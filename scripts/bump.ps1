#requires -Version 7.0
# Changes the version. The same in every project.
. "$PSScriptRoot/helpers/scriptHelper.ps1"
trap { closeOut $_; break }
# $args instead of param(), because PowerShell doesn't pass flags like -++ through.
$flag = "$args".Trim()
# At a prompt PowerShell drops a lone --, so look for it in what was typed.
if (-not $flag -and "$($MyInvocation.Statement)" -match '\s--\s*$') { $flag = '--' }
if ($flag -in '-h', '-help', '--help') {
    Write-Host @'
bump.ps1                      Patch bump, or the last number of a longer version
bump.ps1 major / + / -+       Major bump
bump.ps1 minor / ++ / -++     Minor bump
bump.ps1 patch / +++ / -+++   Patch bump
bump.ps1 -                    Major bump down
bump.ps1 --                   Minor bump down
bump.ps1 ---                  Patch bump down
A version with more numbers takes more signs, such as ++++ for the fourth.
'@
    return
}
$names = @{ major = '+'; minor = '++'; patch = '+++' }
if ($names[$flag]) { $flag = $names[$flag] }
$parts = [int[]][regex]::Matches($versionContents, '\d+').Value
if ($flag -notmatch "^(-?\+{1,$($parts.Count)}|-{1,$($parts.Count)}|)$") { throw "Unknown argument: $flag" }
if (Test-Path -LiteralPath $stateFile) { throw 'Finish the pending release before changing the version.' }

$down = $flag -match '^-+$'
$size = $flag ? $flag.Length - [int]($flag.StartsWith('-+')) : $parts.Count
if (-not $down) { $parts[$size - 1]++ } elseif ($parts[$size - 1] -gt 0) { $parts[$size - 1]-- } else { throw "$versionContents can't go down there." }
for ($i = $size; $i -lt $parts.Count; $i++) { $parts[$i] = 0 }
$position = @{ Next = 0 }
$new = [regex]::Replace($versionContents, '\d+', { $parts[$position.Next++] })
setVersion $new
Write-Host "Version $versionContents -> $new"
closeOut
