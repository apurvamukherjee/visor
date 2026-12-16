import AppKit
import Combine
import Defaults
import Network
import SwiftUI

let defaultImage: NSImage = .init(
    systemSymbolName: "heart.fill",
    accessibilityDescription: "Album Art"
)!

class MusicManager: ObservableObject {
    // MARK: - Properties
    static let shared = MusicManager()
    private var cancellables = Set<AnyCancellable>()
    private var controllerCancellables = Set<AnyCancellable>()
    private var debounceIdleTask: Task<Void, Never>?

    /// Where controls go: the chosen source, or the cast while one is shown.
    private var activeController: (any MediaControllerProtocol)?
    private var sourceController: (any MediaControllerProtocol)?
    private(set) var castController: CastController?
    /// What the Mac's own source is playing, shown or not, for the Playing On tab.
    @Published private(set) var localState: PlaybackState?
    /// The user picked the Mac in the Playing On tab, so a playing cast doesn't take the notch.
    private var macPinned = false
    /// Whether the notch is showing the Mac's source rather than a cast.
    @Published private(set) var isMacShown = true
    private var lastRemote: PlaybackState?

    // Published properties for UI
    @Published var songTitle: String = "I'm Handsome"
    @Published var artistName: String = "Me"
    @Published var albumArt: NSImage = defaultImage
    @Published var isPlaying = false
    @Published var album: String = "Self Love"
    @Published var isPlayerIdle: Bool = true
    @Published var avgColor: NSColor = .white
    /// The cover's two most vivid colours, for the edge glow and the lock screen.
    @Published var palette: [NSColor] = NSImage.neutralPalette
    @Published var bundleIdentifier: String?
    @Published var songDuration: TimeInterval = 0
    @Published var elapsedTime: TimeInterval = 0
    @Published var timestampDate: Date = .init()
    @Published var playbackRate: Double = 1
    @Published var isShuffled: Bool = false
    @Published var repeatMode: RepeatMode = .off
    @Published var volume: Double = 0.5
    @Published var volumeControlSupported: Bool = true
    /// Whether the timeline can be dragged: false for a cast whose receiver won't seek.
    @Published var canSeek: Bool = true
    @ObservedObject var coordinator = VisorViewCoordinator.shared
    @Published var usingAppIconForArtwork: Bool = false
    @Published var currentLyrics: String = ""
    @Published var isFetchingLyrics: Bool = false
    @Published var syncedLyrics: [(time: Double, text: String)] = []
    @Published var canFavoriteTrack: Bool = false
    @Published var isFavoriteTrack: Bool = false

    private var artworkData: Data?

    /// A seek Visor just sent, shown at once. Reports the player made before it
    /// still carry the old position, so until one made after it arrives (or a
    /// moment passes) they are kept from pulling the timeline back.
    private var pendingSeek: (position: TimeInterval, date: Date)?
    private static let seekHoldWindow: TimeInterval = 2
    /// When a seek last went out while the timeline was being dragged.
    private var lastScrubSent = Date.distantPast
    private static let scrubInterval: TimeInterval = 0.25

    // Store last values at the time artwork was changed
    private var lastArtworkTitle: String = "I'm Handsome"
    private var lastArtworkArtist: String = "Me"
    private var lastArtworkAlbum: String = "Self Love"
    private var lastArtworkBundleIdentifier: String?
    // Visor: the track whose lyrics were last requested. See fetchLyricsIfAvailable.
    private var lastLyricsKey: String?
    /// A sharper cover found for a song whose player sent a small one. Later
    /// events for the same song resend the small one; this keeps it out.
    private var sharpCover: (key: String, image: NSImage)?
    /// True while the lock screen is showing lyrics, so they are fetched even
    /// with the notch's lyric line off. Nothing is looked up until then.
    var lyricsWanted = false {
        didSet {
            guard lyricsWanted, !oldValue else { return }
            fetchLyricsIfAvailable(bundleIdentifier: bundleIdentifier, title: songTitle, artist: artistName, duration: songDuration)
        }
    }

    // MARK: - Initialization
    init() {
        // Listen for changes to the default controller preference
        Defaults.publisher(keys: .mediaController, .castPlayback, options: [])
            .sink { [weak self] _ in
                self?.setActiveControllerBasedOnPreference()
            }
            .store(in: &cancellables)

        // Visor: still one main-actor hop, so the controller is created after
        // init returns, as it was behind the removed deprecation check.
        Task { @MainActor in
            self.setActiveControllerBasedOnPreference()
        }
    }

    public func destroy() {
        debounceIdleTask?.cancel()
        cancellables.removeAll()
        controllerCancellables.removeAll()

        activeController = nil
        sourceController = nil
        castController = nil
        localState = nil
        lastRemote = nil
        macPinned = false
    }

    // MARK: - Setup Methods
    private func setActiveControllerBasedOnPreference() {
        controllerCancellables.removeAll()
        let type = Defaults[.mediaController]
        let controller: any MediaControllerProtocol = switch type {
        case .nowPlaying: NowPlayingController()
        case .appleMusic: AppleMusicController()
        case .spotify: SpotifyController()
        }
        // Visor: a cast plays on the speaker whatever the Mac's source is, so it
        // was missed entirely with Spotify or Apple Music picked as the source.
        let cast = Defaults[.castPlayback] ? CastController() : nil
        sourceController = controller
        castController = cast

        let castStates: AnyPublisher<PlaybackState?, Never> = cast.map {
            $0.playbackStatePublisher.map(Optional.some).eraseToAnyPublisher()
        } ?? Just(nil).eraseToAnyPublisher()

        controller.playbackStatePublisher
            .combineLatest(castStates)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] local, remote in
                guard let self, self.sourceController === controller else { return }
                self.localState = local
                self.lastRemote = remote
                self.show()
            }
            .store(in: &controllerCancellables)

        route(to: controller)
        forceUpdate()
    }

    private func show() {
        guard let controller = sourceController, let local = localState else { return }
        if !macPinned, let cast = castController, let remote = lastRemote, Self.prefersCast(local: local, cast: remote) {
            route(to: cast)
            updateFromPlaybackState(remote)
            if isMacShown { isMacShown = false }
        } else {
            route(to: controller)
            updateFromPlaybackState(local)
            if !isMacShown { isMacShown = true }
        }
    }

    /// Hands the notch's player to the Mac's own source.
    func selectMac() {
        macPinned = true
        show()
    }

    /// Hands the notch's player to a cast device.
    func selectCast(_ endpoint: NWEndpoint) {
        macPinned = false
        castController?.select(endpoint)
        show()
    }

    func toggleMacPlay() {
        Task { await sourceController?.togglePlay() }
    }

    /// Whichever is playing is shown; when both or neither are, the one that
    /// changed last. An empty cast never hides the Mac's own track.
    private static func prefersCast(local: PlaybackState, cast: PlaybackState) -> Bool {
        guard !cast.title.isEmpty else { return false }
        if local.isPlaying != cast.isPlaying { return cast.isPlaying }
        return cast.lastUpdated > local.lastUpdated
    }

    private func route(to controller: any MediaControllerProtocol) {
        guard activeController !== controller else { return }
        activeController = controller
        canFavoriteTrack = controller.supportsFavorite
    }

    // MARK: - Update Methods
    @MainActor
    private func updateFromPlaybackState(_ state: PlaybackState) {
        // Check for playback state changes (playing/paused)
        if state.isPlaying != self.isPlaying {
            NSLog("Playback state changed: \(state.isPlaying ? "Playing" : "Paused")")
            withAnimation(.smooth) {
                self.isPlaying = state.isPlaying
                self.updateIdleState(state: state.isPlaying)
            }

            if state.isPlaying && !state.title.isEmpty && !state.artist.isEmpty {
                self.updateSneakPeek()
            }
        }

        // Check for changes in track metadata using last artwork change values
        let titleChanged = state.title != self.lastArtworkTitle
        let artistChanged = state.artist != self.lastArtworkArtist
        let albumChanged = state.album != self.lastArtworkAlbum
        let bundleChanged = state.bundleIdentifier != self.lastArtworkBundleIdentifier

        // Check for artwork changes
        let artworkChanged = state.artwork != nil && state.artwork != self.artworkData
        let hasContentChange = titleChanged || artistChanged || albumChanged || artworkChanged || bundleChanged
        // A new track, or another player, makes the pending seek meaningless.
        if titleChanged || artistChanged || bundleChanged { pendingSeek = nil }
        let holdingSeek = isHoldingSeek(for: state)

        // Handle artwork and visual transitions for changed content
        if hasContentChange {
            if artworkChanged, let artwork = state.artwork {
                self.updateArtwork(artwork, title: state.title, artist: state.artist)
            } else if state.artwork == nil {
                // Try to use app icon if no artwork but track changed
                if let appIconImage = AppIconAsNSImage(for: state.bundleIdentifier) {
                    self.usingAppIconForArtwork = true
                    self.updateAlbumArt(newAlbumArt: appIconImage)
                }
            }
            self.artworkData = state.artwork

            // Visor: recorded on every content change. Skipping it when a new
            // track kept the old cover made each later event count as a new
            // track, replaying the sneak peek until the cover changed.
            self.lastArtworkTitle = state.title
            self.lastArtworkArtist = state.artist
            self.lastArtworkAlbum = state.album
            self.lastArtworkBundleIdentifier = state.bundleIdentifier

            // Only update sneak peek if there's actual content and something changed
            if !state.title.isEmpty && !state.artist.isEmpty && state.isPlaying {
                self.updateSneakPeek()
            }

            // Fetch lyrics on content change
            self.fetchLyricsIfAvailable(
                bundleIdentifier: state.bundleIdentifier, title: state.title, artist: state.artist, duration: state.duration
            )
        }

        set(\.songTitle, state.title)
        set(\.artistName, state.artist)
        set(\.album, state.album)
        if !holdingSeek {
            set(\.elapsedTime, state.currentTime)
        }
        set(\.songDuration, state.duration)
        set(\.playbackRate, state.playbackRate)
        set(\.isShuffled, state.isShuffled)

        if state.bundleIdentifier != self.bundleIdentifier {
            self.bundleIdentifier = state.bundleIdentifier
            // Update volume control support from active controller
            self.volumeControlSupported = activeController?.supportsVolumeControl ?? false
        }

        set(\.repeatMode, state.repeatMode)
        set(\.isFavoriteTrack, state.isFavorite)
        set(\.volume, state.volume)
        set(\.canSeek, activeController?.supportsSeeking ?? true)
        if !holdingSeek {
            set(\.timestampDate, state.lastUpdated)
        }
    }

    /// True while a report from before Visor's own seek would undo it on screen.
    private func isHoldingSeek(for state: PlaybackState) -> Bool {
        guard let seek = pendingSeek else { return false }
        if Date().timeIntervalSince(seek.date) > Self.seekHoldWindow || state.lastUpdated >= seek.date {
            pendingSeek = nil
            return false
        }
        return true
    }

    // Visor: an unconditional @Published write re-renders every observer.
    private func set<Value: Equatable>(_ keyPath: ReferenceWritableKeyPath<MusicManager, Value>, _ value: Value) {
        if self[keyPath: keyPath] != value {
            self[keyPath: keyPath] = value
        }
    }

    func toggleFavoriteTrack() {
        guard canFavoriteTrack else { return }
        // Toggle based on current state
        setFavorite(!isFavoriteTrack)
    }

    func setFavorite(_ favorite: Bool) {
        guard canFavoriteTrack else { return }
        guard let controller = activeController else { return }

        Task { @MainActor in
            await controller.setFavorite(favorite)
            try? await Task.sleep(for: .milliseconds(150))
            await controller.updatePlaybackInfo()
        }
    }

    // MARK: - Lyrics
    private func fetchLyricsIfAvailable(bundleIdentifier: String?, title: String, artist: String, duration: TimeInterval) {
        guard Defaults[.enableLyrics] || lyricsWanted, !title.isEmpty else {
            lastLyricsKey = nil
            DispatchQueue.main.async {
                self.isFetchingLyrics = false
                self.currentLyrics = ""
            }
            return
        }

        // Visor: called on every content change, including artwork arriving for
        // the same song, and each call was an AppleScript or lrclib request.
        let lyricsKey = "\(bundleIdentifier ?? "")|\(title)|\(artist)"
        guard lyricsKey != lastLyricsKey else { return }
        lastLyricsKey = lyricsKey
        // The last song's timed lines would run against this song's clock until the lookup lands.
        syncedLyrics = []

        // Prefer native Apple Music lyrics when available
        if let bundleIdentifier = bundleIdentifier, bundleIdentifier.contains("com.apple.Music") {
            Task { @MainActor in
                let runningApps = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Music")
                guard !runningApps.isEmpty else {
                    await self.fetchLyricsFromWeb(title: title, artist: artist, duration: duration)
                    return
                }

                self.isFetchingLyrics = true
                self.currentLyrics = ""
                do {
                    let script = """
                    tell application \"Music\"
                        if it is running then
                            if player state is playing or player state is paused then
                                try
                                    set l to lyrics of current track
                                    if l is missing value then
                                        return \"\"
                                    else
                                        return l
                                    end if
                                on error
                                    return \"\"
                                end try
                            else
                                return \"\"
                            end if
                        else
                            return \"\"
                        end if
                    end tell
                    """
                    if let result = try await AppleScriptHelper.execute(script), let lyricsString = result.stringValue,
                       !lyricsString.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        // Visor: Music's own lyrics carry no timestamps, so the
                        // web lookup still runs for the synced ones and keeps
                        // this text as the plain version.
                        let plain = lyricsString.trimmingCharacters(in: .whitespacesAndNewlines)
                        self.currentLyrics = plain
                        await self.fetchLyricsFromWeb(title: title, artist: artist, duration: duration, plain: plain)
                        return
                    }
                } catch {
                    // fall through to web lookup
                }
                await self.fetchLyricsFromWeb(title: title, artist: artist, duration: duration)
            }
        } else {
            Task { @MainActor in
                self.isFetchingLyrics = true
                self.currentLyrics = ""
                await self.fetchLyricsFromWeb(title: title, artist: artist, duration: duration)
            }
        }
    }

    // Visor: a reply that lands after the track changed is dropped: it would
    // put the last song's words under this one.
    @MainActor
    private func fetchLyricsFromWeb(title: String, artist: String, duration: TimeInterval, plain known: String = "") async {
        let requestedKey = lastLyricsKey
        let found = await LyricsSearch.lyrics(title: title, artist: artist, duration: duration)
        guard requestedKey == lastLyricsKey else { return }
        let plain = known.isEmpty ? found.plain : known
        currentLyrics = plain.isEmpty ? found.synced.map(\.text).joined(separator: "\n") : plain
        syncedLyrics = found.synced
        isFetchingLyrics = false
    }

    /// Browsers hand over YouTube Music's cover at a few hundred pixels, which
    /// blurs on the lock screen. Its catalog has the same cover at 1200.
    @MainActor
    private func sharpenCover(title: String, artist: String) async {
        let query = LyricsSearch.clean(title: title, artist: artist)
        guard let song = await YouTubeMusic.song(title: query.title, artist: query.artist, duration: songDuration),
              let (data, response) = try? await URLSession.shared.data(from: song.cover),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let image = NSImage.downsampled(from: data, maxPixelSize: 1024),
              songTitle == title, artistName == artist else { return }
        sharpCover = ("\(title)|\(artist)", image)
        usingAppIconForArtwork = false
        updateAlbumArt(newAlbumArt: image)
    }

    func lyricLine(at elapsed: Double) -> String {
        guard let first = syncedLyrics.first else { return currentLyrics }
        // Last line with time <= elapsed, or the first line before it starts
        return (syncedLyrics.last { $0.time <= elapsed } ?? first).text
    }

    private func updateArtwork(_ artworkData: Data, title: String, artist: String) {
        if let sharp = sharpCover, sharp.key == "\(title)|\(artist)" { return }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }

            // 1024 px covers the largest place the cover is drawn, the lock
            // screen's, on a 5K display. At 600 it was stretched there.
            if let artworkImage = NSImage.downsampled(from: artworkData, maxPixelSize: 1024) {
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    self.usingAppIconForArtwork = false
                    self.updateAlbumArt(newAlbumArt: artworkImage)
                    if max(artworkImage.size.width, artworkImage.size.height) < 600 {
                        Task { @MainActor in await self.sharpenCover(title: title, artist: artist) }
                    }
                }
            }
        }
    }

    private func updateIdleState(state: Bool) {
        if state {
            isPlayerIdle = false
            debounceIdleTask?.cancel()
        } else {
            debounceIdleTask?.cancel()
            debounceIdleTask = Task { [weak self] in
                guard let self = self else { return }
                try? await Task.sleep(for: .seconds(Defaults[.waitInterval]))
                withAnimation {
                    self.isPlayerIdle = !self.isPlaying
                }
            }
        }
    }

    func updateAlbumArt(newAlbumArt: NSImage) {
        withAnimation(.smooth) {
            self.albumArt = newAlbumArt
            if Defaults[.coloredSpectrogram] {
                self.calculateAverageColor()
            }
        }
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let palette = newAlbumArt.vividPalette()
            DispatchQueue.main.async {
                // A slower pass for an earlier cover must not overwrite this one's.
                guard let self, self.albumArt === newAlbumArt else { return }
                withAnimation(.smooth(duration: 1)) { self.palette = palette }
            }
        }
    }

    // MARK: - Playback Position Estimation
    public func estimatedPlaybackPosition(at date: Date = Date()) -> TimeInterval {
        guard isPlaying else { return min(elapsedTime, songDuration) }

        let timeDifference = date.timeIntervalSince(timestampDate)
        let estimated = elapsedTime + (timeDifference * playbackRate)
        return min(max(0, estimated), songDuration)
    }

    func calculateAverageColor() {
        // averageColor already calls back on main.
        albumArt.averageColor { [weak self] color in
            withAnimation(.smooth) {
                self?.avgColor = color ?? .white
            }
        }
    }

    private func updateSneakPeek() {
        if isPlaying && Defaults[.enableSneakPeek] {
            if Defaults[.sneakPeekStyles] == .standard {
                coordinator.toggleSneakPeek(status: true, type: .music)
            } else {
                coordinator.toggleExpandingView(status: true, type: .music)
            }
        }
    }

    // MARK: - Public Methods for controlling playback
    func toggleShuffle() {
        Task {
            await activeController?.toggleShuffle()
        }
    }

    func toggleRepeat() {
        Task {
            await activeController?.toggleRepeat()
        }
    }

    func togglePlay() {
        Task {
            await activeController?.togglePlay()
        }
    }

    func nextTrack() {
        Task {
            await activeController?.nextTrack()
        }
    }

    func previousTrack() {
        Task {
            await activeController?.previousTrack()
        }
    }

    /// Jumps to `position` and moves every timeline, lyric and progress view
    /// there at once, before the player confirms it.
    func seek(to position: TimeInterval) {
        // Visor: a receiver that won't seek ignores the request and sends no
        // status, so showing the new position would leave the timeline wrong.
        guard activeController?.supportsSeeking != false else { return }
        let target = songDuration > 0 ? min(max(0, position), songDuration) : max(0, position)
        let showNow = { [weak self] in
            guard let self else { return }
            let now = Date()
            self.pendingSeek = (target, now)
            self.set(\.elapsedTime, target)
            self.set(\.timestampDate, now)
        }
        if Thread.isMainThread { showNow() } else { DispatchQueue.main.async(execute: showNow) }
        Task {
            await activeController?.seek(to: target)
        }
    }

    /// A seek sent while the timeline is dragged, so the song follows the
    /// pointer. Spaced out so a player driven by AppleScript or over the
    /// network isn't flooded; the drag's last position is always sent on release.
    func scrub(to position: TimeInterval) {
        guard Defaults[.liveScrubbing] else { return }
        let now = Date()
        guard now.timeIntervalSince(lastScrubSent) >= Self.scrubInterval else { return }
        lastScrubSent = now
        seek(to: position)
    }

    func setVolume(to level: Double) {
        if let controller = activeController {
            Task {
                await controller.setVolume(level)
            }
        }
    }
    func openMusicApp() {
        guard let bundleID = bundleIdentifier else {
            print("Error: appBundleIdentifier is nil")
            return
        }

        let workspace = NSWorkspace.shared
        if let appURL = workspace.urlForApplication(withBundleIdentifier: bundleID) {
            let configuration = NSWorkspace.OpenConfiguration()
            workspace.openApplication(at: appURL, configuration: configuration) { (_, error) in
                if let error = error {
                    print("Failed to launch app with bundle ID: \(bundleID), error: \(error)")
                } else {
                    print("Launched app with bundle ID: \(bundleID)")
                }
            }
        } else {
            print("Failed to find app with bundle ID: \(bundleID)")
        }
    }

    func forceUpdate() {
        // Request immediate update from the active controller
        Task { [weak self] in
            if self?.activeController?.isActive() == true {
                await self?.activeController?.updatePlaybackInfo()
            }
        }
    }

    func syncVolumeFromActiveApp() async {
        guard let bundleID = bundleIdentifier,
              let appName = AppleScriptHelper.volumeScriptableApps[bundleID],
              NSWorkspace.shared.runningApplications.contains(where: { $0.bundleIdentifier == bundleID }) else { return }

        let script = """
        tell application "\(appName)"
            if it is running then
                get sound volume
            else
                return 50
            end if
        end tell
        """
        if let result = try? await AppleScriptHelper.execute(script) {
            let volumeValue = result.int32Value
            let currentVolume = Double(volumeValue) / 100.0

            await MainActor.run {
                if abs(currentVolume - self.volume) > 0.01 {
                    self.volume = currentVolume
                }
            }
        }
    }
}
