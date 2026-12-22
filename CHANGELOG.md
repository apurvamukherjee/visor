# Changelog

What changed in each Visor release. Downloads are on the [Releases](https://github.com/apurvamukherjee/visor-macos/releases) page; the newest is always [`Visor.dmg`](https://github.com/apurvamukherjee/visor-macos/releases/latest/download/Visor.dmg).

Versions are `MAJOR.MINOR.PATCH`: a new feature bumps MINOR, a fix bumps PATCH.

## 4.13.1 (build 90) · 2026-12-22

### Mac

- **A friendlier Settings window.** Every pane has a coloured icon, sits in a group in the sidebar (Notch, Features, More), and opens with a line on what lives there. Pane names now show in your language. Visor's version and "By Apurva" stay at the bottom of the sidebar; click them for About.
- **A new About page.** The icon, the version, credits and buttons for GitHub, What's New, Report a Bug and the website. Hover the icon, or click it five times to make the notch say hello again.
- **The right title.** Developer and Devices no longer show the previous pane's title at the top of the window.

## 4.13.0 (build 89) · 2026-12-22

### Mac

- **Install in one line.** Paste `curl -fsSL https://raw.githubusercontent.com/apurvamukherjee/visor-macos/main/scripts/install.sh | bash` in Terminal: it downloads the latest Visor, checks it against GitHub's checksum, puts it in Applications and opens it, with no security warning. Run it again to update. Downloaded the DMG instead? Its window now says how to allow Visor the first time: System Settings › Privacy & Security › Open Anyway.
- **Accessibility, start to finish.** The welcome tour's Accessibility step opens System Settings at the right page, waits while you switch Visor on, moves on by itself, and turns on the HUD. Before, granting it left the HUD off until you found the switch in Settings.
- **Copy all screenshots.** A button on the shelf copies every screenshot on it at once.
- **Images paste into WhatsApp.** Images copied or dragged from the shelf now paste into apps that only read image data, like WhatsApp.
- **Reminders sync keeps your reminders.** Turning sync off, deleting a task, and turning it on again no longer deletes the reminder on your iPhone; it comes back as a task.
- **Dotfiles stay linked.** If `~/.claude/settings.json` or `~/.codex/config.toml` is a link into your dotfiles, connecting Claude Code or Codex now writes through it instead of replacing the link.

## 4.12.0 (build 88) · 2026-12-18

### Mac

- **AirPlay speakers.** With the Music app open, speakers under "On your Wi-Fi" in Playing On get a play button: it sends Music to that speaker and plays. While Music plays to it, the row has pause and a volume slider for that speaker. Only what this Mac's Music app sends can be controlled; a speaker another device is playing to can't be.

## 4.11.0 (build 87) · 2026-12-18

### Mac

- **Seek on days with events.** Dragging the music timeline works again when the calendar beside it lists events. The events list was taking the drag.
- **Album art and lyrics, display by display.** With more than one display, pick where each shows: Settings › Media › "Show album art on" for the closed notch's cover and visualizer, and "Show lyrics on" for the lyric line in the player. Each can be Both, Main display only or Extended display only, in the sense of System Settings › Displays.
- **Playing On scrolls without closing.** Scrolling the Playing On list no longer counts as the swipe that closes the notch.

## 4.10.0 (build 86) · 2026-12-18

### Mac

- **Devices on your Wi-Fi.** Playing On now also lists the speakers, TVs, lights and printers on your network under "On your Wi-Fi": AirPlay, Google Cast, Sonos, Spotify Connect, HomeKit, Philips Hue and Elgato.
- **Your other Macs.** A new Devices pane in Settings shows each of your other Macs running Visor: its name, the app in front and the song it's playing. A Mac shares only after you turn on "Share this Mac's status with my other Visor devices". Anyone on the same Wi-Fi can read it, so leave it off on public networks.
- **Drag the timeline again.** Dragging the music timeline in the open notch seeks to that point again. The notch's swipe gestures were taking the drag.

## 4.9.0 (build 85) · 2026-12-16

### Mac

- **Playing On.** A new tab lists what's playing on this Mac and on every Chromecast and Google Cast speaker or TV on your network, by the name you gave it in Google Home. Play or pause any of them from its row, or tap a row to hand the notch's player (timeline, skip, volume) to that device. Turn it off with Settings › Media › "Show music playing on Chromecast and Google Cast speakers".

## 4.8.0 (build 84) · 2026-12-13

### Mac

- **Smoother opening.** The notch's content now grows and sharpens on the same spring as the notch itself, so the two finish together. Home, Shelf and Dev crossfade instead of cutting, and animations no longer jump if you click partway through.
- **Hover and press.** Header and music buttons get a soft highlight on hover and press in slightly.
- **A darker Liquid Glass panel.** When open, it reads nearly as black as the notch.
- **Reduce Motion.** With it on, the content only fades, and swipes no longer stretch the island.
- **A firmer swipe haptic** that fires once per swipe.

### Windows

- **Clipboard lens.** JSON, JWTs, Base64, URL parameters, Unix times and hex colors on the Shelf get a chip that opens a readable view, as on the Mac.
- **Play from wherever you drag the timeline**, with a switch in Settings › Music.
- **A new Tasks window.** Inbox, Today, Upcoming and Completed lists; quick entry that reads "call bank tomorrow 5pm !!" as you type; Later today, Tomorrow and Next week presets; undo for complete and delete; notes with links; drag a task onto a list to re-date it; and keyboard shortcuts.
- **A smoother Windows 11 look.** Mica behind Settings and Tasks on Windows 11, a selection pill that slides between sidebar items, and content that fades and rises in. Reduced motion turns these off.

## 4.7.0 (build 83) · 2026-12-13

- **Answer Claude Code's permission prompts in the notch.** When Claude Code wants to run a tool, the notch shows a card with the tool and what it will run, with Allow and Deny. With the pointer on the card, ⌘↩ allows and ⎋ denies. Turn it on in Settings › Developer › "Answer Claude Code's permission prompts in the notch".
- **Risky commands need a hold.** Commands like rm, sudo, a forced push, `curl … | sh` or `git reset --hard` get a red rim, and you press and hold to allow them.
- **Several agents at once.** Waiting agents stack like notification cards and fan out on hover. If you don't answer within the wait set in Settings (1 minute by default), the card goes away and Claude Code asks in the terminal as usual.
- **A trail of tools.** Each agent's tools tick past in the closed notch's wing and show as small icons in the Dev tab.

## 4.6.0 (build 82) · 2026-12-13

- **A clipboard lens.** Copied JSON, JWTs, Base64, URLs with parameters, Unix times and hex colors now get a small chip on their clipboard card naming the type. Hover the chip to peek at a lens card below the shelf, or click it to keep the card open.
- **What the lens shows.** JSON in syntax colors with folding, and a button to copy it pretty or minified. A JWT's header and payload with a live expiry countdown. Decoded Base64, shown as JSON when it is JSON. Each URL parameter, decoded. A Unix time in your time zone and in UTC. A color as a swatch, with HEX, RGB and HSL to copy.
- **All on your Mac.** Everything is decoded locally. A JWT's signature isn't checked.

## 4.5.0 (build 81) · 2026-12-13

- **Desktop widgets.** Three widgets, each in small, medium and large, show the Dev tab's builds, coding agent sessions and local servers without opening the notch. Add them from the widget gallery and pick a theme per widget in Edit Widget: Glass, Blacked Out, Flat, Aurora, Terminal or Paper. Clicking a widget opens the Dev tab.
- **Coding Agents widget.** Shows either agent or both, with the session that needs you on top and a count of sessions waiting on you.
- **Dev widget.** Builds and agents beside local servers, like the Dev tab. The small size shows three counts.
- **Local Servers widget.** Each server's port, folder and process, with an open-in-browser button on medium and large.

## 4.4.0 (build 80) · 2026-12-13

- **Music on a Chromecast or Google Cast speaker shows, whatever the source.** A song playing on a Cast speaker, including one someone else started on a shared speaker, now appears in the notch with Spotify or Apple Music picked as the music source too. Before, it showed only with Now Playing.
- **Play from wherever you drag the timeline.** The song now moves as you drag, not only when you let go, and the timeline, lyrics and lock screen all jump to the new spot at once instead of snapping back for a moment. Settings › Media › Play from where you drag the timeline turns it off. On a Cast speaker that doesn't allow jumping within a song, the timeline can't be dragged.
- **No more 15 second skip buttons.** With the timeline seeking anywhere, Backward 15s and Forward 15s are gone from the player's buttons. A layout that used them keeps the rest, with those spots left empty.
- **A smoother timeline.** It grows once as you start dragging, on the same spring the notch opens with, and stays still with Reduce Motion on.

## 4.3.0 (build 79) · 2026-12-07

- **The Sony ULT WEAR, drawn in 3D.** When a ULT WEAR connects, the notch opens on a detailed Forest Gray model of it. It drops in with its cups turned flat to show their faces, the ULT button is pressed and rings pulse across the cup, then the cups swivel in and it turns to show its left side. The ULT button, the NC/AMB and power buttons, the ports and the pairing light sit where they do on the real headset, and SONY and ULT shimmer like its holographic foil. Beside it, SONY wipes on, ULT WEAR punches in, and Paired and the battery level follow.

## 4.2.1 (build 78) · 2026-12-06

- **Lyrics fade at the edge, not cut.** On the lock screen, the softened lines around the one being sung were cut off in a hard straight line on their left side. Each line's blur now fades out evenly on every side.

## 4.2.0 (build 77) · 2026-12-06

- **The visor command sets up your shell for you.** Installing it from Settings › Developer used to end with a line to paste into ~/.zshrc. Visor now adds that line itself, keeps a backup of the file first, and takes the line out again when you remove the command. If your ~/.zshrc already puts the folder on your PATH, it adds nothing. Shells other than zsh still get the line to copy.
- **Long commands show in the notch without visor run.** Turn on Show long-running commands in the notch, and any command in the terminal that runs past 10 seconds shows there as busy, then whether it finished or failed and how long it took. Editors, ssh, less, top and other interactive programs are left out.

## 4.1.1 (build 76) · 2026-12-06

- **The Dev tab opens smoothly.** Opening the notch on the Dev tab, or switching to it, stuttered for a moment while the tab worked out whether each list needed to scroll. It now settles that without holding up the animation, so the Dev tab opens as smoothly as Home.

## 4.1.0 (build 75) · 2026-12-06

- **Your headphones and speaker, drawn in 3D.** When a Marshall Major IV, OnePlus Buds or a JBL soundbar connects, the notch opens on a detailed model of it with the brand's own look. The Marshall unfolds beside its script wordmark and MAJOR IV badge, with a battery ring. The OnePlus case opens and the buds spin out of it, next to the red 1+ mark and the model name, then the left, right and case batteries fill. The JBL bar glides in, powers on and thumps three bass notes, with an orange equaliser keeping time. The model number comes from the device's own name, such as Buds 3 or SB510.
- **Scrolling the Dev tab keeps the notch open.** With natural scrolling, scrolling a list down is the same swipe that closes the notch, so scrolling through your builds or servers closed it. Now the notch stays open while you scroll a list, and a short list that doesn't need to scroll still closes it with a swipe.

## 4.0.1 (build 74) · 2026-12-06

- **A Join button you can read.** With the Home, Shelf and Dev tabs all showing, the Join pill beside the notch had room only for its camera icon, and it ran into the notch. The tabs now draw tighter while a call is coming up, and the pill shows as much as fits: the service and the countdown, then "Join Meet", then "Join".

## 4.0.0 (build 73) · 2026-12-05

- **The `visor` command and `visor://` links.** Install it in Settings › Developer, and scripts, build tools and launchers can talk to the notch: `visor run -- npm test` shows a ring while it runs and then how it ended and how long it took, `visor notify` puts a line under the notch, and `visor progress`, `timer`, `task` and `open` do what they say. Every command also works as a link, such as `visor://timer?minutes=25`.
- **Coding agents in the notch.** Connect Claude Code or Codex in Settings › Developer. A spinner shows while the agent works, an amber hand and a "Claude needs you" line appear when it wants a permission or an answer, and a check shows when it's done. Click it to go back to the terminal. Your existing hooks are kept, and a backup is made first.
- **The Dev tab.** Your recent builds and agent sessions, and every server running on localhost, with its port, project folder and process. Open one in the browser, copy its address, or press and hold to stop it.
- **Music pauses for calls.** When Zoom, Teams, Meet or FaceTime takes the mic, the music pauses, and it plays again a few seconds after the call. Settings › Media › Calls.
- **Capture a task from anywhere.** ⌃⌥T opens the notch with a field to type into. The selected text, the open file or the browser's page comes along as a link, and "tomorrow 5pm !!" sets the date and priority.
- **Clipboard history on the shelf.** Turn it on in Settings › Shelf and the shelf gains a Clipboard side with what you copied lately. Click to copy it again, pin it, or copy a link as Markdown or text as a code block. Anything a password manager copies is skipped. Copy on a shelf link now copies the whole address.
- **Shortcuts actions.** Start Timer, Cancel Timer, Add Task, Join Next Call, Open Visor, Show Now Playing, Show in Notch and Set Progress are in the Shortcuts app and Spotlight.
- **A settings search that finds the row.** Search lists matching settings, and picking one opens its pane, scrolls to it and lights it up. Right-click the closed notch to start a timer, capture a task, clear the shelf or jump to the matching settings.
- **Tidier everyday details.** The shelf tab shows how many items it holds, and it bounces when one lands. The Join pill names the service and counts down to the call, and you choose how early it shows and how long it stays. The peek under the notch follows the order you set and can show a second line. After an update, the notch says once what's new.
- **On Windows too.** `visor.cmd` and `visor:` links, the Claude Code and Codex connectors, the Dev tab, pausing for calls, clipboard history, Ctrl+Alt+T for a new task, settings search, and the shelf badge. What works differently is in `windows/README.md`.

## 3.18.3 (build 72) · 2026-12-05

- **Softer lyrics on the lock screen.** The lines further from the one being sung are softened, and their first letters were cut off in a straight edge where the lyrics begin. They now fade out evenly on every side, with the words exactly where they were.

## 3.18.2 (build 71) · 2026-12-05

- **An alert when a timer ends.** Turn on "Alert when a timer ends" in Settings and a finished timer opens out of the notch, like the iPhone's Dynamic Island: "Timer · Done" with Repeat and Stop. The chime keeps ringing until you answer it, for up to a minute, and hovering the notch leaves the alert in place so its buttons are easy to reach. Off by default; with it off, the timer ends with a bell and one chime as before.
- **A calmer lock screen.** With the Lyrics look on, a new song no longer slides the cover to the middle and back while its lyrics are found; three dots wait where the first line will be. The last song's lyrics clear the moment the song changes, the lyrics come in only once the cover has moved aside, and a new cover, or the sharp version of a blurry one, fades in.
- **One lock screen player.** If two copies of Visor are running, only the first one draws on the lock screen, so the player and lyrics are never shown twice.

## 3.18.1 (build 70) · 2026-12-05

- **Lyrics and a sharp cover for songs with several artists.** YouTube Music lists a song's artists as "A, B and C", and with that wording neither the lyrics nor the sharper cover were found, so songs like Only Mine by Darshan Raval had no lyrics and a blurry 120-pixel cover on the lock screen. Both are found now.

## 3.18.0 (build 69) · 2026-12-05

- **Lyrics for many more songs.** Visor now searches YouTube Music alongside LRCLIB and keeps whichever synced lyrics match the song's length, so songs LRCLIB is missing, or has only for a live or extended cut, now get lyrics that line up with the song. Songs played as YouTube videos are found too: "Artist - Song (Official Video) | credits" titles and "ArtistVEVO" channel names are cleaned before the search. Hindi and Arabic titles are searched as written. Going back to a song shows its lyrics instantly.
- **A sharp cover on the lock screen for YouTube Music.** Browsers send YouTube Music's cover at a few hundred pixels, which blurred on the lock screen. Visor now fetches the same cover from YouTube Music at 1200 pixels.

## 3.17.1 (build 68) · 2026-12-03

- **Back to the music when the shelf empties.** Once the last screenshot or file is cleared, removed or dragged out, the notch goes back to the home page instead of staying on an empty shelf.
- **Lyrics on the lock screen only when there are some.** A song with synced lyrics opens in the Lyrics look; a song without them shows just the cover, with no "No synced lyrics" message. Clicking the cover of a song without lyrics no longer turns the Lyrics look off for the songs that have them.

## 3.17.0 (build 67) · 2026-12-03

- **Music on your Cast speakers shows in the notch.** When a Chromecast, Google Nest or other Google Cast speaker or TV is playing (YouTube Music, Spotify and other apps, cast from the Mac or from your phone), the notch shows the song, artist and cover, and play/pause, skip, seek and volume control the speaker. Whichever is playing, the Mac or the speaker, is what the notch shows. macOS asks once to let Visor find devices on your network; turn it off in Settings › Media.

## 3.16.0 (build 66) · 2026-11-19

- **A new Tasks window, on the Mac.** Inbox, Today, Upcoming and Completed, each with a large header and its counts; Today has a progress bar and keeps anything overdue at the top, with Move to Today. Type a date and priority as you add a task ("call the bank tomorrow 5pm !!"), and a new task lands in the list you're looking at.
- **Finishing a task.** Its checkmark shows for a moment before it moves to Completed, and Undo puts it back. Deleting has Undo too.
- **Richer tasks.** Priority shows as `!` and `!!` beside the title, the due date is a chip you can click, and a task can carry a note; a link in the note gets a button. Drag a task onto a list to re-date it. ⌘N adds, Space completes, Return renames, ⌘1–4 switch lists.
- **Sync with Apple Reminders.** Off until you turn it on in Settings › Calendar › Tasks or from the Tasks window's toolbar. Tasks live in a "Visor" list, both ways, so they reach your iPhone and Apple Watch through iCloud. Turning it off deletes nothing, and that list stays out of the calendar so nothing shows twice.
- **The notch's task card** shows the priority marks and a ring for how much of today is done.

## 3.15.0 (build 65) · 2026-11-16

- **Beta features, on Mac and Windows.** A new Beta features group (Settings › Appearance on the Mac, Settings › Extras on Windows). Everything in it is off until you turn it on.
- **Visualizer styles (beta).** The closed island's visualizer can be Bars (as before), Wave, Dots or Pet: a small pixel creature in the cover's colour that bobs to the music and naps when you pause. Each is a loop the system plays by itself, so none costs more than the bars.
- **Copy text from shelf images (beta).** Turn it on and an image on the shelf gets Copy Text (right-click › Image Actions on the Mac, a button on Windows). Its words go to the clipboard, read on your computer by the OCR built into macOS and Windows; nothing is uploaded. New screenshots land on the shelf, so this works for them too.

## 3.14.2 (build 64) · 2026-11-16

- **Lighter on Windows.** Visor used to ask Windows for the pointer, the volume and the song many times a second, all day. It now waits to be told: the volume and the list of outputs come from Windows' own notifications, the player is read when it reports a change, and the pointer is checked less often once it stops moving. The island looks and behaves the same.
- **A cheaper edge glow.** On Windows the light is redrawn 30 times a second rather than on every frame the display shows. On the Mac the glow, and the listening behind it, stop while the displays are asleep.

## 3.14.1 (build 63) · 2026-11-16

- **Sharper lock screen lyrics.** The colour now sweeps across each word behind a soft edge, or fades in over the whole line, and the letters stay crisp while it does. The line being sung and the ones next to it are no longer blurred; only the lines further away soften. The glow behind the sung words is gone.

## 3.14.0 (build 62) · 2026-11-16

- **Lock screen lyrics, rebuilt.** The song's words scroll in one column beside the cover. The line being sung comes into focus out of a blur while the lines around it dim and soften, and the column glides up a line at a time. Settings › Lock Screen › Light up chooses Line by line or Word by word. Big Words, Lens, Stars and Terminal are gone.
- **No more record on the lock screen.** There are two looks now, Cover and Lyrics, and clicking the cover switches between them. If you had Record chosen you get Cover. Vinyl mode in the notch is unchanged.
- **A sharper cover.** Artwork is kept at 1024 px instead of 600, so the lock screen's cover no longer breaks into pixels on large displays.
- **A cleaner card.** It is as wide as the cover, with a larger title and play button and the favorite heart beside the title. The single lyric line under it is gone; the Lyrics look is where the words live.

## 3.13.1 (build 61) · 2026-11-12

- **The edge glow runs under the notch** instead of across it.

## 3.13.0 (build 60) · 2026-11-12

- **Edge glow on Windows.** Settings › Music › Edge glow runs a line of light in the album's colours round every monitor while music plays, thickening on the bass. It hears the output through Windows' own loopback, so nothing asks for permission, and it keeps only how loud the music is. The lock screen player and its lyrics stay Mac only: Windows shows no app windows on its lock screen.
- **The website's lock screen** now shows the cover, the controls, lyrics lit line by line and the edge glow while a song plays.

## 3.12.1 (build 59) · 2026-11-12

- **Edge glow on the lock screen only.** Settings › Media › Edge glow › Show now offers Everywhere, Lock screen only or Desktop only, in place of the lock screen switch. If you had turned that switch off, pick Desktop only.

## 3.12.0 (build 58) · 2026-11-12

- **A full player on the lock screen.** Below the clock a record now turns for whatever is playing, over a card with the progress, the controls and a favorite button. Click the record for the full cover, and again for the lyrics. The look you leave it on is the one it opens with next time. Settings › Lock Screen picks the look and the background (your wallpaper, a dim, the blurred cover, or an aura in its colours), and its Preview button shows all of it without locking your Mac. The timer stays below the card.
- **Lyrics word by word, in five styles.** Lines scrolls the whole song beside the cover and lights each word as it is sung. Big Words, Lens, Stars and Terminal put one line at a time in the middle of the screen. The words take the cover's colour, or stay white. Lyrics are looked up only while they are on screen, and the display stays awake while they play. The lookup now picks the synced version closest to the track's length, so live cuts and covers no longer drift, and Apple Music songs with their own lyrics get synced ones too.
- **Edge glow.** Turn on Settings › Media › Edge glow and a line of light in the album's colours runs around every screen while music plays, on the lock screen too, and thickens on the bass. To hear the bass Visor asks once for System Audio Recording permission (macOS 14.2 or later). It measures loudness only and saves nothing, and listens only while music plays. Without the permission the glow breathes slowly instead. Off by default.

## 3.11.0 (build 57) · 2026-11-08

- **Tasks in the notch, on Mac and Windows.** Turn on Settings › Calendar › Show tasks and your top task sits beside the player, in the calendar's place and at the same size, so the open notch is no wider. With the calendar on too, a button in the notch header switches between them. Only one task shows at a time, highest priority first, then the nearest deadline. Tick it off and the next one takes its place, or step through the rest with the arrow.
- **A Tasks window.** Open it from the menu bar (Mac) or tray (Windows) with **Tasks…** to add tasks with a priority (high, medium or low) and an optional deadline, edit or delete them, and clear the completed ones.
- **Deadline alerts.** From 15 minutes before a deadline (or 5, 30 or 60, your choice), the closed notch counts down to it and chimes once. It turns red as the deadline passes.

## 3.10.0 (build 56) · 2026-11-04

- **The Mac app is unchanged.** This release is for Windows; the Mac build only carries the new version number.
- **Visor for Windows, polished.** The player's buttons no longer pile on top of each other beside the calendar, and there's a volume slider behind the new speaker button (or scroll on it). Long titles drift to their end instead of being cut off, songs and timers past an hour read 1:01:40 instead of 61:40, and seeking or pausing shows straight away instead of jumping back for a moment. The closed Join pill counts down to the call, the timer pill fills as it runs and says Done, the battery notes say how long is left, and the mirror takes the calendar's place instead of squeezing the player. Opening Visor again while it runs brings up Settings, and Settings comes back from minimized when you click the tray icon.

## 3.9.0 (build 55) · 2026-10-30

- **Join has its own labeled pill.** In the open notch the Join button now sits in the empty leading half with the meeting's title, instead of crowding the battery beside the other buttons.
- **The calendar keeps up.** Events refresh as soon as a calendar changes, and opening the notch nudges your accounts to sync.
- **Visor for Windows, a big round of fixes and extras.** Album art no longer sticks on the last song, lyrics show under the artist, boAt Rockerz headphones get their own 3D model, Outlook meetings land at the right time, the idle island shrinks out of the way of your tabs, and there's a new Ctrl+Alt+Space shortcut, shuffle and repeat, a smarter tray menu, low-battery warnings and much more. The full list is in the release notes.

## 3.8.0 (build 54) · 2026-10-27

- **Pick which keys the HUD takes over.** Settings › HUDs › Controls offers Volume, Brightness or Both. It starts on Volume, so brightness keys go back to the smooth macOS HUD; choose Brightness or Both to bring Visor's back.

## 3.7.2 (build 53) · 2026-10-27

- **The Join button fits in the open notch.** It's now a camera button the size of the ones beside it, so it no longer squeezes the battery percentage into a column. With a timer running as well, the mirror button steps aside until the call is over.
- **Visor for Windows.** This release carries the Windows installer, `Visor-Setup-3.7.2.exe`, beside the Mac download.

## 3.7.1 (build 52) · 2026-10-18

- **A fresh build with the new website.** The app is the same as 3.7.0. The website that ships with it got a round of fixes and extras: a vinyl mode, real files on the shelf, notch gestures, media keys and a few hidden surprises.

## 3.7.0 (build 51) · 2026-10-18

- **Screenshots land on the shelf.** New screenshots now show up in the notch's shelf as soon as they're saved, with no setup needed. If you'd turned this off before, it stays off; switch it on in Settings.
- **Earbuds come out of the case.** When AirPods or OnePlus Buds connect, the case lid swings open and the buds rise out one after the other. The soundbar's status light sweeps on and the bar gives a small bass pulse.

## 3.6.5 (build 50) · 2026-10-14

- **Smoother brightness.** The screen and keyboard backlight now fade to each new level like macOS does, instead of jumping, and holding the key no longer skips steps.

## 3.6.4 (build 49) · 2026-10-14

- **Tidier under the hood.** Less code behind the playback times, the calendar dates and the share sheet, with nothing changed on screen.

## 3.6.3 (build 48) · 2026-10-13

- **Lighter on memory.** The earbuds and soundbar models are still ready the moment the notch opens, but preparing them now takes about 10 MB instead of holding over 30 MB for as long as Visor runs.
- **Smaller download.** A leftover sound file is gone and the media helper ships for Apple silicon only.

## 3.6.2 (build 47) · 2026-10-13

- **Updates keep the HUD working.** Visor is now signed with its own certificate instead of a one-off signature, so macOS recognises each update as the same app and keeps the Accessibility permission. Coming from 3.6.1 or earlier, do it once more: Settings → HUDs → **Reset and Ask Again**, then allow Visor.

## 3.6.1 (build 46) · 2026-10-13

- **HUD turns on again after an update.** macOS keeps showing Visor as allowed under Accessibility after an update but no longer honours it. Settings → HUDs now explains this and has a **Reset and Ask Again** button, and Visor no longer switches the HUD setting off while it waits for access.
- **Earbuds and soundbar look and move better.** Finer models (tapered stems, mic tips, sensors, the case LED, soundbar buttons), a fast spin-in that settles into the slow turn, floating buds and a soft shadow.
- **No more lag before the model appears.** The 3D scenes are prepared at launch, so the model is there the moment the notch opens.

## 3.6.0 (build 45) · 2026-10-13

- **Your earbuds and soundbar turn in the notch when they connect.** AirPods, OnePlus Buds and JBL Cinema/Bar soundbars get a slowly spinning 3D model under the notch for a few seconds, with the device's name. AirPods also show left, right and case battery. Turn it off in Settings → Appearance → "Show audio devices connecting".

## 3.5.1 (build 44) · 2026-10-13

- **Screenshot catching now works and is opt-in.** It is off until you turn on "Catch screenshots in the shelf" in Settings → Appearance. macOS asks once for access to your screenshot folder (Desktop or Documents hid new screenshots from Visor before, so 3.5.0 caught nothing there).

## 3.5.0 (build 43) · 2026-10-13

- **Screenshots land in the notch.** Each new screenshot appears on the shelf the moment it is saved, and the notch opens to show it. A Clear button empties the shelf when you are done; the files themselves are kept. Turn it on in Settings → Appearance.
- **A livelier lock-screen player.** Synced lyrics (when Lyrics is on) change line under the player, the card slides in, and a glow in the cover's colour fades with playback.

## 3.4.0 (build 42) · 2026-10-08

- **Join video calls in one click.** Zoom, Google Meet, Teams and Webex events get a Join button in the calendar. Two minutes before the call, a Join button also appears beside the notch and stays until five minutes in. Settings → Calendar.
- **Switch audio output.** An Audio Output button for the player (add it in Settings → Media) moves sound between the Mac's speakers, AirPods, headphones, a display or AirPlay.
- **Camera and microphone dots.** Green in the notch while an app uses a camera, orange while one uses the microphone. Settings → Appearance.
- **Swipe to change track.** Two fingers left on the closed notch plays the next track, right goes back one. Settings → General.
- **Liquid Glass fixes.** The header buttons, the open-notch HUD and the calendar's day strip no longer show black patches over the glass.
- The README's download button now fetches the latest `Visor.dmg` directly.

## 3.3.0 (build 41) · 2026-10-08

- **Lighter on battery.** The visualizer no longer wakes Visor three times a second while music plays, cover art is decoded at 600 px instead of full size, and the glow behind the cover is blurred once per song instead of every frame.
- **Low Power Mode aware.** In Low Power Mode, or when the Mac runs hot, the visualizer holds still and the progress bar updates once a second.
- **Crisper close.** The notch fades and shrinks when it closes instead of blurring.
- **Update notices.** Visor checks GitHub once a day; a new version shows in the menu bar menu and Settings → About.
- **Search in Settings.**
- **Liquid Glass** for the open notch on macOS 26 (Settings → Appearance). The closed notch stays black.
- **Peek before opening** (Settings → General): hovering first shows the timer, your next event or the song.

## 3.2.0 (build 40) · 2026-10-08

- **Timer.** Start a 1 to 60 minute timer from the open notch; the countdown sits beside the closed notch and a bell rings at the end.
- **Lock screen widgets.** While locked, a panel below the clock shows what's playing, with controls, and any running timer.
- **Download progress.** A ring beside the notch while Safari, Chrome or Firefox downloads into your Downloads folder.
- **Weather** under the year in the calendar (off by default; asks for your location once).
- **More shelf actions.** Export a PDF's pages as images, shrink images for sharing, and Copy Path is always in the menu.

## 3.1.4 (build 39) · 2026-09-29

- The lock-screen padlock stays beside the notch until you unlock. If music is playing, the album cover shows instead.

## 3.1.3 (build 38) · 2026-09-28

- Fixed the custom accent colour wheel, which only kept the first change.
- Fixed a thin sliver of the real notch showing below the island with "Match real notch height".
- Fixed the volume and brightness HUD sometimes stopping until relaunch, and the volume HUD watching the old device after switching output.
- Removed the YouTube Music controller; Now Playing already covers it.
- A 1.4 MB download.

## 3.1.2 (build 37) · 2026-09-25

- Fixed dragging the HUD bar on the closed notch, which moved but changed nothing.
- Fixed album covers from browser players showing the app icon or the previous song's cover.
- Fixed the sneak peek replaying on every play/pause.
- A 1.5 MB download and a 4.5 MB app, with three packages and about 3,100 lines of unused code gone.
- Removed the disabled "App icon" and horizontal-gesture options and "Extend hover area".

## 3.1.1 · 2026-09-24

- A 2.8 MB download (was 7 MB) and a 9.5 MB app (was 23 MB).
- Lighter at idle: no timers left running after the notch changes, and no redraws on every volume or battery change.
- Artwork, lyrics and covers fetched and decoded once instead of on every update.
- Fixed favouriting a track in Apple Music.

## 3.1.0 · 2026-09-24

- **Vinyl mode.** A spinning record with the cover on its label, and a tonearm that drops on play.
- **Lock and unlock animation.** A padlock in the notch that morphs closed or open.
- A vinyl-record menu bar icon.
- Visor 3 is a new app from the ground up: the island, settings, welcome tour, HUDs, shelf, calendar and Now Playing from any app.
