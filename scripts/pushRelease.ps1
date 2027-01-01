#requires -Version 7.0
param([switch]$Agent, [Alias('h')][switch]$Help)
if ($Help) {
    Write-Host @'
pushRelease.ps1: commits everything, pushes it and publishes this version as a GitHub release.
It runs prePush if that's still needed, asks for a commit message and release notes, and shows you
everything before it asks whether to publish. If something goes wrong, fix it and run it again.
commit.md and release.md are used instead of asking, if they exist.
-Agent is for agents: it asks nothing and needs both files. In a Versioned project it checks, commits and
pushes the new version, without a GitHub release.
'@
    return
}
. "$PSScriptRoot/core/scriptHelper.ps1"
trap { closeOut $_; break }

if ($Agent -and $projectType -eq 'Versioned') {
    $branch = getBranch
    if ((getPushedVersion $branch) -ceq $appVersion) { throw "Version $appVersion is already pushed. Run bump.ps1 first." }
    $notes = if (getChanges) { readAgentCommit -Release }
    checkProject $architectures
    pushAll $branch $notes
    return
}
$branch = getBranch
if ($projectType -ne 'Published') {
    if (!(askYes "$projectName doesn't make GitHub releases yet. Turn that on?")) { Write-Host 'Nothing changed.'; closeOut; return }
    enableReleases
}

# Look before doing anything.
$notes = $null
$releases = getReleases
$needsCommit = (getChanges) -or (getReadme) -cne [IO.File]::ReadAllText($readme)
if ($Agent) {
    $notes = if ($needsCommit) { readAgentCommit -Release }
    [void](getReleaseNotes)
}
if (!(testPrepared)) {
    Write-Host "publish/ isn't up to date, so prePush runs first."
    runPrePush
}

# The text
if (!$Agent) {
    if ($needsCommit) {
        $notes = askCommit -Default $tag
        if (!$notes.Subject.StartsWith($tag)) { $notes.Subject = "$tag $($notes.Subject)" }
    }
    askReleaseNotes
}
$text = getReleaseNotes $releases.Previous
$subject = $needsCommit ? $notes.Subject : (invokeGit log -1 --format=%s)
$codename = $appCodename ? $appCodename : $subject -cmatch "^$([regex]::Escape($tag)) ([a-z]+[A-Z][a-z]+)(?= |$)" ? $Matches[1] : ''
$title = "$projectName $tag $codename".Trim()

Write-Host "`n=== $title ===" -ForegroundColor Cyan
Write-Host "Commit: $subject"
getChanges | ForEach-Object { Write-Host "  $_" }
Write-Host "`nRelease notes:`n$text`n`nFiles:"
getPackageFiles | ForEach-Object { Write-Host "  $_" }
if (!$Agent -and !(askYes "`nPublish this to $appURL`?")) {
    Write-Host 'Nothing was committed or published. Your release notes are in release.md, to edit or delete before the next try.'
    closeOut
    return
}

# From here on it goes public.
if (!(testPrepared)) { throw 'Files changed after they were built. Nothing was committed. Run this again.' }
if ($needsCommit) { writeFile $readme (getReadme) }
pushAll $branch $notes
publishRelease $title $text $releases.Draft
if (!$Agent) { openUrl "$appURL/releases/tag/$tag" }
closeOut
