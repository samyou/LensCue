# LensCue

LensCue is a native macOS teleprompter. Paste a script and press **Start** or **⌘ Return**. A floating reader puts the active line just below the camera on the built-in display. If that screen is unavailable, the reader uses the main display.

<p align="center">
  <img src="docs/screenshots/auto-scroll.png" width="454" alt="LensCue scrolling at 140 words per minute with the active line between two green markers">
  <br>
  Read the bright line between the green markers. Press <kbd>Space</kbd> to pause or resume.
</p>

## Ask your coding agent to install LensCue

```text
Clone https://github.com/samyou/LensCue.git using authorized access only.
Read “Build and test” in README.md and inspect the scripts. Confirm macOS
14+, Swift, the macOS SDK, and Apple’s command line tools are available.

Run ./test.sh && ./build.sh from the repo root. On success, copy
build/LensCue.app into ~/Applications/ without overwriting anything.
Explain that the app is ad hoc signed, without Developer ID or Apple
notarization. Stop and report any security warning.

Show me how to paste, start, and use the three modes and shortcuts.
Cover the README’s privacy notes, especially screen sharing, on-device
recognition, microphone and speech permissions, and how to stop listening.
Leave Follow voice off unless I opt in.
```

## Use the Mac package

The arm64 package targets Apple silicon Macs running macOS 14 or later. Extract the ZIP and open **LensCue.app**. The local build uses an ad hoc signature. It has no Developer ID signature or Apple notarization. macOS may block copies downloaded from the internet.

Paste your script, choose a reading mode and text size, then click **Start**. In **Auto scroll**, use **−** and **+** to adjust the speed and see the estimated reading time.

<p align="center">
  <img src="docs/screenshots/script-editor.png" width="678" alt="Script editor with a 50-word sample, a 22-second estimate, Auto scroll at 140 wpm, 26 pt text, and the Start button">
</p>

### Reading modes

- **Auto scroll** starts at 140 words per minute with a short lead-in. LensCue remembers speed and font size.
- **Manual** waits for you to scroll or step through the script. Press Space to begin timed scrolling.
- **Follow voice** advances when recognized words match the script. Pause speaking to hold your place and resume reading to continue. This mode needs microphone and speech recognition permission and on-device recognition support for the script language. Very short samples, names, numbers, or departures from the script can affect matching.

### Follow voice in action

<p align="center">
  <picture>
    <source media="(prefers-reduced-motion: reduce)" srcset="docs/screenshots/follow-voice.png">
    <img src="docs/screenshots/follow-voice.gif" width="538" alt="The reader scrolls as the speaker reads, holds on “When you’re ready,” during silence, then scrolls again when speech resumes.">
  </picture>
</p>

This demo uses a sample transcript. During the silent stretch, the text stays still and **Listening** stays on. In a live session, the microphone remains active so you can resume just by speaking.

### Reader controls

| Control | Action |
| --- | --- |
| Space or click the text | Pause or resume |
| ↑ / ↓ | Move one line and pause |
| ← / → | Adjust timed scrolling by 10 words per minute |
| Scroll or drag the text | Move manually |
| Drag the progress bar | Jump to another position |
| Esc | Return to the editor |

Keyboard shortcuts work when the reader has focus. You can still use mouse controls when another app is active.

## Privacy

LensCue keeps your script in memory until you quit. Keep your own copy. The reader may be visible in a screen share or recording. Share a specific window to keep the reader out of the capture.

Follow voice uses the default microphone and requires on-device speech recognition. LensCue does not save recordings or send scripts to a server. During a spoken pause the microphone remains active so reading can resume. Press Space while listening, return to the editor, or finish the script to stop microphone input.

## Build and test

Use macOS with the Apple Swift compiler, macOS SDK and command line tools available. There are no third-party dependencies. Run commands from the project root.

| Command | Result |
| --- | --- |
| `./test.sh` | Test text wrapping, timing, navigation, and transcript matching without accessing the microphone |
| `./test.sh --ui` | Also exercise the editor and reader in a logged-in Mac desktop session with sample text |
| `./build.sh` | Build and locally sign `build/LensCue.app` for the current architecture |
| `./build.sh DIRECTORY` | Put the bundle in a chosen output directory without overwriting another app |
| `./package.sh` | Build a fresh bundle, compress it, verify the extracted contents and signature, and write the ZIP and SHA-256 checksum to `dist/` |

To check a packaged ZIP, run `shasum -a 256 -c LensCue-1.0-macOS-arm64.zip.sha256` beside the matching ZIP and checksum, substituting the filename for your build.

For a live check, choose **Follow voice**, read part of a script, pause for five seconds, and continue. The position should hold while you are silent and advance again when you resume. The reader should show **Finished** after the last line.
