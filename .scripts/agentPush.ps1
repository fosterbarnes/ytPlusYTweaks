#requires -Version 7.0
# Non-interactive push for the agent-push skill. agentPush.json beside this script says which
# optional steps this repo has (none: no build notes, version, tags, tests or wiki); -Context prints
# the steps plus what the agent needs to write buildNotes.txt. The default mode validates the
# message, commits changes and pushes. -Quick allows a subject-only message.
[CmdletBinding()]
param([switch]$Context, [switch]$Quick, [string]$ApprovedRange)
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $root
$message = Join-Path $root 'buildNotes.txt'
$settings = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'agentPush.json') -Raw | ConvertFrom-Json
$optional = @($settings.PSObject.Properties | Where-Object Value | ForEach-Object Name)
if ($optional) { throw "agentPush.json turns on steps this script does not run: $($optional -join ', ')" }

function Invoke-Git {
  git @args
  if ($LASTEXITCODE) { throw "git $args failed." }
}

# Review and push the same branch. Pin both ends so approval cannot cover a different set of commits.
$branch = Invoke-Git symbolic-ref --quiet --short HEAD
$upstream = Invoke-Git rev-parse --symbolic-full-name '@{u}'
if ($upstream -cne "refs/remotes/origin/$branch") { throw "Expected origin/$branch as upstream, found $upstream." }
$base = Invoke-Git rev-parse $upstream
$tip = Invoke-Git rev-parse HEAD
if ((Invoke-Git merge-base $base $tip) -ne $base) { throw "Branch is behind or diverged from origin/$branch." }
$range = "$base..$tip"
$unpushed = @(Invoke-Git log --reverse --format='%h %s' $range)
$needsApproval = [bool]($unpushed | Where-Object { $_ -notmatch '^\w+ checkpoint:' })
$fold = $unpushed.Count -gt 0 -and -not $needsApproval
$changes = @(Invoke-Git status --short)
$newCommit = $fold -or $changes.Count -gt 0
$lastSubject = Invoke-Git log -1 --format=%s

function Test-NewMessage {
  if (-not (Test-Path -LiteralPath $message)) { return $false }
  $first = [string]([IO.File]::ReadAllLines($message)[0])
  return [bool]$first.Trim() -and $first.Trim() -ne $lastSubject
}

if ($Context) {
  "branch: $branch"
  if (-not $newCommit -and -not $unpushed) { 'Nothing to commit or push.'; return }
  if ($newCommit) {
    'steps: message, push'
    'line 1: a plain summary, 72 characters or fewer'
    if (-not $Quick) { 'Follow with a blank line and a non-empty body.' }
    'message file: buildNotes.txt at the repo root (git-ignored)'
  } else { 'steps: push' }
  '--- status'
  $changes
  '--- last 10 subjects'
  git log -10 --format=%s
  '--- last commit message (style sample)'
  git log -1 --format=%B
  if ($fold) { "NOTE: $($unpushed.Count) checkpoint commit(s) will be folded into this push." }
  if ($needsApproval) {
    'ACTION: Ask before pushing these existing commits unchanged:'
    $unpushed
    "After approval, pass -ApprovedRange $range"
  }
  if ($newCommit -and (Test-NewMessage)) { 'WARN: buildNotes.txt already holds a new message; overwrite it.' }
  return
}

# Fail on a bad message or state before anything else runs.
if (($needsApproval -or $ApprovedRange) -and $ApprovedRange -cne $range) {
  throw 'Missing or stale approval. Run -Context and confirm the listed commits before pushing.'
}
if (-not $newCommit -and -not $unpushed) { throw 'Nothing to commit or push.' }
if ($newCommit) {
  if (-not (Test-NewMessage)) { throw 'buildNotes.txt (repo root) has no new message: missing, empty, or line 1 matches the last commit.' }
  $lines = [IO.File]::ReadAllLines($message)
  if ($lines[0].Trim().Length -gt 72) { throw "Line 1 is $($lines[0].Trim().Length) characters; keep it to 72 or fewer." }
  if ($lines.Count -gt 1 -and $lines[1].Trim()) { throw 'Leave a blank line after the subject.' }
  if (-not $Quick -and ($lines.Count -lt 3 -or -not ($lines[2..($lines.Count - 1)] -join '').Trim())) {
    throw 'buildNotes.txt needs line 1, one blank line, then a non-empty body.'
  }
}

if ((Invoke-Git rev-parse HEAD) -ne $tip -or (Invoke-Git symbolic-ref --short HEAD) -cne $branch) {
  throw 'Branch changed during checks. Run -Context again.'
}
if ($newCommit) {
  Invoke-Git add -A
  if ($fold) {
    if ((Invoke-Git write-tree) -eq (Invoke-Git rev-parse "$base^{tree}")) { throw 'Checkpoints have no net changes.' }
    Invoke-Git reset -q --soft $base
    "Folded $($unpushed.Count) checkpoint commit(s)."
  }
  Invoke-Git commit -q -F $message
  $tip = Invoke-Git rev-parse HEAD
}
Invoke-Git push -q origin "${tip}:refs/heads/$branch"

"--- pushed to origin/$branch"
Invoke-Git log --reverse --format='%h %B' --name-status "$base..$tip"
