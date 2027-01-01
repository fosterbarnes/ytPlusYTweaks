# Everything the scripts need to know about this project.
$projectName = 'ytPlusYTweaks'
$repoName = 'ytPlusYTweaks'
$appPublisher = 'fosterbarnes'
$projectType = 'Versioned' # The workflows on GitHub make the releases.
$architectures = @('ios')
$codenames = $false

# Forks compare their copy of this file with main to see whether they are behind, so it has to stay there.
# Every script brings it up to date, so it is always right before a push.
$forkVersionFile = "$repoRoot/.github/workflows/VERSION"
if ([IO.File]::ReadAllText($forkVersionFile).Trim() -cne $appVersion) { writeFile $forkVersionFile "$appVersion`n" }

# What check.ps1 does: the build scripts, the patch and the versions that have to agree. It builds nothing.
function checkApp {
    # On Windows a plain bash can be the one from WSL, so use the one that comes with Git.
    $bash = 'bash'
    if ($IsWindows) {
        $bash = Join-Path (Split-Path (Split-Path (Split-Path (invokeGit --exec-path)))) 'bin/bash.exe'
    }
    foreach ($file in 'build.sh', 'buildDependencies.sh') { runNativeCommand $bash @('-n', $file) $file }
    runNativeCommand perl @('-c', 'scripts/patchYTPlaybackFix.pl') 'patchYTPlaybackFix.pl'

    # The default YTLite version and SDK are written in several places.
    $build = [IO.File]::ReadAllText("$repoRoot/build.sh")
    $ytlite = [regex]::Match($build, '(?m)^YTPLUS_DEFAULT_VERSION="([^"]+)"').Groups[1].Value
    $sdk = [regex]::Match($build, '(?m)^SDK_VERSION="([^"]+)"').Groups[1].Value
    if (!$ytlite -or !$sdk) { throw 'build.sh has no default YTLite version or SDK.' }
    if (!(Test-Path -LiteralPath "Resources/deb/com.dvntm.ytlite_$($ytlite)_iphoneos-arm.deb")) { throw "Resources/deb has no YTLite $ytlite package." }
    foreach ($file in '.github/workflows/main.yml', '.github/workflows/deb.yml', '.github/actions/get-YTLite/action.yml', 'README.md') {
        if (![IO.File]::ReadAllText("$repoRoot/$file").Contains($ytlite)) { throw "$file does not mention the default YTLite version, $ytlite." }
    }
    foreach ($file in '.github/workflows/main.yml', '.github/workflows/deb.yml', 'README.md') {
        if (![IO.File]::ReadAllText("$repoRoot/$file").Contains($sdk)) { throw "$file does not mention the default SDK, $sdk." }
    }

    # Everything build.sh and the workflows run has to exist, and the README's partial checkout has to include it.
    foreach ($file in @('build.sh') + @(invokeGit ls-files '.github/*.yml')) {
        foreach ($match in [regex]::Matches([IO.File]::ReadAllText("$repoRoot/$file"), '\.?scripts/[\w./-]+\.(?:pl|sh|py)')) {
            if (!(Test-Path -LiteralPath "$repoRoot/$($match.Value)")) { throw "$file uses $($match.Value), which is missing." }
        }
    }
    if ([IO.File]::ReadAllText($readme) -notmatch "(?m)^\s+'scripts/\*'") { throw 'The local build steps in the README leave out scripts/.' }
    Write-Host "Checks passed. YTLite $ytlite, SDK $sdk."
}
