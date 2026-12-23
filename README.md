<div align="center">

<img src="assets/readme/icon.png" width="104" alt="Visor app icon">

<h1>Visor</h1>

<p>Your MacBook's notch, put to work.<br>
Music, tasks, files and the tools you build with, right where the camera sits.</p>

<a href="https://github.com/apurvamukherjee/visor-macos/releases/latest/download/Visor.dmg"><picture><source media="(prefers-color-scheme: dark)" srcset="https://img.shields.io/badge/Download_for_Mac-ffffff?style=for-the-badge&logo=apple&logoColor=000000"><img src="https://img.shields.io/badge/Download_for_Mac-000000?style=for-the-badge&logo=apple&logoColor=ffffff" alt="Download for Mac"></picture></a>&nbsp;&nbsp;<a href="https://github.com/apurvamukherjee/visor-macos/releases/latest/download/Visor-Setup.exe"><picture><source media="(prefers-color-scheme: dark)" srcset="https://img.shields.io/badge/Download_for_Windows-ffffff?style=for-the-badge&logo=windows&logoColor=000000"><img src="https://img.shields.io/badge/Download_for_Windows-000000?style=for-the-badge&logo=windows&logoColor=ffffff" alt="Download for Windows"></picture></a>

<a href="https://github.com/apurvamukherjee/visor-macos/releases/latest"><img src="https://img.shields.io/github/v/release/apurvamukherjee/visor-macos?style=flat-square&label=release&color=3f3f46&labelColor=27272a" alt="Latest release"></a>&nbsp;<img src="https://img.shields.io/badge/macOS-14%2B-3f3f46?style=flat-square&labelColor=27272a" alt="macOS 14 or later">&nbsp;<img src="https://img.shields.io/badge/Windows-10%20%7C%2011-3f3f46?style=flat-square&labelColor=27272a" alt="Windows 10 and 11">&nbsp;<a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-3f3f46?style=flat-square&labelColor=27272a" alt="GPL-3.0"></a>

<br><br>

<a href="https://apurvamukherjee.github.io/visor/#quicktime"><img src="assets/readme/visor-film-play.jpg" width="100%" alt="Play the Visor film: a MacBook on a desk in warm morning light with the notch open, under the words Your notch, put to work, and a large Visor"></a>

<sub><b><a href="https://apurvamukherjee.github.io/visor/#quicktime">Watch the Visor film</a></b> (0:30) on the website, or <a href="https://github.com/apurvamukherjee/visor/raw/main/assets/readme/visor-film.mp4">download the MP4</a>.</sub>

<br><br>

<img src="assets/readme/marshall.gif" width="100%" alt="Marshall Major IV headphones connecting: the notch opens, a 3D model of the headphones unfolds, the Marshall wordmark and MAJOR IV badge slide in and a ring fills to 82% battery">

<sub>Marshall Major IV connecting to a MacBook. Every screenshot on this page is a capture of the app running on a Mac.</sub>

</div>

<br>

## Install

Paste this in Terminal. It downloads the latest release, checks it against GitHub's checksum, puts Visor in Applications and opens it, with no security warning:

```bash
curl -fsSL https://raw.githubusercontent.com/apurvamukherjee/visor-macos/main/scripts/install.sh | bash
```

Run it again any time to update. With Homebrew, `brew install --cask apurvamukherjee/tap/visor` does the same.

Or download [Visor.dmg](https://github.com/apurvamukherjee/visor-macos/releases/latest/download/Visor.dmg) and drag Visor to Applications. Builds are self-signed, not notarized, so the first time you open it macOS says it can't verify Visor. Allow it once:

1. Click **Done**.
2. Open **System Settings › Privacy & Security** and scroll down to **Security**.
3. Next to "Visor was blocked", click **Open Anyway**, then confirm with your password or Touch ID.

If there is no Open Anyway button, run `xattr -dr com.apple.quarantine /Applications/Visor.app` in Terminal instead.

The welcome tour explains each permission before it asks. [Try it in your browser](https://apurvamukherjee.github.io/visor/) first if you like, or read [what changed](CHANGELOG.md).

<br>

## Now Playing

<img src="assets/readme/player-vinyl.png" width="100%" alt="The open notch with Blinding Lights by The Weeknd on a spinning vinyl record, the progress bar and controls tinted orange from the cover, and the week's calendar on the right">

Cover art, a scrubbable timeline and the usual controls for anything that reports to macOS: Apple Music, Spotify, or YouTube Music in Chrome and Safari. The player takes its colour from the artwork. Switch outputs between speakers, AirPods and displays from the player, or swap the cover for a record whose tonearm drops when you press play.

<img src="assets/readme/live-music.png" width="50%" align="right" alt="The closed notch with the album cover on the left and a visualizer on the right">

With the notch closed, the cover sits on one side and a visualizer on the other. Swipe sideways on it to change track. Sneak peek flashes the new song when it changes.

<br clear="right">

## Headphones and speakers

Connect AirPods, OnePlus Buds, a JBL soundbar or Marshall Major IV headphones and a 3D model of it turns under the notch with its own wordmark and battery.

<table>
<tr>
<td width="50%"><img src="assets/readme/oneplus.png" width="100%" alt="OnePlus Buds 3: the case opens and both buds rise out, with left, right and case battery levels"></td>
<td width="50%"><img src="assets/readme/jbl.png" width="100%" alt="JBL Cinema SB580: the soundbar's light sweeps on in orange beside a bass meter"></td>
</tr>
<tr>
<td align="center"><sub>OnePlus Buds: the lid swings open and the buds rise out</sub></td>
<td align="center"><sub>JBL soundbar: the light sweeps on with a bass pulse</sub></td>
</tr>
</table>

## Lock screen

<img src="assets/readme/lock-screen.jpg" width="100%" alt="The Mac lock screen with the cover of Blinding Lights and a Now Playing card on the left and synced lyrics on the right, the current line lit in the cover's colour over an aura of the album's colours">

Lock your Mac and the cover, the controls and the song's synced lyrics stay on screen, the current line lit as it is sung. Behind them: your wallpaper, a dim, the blurred cover or an aura in its colours. A line of light in the album's colours can also run round the edge of every screen and thicken on the bass. Settings › Lock Screen has a Preview button.

## Tasks and calendar

<img src="assets/readme/player-tasks.png" width="100%" alt="The open notch with the player beside the Tasks panel: Review the onboarding PR, high priority, due 11:00 AM, three more tasks, and a ring showing 1 of 4 done today">

Beside the player sits your week or your most pressing task. Type tasks the way you'd say them, `call the bank tomorrow 5pm !!`, and the date and priority are read for you. A ring tracks today. Turn on Reminders sync to carry them to your iPhone and Watch through iCloud. Zoom, Meet, Teams and Webex events get a Join button, and one appears beside the notch two minutes before the call. Press <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>T</kbd> in any app to capture a task with the selected text or the open page attached.

## Shelf

<img src="assets/readme/shelf-files.png" width="100%" alt="The shelf tab holding Sonoma.jpg, Launch checklist.pdf and Beach.png next to an AirDrop button">

Drag files onto the notch to park them, then drag them out wherever they need to go. AirDrop or share them, preview with Quick Look, convert or shrink images, turn images into a PDF, or zip them, all from a right-click. New screenshots land here as soon as they're saved. Opt in to clipboard history and the shelf keeps what you copied lately, skipping anything a password manager copies. Copied JSON, JWTs, Base64, URL parameters, Unix times and hex colors get a chip; hover it for the decoded view, all worked out on your Mac.

## For developers

<table>
<tr>
<td width="50%"><img src="assets/readme/live-progress.png" width="100%" alt="A progress ring beside the notch"></td>
<td width="50%"><img src="assets/readme/live-agent.png" width="100%" alt="The notch reading Claude needs you, with an amber hand"></td>
</tr>
<tr>
<td align="center"><sub><code>visor progress 0.6 --id build</code></sub></td>
<td align="center"><sub>A coding agent waiting on you</sub></td>
</tr>
<tr>
<td><img src="assets/readme/live-notify.png" width="100%" alt="The notch reading Deployed, visor-site, 42 s, with a green check"></td>
<td><img src="assets/readme/live-timer.png" width="100%" alt="A 24:58 countdown beside the notch"></td>
</tr>
<tr>
<td align="center"><sub><code>visor notify "Deployed" --style success</code></sub></td>
<td align="center"><sub><code>visor timer 25</code></sub></td>
</tr>
</table>

Turn on the Dev tab in Settings › Developer and install the `visor` command from there. Scripts, build tools and coding agents can then talk to the notch:

```bash
visor run -- npm test                    # a ring while it runs, then the result and how long it took
visor notify "Deployed" --style success  # a line under the notch for a few seconds
visor progress 0.4 --id build            # a ring that fills; send done or failed when it ends
visor task review the PR tomorrow 10am !!
open "visor://settings/media#edgeGlow"   # every command is also a link, for Raycast, Alfred or a web page
```

Connect Claude Code or Codex in the same pane and the notch shows a spinner while the agent works, an amber hand when it needs a permission or an answer, and a check when it's done. Click it to jump back to the terminal. Any other agent can send `visor agent generic working|waiting|done|end`.

<img src="assets/readme/dev-tab.png" width="100%" alt="The Dev tab: an activity list with xcodebuild Release in progress, a Claude session and a finished npm test, and a servers list with a Python server on port 5173 and two more local ports, each with copy, open and stop buttons">

The Dev tab lists recent builds and agent sessions next to every server listening on localhost, with its port, folder and process. Copy its address, open it, or press and hold to stop it. Start Timer, Add Task, Join Next Call and Set Progress are also actions in the Shortcuts app.

The same work sits on your desktop as widgets: **Coding Agents** (Claude Code, Codex or both), **Dev** (builds, agents and servers) and **Local Servers**, each in small, medium and large. Right-click the desktop, choose **Edit Widgets** and search for Visor. Pick a theme per widget in **Edit Widget**: Glass, Blacked Out, Flat, Aurora, Terminal or Paper. Clicking a widget opens the Dev tab. Servers are read for the widgets every 30 seconds, and only while one that lists them is on the desktop.

## And the rest

- **HUDs.** Volume, brightness and keyboard backlight appear in the notch instead of the big macOS overlay.
- **Battery.** Charge beside the notch and a heads-up when you plug in or unplug.
- **Timer.** 1 to 60 minutes from the open notch, counting down beside it, with a bell at the end.
- **Downloads.** A ring fills while Safari, Chrome or Firefox downloads to your Downloads folder.
- **Camera and mic.** A green dot in the notch while an app uses the camera, orange for the microphone.
- **Mirror.** A one-click camera check before a call.
- **Calls.** Music pauses when a call takes the mic and resumes a few seconds after it ends.
- **Any display.** Built for notched MacBooks; other screens get a floating island, on one display or all of them.
- **Yours to tune.** Accent colour, Liquid Glass on macOS 26, the player's buttons, hiding the notch from screen recordings, and a search field in Settings.
- **Light.** Animations run in the system renderer, so Visor barely wakes while music plays and calms down further in Low Power Mode.

<p align="center"><img src="assets/readme/settings.png" width="72%" alt="Visor's Settings window on the Appearance pane, with a search field and panes for General, Media, Lock Screen, Calendar, HUDs, Battery, Shelf, Shortcuts, Developer and Advanced"></p>

## On Windows

The same island floats at the top centre of every screen on Windows 10 and 11. It plays whatever the Windows media flyout shows, with synced lyrics, reads your calendar from an ICS link with Join buttons before calls, shares and converts files from the shelf, and takes the same `visor` commands. <kbd>Ctrl</kbd> <kbd>Alt</kbd> <kbd>Space</kbd> opens it from anywhere. Download [Visor-Setup.exe](https://github.com/apurvamukherjee/visor-macos/releases/latest/download/Visor-Setup.exe); it installs for your user, no admin needed, and SmartScreen asks once (**More info › Run anyway**) until the installer is signed. What works differently: [`windows/README.md`](windows/README.md).

## Gallery

Pictures from the Visor film: each feature drawn on a rendered laptop, with a made-up song and files. The screenshots above are captures of the app itself.

<img src="assets/gallery/visor-film-visor-at-noon.jpg" width="100%" alt="Visor on a MacBook at midday, the notch open on the player">

<img src="assets/gallery/visor-film-mac-and-windows.jpg" width="100%" alt="Visor open on a Mac and on a Windows laptop, side by side">

<img src="assets/gallery/visor-film-all-24-features.jpg" width="100%" alt="24 features, one notch: a grid of every feature from the film">

<table>
<tr>
<td width="33%"><img src="assets/gallery/visor-film-now-playing.jpg" width="100%" alt="Now Playing"></td>
<td width="33%"><img src="assets/gallery/visor-film-vinyl.jpg" width="100%" alt="Vinyl"></td>
<td width="33%"><img src="assets/gallery/visor-film-lock-screen.jpg" width="100%" alt="Lock screen player, on Mac"></td>
</tr>
<tr>
<td align="center"><sub>Now Playing</sub></td>
<td align="center"><sub>Vinyl</sub></td>
<td align="center"><sub>Lock screen player, on Mac</sub></td>
</tr>
<tr>
<td width="33%"><img src="assets/gallery/visor-film-synced-lyrics.jpg" width="100%" alt="Synced lyrics"></td>
<td width="33%"><img src="assets/gallery/visor-film-edge-glow.jpg" width="100%" alt="Edge glow"></td>
<td width="33%"><img src="assets/gallery/visor-film-headphones.jpg" width="100%" alt="Headphones"></td>
</tr>
<tr>
<td align="center"><sub>Synced lyrics</sub></td>
<td align="center"><sub>Edge glow</sub></td>
<td align="center"><sub>Headphones</sub></td>
</tr>
<tr>
<td width="33%"><img src="assets/gallery/visor-film-playing-on.jpg" width="100%" alt="Playing On, on Mac"></td>
<td width="33%"><img src="assets/gallery/visor-film-tasks.jpg" width="100%" alt="Tasks"></td>
<td width="33%"><img src="assets/gallery/visor-film-calendar.jpg" width="100%" alt="Calendar"></td>
</tr>
<tr>
<td align="center"><sub>Playing On, on Mac</sub></td>
<td align="center"><sub>Tasks</sub></td>
<td align="center"><sub>Calendar</sub></td>
</tr>
<tr>
<td width="33%"><img src="assets/gallery/visor-film-join-calls.jpg" width="100%" alt="Join calls"></td>
<td width="33%"><img src="assets/gallery/visor-film-pauses-for-calls.jpg" width="100%" alt="Pauses for calls"></td>
<td width="33%"><img src="assets/gallery/visor-film-mirror.jpg" width="100%" alt="Mirror"></td>
</tr>
<tr>
<td align="center"><sub>Join calls</sub></td>
<td align="center"><sub>Pauses for calls</sub></td>
<td align="center"><sub>Mirror</sub></td>
</tr>
<tr>
<td width="33%"><img src="assets/gallery/visor-film-file-shelf.jpg" width="100%" alt="File shelf"></td>
<td width="33%"><img src="assets/gallery/visor-film-share-files.jpg" width="100%" alt="Share files"></td>
<td width="33%"><img src="assets/gallery/visor-film-clipboard-history.jpg" width="100%" alt="Clipboard history"></td>
</tr>
<tr>
<td align="center"><sub>File shelf</sub></td>
<td align="center"><sub>Share files</sub></td>
<td align="center"><sub>Clipboard history</sub></td>
</tr>
<tr>
<td width="33%"><img src="assets/gallery/visor-film-clipboard-lens.jpg" width="100%" alt="Clipboard lens"></td>
<td width="33%"><img src="assets/gallery/visor-film-timer.jpg" width="100%" alt="Timer"></td>
<td width="33%"><img src="assets/gallery/visor-film-downloads.jpg" width="100%" alt="Downloads"></td>
</tr>
<tr>
<td align="center"><sub>Clipboard lens</sub></td>
<td align="center"><sub>Timer</sub></td>
<td align="center"><sub>Downloads</sub></td>
</tr>
<tr>
<td width="33%"><img src="assets/gallery/visor-film-volume-and-brightness.jpg" width="100%" alt="Volume and brightness"></td>
<td width="33%"><img src="assets/gallery/visor-film-battery.jpg" width="100%" alt="Battery"></td>
<td width="33%"><img src="assets/gallery/visor-film-camera-and-mic-in-use.jpg" width="100%" alt="Camera and mic in use"></td>
</tr>
<tr>
<td align="center"><sub>Volume and brightness</sub></td>
<td align="center"><sub>Battery</sub></td>
<td align="center"><sub>Camera and mic in use</sub></td>
</tr>
<tr>
<td width="33%"><img src="assets/gallery/visor-film-build-progress.jpg" width="100%" alt="Build progress"></td>
<td width="33%"><img src="assets/gallery/visor-film-coding-agents.jpg" width="100%" alt="Coding agents"></td>
<td width="33%"><img src="assets/gallery/visor-film-local-servers.jpg" width="100%" alt="Local servers"></td>
</tr>
<tr>
<td align="center"><sub>Build progress</sub></td>
<td align="center"><sub>Coding agents</sub></td>
<td align="center"><sub>Local servers</sub></td>
</tr>
</table>

<table>
<tr>
<td width="33%"><img src="assets/gallery/visor-film-visor-at-dawn.jpg" width="100%" alt="Visor at dawn"></td>
<td width="33%"><img src="assets/gallery/visor-film-visor-at-dusk.jpg" width="100%" alt="Visor at dusk"></td>
<td width="33%"><img src="assets/gallery/visor-film-the-notch-asleep.jpg" width="100%" alt="The notch, asleep"></td>
</tr>
<tr>
<td align="center"><sub>Visor at dawn</sub></td>
<td align="center"><sub>Visor at dusk</sub></td>
<td align="center"><sub>The notch, asleep</sub></td>
</tr>
<tr>
<td width="33%"><img src="assets/gallery/visor-film-the-notch-open.jpg" width="100%" alt="The notch, open"></td>
<td width="33%"><img src="assets/gallery/visor-film-lock-screen-lyrics.jpg" width="100%" alt="Lyrics on the lock screen"></td>
<td width="33%"><img src="assets/gallery/visor-film-mac-and-windows-side.jpg" width="100%" alt="Mac and Windows, side by side"></td>
</tr>
<tr>
<td align="center"><sub>The notch, open</sub></td>
<td align="center"><sub>Lyrics on the lock screen</sub></td>
<td align="center"><sub>Mac and Windows, side by side</sub></td>
</tr>
</table>

<p align="center"><img src="assets/gallery/visor-film-visor-logo.jpg" width="60%" alt="The Visor icon over the words Visor, free and open source, for Mac and Windows 10 and 11"></p>

Browse all 34 in the [website's Photos app](https://apurvamukherjee.github.io/visor/#photos).

## Using it

| Do this | And Visor |
| --- | --- |
| Hover over the notch, or click it | opens |
| Move the pointer away | closes |
| Two-finger scroll down on the notch, or up on the open one | opens or closes |
| Two-finger swipe left or right on the closed notch | skips a track |
| Drag a file toward the notch | opens the shelf for the drop |
| Right-click the closed notch | starts a timer, captures a task, clears the shelf |
| <kbd>⌘</kbd> <kbd>⇧</kbd> <kbd>I</kbd> | opens or closes the notch |
| <kbd>⌘</kbd> <kbd>⇧</kbd> <kbd>H</kbd> | sneaks a peek at what's playing |
| <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>T</kbd> | captures a task from any app |

Change the shortcuts in Settings › Shortcuts.

## Permissions

Every permission is optional. Skip one and only the feature that needs it stays off.

| Permission | Used for |
| --- | --- |
| Accessibility | Replacing the system HUDs; the selected text or open file for a captured task |
| Calendars, Reminders | Events and reminders beside the player; syncing tasks (off until you turn it on) |
| Camera | The mirror |
| Automation | Controlling Apple Music and Spotify; the browser's page for a captured task |
| Location | Weather beside the calendar (off until you turn it on) |
| System Audio Recording | The edge glow reacting to the music; it measures loudness only (off until you turn it on) |

<details>
<summary>Updating from 3.6.1 or earlier</summary>

Those builds were signed differently, so macOS forgets the Accessibility permission once and the HUD stays off. Open Settings › HUDs, click **Reset and Ask Again** and allow Visor. From 3.6.2 on, updates keep the permission.

</details>

## Requirements

macOS 14 Sonoma or later on Apple silicon. A MacBook with a notch gets the full effect; other displays get a floating island. Or Windows 10 or 11.

## Build from source

```bash
brew install xcodegen
xcodegen generate
xcodebuild -scheme Visor -configuration Debug build
```

`bash scripts/make-dmg.sh` packages a styled `dist/Visor.dmg` and a dated copy in `new-releases/`. Attach both to a GitHub release; publishing it makes CI build and attach the Windows installer, and the download buttons above always fetch the newest release.

```bash
gh release create vX.Y.Z new-releases/Visor-X.Y.Z-build….dmg dist/Visor.dmg --title "Visor X.Y.Z" --notes-file notes.md
```

For the Windows app, with Node 22+ and Rust:

```bash
cd windows
npm ci && npm ci --prefix ../website
npm run tauri build
```

The installer lands in `windows/src-tauri/target/release/bundle/nsis`. More in [`CONTRIBUTING.md`](CONTRIBUTING.md) and [`windows/README.md`](windows/README.md).

## License

Visor is free and open source under the [GPL-3.0](LICENSE). Read the code, fork it, [open an issue](https://github.com/apurvamukherjee/visor-macos/issues) when something breaks, or send a pull request.

<br>

<div align="center">

<a href="https://macnative.io/apps/visor?utm_source=macnative-badge&utm_medium=referral"><picture><source media="(prefers-color-scheme: dark)" srcset="https://macnative.io/badge?kind=listed&theme=dark&slug=visor"><img src="https://macnative.io/badge?kind=listed&theme=light&slug=visor" alt="Listed on MacNative" width="160" height="44"></picture></a>

<sub>Made by <a href="https://github.com/apurvamukherjee">Apurva Mukherjee</a></sub>

</div>
