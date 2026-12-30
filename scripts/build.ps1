#requires -Version 7.0
# Builds the app with build.sh, which needs a Mac. $args instead of param(), so its options pass straight through.
if ("$args" -in '-h', '-help', '--help') {
    Write-Host @'
build.ps1 [build.sh options]   Build the IPA on this Mac, or on another one through scripts/remoteHelper.ps1.
build.ps1 -test                Its own name and ID, so it installs beside the normal app.
Put a decrypted YouTube IPA in ipa/ first. The finished IPA goes in the project folder. All options: build.sh -h
'@
    return
}
. "$PSScriptRoot/helpers/scriptHelper.ps1"
trap { closeOut $_; break }
assertVersion
if ($IsMacOS) { runNativeCommand bash (@('build.sh') + $args) 'build.sh' }
else {
    $helper = "$PSScriptRoot/remoteHelper.ps1"
    if (!(Test-Path -LiteralPath $helper)) { throw 'This build needs a Mac. Run it there, or supply scripts/remoteHelper.ps1.' }
    & $helper -Arguments $args
}
closeOut
