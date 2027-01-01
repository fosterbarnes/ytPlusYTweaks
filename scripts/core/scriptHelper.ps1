# The basics. Every script starts by loading this file, which loads the rest.
$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$versionFile = "$repoRoot/VERSION"
$readme = "$repoRoot/README.md"
$commitFile = "$repoRoot/commit.md"
$releaseFile = "$repoRoot/release.md"
$publishFolder = "$repoRoot/publish"
$iconFolder = "$repoRoot/res/icon"

function runNativeCommand {
    param([Parameter(Mandatory)][string]$FilePath, [Parameter(Mandatory)]$ArgumentList, [Parameter(Mandatory)][string]$Name)
    & $FilePath @ArgumentList
    if ($LASTEXITCODE) { throw "$Name failed (exit $LASTEXITCODE)." }
}

function writeFile([string]$Path, [string]$Text) { [IO.File]::WriteAllText($Path, $Text, [Text.UTF8Encoding]::new($false)) }

function openUrl([string]$Url) { Start-Process $Url }

# x64, arm64 and x86 are Windows. The others are called mac and linux.
function getHostArchitecture {
    if ($IsMacOS) { return 'mac' }
    if ($IsLinux) { return 'linux' }
    "$([Runtime.InteropServices.RuntimeInformation]::OSArchitecture)".ToLowerInvariant()
}

# Turns what was typed after a script, such as "x64 arm64" or "all", into a list. Nothing typed means the kind this PC has.
function selectArchitectures([string[]]$Typed) {
    if (!$Typed) { $own = getHostArchitecture; return $own -in $architectures ? $own : $architectures }
    if ('all' -in $Typed) { return $architectures }
    foreach ($one in $Typed) { if ($one -notin $architectures) { throw "Unknown architecture '$one'. Choose from: $($architectures -join ' ') all" } }
    $Typed.ToLowerInvariant() | Select-Object -Unique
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

# --- The rest

# A project that only uses push.ps1 has no version, no architectures and no buildHelper.ps1.
# VERSION can have a codename on its second line, for an app that shows it or has it in its download names.
$appVersion, $appCodename = (Test-Path -LiteralPath $versionFile) ? [IO.File]::ReadAllLines($versionFile).Trim() : ''

. "$PSScriptRoot/config.ps1"
if ($architectures) { . "$PSScriptRoot/buildHelper.ps1" }
. "$PSScriptRoot/pushHelper.ps1"

if (($appVersion -or $architectures) -and $appVersion -notmatch '^\d+\.\d+\.\d+$') { throw "VERSION should look like 1.2.3, not '$appVersion'." }
$tag = "v$appVersion"
$ghRepo = "$appPublisher/$repoName"
$appURL = "https://github.com/$ghRepo"

Set-Location -LiteralPath $repoRoot
