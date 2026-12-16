import Combine
import Defaults
import KeyboardShortcuts
import SwiftUI

@main
struct VisorApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @Default(.menubarIcon) var showMenuBarIcon
    @ObservedObject private var updates = UpdateChecker.shared

    var body: some Scene {
        // Visor: a record, for the music-first island (and vinyl mode).
        MenuBarExtra("Visor", systemImage: "opticaldisc.fill", isInserted: $showMenuBarIcon) {
            if let release = updates.available {
                Button("Visor \(release.version) Is Available…") {
                    NSWorkspace.shared.open(release.url)
                }
                Divider()
            }
            Button("Settings") {
                DispatchQueue.main.async {
                    SettingsWindowController.shared.showWindow()
                }
            }
            Button("Tasks…") {
                DispatchQueue.main.async {
                    TasksWindowController.shared.showWindow()
                }
            }
            // Visor: a menu Text is a disabled item, so this is a credit line,
            // not something to click.
            Text("By Apurva")
            Divider()
            Button("Restart Visor") {
                // Visor: relaunch this copy; a bundle ID lookup could pick another build.
                let configuration = NSWorkspace.OpenConfiguration()
                configuration.createsNewApplicationInstance = true
                NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration)
                NSApplication.shared.terminate(nil)
            }
            Button("Quit", role: .destructive) {
                NSApplication.shared.terminate(self)
            }
            .keyboardShortcut(KeyEquivalent("Q"), modifiers: .command)
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    var windows: [String: NSWindow] = [:] // UUID -> NSWindow
    var viewModels: [String: VisorViewModel] = [:] // UUID -> VisorViewModel
    var window: NSWindow?
    let vm: VisorViewModel = .init()
    @ObservedObject var coordinator = VisorViewCoordinator.shared
    var quickShareService = QuickShareService.shared
    var closeNotchTask: Task<Void, Never>?
    // Visor: was NotchSpaceManager, a singleton holding only this space.
    private static let notchSpace = CGSSpace(level: 2147483647) // Max level
    private var previousScreens: [NSScreen]?
    private var onboardingWindowController: NSWindowController?
    private var isScreenLocked: Bool = false
    // Visor: true while the windows were kept above the lock shield only for
    // the lock animation (not because "Show notch on lock screen" is on).
    private var keptWindowsForLockAnimation = false
    // Visor: one per notch window. A single stored token was overwritten by
    // each display's window in multi-display mode, so all but the last leaked.
    private var windowScreenDidChangeObservers: [ObjectIdentifier: Any] = [:]
    private var dragDetectors: [String: DragDetector] = [:] // UUID -> DragDetector
    private var preferenceObservers: Set<AnyCancellable> = []

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }

    // Visor: observers die with the process; the teardown that matters is
    // stopping the media adapter and closing the notch windows.
    func applicationWillTerminate(_ notification: Notification) {
        MusicManager.shared.destroy()
        WidgetBridge.shared.stop()
        cleanupDragDetectors()
        cleanupWindows()
        AccessibilityPermission.shared.stopMonitoring()
    }

    @MainActor
    func onScreenLocked(_ notification: Notification) {
        isScreenLocked = true
        if Defaults[.showOnLockScreen] {
            enableSkyLightOnAllWindows()
        } else if Defaults[.lockScreenAnimation] {
            // Visor: the closed notch stays above the lock shield so the
            // padlock (and the cover after it) can show there. It is
            // display-only while locked: nothing on a locked screen should
            // open a panel or take a click.
            keptWindowsForLockAnimation = true
            viewModelsForLockAnimation.forEach { $0.close() }
            notchWindowsForLockAnimation.forEach { $0.ignoresMouseEvents = true }
            enableSkyLightOnAllWindows()
        } else {
            cleanupWindows()
        }
        coordinator.isScreenLocked = true
        LockScreenPlayer.shared.show()
        EdgeGlow.shared.setLocked(true)
        if Defaults[.lockScreenAnimation] {
            coordinator.toggleExpandingView(status: true, type: .lock, value: 1)
        }
    }

    @MainActor
    func onScreenUnlocked(_ notification: Notification) {
        isScreenLocked = false
        LockScreenPlayer.shared.hide()
        EdgeGlow.shared.setLocked(false)
        if Defaults[.showOnLockScreen] {
            disableSkyLightOnAllWindows()
        } else if keptWindowsForLockAnimation {
            keptWindowsForLockAnimation = false
            notchWindowsForLockAnimation.forEach { $0.ignoresMouseEvents = false }
            disableSkyLightOnAllWindows()
        } else {
            adjustWindowPosition(changeAlpha: true)
        }
        if Defaults[.lockScreenAnimation] {
            coordinator.toggleExpandingView(status: true, type: .lock, value: 0)
        }
        // Queued behind the unlock animation's own main-actor task, so the held
        // padlock hands straight to the open one without a blank frame between.
        Task { @MainActor in
            coordinator.isScreenLocked = false
        }
    }

    /// Visor: the notch windows and their models, whichever display mode is on.
    private var notchWindowsForLockAnimation: [NSWindow] {
        Defaults[.showOnAllDisplays] ? Array(windows.values) : [window].compactMap { $0 }
    }

    private var viewModelsForLockAnimation: [VisorViewModel] {
        Defaults[.showOnAllDisplays] ? Array(viewModels.values) : [vm]
    }

    @MainActor
    private func enableSkyLightOnAllWindows() {
        notchWindowsForLockAnimation.forEach { ($0 as? SkyLightWindow)?.enableSkyLight() }
    }

    @MainActor
    private func disableSkyLightOnAllWindows() {
        // Delay disabling SkyLight to avoid flicker during unlock transition
        Task {
            try? await Task.sleep(for: .milliseconds(150))
            self.notchWindowsForLockAnimation.forEach { ($0 as? SkyLightWindow)?.disableSkyLight() }
        }
    }

    private func cleanupWindows(shouldInvert: Bool = false) {
        let shouldCleanupMulti = shouldInvert ? !Defaults[.showOnAllDisplays] : Defaults[.showOnAllDisplays]

        if shouldCleanupMulti {
            windows.values.forEach(closeNotchWindow)
            windows.removeAll()
            viewModels.removeAll()
        } else if let window = window {
            closeNotchWindow(window)
            self.window = nil
        }
    }

    private func closeNotchWindow(_ window: NSWindow) {
        window.close()
        Self.notchSpace.windows.remove(window)
        if let obs = windowScreenDidChangeObservers.removeValue(forKey: ObjectIdentifier(window)) {
            NotificationCenter.default.removeObserver(obs)
        }
    }

    private func cleanupDragDetectors() {
        dragDetectors.values.forEach { detector in
            detector.stopMonitoring()
        }
        dragDetectors.removeAll()
    }

    private func setupDragDetectors() {
        cleanupDragDetectors()

        guard Defaults[.expandedDragDetection] else { return }

        if Defaults[.showOnAllDisplays] {
            for screen in NSScreen.screens {
                setupDragDetectorForScreen(screen)
            }
        } else {
            let preferredScreen: NSScreen? = window?.screen
                ?? NSScreen.screen(withUUID: coordinator.selectedScreenUUID)
                ?? NSScreen.main

            if let screen = preferredScreen {
                setupDragDetectorForScreen(screen)
            }
        }
    }

    private func setupDragDetectorForScreen(_ screen: NSScreen) {
        guard let uuid = screen.displayUUID else { return }

        let screenFrame = screen.frame
        let notchHeight = openNotchSize.height
        let notchWidth = openNotchSize.width

        // Create notch region at the top-center of the screen where an open notch would occupy
        let notchRegion = CGRect(
            x: screenFrame.midX - notchWidth / 2,
            y: screenFrame.maxY - notchHeight,
            width: notchWidth,
            height: notchHeight
        )

        let detector = DragDetector(notchRegion: notchRegion)

        detector.onDragEntersNotchRegion = { [weak self] in
            Task { @MainActor in
                self?.handleDragEntersNotchRegion(onScreen: screen)
            }
        }

        dragDetectors[uuid] = detector
        detector.startMonitoring()
    }

    private func handleDragEntersNotchRegion(onScreen screen: NSScreen) {
        guard let uuid = screen.displayUUID else { return }

        if Defaults[.showOnAllDisplays], let viewModel = viewModels[uuid] {
            viewModel.open()
            coordinator.currentView = .shelf
        } else if !Defaults[.showOnAllDisplays], let windowScreen = window?.screen, screen == windowScreen {
            vm.open()
            coordinator.currentView = .shelf
        }
    }

    private func createWindow(for screen: NSScreen, with viewModel: VisorViewModel) -> NSWindow {
        let rect = NSRect(x: 0, y: 0, width: windowSize.width, height: windowSize.height)
        let styleMask: NSWindow.StyleMask = [.borderless, .nonactivatingPanel, .utilityWindow, .hudWindow]

        let window = SkyLightWindow(contentRect: rect, styleMask: styleMask, backing: .buffered, defer: false)

        // Enable SkyLight only when screen is locked
        if isScreenLocked {
            window.enableSkyLight()
        } else {
            window.disableSkyLight()
        }

        window.contentView = NSHostingView(
            rootView: ContentView()
                .environmentObject(viewModel)
        )

        window.orderFrontRegardless()
        Self.notchSpace.windows.insert(window)

        // Observe when the window's screen changes so we can update drag detectors
        windowScreenDidChangeObservers[ObjectIdentifier(window)] = NotificationCenter.default.addObserver(
            forName: NSWindow.didChangeScreenNotification,
            object: window,
            queue: .main) { [weak self] _ in
                Task { @MainActor in
                    self?.setupDragDetectors()
                }
        }
        return window
    }

    @MainActor
    private func positionWindow(_ window: NSWindow, on screen: NSScreen, changeAlpha: Bool = false) {
        if changeAlpha {
            window.alphaValue = 0
        }

        let screenFrame = screen.frame
        window.setFrameOrigin(
            NSPoint(
                x: screenFrame.origin.x + (screenFrame.width / 2) - window.frame.width / 2,
                y: screenFrame.origin.y + screenFrame.height - window.frame.height
            ))
        window.alphaValue = 1
    }

    // Visor: the notch under the pointer, where quick capture opens.
    @MainActor
    private func notchUnderPointer() -> (VisorViewModel, NSWindow?) {
        guard Defaults[.showOnAllDisplays] else { return (vm, window) }
        let mouse = NSEvent.mouseLocation
        for screen in NSScreen.screens where screen.frame.contains(mouse) {
            if let uuid = screen.displayUUID, let model = viewModels[uuid] { return (model, windows[uuid]) }
        }
        return (vm, window)
    }

    @MainActor
    private func startQuickCapture() {
        let capture = QuickCapture.shared
        if capture.isActive {
            capture.end()
            return
        }
        let (model, window) = notchUnderPointer()
        let panel = window as? SkyLightWindow
        capture.setKeyboardFocus = { focus in
            panel?.acceptsKeyboard = focus
            if focus { panel?.makeKey() } else { panel?.resignKey() }
        }
        capture.closeNotch = { model.close() }
        closeNotchTask?.cancel()
        capture.begin()
        model.open()
    }

    // Visor: `visor://` links, which the `visor` tool and agent hooks send.
    func application(_ application: NSApplication, open urls: [URL]) {
        Task { @MainActor in urls.forEach(CommandCenter.shared.handle) }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        CommandCenter.shared.openNotch = { [weak self] in
            guard let self else { return }
            let target = Defaults[.showOnAllDisplays] ? Array(self.viewModels.values) : [self.vm]
            target.forEach { $0.open() }
        }
        UpdateChecker.shared.startAutomaticChecks()
        EdgeGlow.shared.start()
        AgentCockpit.shared.start()
        #if DEBUG
        // The lock screen cannot be screenshotted, so a debug build can open
        // its preview at launch: `Visor -previewLockScreen`.
        if CommandLine.arguments.contains("-previewLockScreen") {
            LockScreenPlayer.shared.preview()
        }
        // A connect animation needs the hardware, so a debug build can play
        // one at launch: `Visor -previewDevice "Marshall Major IV"`.
        if let index = CommandLine.arguments.firstIndex(of: "-previewDevice"),
           index + 1 < CommandLine.arguments.count,
           let kind = DeviceKind(deviceName: CommandLine.arguments[index + 1]) {
            let name = CommandLine.arguments[index + 1]
            DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
                DeviceMonitor.shared.preview(kind, name: name, battery: nil)
            }
            if kind.hasBattery {
                DispatchQueue.main.asyncAfter(deadline: .now() + 5.2) {
                    DeviceMonitor.shared.preview(kind, name: name, battery: [.marshallMajor, .sonyUltWear].contains(kind)
                        ? DeviceBattery(main: 82) : DeviceBattery(left: 90, right: 88, caseLevel: 64))
                }
            }
        }
        #endif
        MeetingMonitor.shared.reschedule()
        TaskMonitor.shared.reschedule()
        CallAudioGuard.shared.start()
        _ = ClipboardWatcher.shared
        WhatsNew.shared.checkAtLaunch(firstLaunch: coordinator.firstLaunch)
        RemindersSync.shared.start()
        WidgetBridge.shared.start()
        DeviceStatus.shared.start()
        ScreenshotMonitor.shared.onCapture = { [weak self] in
            guard let self else { return }
            let target = Defaults[.showOnAllDisplays] ? Array(self.viewModels.values) : [self.vm]
            target.forEach { $0.open() }
            self.coordinator.currentView = .shelf
        }

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenConfigurationDidChange),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )

        NotificationCenter.default.addObserver(
            forName: Notification.Name.selectedScreenChanged, object: nil, queue: nil
        ) { [weak self] _ in
            Task { @MainActor in
                self?.adjustWindowPosition(changeAlpha: true)
                self?.setupDragDetectors()
            }
        }

        Defaults.publisher(keys: .notchHeight, .notchHeightMode, .nonNotchHeight, .nonNotchHeightMode, .minimumHoverDuration, options: [])
            .sink { [weak self] in
                Task { @MainActor in
                    self?.adjustWindowPosition()
                    self?.setupDragDetectors()
                }
            }
            .store(in: &preferenceObservers)

        Defaults.publisher(.automaticallySwitchDisplay, options: [])
            .sink { [weak self] _ in
                Task { @MainActor in
                    guard let self, let window = self.window else { return }
                    window.alphaValue = self.coordinator.selectedScreenUUID == self.coordinator.preferredScreenUUID ? 1 : 0
                }
            }
            .store(in: &preferenceObservers)

        Defaults.publisher(.showOnAllDisplays, options: [])
            .sink { [weak self] _ in
                Task { @MainActor in
                    guard let self else { return }
                    self.cleanupWindows(shouldInvert: true)
                    self.adjustWindowPosition(changeAlpha: true)
                    self.setupDragDetectors()
                }
            }
            .store(in: &preferenceObservers)

        Defaults.publisher(.expandedDragDetection, options: [])
            .sink { [weak self] _ in
                Task { @MainActor in
                    self?.setupDragDetectors()
                }
            }
            .store(in: &preferenceObservers)

        // Use closure-based observers for DistributedNotificationCenter and keep tokens for removal
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name(rawValue: "com.apple.screenIsLocked"),
            object: nil, queue: .main) { [weak self] notification in
                Task { @MainActor in
                    self?.onScreenLocked(notification)
                }
        }

        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name(rawValue: "com.apple.screenIsUnlocked"),
            object: nil, queue: .main) { [weak self] notification in
                Task { @MainActor in
                    self?.onScreenUnlocked(notification)
                }
        }

        KeyboardShortcuts.onKeyDown(for: .toggleSneakPeek) { [weak self] in
            guard let self = self else { return }
            if Defaults[.sneakPeekStyles] == .inline {
                let newStatus = !self.coordinator.expandingView.show
                self.coordinator.toggleExpandingView(status: newStatus, type: .music)
            } else {
                self.coordinator.toggleSneakPeek(
                    status: !self.coordinator.sneakPeek.show,
                    type: .music,
                    duration: 3.0
                )
            }
        }

        QuickCapture.shared.launch = { [weak self] in self?.startQuickCapture() }
        KeyboardShortcuts.onKeyDown(for: .quickCapture) { [weak self] in
            self?.startQuickCapture()
        }

        KeyboardShortcuts.onKeyDown(for: .toggleNotchOpen) { [weak self] in
            Task { [weak self] in
                guard let self = self else { return }

                let mouseLocation = NSEvent.mouseLocation

                var viewModel = self.vm

                if Defaults[.showOnAllDisplays] {
                    for screen in NSScreen.screens where screen.frame.contains(mouseLocation) {
                        if let uuid = screen.displayUUID, let screenViewModel = self.viewModels[uuid] {
                            viewModel = screenViewModel
                            break
                        }
                    }
                }

                self.closeNotchTask?.cancel()
                self.closeNotchTask = nil

                switch viewModel.notchState {
                case .closed:
                    await MainActor.run {
                        viewModel.open()
                    }

                    let task = Task { [weak viewModel] in
                        do {
                            try await Task.sleep(for: .seconds(3))
                            await MainActor.run {
                                viewModel?.close()
                            }
                        } catch { }
                    }
                    self.closeNotchTask = task
                case .open:
                    await MainActor.run {
                        viewModel.close()
                    }
                }
            }
        }

        if !Defaults[.showOnAllDisplays] {
            let viewModel = self.vm
            let window = createWindow(
                for: NSScreen.main ?? NSScreen.screens.first!, with: viewModel)
            self.window = window
            adjustWindowPosition(changeAlpha: true)
        } else {
            adjustWindowPosition(changeAlpha: true)
        }

        setupDragDetectors()

        if coordinator.firstLaunch {
            DispatchQueue.main.async {
                self.showOnboardingWindow()
            }
            playWelcomeSound()
        }

        previousScreens = NSScreen.screens
    }

    func playWelcomeSound() {
        // Visor: inlined the one-method AudioPlayer, minus its force unwrap.
        guard let url = Bundle.main.url(forResource: "visor", withExtension: "m4a") else { return }
        NSSound(contentsOf: url, byReference: false)?.play()
    }

    @objc func screenConfigurationDidChange() {
        let currentScreens = NSScreen.screens

        let screensChanged =
            currentScreens.count != previousScreens?.count
            || Set(currentScreens.compactMap { $0.displayUUID })
                != Set(previousScreens?.compactMap { $0.displayUUID } ?? [])
            // Visor: CGRect is Hashable only from macOS 15; NSValue compares the rect on 14.
            || Set(currentScreens.map { NSValue(rect: $0.frame) })
                != Set(previousScreens?.map { NSValue(rect: $0.frame) } ?? [])

        previousScreens = currentScreens

        if screensChanged {
            DispatchQueue.main.async { [weak self] in
                self?.cleanupWindows()
                self?.adjustWindowPosition()
                self?.setupDragDetectors()
            }
        }
    }

    @objc func adjustWindowPosition(changeAlpha: Bool = false) {
        if Defaults[.showOnAllDisplays] {
            let currentScreenUUIDs = Set(NSScreen.screens.compactMap { $0.displayUUID })

            // Remove windows for screens that no longer exist
            for uuid in windows.keys where !currentScreenUUIDs.contains(uuid) {
                if let window = windows[uuid] {
                    closeNotchWindow(window)
                    windows.removeValue(forKey: uuid)
                    viewModels.removeValue(forKey: uuid)
                }
            }

            // Create or update windows for all screens
            for screen in NSScreen.screens {
                guard let uuid = screen.displayUUID else { continue }

                if windows[uuid] == nil {
                    let viewModel = VisorViewModel(screenUUID: uuid)
                    let window = createWindow(for: screen, with: viewModel)

                    windows[uuid] = window
                    viewModels[uuid] = viewModel
                }

                if let window = windows[uuid], let viewModel = viewModels[uuid] {
                    positionWindow(window, on: screen, changeAlpha: changeAlpha)

                    if viewModel.notchState == .closed {
                        viewModel.close()
                    }
                }
            }
        } else {
            let selectedScreen: NSScreen

            if let preferredScreen = NSScreen.screen(withUUID: coordinator.preferredScreenUUID ?? "") {
                coordinator.selectedScreenUUID = coordinator.preferredScreenUUID ?? ""
                selectedScreen = preferredScreen
            } else if Defaults[.automaticallySwitchDisplay], let mainScreen = NSScreen.main,
                      let mainUUID = mainScreen.displayUUID {
                coordinator.selectedScreenUUID = mainUUID
                selectedScreen = mainScreen
            } else {
                if let window = window {
                    window.alphaValue = 0
                }
                return
            }

            vm.screenUUID = selectedScreen.displayUUID
            vm.notchSize = getClosedNotchSize(screenUUID: selectedScreen.displayUUID)

            if window == nil {
                window = createWindow(for: selectedScreen, with: vm)
            }

            if let window = window {
                positionWindow(window, on: selectedScreen, changeAlpha: changeAlpha)

                if vm.notchState == .closed {
                    vm.close()
                }
            }
        }
    }

    private func showOnboardingWindow() {
        if onboardingWindowController == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 400, height: 600),
                styleMask: [.titled, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            window.center()
            window.title = "Onboarding"
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.contentView = NSHostingView(
                rootView: OnboardingView(
                    onFinish: {
                        window.orderOut(nil)
                        window.close()
                        NSApp.deactivate()
                    },
                    onOpenSettings: {
                        window.close()
                        SettingsWindowController.shared.showWindow()
                    }
                ))
            window.isRestorable = false
            window.identifier = NSUserInterfaceItemIdentifier("OnboardingWindow")

            onboardingWindowController = NSWindowController(window: window)
        }

        NSApp.activate(ignoringOtherApps: true)
        onboardingWindowController?.window?.makeKeyAndOrderFront(nil)
        onboardingWindowController?.window?.orderFrontRegardless()
    }
}

extension Notification.Name {
    static let selectedScreenChanged = Notification.Name("SelectedScreenChanged")
}
