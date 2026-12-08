#requires -Version 7.0
# Non-interactive push for the agent-push skill. agentPush.json beside this script says which
# optional steps this repo has (none: no build notes, version, tags, tests or wiki); -Context prints
# the steps plus what the agent needs to write buildNotes.txt. The default mode validates the
# message, folds checkpoint commits, commits every change by path, and pushes.
param([switch]$Context)
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $root
$message = Join-Path $root 'buildNotes.txt'
$lastSubject = (git log -1 --format=%s 2>$null)
$settings = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'agentPush.json') -Raw | ConvertFrom-Json
$optional = @($settings.PSObject.Properties | Where-Object Value | ForEach-Object Name)
if ($optional) { throw "agentPush.json turns on steps this script does not run: $($optional -join ', ')" }

# Commits since the last push. All `checkpoint:` commits (core "Local commits") are folded back into
# uncommitted changes before the push; any other commit stops the push for the user to decide.
$unpushed = @(git log '@{u}..HEAD' --format=%s)
if ($LASTEXITCODE) { throw 'git log @{u}..HEAD failed: the branch needs an upstream.' }
$strangers = @($unpushed | Where-Object { $_ -notlike 'checkpoint:*' })

function Test-NewMessage {
  if (-not (Test-Path -LiteralPath $message)) { return $false }
  $first = @([IO.File]::ReadAllLines($message))[0]
  return [bool]$first.Trim() -and $first.Trim() -ne $lastSubject
}

if ($Context) {
  "branch: $(git branch --show-current)"
  'steps: message, push'
  'line 1: a plain summary, 72 characters or fewer'
  'message file: buildNotes.txt at the repo root (git-ignored)'
  '--- status'
  git status --short
  '--- last 10 subjects'
  git log -10 --format=%s
  '--- last commit message (style sample)'
  git log -1 --format=%B
  if ($unpushed -and -not $strangers) { "NOTE: $($unpushed.Count) checkpoint commit(s) will be folded into this push." }
  if ($strangers) { "ACTION: unpushed commits that are not checkpoints; ask the user before pushing: $($strangers -join ' | ')" }
  if (Test-NewMessage) { 'WARN: buildNotes.txt already holds a new message; overwrite it.' }
  return
}

# Fail on a bad message or state before anything else runs.
if ($strangers) { throw "Unpushed commits that are not checkpoints: $($strangers -join ' | '). Ask the user." }
if (-not (Test-NewMessage)) { throw 'buildNotes.txt (repo root) has no new message: missing, empty, or line 1 matches the last commit.' }
$lines = @([IO.File]::ReadAllLines($message))
if ($lines[0].Trim().Length -gt 72) { throw "Line 1 is $($lines[0].Trim().Length) characters; keep it to 72 or fewer." }
if ($lines.Count -lt 3 -or $lines[1].Trim() -or -not ($lines[2..($lines.Count - 1)] -join '').Trim()) {
  throw 'buildNotes.txt needs line 1, one blank line, then a non-empty body.'
}

if ($unpushed) {
  git reset -q --soft '@{u}'
  if ($LASTEXITCODE) { throw 'git reset --soft @{u} (fold checkpoints) failed.' }
  if (git log '@{u}..HEAD' --format=%s) { throw 'Checkpoint fold left commits ahead of the upstream.' }
  "Folded $($unpushed.Count) checkpoint commit(s)."
}

# Stage every change by path, then commit and push. Entries already fully staged (work-tree column
# blank) are skipped: git add refuses a staged removal whose path is now in .gitignore.
$entries = @(git status --porcelain=v1 -z | ForEach-Object { $_ -split "`0" } | Where-Object { $_ })
if (-not $entries) { throw 'Nothing to commit.' }
$paths = @(for ($i = 0; $i -lt $entries.Count; $i++) {
  $entry = $entries[$i]
  if ($entry[0] -in 'R', 'C') { $i++ } # the next entry is the source path, with no status prefix
  if ($entry[1] -ne ' ') { $entry.Substring(3) }
})
if ($paths) {
  git add -- @paths
  if ($LASTEXITCODE -ne 0) { throw 'git add failed.' }
}
git commit -q -F $message
if ($LASTEXITCODE -ne 0) { throw 'git commit failed.' }
$branch = git branch --show-current
git push -q origin $branch
if ($LASTEXITCODE -ne 0) { throw 'git push failed.' }

"--- pushed $(git rev-parse --short=7 HEAD) to origin/$branch"
git show -s --format=%B HEAD
git show --name-status --format= HEAD
