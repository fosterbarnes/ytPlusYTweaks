#requires -Version 7.0
# Shared project paths, target selection, versioning and Git operations.
$ErrorActionPreference = 'Stop'

$scriptsDir = Split-Path -Parent $PSScriptRoot
$repoRoot = Split-Path -Parent $scriptsDir
$readme = "$repoRoot/README.md"
$commitFile = "$repoRoot/commit.md"
$releaseFile = "$repoRoot/release.md"
$stateFile = "$scriptsDir/releaseState.json"
$publishFolder = "$repoRoot/publish"
$buildFolder = "$publishFolder/build"
$iconFolder = "$repoRoot/res/icon"
$versionFile = 'VERSION'
$version = "$repoRoot/$versionFile"
$versionContents = (Test-Path -LiteralPath $version) ? [IO.File]::ReadAllText($version).Trim() : ''
$tag = "v$versionContents"

# config.ps1 can change these.
$exeName = $null
$projectType = $null
$targets = $null
$packages = @{}
$supportedTargets = $null
$versionFiles = @{}                # Other files that hold the version, each with a pattern matching only the number.
                                   # When it is there more than once: @{ 'file' = 2, 'pattern' }
$versionPattern = '\d+\.\d+\.\d+' # What a version looks like. $versionFile can also move, for a project that can't have VERSION in its root.
$codenames = $true                 # Release commits have a codename after the version.
$downloads = $null                 # Derived from the target and package lists below.


# --- Files and tools

function runNativeCommand {
    param([Parameter(Mandatory)][string]$FilePath, [Parameter(Mandatory)]$ArgumentList, [Parameter(Mandatory)][string]$Name)
    & $FilePath @ArgumentList
    if ($LASTEXITCODE) { throw "$Name failed (exit $LASTEXITCODE)." }
}

function writeFileNoBom {
    param([Parameter(Mandatory)][string]$LiteralPath, [Parameter(Mandatory)][string]$Content)
    [IO.File]::WriteAllText($LiteralPath, $Content, [Text.UTF8Encoding]::new($false))
}

function deleteDir {
    param([Parameter(Mandatory)][string]$Path)
    if (Test-Path -LiteralPath $Path) { Remove-Item -LiteralPath $Path -Recurse -Force }
}

function openUrl {
    param([Parameter(Mandatory)][string]$Url)
    Start-Process $Url
}

# --- Building

function getHostArchitecture { "$([Runtime.InteropServices.RuntimeInformation]::OSArchitecture)".ToLowerInvariant() }

function getHostPlatform {
    if ($IsWindows) { return 'Windows' }
    if ($IsMacOS) { return 'macOS' }
    if ($IsLinux) { return 'Linux' }
    throw 'Unsupported host platform.'
}

function getConfiguredTargets {
    $known = [ordered]@{ Windows = 'x64','arm64','x86'; macOS = 'universal','arm64','x64'; Linux = 'x64','arm64' }
    foreach ($os in $targets.Keys) {
        if ($os -notin $known.Keys -or !$targets[$os]) { throw "Invalid or empty platform '$os' in scripts/config.ps1." }
    }
    foreach ($os in $known.Keys) {
        $seen = @()
        foreach ($arch in $targets[$os]) {
            if ($arch -isnot [string] -or $arch -notin $known[$os]) { throw "Invalid target $os-$arch." }
            $id = "$os-$($arch.ToLowerInvariant())"
            if ($id -in $seen) { throw "Repeated target $id." }
            if ($supportedTargets -and $id -notin $supportedTargets) { throw "This project cannot build $id." }
            $seen += $id
            $id
        }
    }
}

# Resolve the whole request before running any tools or changing files.
function resolveTargets {
    param([object[]]$Requested, $Platform = (getHostPlatform), $Architecture = (getHostArchitecture))
    $local = @($configuredTargets | Where-Object { $_ -like "$Platform-*" })
    $choices = $configuredTargets -join ' '
    if (!$Requested.Count) {
        $native = "$Platform-$Architecture"
        if ($native -in $local) { $Requested = $native; $reason = 'native' }
        elseif ($Platform -eq 'macOS' -and 'macOS-universal' -in $local) { $Requested = 'macOS-universal'; $reason = 'universal' }
        elseif ($local.Count -eq 1) { $Requested = $local; $reason = 'only configured target on this OS' }
        else { throw "No default for $native. Choose a target from: $choices" }
    } else { $reason = 'requested' }
    $selected = @()
    foreach ($item in $Requested) {
        if ($item -isnot [string] -or $item.Contains(',')) { throw 'Separate targets with spaces.' }
        $found = @($configuredTargets | Where-Object {
            $item -eq 'all' -or $item -eq ($_ -split '-')[0] -or $_ -eq $item -or $_ -eq "$Platform-$item"
        })
        if (!$found.Count) { throw "Unknown or unconfigured target '$item'. Choose from: $choices" }
        foreach ($id in $found) { if ($id -notin $selected) { $selected += $id } }
    }
    Write-Host "Targets ($reason): $($selected -join ' ')"
    $selected
}

function selectTargets($Arguments) {
    $requested = @()
    if ($Arguments.ContainsKey('Target')) { $requested += ,$Arguments.Target }
    foreach ($item in $Arguments.More) { $requested += ,$item }
    resolveTargets -Requested $requested
}

# --- Version and README

# Finds every place $File holds the version. Any other number of places means the pattern is wrong.
function getVersionMatches([string]$File, [string]$Text) {
    $count, $pattern = $versionFiles[$File] -is [array] ? $versionFiles[$File] : (1, $versionFiles[$File])
    $found = [regex]::Matches($Text, $pattern)
    if (!$found.Count) { throw "Could not find the version in $File." }
    if ($found.Count -ne $count) { throw "Ambiguous version in $File. Found $($found.Count) places instead of $count." }
    @{ Pattern = $pattern; Values = @($found.Value) }
}

# Orders versions of any length as text.
function getVersionOrder([string]$Text) { -join ([regex]::Matches($Text, '\d+').Value | ForEach-Object { $_.PadLeft(8, '0') }) }

# Prepare every edit before writing. Cargo.lock and the manifest must agree.
function setVersion {
    param([Parameter(Mandatory)][string]$New)
    if ($New -notmatch "^$versionPattern$") { throw "Invalid version '$New'." }
    $updates = [ordered]@{}
    foreach ($file in $versionFiles.Keys) {
        $path = Join-Path $repoRoot $file
        $text = [IO.File]::ReadAllText($path)
        $found = getVersionMatches $file $text
        if ($found.Values -cne $New) { $updates[$file] = [regex]::Replace($text, $found.Pattern, $New) }
    }
    if ($New -cne $versionContents) {
        $updates[$versionFile] = [IO.File]::ReadAllText($version).Replace($versionContents, $New)
    }
    foreach ($file in $updates.Keys) {
        $path = Join-Path $repoRoot $file
        $reader = [IO.StreamReader]::new($path, [Text.UTF8Encoding]::new($false, $true), $true)
        try { [void]$reader.Peek(); $encoding = $reader.CurrentEncoding } finally { $reader.Dispose() }
        [IO.File]::WriteAllText($path, $updates[$file], $encoding)
        Write-Host "Updated $file to $New"
    }
}

function syncVersion {
    if (Test-Path -LiteralPath $stateFile) { assertVersion; return }
    setVersion $versionContents
}

function assertVersion {
    if ($versionContents -notmatch "^$versionPattern$") { throw "Invalid version '$versionContents' in $versionFile." }
    foreach ($file in $versionFiles.Keys) {
        $found = (getVersionMatches $file ([IO.File]::ReadAllText("$repoRoot/$file"))).Values
        if ($found -cne $versionContents) { throw "$file has version '$($found -join ', ')' instead of $versionContents. Change versions with bump.ps1." }
    }
}

# Use the same asset names for packaging, README links and release verification.
function getDownloads {
    foreach ($os in $packages.Keys) {
        if ($os -notin $targets.Keys) { throw "Packages configured for disabled platform $os." }
    }
    foreach ($id in $configuredTargets) {
        $os, $arch = $id.Split('-')
        $prefix = "$($projectName)_v$($versionContents)_$($id.ToLowerInvariant())"
        $win = "win$($arch.Substring(0,1).ToUpperInvariant())$($arch.Substring(1))"
        $chip = $arch -eq 'arm64' ? 'Arm' : 'Intel'
        if (!$packages[$os]) { throw "No packages configured for $os." }
        $seen = @()
        foreach ($kind in $packages[$os]) {
            if ($kind -in $seen) { throw "Duplicate package $os $kind." }
            $seen += $kind
            $suffix, $button, $label, $row = switch ("$os/$kind") {
                'Windows/installer' { '_installer.exe', "$($win)InstallerExe.svg", 'installer', 1 }
                'Windows/zip'       { '_portable.zip', "$($win)PortableZip.svg", 'portable ZIP', 2 }
                'Windows/exe'       { '_portable.exe', "$($win)PortableExe.svg", 'portable EXE', 2 }
                'macOS/dmg'         { '.dmg', ($arch -eq 'universal' ? 'download.svg' : "macDmg$chip.svg"), 'disk image', 3 }
                'macOS/zip'         { '.app.zip', ($arch -eq 'universal' ? 'zip.svg' : "macApp$chip.svg"), 'app ZIP', 4 }
                'Linux/tar.gz'      { '.tar.gz', 'download.svg', 'archive', 5 }
                default { throw "Unsupported package '$kind' for $os." }
            }
            @{ Target=$id; Kind=$kind; File="$prefix$suffix"; Button=$button; Label="$os $arch $label"; Row=$row }
        }
    }
}

function assertDownloads {
    $assets = @($downloads.File)
    if (!$configuredTargets.Count -or !$assets.Count) { throw 'config.ps1 lists no downloads.' }
    foreach ($id in $configuredTargets) {
        if ($id -notin $downloads.Target) { throw "No downloads configured for $id." }
    }
    foreach ($download in $downloads) {
        if ($download.Target -notin $configuredTargets -or $download.File -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]*$') {
            throw "Invalid release target or filename: $($download.File)"
        }
    }
    if (@($assets | Sort-Object -Unique).Count -ne $assets.Count) { throw 'Duplicate release filenames.' }
}

# The README with this version's download buttons between its Quick Reference markers.
function getReadme {
    $names = @{ 'macOS-arm64' = 'macOS Apple Silicon'; 'macOS-x64' = 'macOS Intel'; 'macOS-universal' = 'macOS Universal (Intel and Apple Silicon)' }
    $headed = @()
    $rows = foreach ($row in $downloads | Group-Object { $_.Row }) {
        # Name the columns once per platform. Some platforms share one button image.
        $os = $row.Group[0].Target.Split('-')[0]
        if ($configuredTargets.Count -gt 1 -and $os -notin $headed) {
            $headed += $os
            "<tr>$(-join ($row.Group.Target | ForEach-Object { "<th>$($names[$_] ?? $_.Replace('-', ' '))</th>" }))</tr>"
        }
        '<tr>'
        foreach ($download in $row.Group) {
            $button = "https://raw.githubusercontent.com/fosterbarnes/res/main/btn/$($download.Button)"
            "<td valign=`"top`"><a href=`"$appURL/releases/download/$tag/$($download.File)`"><img src=`"$button`" width=`"180`" height=`"auto`" alt=`"$($download.Label)`"/></a></td>"
        }
        '</tr>'
    }
    $parts = [IO.File]::ReadAllText($readme) -split '(<!-- (?:End )?Quick Reference -->)'
    if ($parts.Count -ne 5) { throw 'The README needs one pair of Quick Reference markers.' }
    $newLine = $parts[0].Contains("`r`n") ? "`r`n" : "`n"
    $parts[2] = @('', '<table border="0">', '<tbody>') + $rows + @('</tbody>', '</table>', '') -join $newLine
    -join $parts
}

function checkDownloadLinks {
    param([switch]$Refresh)
    if ($Refresh) { updateReadme }
    elseif ($projectType -eq 'Published' -and (getReadme) -cne [IO.File]::ReadAllText($readme)) {
        Write-Host 'README download buttons are out of date. Publication refreshes them automatically.'
    }
}

function updateReadme {
    if ($projectType -ne 'Published') { throw 'Only Published apps manage download buttons.' }
    $updated = getReadme
    if ($updated -cne [IO.File]::ReadAllText($readme)) { writeFileNoBom -LiteralPath $readme -Content $updated }
}

# --- Closing the window

# True when the window was opened only to run the script named $Script, from a shortcut, Explorer or another app.
# False for a script inside another one, in a terminal that was already open, and when an agent runs it.
function testOwnWindow {
    param([string]$Script)
    if (-not $Script -or -not $IsWindows -or [Console]::IsInputRedirected -or [Console]::IsOutputRedirected) { return $false }
    $launch = [Environment]::GetCommandLineArgs() | Select-Object -Skip 1
    if ($launch -match '^[-/]noni') { return $false }
    if (-not ($launch -match "(?<![\w.-])$([regex]::Escape((Split-Path -Leaf $Script)))(?![\w.-])")) { return $false }
    # A terminal that was already open shares its console with this process.
    $native = Add-Type -PassThru -Namespace BaseScripts -Name Console -MemberDefinition @'
[DllImport("kernel32.dll")] public static extern uint GetConsoleProcessList(uint[] ids, uint count);
'@
    $ids = [uint[]]::new(256)
    $count = $native::GetConsoleProcessList($ids, $ids.Length)
    $count -gt 0 -and (Get-Process -Id $PID).Parent.Id -notin $ids
}

# Closes the window a script was opened in, and does nothing in any other window.
#   closeOut             Last line of a script: a short countdown, then closes.
#   closeOut -Seconds 0  Closes right away.
#   closeOut $_          In the script's trap: shows the error and waits for Enter.
function closeOut {
    param([Management.Automation.ErrorRecord]$Failure, [int]$Seconds = 3)
    $script = $MyInvocation.PSCommandPath
    if (-not (testOwnWindow $script)) { return }
    if ($Failure) {
        $Failure | Out-Host
        Write-Host "`n$(Split-Path -Leaf $script) failed. Press Enter to close." -ForegroundColor Red
        # Forget keys that were pressed while the script was still running.
        while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
        [void][Console]::ReadLine()
    } else {
        for ($left = $Seconds; $left -gt 0; $left--) {
            Write-Host "`rClosing in $left..." -NoNewline
            Start-Sleep -Seconds 1
        }
    }
    # Also closes a window that was opened with -NoExit.
    [Environment]::Exit([int][bool]$Failure)
}

# --- Git

function invokeGit { runNativeCommand git $args "git $args" }

# The drafts, the release state and the private remote builder may never end up in a commit.
function assertIgnored {
    $files = @('commit.md', 'release.md', 'scripts/releaseState.json', 'scripts/releaseState.json.tmp', 'scripts/remoteHelper.ps1')
    if (invokeGit ls-files @files) { throw 'A draft, release state or private helper file is staged or tracked.' }
    foreach ($file in $files) {
        git check-ignore -q $file
        if ($LASTEXITCODE) { throw "Missing ignore rule for $file." }
    }
}

# commit.md is the next commit message: a subject, a blank line and an optional body.
function readCommit {
    if (-not (Test-Path -LiteralPath $commitFile)) { return }
    $lines = [IO.File]::ReadAllLines($commitFile)
    if (-not $lines.Count -or -not $lines[0].Trim()) { throw 'Empty commit.md.' }
    if ($lines.Count -gt 1 -and $lines[1].Trim()) { throw 'commit.md needs a blank line after the first line.' }
    @{ Subject = $lines[0].Trim(); Body = (($lines | Select-Object -Skip 2) -join "`n").Trim() }
}

function assertSubject {
    param([Parameter(Mandatory)][string]$Subject, [switch]$Release)
    $prefix = $Release ? "$([regex]::Escape($tag)) $($codenames ? '[a-z]{2,10}[A-Z][a-z]{1,9} ' : '')" : ''
    $part = '[a-z]+\.? > (?! )[^\[\]>;]+(?<! )'
    if ($Subject.Length -gt 100 -or $Subject -match '[^\x20-\x7E]' -or $Subject -cnotmatch "^$prefix\[$part(?:; $part)?\]$") {
        throw "Invalid subject. Expected $($Release ? "$tag $($codenames ? 'firstSecond ' : '')" : '')[label > summary] with up to two labels, in 100 plain characters or fewer."
    }
}

# The tree a commit of everything would have now, worked out in a separate index.
function getSourceTree {
    if ($env:GIT_INDEX_FILE) { throw 'Run outside a Git hook.' }
    $index = Join-Path ([IO.Path]::GetTempPath()) "check-$([guid]::NewGuid()).index"
    $source = invokeGit rev-parse --git-path index
    if (Test-Path -LiteralPath $source) { Copy-Item -LiteralPath $source -Destination $index }
    $env:GIT_INDEX_FILE = $index
    try {
        invokeGit -c core.safecrlf=false add --all
        invokeGit write-tree
    } finally {
        Remove-Item Env:GIT_INDEX_FILE
        Remove-Item -LiteralPath $index -Force
    }
}

function saveCommit {
    param([Parameter(Mandatory)][hashtable]$Notes, [switch]$Amend)
    invokeGit add --all
    assertIgnored
    $options = @(if ($Amend) { '--amend' }; '-m', $Notes.Subject; if ($Notes.Body) { '-m', $Notes.Body })
    invokeGit commit @options
}

# The branch that is checked out, as long as origin is this project on GitHub.
function getPushBranch {
    $origin = @(git config --get-all remote.origin.pushurl)
    if (-not $origin) { $origin = @(git config --get-all remote.origin.url) }
    if ($origin.Count -ne 1 -or $origin[0] -notmatch "^(https://github\.com/|git@github\.com:|ssh://git@github\.com/)$([regex]::Escape($ghRepo))(\.git)?/?$") {
        throw "Expected origin to push to $ghRepo on GitHub."
    }
    $branch = invokeGit branch --show-current
    if (-not $branch) { throw 'No branch is checked out.' }
    $branch
}

# The commit GitHub has for the branch. Nothing before its first push.
function getRemoteHead {
    param([Parameter(Mandatory)][string]$Branch)
    $ref = invokeGit ls-remote origin "refs/heads/$Branch"
    if ($ref) { ($ref -split '\s')[0] }
}

function assertAncestor {
    param([Parameter(Mandatory)][string]$Hash)
    git merge-base --is-ancestor $Hash HEAD
    if ($LASTEXITCODE) { throw "This branch does not contain $Hash. Fetch, and check whether the history has split." }
}

function assertPushed {
    param([Parameter(Mandatory)][string]$Branch)
    if ((getRemoteHead $Branch) -cne (invokeGit rev-parse HEAD)) { throw "origin/$Branch does not have the latest commit." }
}

function pushBranch {
    param([Parameter(Mandatory)][string]$Branch)
    invokeGit push --set-upstream origin "HEAD:refs/heads/$Branch"
    assertPushed $Branch
}

# --- This project

. "$scriptsDir/config.ps1"
if ($versionFile -ne 'VERSION') {
    $version = "$repoRoot/$versionFile"
    $versionContents = [IO.File]::ReadAllText($version).Trim()
    $tag = "v$versionContents"
}
if ($projectType -isnot [string] -or $projectType -notin 'Versioned', 'Published') { throw "Invalid project type '$projectType' in scripts/config.ps1. Expected Versioned or Published." }
if ($targets -isnot [hashtable]) { throw 'Expected a $targets table in scripts/config.ps1.' }
$configuredTargets = @(getConfiguredTargets)
if ($exeName -and !$configuredTargets.Count) { throw 'Configure targets in scripts/config.ps1.' }
$ghRepo = "$appPublisher/$repoName"
$appURL = "https://github.com/$ghRepo"
$downloads ??= @(getDownloads)

Set-Location -LiteralPath $repoRoot
