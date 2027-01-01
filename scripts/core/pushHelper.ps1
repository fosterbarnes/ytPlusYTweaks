# Git, pushing and releasing. People and agents use the same functions. Agents are never asked anything.

# --- Git

function invokeGit { runNativeCommand git $args "git $args" }

function testRepo {
    $top = git rev-parse --show-toplevel 2>$null
    [bool]($top -and [IO.Path]::GetFullPath($top) -eq [IO.Path]::GetFullPath($repoRoot))
}

function getChanges { invokeGit --no-optional-locks status --short --untracked-files=all }

# A hash of every file that would be committed now. The README is left out, because a release changes it.
function getSource {
    $index = Join-Path ([IO.Path]::GetTempPath()) "source-$([guid]::NewGuid()).index"
    $current = invokeGit rev-parse --git-path index
    if (Test-Path -LiteralPath $current) { Copy-Item -LiteralPath $current -Destination $index }
    $env:GIT_INDEX_FILE = $index
    try {
        invokeGit -c core.safecrlf=false add --all
        invokeGit rm --cached --quiet -f --ignore-unmatch README.md
        invokeGit write-tree
    } finally {
        Remove-Item Env:GIT_INDEX_FILE
        Remove-Item -LiteralPath $index -Force -ErrorAction Ignore
    }
}

# Checks that this is ready to push, and returns the branch and the commit GitHub has. Changes nothing.
function getBranch {
    if (!(testRepo)) { throw "This folder isn't a Git repo yet. Create $ghRepo on GitHub, then run: git init -b main && git remote add origin $appURL" }
    $origin = (git config remote.origin.pushurl) ?? (git config remote.origin.url)
    if (!$origin) { throw "This project isn't connected to GitHub yet. Create $ghRepo there, then run: git remote add origin $appURL" }
    if ($origin -notmatch "github\.com[:/]$([regex]::Escape($ghRepo))(\.git)?/?$") { throw "This folder pushes to $origin instead of $ghRepo." }
    foreach ($draft in 'commit.md', 'release.md') {
        git check-ignore -q $draft
        if ($LASTEXITCODE) { throw "$draft would end up in the commit. Add /$draft to .gitignore." }
    }
    $name = invokeGit branch --show-current
    if (!$name) { throw 'No branch is checked out.' }
    $remote = "$(invokeGit ls-remote origin "refs/heads/$name")".Split("`t")[0]
    if ($remote) {
        git merge-base --is-ancestor $remote HEAD 2>$null
        if ($LASTEXITCODE) { throw "GitHub has commits that this PC doesn't. Run git pull, then try again." }
    }
    @{ Name = $name; Remote = $remote }
}

# The version GitHub has. Nothing before the first push.
function getPushedVersion($Branch) { if ($Branch.Remote) { "$(git show "$($Branch.Remote):VERSION" 2>$null | Select-Object -First 1)".Trim() } }

# --- Commit messages

# commit.md holds a subject, a blank line and an optional body.
function readCommit {
    if (!(Test-Path -LiteralPath $commitFile)) { return }
    $subject, $blank, $body = [IO.File]::ReadAllText($commitFile).Replace("`r", '').Trim() -split "`n", 3
    if (!$subject) { throw 'commit.md is empty.' }
    if ("$blank".Trim()) { throw 'commit.md needs a blank line after the first line.' }
    @{ Subject = $subject.Trim(); Body = "$body".Trim(); File = $true }
}

# What was typed, then commit.md, and otherwise asks.
function askCommit([string]$Typed, [string]$Default) {
    if ($Typed.Trim()) { return @{ Subject = $Typed.Trim() } }
    $notes = readCommit
    if ($notes) { Write-Host "Using commit.md: $($notes.Subject)"; return $notes }
    $question = $Default ? "Commit message (Enter for just $Default)" : 'Commit message'
    $answer = "$(Read-Host $question)".Trim()
    if (!$answer) { $answer = $Default }
    if (!$answer) { throw 'Nothing was committed, because there was no message.' }
    @{ Subject = $answer }
}

# Agents have to write commit.md, in this format. People can write what they like.
function readAgentCommit([switch]$Release) {
    $notes = readCommit
    if (!$notes) { throw 'Missing commit.md.' }
    # $codenames = $false in config.ps1 leaves the codename out.
    $codename = $codenames -eq $false ? '' : $appCodename ? "$appCodename " : '[a-z]{2,10}[A-Z][a-z]{1,9} '
    $prefix = $Release ? "$([regex]::Escape($tag)) $codename" : ''
    $part = '[a-z]+\.? > (?! )[^\[\]>;]+(?<! )'
    if ($notes.Subject.Length -gt 100 -or $notes.Subject -match '[^\x20-\x7E]' -or $notes.Subject -cnotmatch "^$prefix\[$part(?:; $part)?\]$") {
        throw "Invalid subject. Expected $($Release ? "$tag $($codename ? "$($appCodename ?? 'firstSecond') " : '')" : '')[label > summary] with up to two labels, in 100 plain characters or fewer."
    }
    $notes
}

# --- Pushing

# Commits everything, when there is a message for it, and pushes.
function pushAll($Branch, $Notes) {
    if ($Notes) {
        invokeGit add --all
        $message = @('-m', $Notes.Subject; if ($Notes.Body) { '-m', $Notes.Body })
        invokeGit commit --quiet @message
        if ($Notes.File) { Remove-Item -LiteralPath $commitFile }
    }
    if ($Branch.Remote -and $Branch.Remote -ceq (invokeGit rev-parse HEAD)) { Write-Host 'Everything is already on GitHub.'; return }
    invokeGit push --quiet --set-upstream origin "HEAD:refs/heads/$($Branch.Name)"
    Write-Host "Pushed $($Branch.Name) to $appURL" -ForegroundColor Green
}

# --- Releases

function askYes([string]$Question) { "$(Read-Host "$Question (y/n)")".Trim() -in 'y', 'yes' }

function enableReleases {
    $config = "$PSScriptRoot/config.ps1"
    $text = [IO.File]::ReadAllText($config)
    if (!$text.Contains("`$projectType = 'Versioned'")) { throw "Set `$projectType to 'Published' in core/config.ps1 first." }
    writeFile $config $text.Replace("`$projectType = 'Versioned'", "`$projectType = 'Published'")
}

# Looks at GitHub's releases and stops when this version can't be released. Returns the previous tag and any unfinished draft.
function getReleases {
    if (!(Get-Command gh -ErrorAction SilentlyContinue)) { throw 'Releases need the GitHub CLI. Get it from https://cli.github.com and run: gh auth login' }
    $list = runNativeCommand gh @('release', 'list', '--repo', $ghRepo, '--limit', '100', '--json', 'tagName,isDraft,isLatest') 'Reading the GitHub releases'
    $all = @($list | ConvertFrom-Json)
    $previous = ($all | Where-Object isLatest).tagName
    if ($previous -match '^v\d+\.\d+\.\d+$' -and [version]$appVersion -le [version]$previous.TrimStart('v')) { throw "$previous is already released. Run bump.ps1 for a newer version." }
    if (invokeGit ls-remote origin "refs/tags/$tag") { throw "GitHub already has a tag $tag. Run bump.ps1 for a newer version." }
    @{ Previous = $previous; Draft = [bool]($all | Where-Object { $_.isDraft -and $_.tagName -ceq $tag }) }
}

function getSystemName($Architecture) {
    switch ($Architecture) { 'mac' { 'macOS' } 'linux' { 'Linux' } default { "Windows $_" } }
}

# The buttons for the downloads of one architecture. The images are in https://github.com/fosterbarnes/res
function getButtons($Architecture) {
    foreach ($file in getPackage $Architecture) {
        $type = [IO.Path]::GetExtension($file).TrimStart('.')
        $images = if ($Architecture -in 'x64', 'arm64', 'x86' -and $type -in 'exe', 'zip') {
            $kind = $file -like '*installer.exe' ? 'Installer' : 'Portable'
            "win$($Architecture.Substring(0, 1).ToUpper())$($Architecture.Substring(1))$kind$($type.Substring(0, 1).ToUpper())$($type.Substring(1))"
        } elseif ($Architecture -eq 'mac' -and $type -eq 'zip') { 'macAppArm', 'macAppIntel' } # One app for both kinds of Mac
        else { $type.Substring(0, 1).ToLower() + $type.Substring(1) }
        foreach ($image in $images) {
            "<a href=`"$appURL/releases/download/$tag/$file`"><img src=`"https://raw.githubusercontent.com/fosterbarnes/res/main/btn/$image.svg`" width=`"180`" height=`"auto`" alt=`"$file`"/></a>"
        }
    }
}

# The README with download buttons for this version between its Quick Reference markers.
function getReadme {
    # A column for each architecture, or everything in one row when there is only one.
    $columns = @(foreach ($arch in $architectures) { , @(getButtons $arch) })
    if ($columns.Count -eq 1) { $columns = @($columns[0] | ForEach-Object { , @($_) }) }
    $rows = @(if ($architectures.Count -gt 1) { "<tr>$(-join ($architectures | ForEach-Object { "<th>$(getSystemName $_)</th>" }))</tr>" })
    for ($row = 0; $row -lt ($columns | ForEach-Object { $_.Count } | Measure-Object -Maximum).Maximum; $row++) {
        $rows += '<tr>'
        foreach ($column in $columns) { $rows += "<td valign=`"top`">$($column[$row])</td>" }
        $rows += '</tr>'
    }
    $parts = [IO.File]::ReadAllText($readme) -split '(<!-- (?:End )?Quick Reference -->)'
    if ($parts.Count -ne 5) { throw 'The README needs one pair of Quick Reference markers.' }
    $parts[2] = (@('', '<table border="0">', '<tbody>') + $rows + @('</tbody>', '</table>', '')) -join "`n"
    -join $parts
}

# Asks for release notes and saves them in release.md, unless that already has some.
function askReleaseNotes {
    if ((Test-Path -LiteralPath $releaseFile) -and [IO.File]::ReadAllText($releaseFile).Trim()) { Write-Host 'Using release.md for the release notes.'; return }
    Write-Host 'Release notes: what changed for the people using the app? One change per line. Press Enter on an empty line to finish.'
    $lines = @(while ($line = "$(Read-Host '-')".Trim()) { $line -match '^[-#*] ?' ? $line : "- $line" })
    if (!$lines) { throw 'Nothing was released, because there were no release notes.' }
    writeFile $releaseFile (($lines -join "`n") + "`n")
}

function getReleaseNotes([string]$Previous) {
    $text = (Test-Path -LiteralPath $releaseFile) ? [IO.File]::ReadAllText($releaseFile).Replace("`r", '').Trim() : ''
    if (!$text) { throw 'Missing or empty release.md. Write the release notes first.' }
    if ($Previous) { $text += "`n`n**Full changelog:** [$Previous...$tag]($appURL/compare/$Previous...$tag)" }
    $text
}

# GitHub's tool uploads to a hidden draft first, and only makes the release and its tag public when every file is there.
function publishRelease([string]$Title, [string]$Text, [bool]$Draft) {
    if ($Draft) { runNativeCommand gh @('release', 'delete', $tag, '--repo', $ghRepo, '--yes') 'Removing the unfinished draft' }
    $notesFile = "$publishFolder/notes.md"
    writeFile $notesFile $Text
    $files = getPackageFiles | ForEach-Object { "$publishFolder/$_" }
    runNativeCommand gh (@('release', 'create', $tag, '--repo', $ghRepo, '--target', (invokeGit rev-parse HEAD), '--title', $Title, '--notes-file', $notesFile) + $files) 'Publishing the release'
    Remove-Item -LiteralPath $notesFile, $releaseFile
    Write-Host "Published $Title." -ForegroundColor Green
}
