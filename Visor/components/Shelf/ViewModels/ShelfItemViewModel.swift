import Foundation
import AppKit
import Defaults
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class ShelfItemViewModel: ObservableObject {
    @Published private(set) var item: ShelfItem
    @Published var thumbnail: NSImage?
    private var sharingLifecycle: SharingLifecycleDelegate?
    private var sharingAccessingURLs: [URL] = []
    private static var copiedURLs: [URL] = []

    private let selection = ShelfSelectionModel.shared

    init(item: ShelfItem) {
        self.item = item
        Task { await loadThumbnail() }
    }

    var isSelected: Bool { selection.isSelected(item.id) }

    static func copy(_ fileURLs: [URL]) {
        let pb = NSPasteboard.general
        for url in copiedURLs {
            url.stopAccessingSecurityScopedResource()
        }
        // Held until the next copy, so the files can still be read when pasted.
        copiedURLs = fileURLs.filter { $0.startAccessingSecurityScopedResource() }
        pb.clearContents()
        pb.writeObjects(fileURLs as [NSURL])
        for (item, url) in zip(pb.pasteboardItems ?? [], fileURLs) {
            item.addImageData(of: url)
        }
    }

    private func loadThumbnail() async {
        guard let url = item.fileURL else { return }
        if let image = await ThumbnailService.shared.thumbnail(for: url, size: CGSize(width: 56, height: 56)) {
            self.thumbnail = image
        }
    }

    // MARK: - Actions
    func handleClick(event: NSEvent, view: NSView) {
        let flags = event.modifierFlags
        if flags.contains(.shift) {
            selection.shiftSelect(to: item, in: ShelfStateViewModel.shared.items)
        } else if flags.contains(.command) {
            selection.toggle(item)
        } else if flags.contains(.control) {
            handleRightClick(event: event, view: view)
        } else {
            selection.ensureSelected(item)
        }
        if event.clickCount == 2 { handleDoubleClick() }
    }

    func handleRightClick(event: NSEvent, view: NSView) {
        presentContextMenu(event: event, in: view)
    }

    func handleDoubleClick() {
        for it in selectedShelfItems { ShelfActionService.open(it) }
    }

    func shareItem(from view: NSView?) {
        var itemsToShare: [Any] = []
        var fileURLs: [URL] = []
        if case .text(let text) = item.kind {
            itemsToShare.append(text)
        } else {
            for item in selectedShelfItems {
                switch item.kind {
                case .file:
                    // Use immediate update for user-initiated share action
                    if let url = ShelfStateViewModel.shared.resolveAndUpdateBookmark(for: item) {
                        itemsToShare.append(url)
                        fileURLs.append(url)
                    }
                case .text(let string):
                    itemsToShare.append(string)
                case .link(let url):
                    itemsToShare.append(url)
                }
            }
        }

        guard !itemsToShare.isEmpty else { return }

        stopSharingAccessingURLs()
        // Start security-scoped access for all file URLs and keep it active during sharing
        sharingAccessingURLs = fileURLs.filter { $0.startAccessingSecurityScopedResource() }

        // Create and retain lifecycle delegate for the entire share operation
        let lifecycle = SharingStateManager.shared.makeDelegate { [weak self] in
            self?.sharingLifecycle = nil
            self?.stopSharingAccessingURLs()
        }
        self.sharingLifecycle = lifecycle

        let picker = NSSharingServicePicker(items: itemsToShare)
        picker.delegate = lifecycle
        lifecycle.markPickerBegan()
        if let view {
            picker.show(relativeTo: .zero, of: view, preferredEdge: .minY)
        }
    }

    private func stopSharingAccessingURLs() {
        for url in sharingAccessingURLs {
            url.stopAccessingSecurityScopedResource()
        }
        sharingAccessingURLs.removeAll()
    }

    /// Call this closure to request a QuickLook preview for the given URLs.
    var onQuickLookRequest: (([URL]) -> Void)?

    // MARK: - Context Menu helpers (extracted from view)
    func presentContextMenu(event: NSEvent, in view: NSView) {
        selection.ensureSelected(item)
        let menu = NSMenu()

        func addMenuItem(title: String) {
            let mi = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            menu.addItem(mi)
        }

        let selectedItems = selectedShelfItems
        let selectedFileURLs = selectedItems.compactMap { $0.fileURL }
        // URLs valid for Open/Open With (exclude folders)
        let selectedOpenableURLs = selectedItems.compactMap(\.openableURL).filter { !isDirectory($0) }

        if !selectedOpenableURLs.isEmpty {
            addMenuItem(title: "Open")

            let openWith = NSMenuItem(title: "Open With", action: nil, keyEquivalent: "")
            let submenu = NSMenu()

            // Choose a representative URL to compute apps (prefer current item if not a folder)
            let baseURLForApps = item.openableURL.flatMap { isDirectory($0) ? nil : $0 } ?? selectedOpenableURLs.first

            let openWithApps: [URL] = {
                guard let u = baseURLForApps else { return [] }
                var results = NSWorkspace.shared.urlsForApplications(toOpen: u)
                // A file with no direct handler may still have apps for its type
                if results.isEmpty, u.isFileURL, let uti = try? u.resourceValues(forKeys: [.contentTypeKey]).contentType {
                    results = NSWorkspace.shared.urlsForApplications(toOpen: uti)
                }
                return Array(Set(results))
            }()
            let defaultApp = defaultAppURL()

            if openWithApps.isEmpty {
                let noApps = NSMenuItem(title: "No Compatible Apps Found", action: nil, keyEquivalent: "")
                noApps.isEnabled = false
                submenu.addItem(noApps)
            } else {
                if let defaultApp = defaultApp {
                    let appName = appDisplayName(for: defaultApp)
                    let def = NSMenuItem(title: appName, action: nil, keyEquivalent: "")
                    def.representedObject = defaultApp
                    def.image = nsAppIcon(for: defaultApp, size: 16)

                    let title = NSMutableAttributedString(string: appName, attributes: [
                        .font: NSFont.menuFont(ofSize: 0),
                        .foregroundColor: NSColor.labelColor
                    ])
                    let defaultPart = NSAttributedString(string: " (default)", attributes: [
                        .font: NSFont.menuFont(ofSize: 0),
                        .foregroundColor: NSColor.secondaryLabelColor
                    ])
                    title.append(defaultPart)
                    def.attributedTitle = title
                    submenu.addItem(def)

                    if openWithApps.count > 1 || !openWithApps.contains(defaultApp) {
                        submenu.addItem(NSMenuItem.separator())
                    }
                }
                for appURL in openWithApps where appURL != defaultApp {
                    let mi = NSMenuItem(title: appDisplayName(for: appURL), action: nil, keyEquivalent: "")
                    mi.representedObject = appURL
                    mi.image = nsAppIcon(for: appURL, size: 16)
                    submenu.addItem(mi)
                }
            }

            openWith.submenu = submenu
            menu.addItem(openWith)
        }

        if !selectedFileURLs.isEmpty { addMenuItem(title: "Show in Finder") }
        // Allow Quick Look for files and link URLs
        if selectedItems.contains(where: { $0.openableURL != nil }) {
            addMenuItem(title: "Quick Look")
        }

        menu.addItem(NSMenuItem.separator())
        addMenuItem(title: "Share…")

        // Add image processing options for image files grouped under "Image Actions"
        let imageURLs = selectedFileURLs.filter { ImageProcessingService.shared.isImageFile($0) }
        if !imageURLs.isEmpty {
            menu.addItem(NSMenuItem.separator())

            let imageActions = NSMenuItem(title: "Image Actions", action: nil, keyEquivalent: "")
            let imageSubmenu = NSMenu()

            // Remove Background and Convert Image - only for single images
            if imageURLs.count == 1 {
                imageSubmenu.addItem(NSMenuItem(title: "Remove Background", action: nil, keyEquivalent: ""))
                imageSubmenu.addItem(NSMenuItem(title: "Convert Image…", action: nil, keyEquivalent: ""))
                if Defaults[.shelfCopyText] {
                    imageSubmenu.addItem(NSMenuItem(title: "Copy Text", action: nil, keyEquivalent: ""))
                }
            }
            imageSubmenu.addItem(NSMenuItem(title: "Shrink for Sharing", action: nil, keyEquivalent: ""))

            // Create PDF - for one or more images
            imageSubmenu.addItem(NSMenuItem(title: "Create PDF", action: nil, keyEquivalent: ""))

            imageActions.submenu = imageSubmenu
            menu.addItem(imageActions)
            menu.addItem(NSMenuItem.separator())
        }

        if selectedFileURLs.count == 1, let pdfURL = selectedFileURLs.first, ImageProcessingService.shared.isPDFFile(pdfURL) {
            addMenuItem(title: "Export Pages as Images")
        }

        // Add compression option for files/folders (single or multiple)
        if !selectedFileURLs.isEmpty { addMenuItem(title: "Compress") }

        if selectedItems.count == 1, case .file = item.kind { addMenuItem(title: "Rename") }

        // Always show "Copy" for all item types
        addMenuItem(title: "Copy")
        if !selectedFileURLs.isEmpty { addMenuItem(title: "Copy Path") }

        menu.addItem(NSMenuItem.separator())
        addMenuItem(title: "Remove")

        let actionTarget = MenuActionTarget(item: item, view: view, viewModel: self)

        for menuItem in menu.items {
            if menuItem.isSeparatorItem { continue }
            menuItem.target = actionTarget
            menuItem.action = #selector(MenuActionTarget.handle(_:))

            if let submenu = menuItem.submenu {
                for subItem in submenu.items where !subItem.isSeparatorItem {
                    subItem.target = actionTarget
                    subItem.action = #selector(MenuActionTarget.handle(_:))
                }
            }
        }

        // Visor: menu items hold their target weakly; popUpContextMenu blocks
        // until the menu closes, so this keeps the target alive long enough.
        withExtendedLifetime(actionTarget) {
            NSMenu.popUpContextMenu(menu, with: event, for: view)
        }
    }

    private func isDirectory(_ url: URL) -> Bool {
        return url.accessSecurityScopedResource { scoped in
            (try? scoped.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
        }
    }

    private final class MenuActionTarget: NSObject {
        let item: ShelfItem
        weak var view: NSView?
        unowned let viewModel: ShelfItemViewModel

        init(item: ShelfItem, view: NSView, viewModel: ShelfItemViewModel) {
            self.item = item
            self.view = view
            self.viewModel = viewModel
        }

        @MainActor @objc func handle(_ sender: NSMenuItem) {
            let title = sender.title

            if let appURL = sender.representedObject as? URL {
                let selected = selectedShelfItems

                let allSelectedURLs = selected.compactMap { $0.openableURL }
                guard !allSelectedURLs.isEmpty else { return }
                // Visor: with no file URLs, accessSecurityScopedResources just runs the open.
                let fileURLs = allSelectedURLs.filter { $0.isFileURL }
                Task {
                    do {
                        _ = try await fileURLs.accessSecurityScopedResources { _ in
                            try await NSWorkspace.shared.open(allSelectedURLs, withApplicationAt: appURL, configuration: NSWorkspace.OpenConfiguration())
                        }
                    } catch {
                        print("❌ Failed to open with application: \(error.localizedDescription)")
                    }
                }
                return
            }

            switch title {
            case "Quick Look":
                // Handle all selected items for Quick Look, not just the clicked item
                let selected = selectedShelfItems
                let urls = selected.compactMap { $0.openableURL }
                if !urls.isEmpty {
                    viewModel.onQuickLookRequest?(urls)
                }

            case "Open":
                let selected = selectedShelfItems
                for it in selected { ShelfActionService.open(it) }

            case "Share…":
                viewModel.shareItem(from: view)

            case "Rename":
                let selected = selectedShelfItems
                if selected.count == 1, let single = selected.first { showRenameDialog(for: single) }

            case "Show in Finder":
                // Visor: resolveAndUpdateBookmark is synchronous and nil for non-file items.
                // Use immediate update for user-initiated menu action
                let urls = selectedShelfItems.compactMap { ShelfStateViewModel.shared.resolveAndUpdateBookmark(for: $0) }
                if !urls.isEmpty {
                    Task {
                        await urls.accessSecurityScopedResources { accessibleURLs in
                            NSWorkspace.shared.activateFileViewerSelecting(accessibleURLs)
                        }
                    }
                }

            case "Copy Path":
                let selected = selectedShelfItems
                let paths = selected.compactMap { $0.fileURL?.path }
                if !paths.isEmpty {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(paths.joined(separator: "\n"), forType: .string)
                }

            case "Copy":
                let selected = selectedShelfItems
                let fileURLs = selected.compactMap { ShelfStateViewModel.shared.resolveAndUpdateBookmark(for: $0) }
                if !fileURLs.isEmpty {
                    ShelfItemViewModel.copy(fileURLs)
                } else {
                    let pb = NSPasteboard.general
                    pb.clearContents()
                    // Visor: the item itself, not its label, which drops a link's https://.
                    let strings = selected.map { item -> String in
                        switch item.kind {
                        case .text(let string): string
                        case .link(let url): url.absoluteString
                        case .file: item.displayName
                        }
                    }
                    if !strings.isEmpty {
                        pb.setString(strings.joined(separator: "\n"), forType: .string)
                    }
                }

            case "Remove":
                let selected = selectedShelfItems
                for it in selected { ShelfStateViewModel.shared.remove(it) }

            case "Remove Background":
                handleRemoveBackground()

            case "Convert Image…":
                showConvertImageDialog()

            case "Copy Text":
                handleCopyText()

            case "Create PDF":
                handleCreatePDF()

            case "Shrink for Sharing":
                handleShrinkImages()

            case "Export Pages as Images":
                handleExportPDFPages()

            case "Compress":
                let selected = selectedShelfItems
                let fileURLs = selected.compactMap { $0.fileURL }
                guard !fileURLs.isEmpty else { break }

                Task {
                    // Create ZIP in a temporary location while holding access to selected resources
                    if let zipTempURL = await fileURLs.accessSecurityScopedResources(accessor: { urls in
                        await TemporaryFileStorageService.shared.createZip(from: urls)
                    }) {
                        if !addTemporaryItem(at: zipTempURL) {
                            // Fallback: reveal the temporary file in Finder
                            NSWorkspace.shared.activateFileViewerSelecting([zipTempURL])
                        }
                    }
                }

            default:
                break
            }
        }

        @MainActor
        private func showRenameDialog(for item: ShelfItem) {
            guard case let .file(bookmarkData) = item.kind else { return }
            Task {
                let bookmark = Bookmark(data: bookmarkData)
                if let fileURL = bookmark.resolveURL() {
                    // Start security-scoped access and keep it active until rename completes.
                    let didStart = fileURL.startAccessingSecurityScopedResource()

                    let savePanel = NSSavePanel()
                    savePanel.title = "Rename File"
                    savePanel.prompt = "Rename"
                    savePanel.nameFieldStringValue = fileURL.lastPathComponent
                    savePanel.directoryURL = fileURL.deletingLastPathComponent()
                    savePanel.begin { response in
                        if response == .OK, let newURL = savePanel.url {
                            Task {
                                do {
                                    NSLog("🔐 Rename: moving from \(fileURL.path) to \(newURL.path) (securityScope=\(didStart))")

                                    try FileManager.default.moveItem(at: fileURL, to: newURL)

                                    if let newBookmark = try? Bookmark(url: newURL) {
                                        ShelfStateViewModel.shared.updateBookmark(for: item, bookmark: newBookmark.data)
                                    }
                                } catch {
                                    print("❌ Failed to rename file: \(error.localizedDescription)")
                                }
                                if didStart { fileURL.stopAccessingSecurityScopedResource() }
                            }
                        } else {
                            if didStart { fileURL.stopAccessingSecurityScopedResource() }
                        }
                    }
                }
            }
        }

        @MainActor
        private func handleRemoveBackground() {
            let imageURLs = selectedImageURLs

            guard let imageURL = imageURLs.first else { return }

            Task {
                do {
                    let resultURL = try await imageURL.accessSecurityScopedResource { url in
                        try await ImageProcessingService.shared.removeBackground(from: url)
                    }

                    if let resultURL {
                        addTemporaryItem(at: resultURL)
                    }
                } catch {
                    print("❌ Failed to remove background: \(error.localizedDescription)")
                    showErrorAlert(title: "Background Removal Failed", message: error.localizedDescription)
                }
            }
        }

        @MainActor
        private func handleCopyText() {
            guard let imageURL = selectedImageURLs.first else { return }
            Task {
                do {
                    let text = try await imageURL.accessSecurityScopedResource { url in
                        try await ImageProcessingService.shared.recognizeText(in: url)
                    }
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                } catch {
                    showErrorAlert(title: "Couldn't Copy Text", message: error.localizedDescription)
                }
            }
        }

        @MainActor
        private func handleCreatePDF() {
            let imageURLs = selectedImageURLs

            guard !imageURLs.isEmpty else { return }

            Task {
                do {
                    let resultURL = try await imageURLs.accessSecurityScopedResources { urls in
                        try await ImageProcessingService.shared.createPDF(from: urls)
                    }

                    if let resultURL {
                        addTemporaryItem(at: resultURL)
                    }
                } catch {
                    print("❌ Failed to create PDF: \(error.localizedDescription)")
                    showErrorAlert(title: "PDF Creation Failed", message: error.localizedDescription)
                }
            }
        }

        // Visor: 2048 px JPEG at 0.75 with metadata stripped is small enough
        // for chat apps and email while still looking sharp on a Retina screen.
        @MainActor
        private func handleShrinkImages() {
            let options = ImageConversionOptions(format: .jpeg, compressionQuality: 0.75, maxDimension: 2048, removeMetadata: true)
            for imageURL in selectedImageURLs {
                Task {
                    do {
                        let resultURL = try await imageURL.accessSecurityScopedResource { url in
                            try await ImageProcessingService.shared.convertImage(from: url, options: options)
                        }
                        if let resultURL { addTemporaryItem(at: resultURL) }
                    } catch {
                        showErrorAlert(title: "Shrinking Failed", message: error.localizedDescription)
                    }
                }
            }
        }

        @MainActor
        private func handleExportPDFPages() {
            guard let pdfURL = selectedShelfItems.compactMap({ $0.fileURL }).first else { return }
            Task {
                do {
                    let pages = try await pdfURL.accessSecurityScopedResource { url in
                        try await ImageProcessingService.shared.renderPDFPages(from: url)
                    }
                    pages.forEach { addTemporaryItem(at: $0) }
                } catch {
                    showErrorAlert(title: "Export Failed", message: error.localizedDescription)
                }
            }
        }

        @MainActor
        private func showConvertImageDialog() {
            let imageURLs = selectedImageURLs

            guard let imageURL = imageURLs.first else { return }

            // Create and show conversion options dialog with better layout
            let alert = NSAlert()
            alert.messageText = "Convert Image"
            alert.alertStyle = .informational
            alert.addButton(withTitle: "Convert")
            alert.addButton(withTitle: "Cancel")

            // Create accessory view with better spacing and organization
            let accessoryView = NSView(frame: NSRect(x: 0, y: 0, width: 380, height: 180))
            accessoryView.wantsLayer = true

            // MARK: Format Row
            let formatLabel = NSTextField(labelWithString: "Format:")
            formatLabel.frame = NSRect(x: 0, y: 145, width: 100, height: 20)
            formatLabel.font = .systemFont(ofSize: 12, weight: .medium)
            accessoryView.addSubview(formatLabel)

            let formatPopup = NSPopUpButton(frame: NSRect(x: 120, y: 140, width: 250, height: 28))
            formatPopup.addItems(withTitles: ImageConversionOptions.ImageFormat.allCases.map { $0.rawValue.uppercased() })
            formatPopup.selectItem(at: 0)
            formatPopup.font = .systemFont(ofSize: 12)
            accessoryView.addSubview(formatPopup)

            // MARK: Image Size Row
            let imageSizeLabel = NSTextField(labelWithString: "Image Size:")
            imageSizeLabel.frame = NSRect(x: 0, y: 105, width: 100, height: 20)
            imageSizeLabel.font = .systemFont(ofSize: 12, weight: .medium)
            accessoryView.addSubview(imageSizeLabel)

            let imageSizePopup = NSPopUpButton(frame: NSRect(x: 120, y: 100, width: 160, height: 28))
            imageSizePopup.addItems(withTitles: ["Actual Size", "Large", "Medium", "Small", "Custom..."])
            imageSizePopup.selectItem(at: 0)
            imageSizePopup.font = .systemFont(ofSize: 12)
            accessoryView.addSubview(imageSizePopup)

            // Custom size field (initially hidden)
            let customSizeField = NSTextField(frame: NSRect(x: 285, y: 103, width: 85, height: 22))
            customSizeField.placeholderString = "e.g., 1920"
            customSizeField.font = .systemFont(ofSize: 12)
            customSizeField.isHidden = true
            accessoryView.addSubview(customSizeField)

            // MARK: Preserve Metadata Checkbox
            let metadataCheckbox = NSButton(checkboxWithTitle: "Preserve Metadata", target: nil, action: nil)
            metadataCheckbox.frame = NSRect(x: 120, y: 65, width: 200, height: 20)
            metadataCheckbox.font = .systemFont(ofSize: 12)
            metadataCheckbox.state = .on
            accessoryView.addSubview(metadataCheckbox)

            // MARK: Separator line
            let separatorLine = NSView(frame: NSRect(x: 0, y: 50, width: 380, height: 1))
            separatorLine.wantsLayer = true
            separatorLine.layer?.backgroundColor = NSColor.separatorColor.cgColor
            accessoryView.addSubview(separatorLine)

            // MARK: Format-specific options (shown/hidden based on format selection)
            let qualityRow = NSView(frame: NSRect(x: 0, y: 15, width: 380, height: 30))
            qualityRow.wantsLayer = true

            let qualityLabel = NSTextField(labelWithString: "Compression:")
            qualityLabel.frame = NSRect(x: 0, y: 7, width: 100, height: 20)
            qualityLabel.font = .systemFont(ofSize: 12, weight: .medium)
            qualityRow.addSubview(qualityLabel)

            let qualitySlider = NSSlider(frame: NSRect(x: 120, y: 12, width: 200, height: 20))
            qualitySlider.minValue = 0.0
            qualitySlider.maxValue = 1.0
            qualitySlider.doubleValue = 0.85
            accessoryView.addSubview(qualitySlider)

            let qualityValueLabel = NSTextField(labelWithString: "85%")
            qualityValueLabel.frame = NSRect(x: 325, y: 7, width: 55, height: 20)
            qualityValueLabel.font = .systemFont(ofSize: 12)
            qualityValueLabel.alignment = .left
            accessoryView.addSubview(qualityValueLabel)

            // Visor: one refresh for every control; each part is idempotent,
            // so running all of them on any change is the same as running one.
            let refresh = {
                qualityValueLabel.stringValue = "\(Int(qualitySlider.doubleValue * 100))%"
                let showCompression = ImageConversionOptions.ImageFormat.allCases[formatPopup.indexOfSelectedItem].usesCompression
                qualitySlider.isHidden = !showCompression
                qualityValueLabel.isHidden = !showCompression
                qualityLabel.isHidden = !showCompression
                customSizeField.isHidden = imageSizePopup.indexOfSelectedItem != 4 // Show only for "Custom..."
            }

            class ControlHandler: NSObject {
                let refresh: () -> Void
                init(refresh: @escaping () -> Void) {
                    self.refresh = refresh
                }
                @objc func changed(_ sender: NSControl) {
                    refresh()
                }
            }

            let handler = ControlHandler(refresh: refresh)
            for control in [qualitySlider, formatPopup, imageSizePopup] as [NSControl] {
                control.target = handler
                control.action = #selector(ControlHandler.changed(_:))
            }
            qualitySlider.isContinuous = true
            refresh()

            alert.accessoryView = accessoryView

            // Visor: controls hold their target weakly; runModal blocks, so this
            // keeps the handler alive for as long as the dialog is up.
            let response = withExtendedLifetime(handler) { alert.runModal() }

            if response == .alertFirstButtonReturn {
                // Get selected options
                let format = ImageConversionOptions.ImageFormat.allCases[formatPopup.indexOfSelectedItem]

                let quality = qualitySlider.doubleValue

                // Get max dimension based on image size selection
                let maxDimension: CGFloat? = {
                    let sizeIndex = imageSizePopup.indexOfSelectedItem
                    switch sizeIndex {
                    case 0: return nil // Actual Size
                    case 1: return 1280 // Large 
                    case 2: return 640  // Medium 
                    case 3: return 320  // Small 
                    case 4: // Custom (user-specified)
                        let text = customSizeField.stringValue.trimmingCharacters(in: .whitespaces)
                        guard !text.isEmpty, let value = Double(text), value > 0 else { return nil }
                        return CGFloat(value)
                    default: return nil
                    }
                }()

                let removeMetadata = metadataCheckbox.state == .off // Note: we invert this

                let options = ImageConversionOptions(
                    format: format,
                    compressionQuality: quality,
                    maxDimension: maxDimension,
                    removeMetadata: removeMetadata
                )

                Task {
                    do {
                        let resultURL = try await imageURL.accessSecurityScopedResource { url in
                            try await ImageProcessingService.shared.convertImage(from: url, options: options)
                        }

                        if let resultURL {
                            addTemporaryItem(at: resultURL)
                        }
                    } catch {
                        print("❌ Failed to convert image: \(error.localizedDescription)")
                        showErrorAlert(title: "Image Conversion Failed", message: error.localizedDescription)
                    }
                }
            }
        }

        // Visor: the image actions all work on the selected image files.
        @MainActor
        private var selectedImageURLs: [URL] {
            selectedShelfItems.compactMap { $0.fileURL }.filter { ImageProcessingService.shared.isImageFile($0) }
        }

        // Visor: processed results land on the shelf as temporary items.
        @MainActor
        @discardableResult
        private func addTemporaryItem(at url: URL) -> Bool {
            guard let bookmark = try? Bookmark(url: url) else { return false }
            ShelfStateViewModel.shared.add([ShelfItem(kind: .file(bookmark: bookmark.data), isTemporary: true)])
            return true
        }

        @MainActor
        private func showErrorAlert(title: String, message: String) {
            let alert = NSAlert()
            alert.messageText = title
            alert.informativeText = message
            alert.alertStyle = .warning
            alert.addButton(withTitle: "OK")
            alert.runModal()
        }
    }

    // MARK: - Private helpers
    private func appDisplayName(for appURL: URL) -> String {
        (try? appURL.resourceValues(forKeys: [.localizedNameKey]).localizedName) ?? appURL.lastPathComponent
    }

    // Visor: an icon from NSWorkspace is a fresh multi-size image; setting its
    // size picks the matching representation, as the hand-drawn copy did.
    private func nsAppIcon(for appURL: URL, size: CGFloat) -> NSImage {
        let icon = NSWorkspace.shared.icon(forFile: appURL.path)
        icon.size = NSSize(width: size, height: size)
        return icon
    }

    private func defaultAppURL() -> URL? {
        item.openableURL.flatMap { NSWorkspace.shared.urlForApplication(toOpen: $0) }
    }
}

// Visor: every menu action works on the whole selection, not just the clicked item.
@MainActor
private var selectedShelfItems: [ShelfItem] {
    ShelfSelectionModel.shared.selectedItems(in: ShelfStateViewModel.shared.items)
}
