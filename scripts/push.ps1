#requires -Version 7.0
# Commit and push by hand. The same in every project.
param([Parameter(Position = 0)][string]$Message, [Alias('n')][switch]$DryRun, [Alias('h')][switch]$Help)
if ($Help) {
    Write-Host @'
push.ps1 [message] [-DryRun]: commits everything and pushes. Without a message it uses commit.md, or asks.
commit.md is deleted once it is committed. With nothing to commit, it pushes the commits that are left.
'@
    return
}
. "$PSScriptRoot/helpers/scriptHelper.ps1"
trap { closeOut $_; break }
if (Test-Path -LiteralPath $stateFile) { throw 'Finish the pending release first. See pushRelease.ps1 -h.' }
assertIgnored
$branch = getPushBranch
$changes = @(invokeGit --no-optional-locks status --short)
if ($changes) {
    $typed = $Message.Trim()
    $notes = $typed ? @{ Subject = $typed } : (readCommit)
    if ($DryRun) {
        $changes
        Write-Host "Would commit everything: $($notes ? $notes.Subject : '<asks for a message>')"
    } else {
        $notes ??= @{ Subject = (Read-Host 'Commit message').Trim() }
        if (-not $notes.Subject) { throw 'A commit message is needed.' }
        saveCommit $notes
        if (-not $typed -and (Test-Path -LiteralPath $commitFile)) { Remove-Item -LiteralPath $commitFile }
    }
}
if ($DryRun) { Write-Host "Would push to origin/$branch"; return }
pushBranch $branch
openUrl $appURL
closeOut
