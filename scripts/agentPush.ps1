#requires -Version 7.0
# Commit and push for agents. The same in every project.
param([switch]$Release, [Alias('n')][switch]$DryRun, [string]$AmendCommit, [Alias('h')][switch]$Help)
if ($Help) {
    Write-Host @'
agentPush.ps1            Commits everything with commit.md and pushes. The version has to stay the same.
agentPush.ps1 -Release   Versioned: commit and push the prepared version. Published also needs release.md:
                         checks, README buttons, commit, build, push, publish. Repeat it to resume.
-DryRun                  Checks and shows what would happen. Changes and builds nothing.
-AmendCommit <hash>      With -Release, after a failed build: puts the fix into that unpushed release
                         commit. Takes the full hash. commit.md is only needed to change the message.

commit.md    A subject, a blank line and an optional body. Never used as release notes.
             Subject: [label > summary], or vX.Y.Z firstSecond [label > summary] for a release.
release.md   What changed for the people using the app. The changelog link is added.
Both go in the project root, are ignored by Git, and are deleted once they are used.
Everything that isn't ignored gets committed, so review the changes first.
'@
    return
}
. "$PSScriptRoot/helpers/scriptHelper.ps1"
$publish = $Release -and $projectType -eq 'Published'
if ($publish -and -not (Test-Path -LiteralPath "$PSScriptRoot/pushRelease.ps1")) { throw 'Missing scripts/pushRelease.ps1 in a Published project.' }
if ((Test-Path -LiteralPath $stateFile) -and !$publish) { throw 'Resume the pending release with -Release in its original Published configuration.' }
if ($AmendCommit -and -not $publish) { throw '-AmendCommit needs -Release.' }
assertIgnored

$branch = getPushBranch
$base = getRemoteHead $branch
$started = [bool](git rev-parse -q --verify HEAD)
if ($base) { assertAncestor $base }
$outgoing = @(if ($base) { invokeGit log --reverse --format='%h %s' "$base..HEAD" }
    elseif ($started) { invokeGit log --reverse --format='%h %s' HEAD --not --remotes=origin })
$changes = @(invokeGit --no-optional-locks status --short --untracked-files=all)
Write-Host "$branch -> origin/$branch, outgoing commits and changes:"
$outgoing
$changes
if ($publish) {
    & "$PSScriptRoot/pushRelease.ps1" -Agent -DryRun:$DryRun -AmendCommit $AmendCommit
    return
}

$pushedVersion = if ($base) { "$(git show "${base}:$versionFile" 2>$null)".Trim() }
if ($Release) {
    if ($exeName -and !(Test-Path -LiteralPath "$PSScriptRoot/check.ps1")) { throw 'Missing application checks in scripts/check.ps1.' }
    assertVersion
    if (!$changes -and $started -and $base -cne (invokeGit rev-parse HEAD)) {
        assertSubject (invokeGit log -1 --format=%s) -Release
    }
    if ($pushedVersion -eq $versionContents) { throw 'Prepare a new VERSION with bump.ps1 before a versioned push.' }
}
if (!$Release -and $pushedVersion -and $versionContents -cne $pushedVersion) { throw "The version changed ($pushedVersion to $versionContents). Use -Release." }
if (-not $changes -and ($base -ceq (git rev-parse -q --verify HEAD) -or -not $started)) { throw 'Nothing to commit or push.' }
if ($changes) {
    $notes = readCommit
    if (-not $notes) { throw 'Missing commit.md.' }
    assertSubject $notes.Subject -Release:$Release
    Write-Host "$($notes.Subject)`n$($notes.Body)"
}
$before = $null
if ($Release -and (Test-Path -LiteralPath "$PSScriptRoot/check.ps1")) {
    if ($DryRun) { Write-Host 'Would run application checks' }
    else {
        $before = getSourceTree
        & "$PSScriptRoot/check.ps1" all
        if ($before -cne (getSourceTree)) { throw 'Files changed during the checks. Review the changes.' }
    }
}
if ($changes) {
    if (-not $DryRun) {
        saveCommit $notes
        if ($before -and (invokeGit rev-parse 'HEAD^{tree}') -cne $before) { throw 'The commit differs from the checked files.' }
        Remove-Item -LiteralPath $commitFile
    }
}
if ($DryRun) { Write-Host "Would push to origin/$branch"; return }
pushBranch $branch
