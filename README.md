# Lucid Timer 0.1.0 Beta

Native macOS menu-bar timer with independent floating desktop timers, translucent glass appearance, and optional preparation countdown.

## Beta target
- Audience: invited testers
- Architecture: Apple Silicon (arm64)
- Minimum macOS: 27.0 (current project setting)
- Bundle ID: com.future.lucidtimer
- Version: 0.1.0 (build 1)
- No network access or third-party runtime dependencies.

## Features
- Menu bar timer popover and multiple independent floating timers.
- Draggable translucent desktop timer panels.
- Natural-language duration input, e.g. 30 sec, 25 min, 1 hr, 20 min.
- Immediate start or three-second preparation countdown.
- Preparation/start sound cues and bundled Echo Chime completion sound.
- Pause, resume, restart, and delete controls.

## Build
Open LucidTimer.xcodeproj in Xcode, select the shared LucidTimer scheme, choose Any Mac (Apple Silicon), and build with Release configuration.

Command-line build and test commands:

```bash
xcodebuild -project LucidTimer.xcodeproj -scheme LucidTimer -configuration Release -destination 'platform=macOS,arch=arm64' -derivedDataPath /tmp/LucidTimerRelease build
xcodebuild -project LucidTimer.xcodeproj -scheme LucidTimer -configuration Debug -destination 'platform=macOS,arch=arm64' -derivedDataPath /tmp/LucidTimerRelease test
```

## Internal beta packaging
1. Build the Release app.
2. Confirm the MP3 exists inside Lucid Timer.app/Contents/Resources.
3. Run outside Xcode and verify menu bar, floating windows, drag, multiple timers, countdown cues, completion sound, pause/resume, and delete.
4. Create a DMG containing Lucid Timer.app and an Applications shortcut.
5. Test the DMG on a second Apple Silicon Mac running macOS 27 or later.

The current project uses ad-hoc signing. macOS may warn or block an app downloaded from the internet. For smoother distribution, sign with an Apple Developer ID certificate and notarize the app/DMG. Do not claim an ad-hoc build is notarized.

## Audio asset license
The bundled sound is “Echo Chime Chime” by husky70 (Freesound), hosted on Pixabay:
https://pixabay.com/sound-effects/musical-echo-chime-chime-89653/

The Pixabay page identifies it as free to use under the Pixabay Content License. The license summary permits free use, adaptation, and use without mandatory attribution, but prohibits distributing the audio as a standalone asset. In this app it is bundled as an integrated timer-completion sound, not offered as a separate download. Re-check the full license and source page before any commercial or wider public release.

## Beta checklist
- [ ] Release build succeeds.
- [ ] MP3 is inside the built app and plays at completion.
- [ ] 3, 2, 1 are fully visible and countdown cues play in order.
- [ ] Immediate-start skips preparation but plays the start cue.
- [ ] Cancelling preparation does not play the start cue.
- [ ] Multiple timers work independently.
- [ ] Popover expands and contracts as timers change.
- [ ] Floating panels drag correctly and persist when popover closes.
- [ ] Pause/resume/restart/delete work.
- [ ] App launches after moving to Applications, without Xcode.
- [ ] Tested on a second Apple Silicon Mac.

## Current compatibility limit
This beta targets arm64 and macOS 27.0 or later. Lowering the deployment target requires API-availability review and testing.