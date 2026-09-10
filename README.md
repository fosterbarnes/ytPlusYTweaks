# <p align="left"><img src="./Resources/repoHeader.png" width="1000"></p>



[YouTube Plus](https://github.com/dayanch96/YTLite) with added plugins and fixes.

v20.10.4 is ***strongly*** recommended for proper compatibility

This project focuses on bundling YouTube Plus with [YTweaks](https://github.com/fosterbarnes/YTweaks) and other various tweaks. 

When building the app, the latest patches to YouTube Plus, YTweaks, theos and all other included tweaks are cloned and built from source. All tweaks are then injected into your IPA. If you follow either build tutorial, you'll automatically end up with the latest tweaks and patches.

YTweaks added settings:
- **Force Fullscreen Direction (Button)**: Choose Off, Left, Right, or Portrait for the fullscreen button.
- **Force Fullscreen Direction (Gesture)**: Choose Off, Left, Right, or Portrait for the swipe-up gesture. Independent of the button setting.
- **Disable floating miniplayer**: Restores the old miniplayer by disabling the floating miniplayer.
- **Virtual fullscreen bezels**: Adds invisible touch-safe zones on black bars to prevent accidental taps and skips.
- **Fix Casting** - Attempts to fix casting by changing some A/B flags. Only works on v20.10.4 or lower.
- **Hide AI Summaries**: Attempts to block/hide AI summaries below videos in the home feed.
- **Fake Brightness**: Lowers apparent brightness below the system minimum. Works best on OLED devices.
- **Schedule Fake Brightness (Night Mode)**: Automatically applies fake brightness during a set time range.


Added tweaks:
- [YTweaks](https://github.com/fosterbarnes/YTweaks)
- [YTABConfig](https://github.com/PoomSmart/YTABConfig)
- [YTIcons](https://github.com/PoomSmart/YTIcons)
- [YouGroupSettings](https://github.com/fosterbarnes/YouGroupSettings)
- [Gonerino](https://github.com/fosterbarnes/YGonerino)
- [AutoFLEX](https://github.com/pwnless/AutoFLEX)
- [YouMute](https://github.com/PoomSmart/YouMute)
- [YouLoop](https://github.com/bhackel/YouLoop)
- [YouSpeed](https://github.com/PoomSmart/YouSpeed)
- [YouGetCaption](https://github.com/PoomSmart/YouGetCaption)
- [YTLocalQueue](https://github.com/bpetrynski/YTLocalQueue)

Original repo: https://github.com/dayanch96/YTLite

## How to build a YTPlusYTweaks app
If you just need to build the YouTube app without much fuss, use GitHub actions. Actions are easy to set up, but slow to run.

If you plan on testing, adding tweaks that aren't integrated with this repo, making changes, or building very frequently, build locally. Building locally on your computer takes a bit of setup initially, but is much quicker than actions after setup.

### GitHub Actions
> [!NOTE]
> If this your first time, complete following steps before starting:
>
> 1. Fork this repository using the fork button on the top right
> 2. On your forked repository, go to **Repository Settings** > **Actions**, enable **Read and Write** permissions.

<details>
  <summary>How to build YTPlusYTweaks app</summary>
  <ol>
    <li>Fork this repo if you haven't already. Sync if your branch is out of date.</li>
    <li>Go to the "Actions" tab of your new repo.</li>
    <li>Select "Build YTPlusYTweaks".</li>
    <li>Click "Run workflow".</li>
    <li>Select bundled tweaks.</li>
    <li>
        Prepare & upload base .ipa<br>
        
- Prepare a decrypted .ipa file (version 20.10.4 or earlier for Fix Casting to work). <br>
<em>We cannot provide this file due to legal reasons.</em><br>

- Upload the decrypted IPA to a file hosting service (e.g., litterbox.catbox.moe or Dropbox).<br>
<em>You can't skip this step, copy/pasting a link from a decrypt IPA site will not work.</em><br>

- Paste the direct download link to the decrypted IPA into the provided field.<br>
<em><strong>NOTE:</strong> Make sure to provide a direct download link to the file, not a webpage. Otherwise, the process will fail.</em><br>
    </li>
        
<li>Click "Run workflow".</li>
    <td><img src="Resources/scr15.jpg" alt="Screenshot 15" /></td>
    <li>Wait for the build to finish. You can download the YouTube Plus app from the releases section of your forked repo. (If you can't find the releases section, go to your forked repo and add /releases to the URL, i.e., github.com/user/YTPlusYTweaks/releases.)</li><br>
    

<strong>Additional workflow options:</strong><br>
- The version of YTLite to use:<br>
  <em>Input a release tag from [dayanch96/YTLite/tags](https://github.com/dayanch96/YTLite/tags)</em><br>
  Example: `5.2b3` or `v5.2b4`<br>
- iOS SDK Version:<br>
  <em>16.5 should be used for older devices, 18.6 can be used for newer devices</em><br>
  Example: `16.5`<br>
- Inject pre-built DEB(s):<br>
  <em>User-provided DEBs can be downloaded and injected alongside other tweaks. Either provide comma-separated direct download links to .deb files OR a direct download link to zipped .deb files</em><br>
  .deb example: `https://litter.catbox.moe/1.deb, https://litter.catbox.moe/2.deb`<br>
  .zip example: `https://litter.catbox.moe/debs.zip`<br>
- App Name:<br>
  <em>Display name for the app on the homescreen</em><br>
  Example: `YTPlusYTweaks`<br>
- BundleID:<br>
  <em>Unique identifier assigned to every application. Change if you want to have multiple installs of YouTube</em><br>
  Example: `com.google.ios.youtube2`<br>


  </ol>
</details>

<details>
  <summary>How to build .debs</summary>
  <ol>
    <li>Fork this repo if you haven't already. Sync if your branch is out of date.</li>
    <li>Go to the "Actions" tab of your new repo.</li>
    <li>Select "Build .deb packages".</li>
    <li>Click "Run workflow".</li>
    <li>Select tweaks.</li>
    <li>Click "Run workflow".</li>
    <td><img src="Resources/scr10.jpg" alt="Screenshot 10" /></td>
    <li>Wait for the build to finish. You can download the YouTube Plus app from the releases section of your forked repo. (If you can't find the releases section, go to your forked repo and add /releases to the URL, i.e., github.com/user/YTPlusYTweaks/releases.)</li>
  </ol>
</details>

### Local (Tested on macOS 15 Sequoia)
<details>
  <summary>How to build locally on your machine</summary>

1. Install brew and git if not already present, then clone this repo to download the required build scripts:

```bash
if ! command -v brew &> /dev/null; then
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
else
    echo "Homebrew already installed."
fi

brew install git
cd "$HOME/Desktop"
git clone --filter=blob:none --no-checkout https://github.com/fosterbarnes/ytPlusYTweaks
cd ytPlusYTweaks || exit
git sparse-checkout init --no-cone
git sparse-checkout set \
    'deb/*' \
    'ipa/*' \
    'build.sh' \
    'buildDependencies.sh' \
    'README.md'
git checkout main
```
2. Run the build dependencies script

```bash
./buildDependencies.sh
```
3. Run the build script to build your app

Option A: Place a decrypted IPA into 'ytPlusYTweaks/ipa'. Build with default included tweaks.

```bash
./build.sh
```

Option B: Use a direct link to an IPA. Build with default included tweaks.

```bash
./build.sh -ipa <URL> 
```

Option C: Build with your own debs from 'ytPlusYTweaks/deb'

```bash
./build.sh -myDebs
```
To list all options:
```bash
./build.sh -h
```

```bash
Usage: ./build.sh [options]

Default (no flags): builds using the IPA in the ipa/ directory, integrating all default integrated tweaks.
By default, all tweaks are cloned and built from source. Use '--myDebs' to use your local files in the deb/ directory.

Options:
    -ipa <URL>                          Download IPA from URL to ipa/ before building
    -myDebs, -md                        Use existing .deb files in deb/ 
    -sdk <version>                      iOS SDK version: 16.5, 17.5, or 18.6 (default: 16.5)
    -ytPlusVersion, -ytpv <version>     Version of YTPlus tweak (default: auto-detect latest)
    -displayName, -dn <name>            App display name (default: YouTube)
    -bundleID, -bid <id>                Bundle ID (default: com.google.ios.youtube)
    -test                               Quickly change display name and bundle ID when testing
                                        Display Name: YTest | Bundle ID: com.google.ios.youtube2
    -help, -h                           Show this help message

Examples:
    ./build.sh
    ./build.sh --ipa https://example.com/youtube.ipa
    ./build.sh --myDebs
    ./build.sh --sdk 17.5 --displayName "YT"
```
</details>

## Table of Contents
- [Project description](#youtube-plus-ytweaks-fork)
- [Building with GitHub Actions](#github-actions)
- [Building locally](#local-tested-on-macos-15-sequoia)
- [Issues](#issues-bugs--feature-requests)
- [Screenshots](#screenshots)
- [YouTube Plus](#youtube-plus-features)
- [FAQ](#faq)
- [Supported YouTube Version](#supported-youtube-version)
- [Tweak Integration Details](#tweak-integration-details)
- [Credits](#credits)

## Screenshots
<table>
   <tr>
      <td><img src="Resources/scr11.jpg" alt="Screenshot 1" /></td>
      <td><img src="Resources/scr13.jpg" alt="Screenshot 2" /></td>
      <td><img src="Resources/scr14.jpg" alt="Screenshot 3" /></td>
   </tr>
</table>

<details>
  <summary>More screenshots</summary>
  <table>
    <tr>
      <td><img src="Resources/scr4.jpg" alt="Screenshot 4" /></td>
      <td><img src="Resources/scr5.jpg" alt="Screenshot 5" /></td>
      <td><img src="Resources/scr6.jpg" alt="Screenshot 6" /></td>
    </tr>
    <tr>
      <td><img src="Resources/scr7.jpg" alt="Screenshot 7" /></td>
      <td><img src="Resources/scr8.jpg" alt="Screenshot 8" /></td>
      <td><img src="Resources/scr9.jpg" alt="Screenshot 9" /></td>
    </tr>
  </table>
</details>

## Issues, Bugs & Feature Requests
Fill out an [issue form](https://github.com/fosterbarnes/YTPlusYTweaks/issues) with the applicable option selected and fill out all required info.

## FAQ
- [🇺🇸 English FAQ](https://github.com/dayanch96/YTLite/blob/main/FAQs/FAQ_EN.md)
- [🇷🇺 ЧаВо на Русском](https://github.com/dayanch96/YTLite/blob/main/FAQs/FAQ_RU.md)
- [🇮🇹 FAQ in Italiano](https://github.com/dayanch96/YTLite/blob/main/FAQs/FAQ_IT.md)
- [🇵🇱 FAQ po polsku](https://github.com/dayanch96/YTLite/blob/main/FAQs/FAQ_PL.md)

## Supported Versions
<ul>
    <li><strong>Recommended:</strong> <em>20.10.4</em></li>
   <li><strong>Latest confirmed:</strong> <em>21.26.4</em></li>
   <li><strong>Date tested:</strong> <em>7/3/26</em></li>
   <li><strong>YouTube Plus:</strong> <em>5.2.1</em></li>
</ul>

## Tweak Integration Details
<details>
  <summary>YouPiP</summary>
  <p>YouPiP is a tweak developed by <a href="https://github.com/PoomSmart">PoomSmart</a> that enables the native Picture-in-Picture feature for videos in the iOS YouTube app.</p>
  <p><strong>YouPiP preferences</strong> are available in the <strong>YouTube settings</strong>.</p>
  <p>Source code and additional information are available <a href="https://github.com/PoomSmart/YouPiP">in PoomSmart's GitHub repository</a>.</p>
</details>

<details>
  <summary>YTUHD</summary>
  <p>YTUHD is a tweak developed by <a href="https://github.com/PoomSmart">PoomSmart</a> that unlocks 1440p (2K) and 2160p (4K) resolutions in the iOS YouTube app. Forked by <a href="https://github.com/Tonwalter888">Tonwalter888</a> to fix some issues when using the tweak while sideloading</p>
  <p><strong>YTUHD preferences</strong> are available in the <strong>Video quality preferences</strong> section under <strong>YouTube settings</strong>.</p>
  <p>Source code and additional information are available <a href="https://github.com/Tonwalter888/YTUHD">in PoomSmart's GitHub repository</a>.</p>
</details>

<details>
  <summary>Return YouTube Dislikes</summary>
  <p>Return YouTube Dislikes is a tweak developed by <a href="https://github.com/PoomSmart">PoomSmart</a> that brings back dislikes on the YouTube app.</p>
  <p><strong>Return YouTube Dislikes preferences</strong> are available in the <strong>YouTube settings</strong>.</p>
  <p>Source code and additional information are available <a href="https://github.com/PoomSmart/Return-YouTube-Dislikes">in PoomSmart's GitHub repository</a>.</p>
</details>

<details>
  <summary>YouQuality</summary>
  <p>YouQuality is a tweak developed by <a href="https://github.com/PoomSmart">PoomSmart</a> that allows to view and change video quality directly from the video overlay.</p>
  <p><strong>YouQuality can be enabled</strong> in the <strong>Video overlay</strong> section under <strong>YouTube settings</strong>.</p>
  <p>Source code and additional information are available <a href="https://github.com/PoomSmart/YouQuality">in PoomSmart's GitHub repository</a>.</p>
</details>

<details>
  <summary>DontEatMyContent</summary>
  <p>DontEatMyContent is a tweak developed by <a href="https://github.com/therealFoxster">therealFoxster</a> that prevents the Notch/Dynamic Island from munching on 2:1 video content in the iOS YouTube app.</p>
  <p><strong>DontEatMyContent preferences</strong> are available in the <strong>YouTube settings</strong>.</p>
  <p>Source code and additional information are available <a href="https://github.com/therealFoxster/DontEatMyContent">in therealFoxster's GitHub repository</a>.</p>
</details>

<details>
  <summary>YTABConfig</summary>
  <p>YTABConfig is a tweak developed by <a href="https://github.com/PoomSmart">PoomSmart</a> that configures A/B settings in the iOS YouTube app.</p>
  <p><strong>YTABConfig preferences</strong> are available in the <strong>YouTube settings</strong>.</p>
  <p>Source code and additional information are available <a href="https://github.com/PoomSmart/YTABConfig">in PoomSmart's GitHub repository</a>.</p>
</details>

<details>
  <summary>YTIcons</summary>
  <p>YTIcons is a tweak developed by <a href="https://github.com/PoomSmart">PoomSmart</a> that displays all usable icons in the iOS YouTube app.</p>
  <p><strong>YTIcons</strong> are available in the <strong>YouTube settings</strong>.</p>
  <p>Source code and additional information are available <a href="https://github.com/PoomSmart/YTIcons">in PoomSmart's GitHub repository</a>.</p>
</details>

<details>
  <summary>YTweaks</summary>
  <p>YTweaks is a tweak developed by <a href="https://github.com/fosterbarnes">fosterbarnes</a> that adds a few extra settings like "Fullscreen to Right" and "Fullscreen to Left"</p>
  <p><strong>YTweaks</strong> preferences are available in the <strong>YouTube settings</strong>.</p>
  <p>Source code and additional information are available <a href="https://github.com/fosterbarnes/YTweaks">in fosterbarnes's GitHub repository</a>.</p>
</details>

<details>
  <summary>YouGroupSettings</summary>
  <p>YouGroupSettings is a tweak developed by <a href="https://github.com/PoomSmart">PoomSmart</a> that allows custom settings (made by tweaks) to be displayed when the grouped settings experiment is active. Forked by <a href="https://github.com/FosterBarnes">FosterBarnes</a> to support YTweaks</p>
  <p>Source code and additional information are available <a href="https://github.com/fosterbarnes/YouGroupSettings">in fosterbarnes's GitHub repository</a>.</p>
</details>

<details>
  <summary>Gonerino</summary>
  <p>Gonerino is a tweak developed by <a href="https://github.com/castdrian">castdrian</a> that lets you block certain content from your home feed. Forked by <a href="https://github.com/FosterBarnes">FosterBarnes</a> as <a href="https://github.com/fosterbarnes/YGonerino">YGonerino</a> with a v1.3.3 fix for home feed blocking.</p>
  <p>Source code and additional information are available <a href="https://github.com/fosterbarnes/YGonerino">in fosterbarnes's GitHub repository</a>.</p>
</details>

<details>
  <summary>AutoFLEX</summary>
  <p>AutoFLEX is a tweak developed by <a href="https://github.com/pwnless">pwnless</a> that injects the <a href="https://github.com/FLEXTool/FLEX">FLEX</a> in-app debugger into sideloaded apps.</p>
  <p>Source code and additional information are available <a href="https://github.com/pwnless/AutoFLEX">in pwnless's GitHub repository</a>.</p>
</details>

<details>
  <summary>YouMute</summary>
  <p>Mutes/unmutes videos on iOS YouTube app faster. Developed by <a href="https://github.com/PoomSmart">PoomSmart</a> 
  <p>Source code and additional information are available <a href="https://github.com/PoomSmart/YouMute">in PoomSmart's GitHub repository</a>.</p>
</details>

<details>
  <summary>YouSpeed</summary>
  <p>Views/changes video speed in iOS YouTube app faster. Developed by <a href="https://github.com/PoomSmart">PoomSmart</a> 
  <p>Source code and additional information are available <a href="https://github.com/PoomSmart/YouSpeed">in PoomSmart's GitHub repository</a>.</p>
</details>

<details>
  <summary>YouGetCaption</summary>
  <p>Adds a player button to enable/disable looping on the current video. Developed by <a href="https://github.com/bhackel">bhackel</a> 
  <p>Source code and additional information are available <a href="https://github.com/bhackel/YouGetCaption">in bhackel's GitHub repository</a>.</p>
</details>

<details>
  <summary>YouLoop</summary>
  <p>Views and copies captions from YouTube videos. Developed by <a href="https://github.com/PoomSmart">PoomSmart</a> 
  <p>Source code and additional information are available <a href="https://github.com/PoomSmart/YouGetCaption">in PoomSmart's GitHub repository</a>.</p>
</details>

<details>
  <summary>YouFixPlaybackIssues</summary>
  <p>Fixes the notorious playback issue by presenting to YouTube servers as an Oculus Quest, bypassing the iOS sideload check. Developed by <a href="https://github.com/AppropriateNet2928">AppropriateNet2928</a> with the help of <a href="https://github.com/Tonwalter888">Tonwalter888</a>
  <p>Source code and additional information are available <a href="https://github.com/AppropriateNet2928/YTLitePlusRenewed/tree/main/YouFixPlaybackIssues">in AppropriateNet2928's GitHub repository</a>.</p>
</details>

<details>
  <summary>YTLocalQueue</summary>
  <p>Adds a local, on-device "up next" queue to the YouTube app. Developed by <a href="https://github.com/bpetrynski">bpetrynski</a>.
  <p>Source code and additional information are available <a href="https://github.com/bpetrynski/YTLocalQueue">in bpetrynski's GitHub repository</a>.</p>
</details>

## Credits
Thank you to everyone that made this project possible! This project would not exist without the existing tools made by these developers. I really appreciate your work :)

[dayanch96](https://github.com/dayanch96) - YTLite

[PoomSmart](https://github.com/PoomSmart) - YouPiP, YTUHD, Return YouTube Dislikes, YouQuality, YTABConfig, YTIcons, YouGroupSettings, YouMute, YouSpeed, YouGetCaption

[therealFoxster](https://github.com/therealFoxster) - DontEatMyContent

[castdrian](https://github.com/castdrian/Gonerino) - Gonerino

[pwnless](https://github.com/pwnless/AutoFLEX) - AutoFLEX

[theos](https://github.com/theos) - theos, SDKs

[Tonwalter888](https://github.com/Tonwalter888/) - YTUHD, SDKs, YouFixPlaybackIssues

[bhackel](https://github.com/bhackel/) - YouLoop

[bpetrynski](https://github.com/bpetrynski/YTLocalQueue) - YTLocalQueue

[AppropriateNet2928](https://github.com/AppropriateNet2928/YTLitePlusRenewed/tree/main/YouFixPlaybackIssues) - YouFixPlaybackIssues

## Join the Telegram channel for more info

[https://t.me/+eMTckUjVWWsxOGZh](https://t.me/+eMTckUjVWWsxOGZh)