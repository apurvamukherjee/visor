import Defaults
import SwiftUI
import AppKit
import QuickLook

struct ShelfView: View {
    @EnvironmentObject var vm: VisorViewModel
    @StateObject var tvm = ShelfStateViewModel.shared
    @StateObject var selection = ShelfSelectionModel.shared
    @StateObject private var quickLookService = QuickLookService()
    private let spacing: CGFloat = 8
    @Default(.clipboardHistory) private var clipboardHistory
    @State private var showsClipboard = false
    @State private var copiedScreenshots = false
    @State private var copiedReset: Task<Void, Never>?
    @State private var screenshots: [URL] = []

    var body: some View {
        HStack(spacing: 12) {
            FileShareView()
                .aspectRatio(1, contentMode: .fit)
                .environmentObject(vm)
            panel
                .onDrop(of: [.fileURL, .url, .utf8PlainText, .plainText, .data], isTargeted: $vm.dragDetectorTargeting) { providers in
                    handleDrop(providers: providers)
                }
        }
        // Bind Quick Look to shelf selection
        .onChange(of: selection.selectedIDs) {
            updateQuickLookSelection()
        }
        .quickLookPreview($quickLookService.selectedURL, in: quickLookService.urls)
        .onChange(of: quickLookService.selectedURL) { _, url in
            if url == nil { quickLookService.close() }
        }
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        guard !selection.isDragging else { return false }
        vm.dropEvent = true
        ShelfStateViewModel.shared.load(providers)
        return true
    }

    private func updateQuickLookSelection() {
        guard quickLookService.isQuickLookOpen && !selection.selectedIDs.isEmpty else { return }

        let selectedItems = selection.selectedItems(in: tvm.items)
        let urls = selectedItems.compactMap(\.openableURL)

        if !urls.isEmpty {
            quickLookService.updateSelection(urls: urls)
        }
    }

    var panel: some View {
        RoundedRectangle(cornerRadius: 16)
            .stroke(
                vm.dragDetectorTargeting
                    ? Color.accentColor.opacity(0.9)
                    : Color.white.opacity(0.1),
                style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [10])
            )
            .overlay {
                Group {
                    if clipboardHistory && showsClipboard {
                        ClipboardStrip()
                    } else {
                        content
                    }
                }
                .padding()
                .padding(.top, clipboardHistory ? 14 : 0)
            }
            .overlay(alignment: .top) {
                if clipboardHistory {
                    Picker("Shelf", selection: $showsClipboard.animation(.smooth)) {
                        Text("Files").tag(false)
                        Text("Clipboard").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .controlSize(.mini)
                    .fixedSize()
                    .padding(.top, 6)
                }
            }
            .transaction { transaction in
                transaction.animation = vm.animation
            }
            .overlay(alignment: .topTrailing) {
                if !tvm.isEmpty && !(clipboardHistory && showsClipboard) {
                    HStack(spacing: 10) {
                        if !screenshots.isEmpty {
                            Button("Copy All Screenshots", systemImage: copiedScreenshots ? "checkmark" : "doc.on.doc") {
                                ShelfItemViewModel.copy(screenshots)
                                copiedScreenshots = true
                                copiedReset?.cancel()
                                copiedReset = Task {
                                    guard (try? await Task.sleep(for: .seconds(1.5))) != nil else { return }
                                    copiedScreenshots = false
                                }
                            }
                            .labelStyle(.iconOnly)
                            .contentTransition(.symbolEffect(.replace))
                            .help("Copy All Screenshots")
                        }
                        Button("Clear", systemImage: "trash") {
                            tvm.removeAll()
                            selection.clear()
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.7))
                    .padding(8)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { selection.clear() }
            // Shelf files macOS marked as screenshots, the flag ScreenshotMonitor watches. Spotlight lookups
            // cost ~0.4 ms a file, so only when the items change, not on every redraw.
            .task(id: tvm.items) {
                screenshots = tvm.items.compactMap(\.fileURL).filter {
                    NSMetadataItem(url: $0)?.value(forAttribute: "kMDItemIsScreenCapture") as? Bool == true
                }
            }
    }

    var content: some View {
        Group {
            if tvm.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "tray.and.arrow.down")
                        .symbolVariant(.fill)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.white, .gray)
                        .imageScale(.large)

                    Text("Drop files here")
                        .foregroundStyle(.gray)
                        .font(.system(.title3, design: .rounded))
                        .fontWeight(.medium)
                }
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: spacing) {
                        ForEach(tvm.items) { item in
                            ShelfItemView(item: item)
                                .environmentObject(quickLookService)
                        }
                    }
                }
                .padding(-spacing)
                .scrollIndicators(.never)
                .onDrop(of: [.fileURL, .url, .utf8PlainText, .plainText, .data], isTargeted: $vm.dragDetectorTargeting) { providers in
                    handleDrop(providers: providers)
                }
            }
        }
        .onAppear {
            ShelfStateViewModel.shared.cleanupInvalidItems()
        }
    }
}
