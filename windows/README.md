# Visor for Windows

The Mac app's island at the top center of every monitor, built with Tauri (Rust + React). The icons, padlock, bell and `useNow` come from `../website/src`.

## Run it

On Windows 10 or 11, with Node 22+ and Rust:

```sh
npm ci && npm ci --prefix ../website
npm run tauri dev       # live reload
npm run tauri build     # installer in src-tauri/target/release/bundle/nsis
```

Checks: `npm run typecheck`, `npm run lint`, `npm test`, and `cargo test` in `src-tauri`.

From a Mac, `cargo check --target x86_64-pc-windows-msvc` type-checks the Rust once an `llvm-rc` is on the PATH (any stub that writes its `/fo` file will do).

## For developers

The same commands as the Mac's `visor` tool, as `visor.cmd`, as `Visor.exe` arguments, or as `visor:` links:

```bat
visor notify "Deploy done" --style success
visor progress 0.4 --id build --title Build
visor run -- npm test
visor timer 25
visor task review the PR
start visor://settings/music#callPause
```

A second `Visor.exe` hands its arguments to the running one in a `WM_COPYDATA` message and exits, so a terminal, a batch file or a hook never waits on Visor; if Visor isn't running, it starts a detached copy that runs the command once its islands are up. Every island shows a command; the first monitor's acts on it. Parsing is in `src/island/command.ts`, with tests.

## Releases

Since 3.7.2 the Mac and Windows ship in one release under the plain `v<version>` tag (`windows-v<version>` tags still build). Publishing a release runs `.github/workflows/windows.yml`. It builds the tag's version, attaches `Visor-Setup-<version>.exe` and the same file as `Visor-Setup.exe`, and leaves a filled-in winget manifest as a run artifact for submitting to `microsoft/winget-pkgs`. The site and README link to `releases/latest/download/Visor-Setup.exe`, so they never need bumping. Builds are unsigned, so SmartScreen asks once: More info › Run anyway.

## Where the Mac and Windows differ

| Feature | Windows |
| --- | --- |
| Notch | Floats at the top center of each monitor, like Visor on Macs without a notch |
| Music | Whatever Windows' media flyout shows (Spotify, browsers, Media Player) |
| Volume HUD | Takes the volume keys from Windows when "Volume and brightness in the island" is on and Controls includes volume |
| Brightness HUD | Laptop panels only, and Windows' own flyout still shows: the keys never reach apps |
| Idle notch | With nothing to show, the island shrinks to a sliver at the screen edge so it doesn't cover tabs; hover to bring it back |
| Shortcut | <kbd>Ctrl</kbd> <kbd>Alt</kbd> <kbd>Space</kbd> opens the island on the pointer's monitor; <kbd>Ctrl</kbd> <kbd>Alt</kbd> <kbd>T</kbd> opens Tasks with a new task to type. Neither is configurable |
| Quick capture | Opens the Tasks window; the selected text, file or browser page doesn't come along as it does on the Mac |
| `visor` command | Settings › Developer › Install writes `visor.cmd` to `%LOCALAPPDATA%\Microsoft\WindowsApps`, already on PATH. `visor run` is done in the batch file, so its title loses any quotes |
| Shortcuts / App Intents | Not available. `visor:` links and `visor.cmd` cover Stream Deck, PowerToys and AutoHotkey |
| Coding agents | Clicking an agent doesn't bring its terminal forward |
| Pause music for calls | Knows which app holds the mic, from Windows' privacy record, so "Calls only" needs no calendar |
| Clipboard history | Told of each copy by Windows instead of checking; skips what password managers mark as private, as Windows' own history does |
| Dev tab servers | Shows the program, not its project folder: Windows has no cheap way to read another process's folder |
| Peek on hover | Not available: the island opens on hover instead |
| What's New | A one-time line in the island after an update; the notes are behind Settings › About › What's new |
| Menu bar icon | A tray icon: click for Settings, or use its menu to hide the island or start a timer. Launching Visor again while it runs opens Settings too |
| Volume | The player's speaker button opens a slider for the current output; scrolling on the speaker changes it too |
| Lyrics | Synced lyrics only; unsynced ones don't show |
| Timer | Presets plus +1 min, since the island can't take typing; the header pill fills as it runs |
| Battery | Low-battery and on-battery notes add Windows' estimate of the time left once it has one |
| Logs | Release builds write `%LOCALAPPDATA%\Visor\visor.log`; Settings › About › Show log file |
| Lock screen | Windows shows no app windows there; the padlock opens on unlock instead, and the lock screen player and its lyrics are Mac only |
| Edge glow | Settings › Music › Edge glow. Hears the output through WASAPI loopback, so no permission is asked; on the desktop only, since the lock screen takes no app windows |
| Liquid Glass | Not available. On Windows 11, Settings and Tasks sit on Mica instead |
| Tasks | Inbox, Today, Upcoming and Completed with quick entry ("call bank tomorrow 5pm !!"), as on the Mac. Dates are read in English; there's no Reminders sync |
| Desktop widgets | Not yet |
| Background removal | Not available: Windows has no built-in subject cutout |
| HEIC | Converts only with Microsoft's HEIF extension installed |
| Earbud battery | Not available: Windows doesn't expose AirPods battery |
| Calendar | ICS links only, no account sign-in |
