#requires -Version 7.0
param([Parameter(Position = 0)][string]$Message, [switch]$Agent, [Alias('h')][switch]$Help)
if ($Help) {
    Write-Host @'
push.ps1 [message]: commits everything and pushes it to GitHub. Asks for a message if you don't give one.
It uses commit.md as the message if that file exists. -Agent is for agents: it asks nothing and needs commit.md.
'@
    return
}
. "$PSScriptRoot/core/scriptHelper.ps1"
trap { closeOut $_; break }
$branch = getBranch
$changes = getChanges
$changes
$pushed = getPushedVersion $branch
if ($Agent -and $pushed -and $pushed -cne $appVersion) { throw "The version changed from $pushed to $appVersion. Use pushRelease.ps1 -Agent." }
$notes = if ($changes) { $Agent ? (readAgentCommit) : (askCommit $Message) }
pushAll $branch $notes
if (!$Agent) { openUrl $appURL }
closeOut
