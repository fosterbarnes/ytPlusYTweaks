#requires -Version 7.0
# Changes the version.
. "$PSScriptRoot/core/scriptHelper.ps1"
trap { closeOut $_; break }
# $args instead of param(), because PowerShell doesn't pass flags like -++ through.
# When VERSION has a codename, a new one can be typed too.
$codename = if ($appCodename) { $args | Where-Object { $_ -cmatch '^[a-z]{2,10}[A-Z][a-z]{1,9}$' } }
$flag = "$($args | Where-Object { $_ -cne $codename })".Trim()
# At a prompt PowerShell drops a lone --, so look for it in what was typed.
if (-not $flag -and "$($MyInvocation.Statement)" -match '\s--(\s|$)') { $flag = '--' }
if ($flag -in '-h', '-help', '--help') {
    Write-Host @'
bump.ps1                      Patch bump
bump.ps1 major / + / -+       Major bump
bump.ps1 minor / ++ / -++     Minor bump
bump.ps1 patch / +++ / -+++   Patch bump
bump.ps1 -                    Major bump down
bump.ps1 --                   Minor bump down
bump.ps1 ---                  Patch bump down
If VERSION has a codename, it gets a new one. Add your own like this: bump.ps1 patch wittyTeapot
'@
    return
}
$names = @{ major = '+'; minor = '++'; patch = '+++' }
if ($names[$flag]) { $flag = $names[$flag] }
$parts = [int[]]$appVersion.Split('.')
if ($flag -notmatch "^(-?\+{1,$($parts.Count)}|-{1,$($parts.Count)}|)$") { throw "Unknown argument: $flag" }

$down = $flag -match '^-+$'
$size = $flag ? $flag.Length - [int]($flag.StartsWith('-+')) : $parts.Count
if (-not $down) { $parts[$size - 1]++ } elseif ($parts[$size - 1] -gt 0) { $parts[$size - 1]-- } else { throw "$appVersion can't go down there." }
for ($i = $size; $i -lt $parts.Count; $i++) { $parts[$i] = 0 }
$new = $parts -join '.'
if ($appCodename -and !$codename) { $codename = newCodename } # From config.ps1
writeFile $versionFile (($new, $codename | Where-Object { $_ } | ForEach-Object { "$_`n" }) -join '')
Write-Host "Version $appVersion $appCodename -> $new $codename"
closeOut
