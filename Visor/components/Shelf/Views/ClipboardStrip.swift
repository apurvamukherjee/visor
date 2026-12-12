import SwiftUI

/// The shelf's Clipboard side: what you copied lately, newest first. A click
/// copies it again; pin keeps it on the shelf. JSON, JWTs, Base64, URL
/// parameters, Unix times and hex colors get a chip that opens the lens.
struct ClipboardStrip: View {
    @ObservedObject private var watcher = ClipboardWatcher.shared

    var body: some View {
        if watcher.entries.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "doc.on.clipboard")
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.white, .gray)
                    .imageScale(.large)
                Text("Copy some text or a link")
                    .foregroundStyle(.gray)
                    .font(.system(.title3, design: .rounded))
                    .fontWeight(.medium)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(watcher.entries) { ClipCard(entry: $0) }
                }
            }
            .scrollIndicators(.never)
        }
    }
}

private struct ClipCard: View {
    let entry: ClipboardEntry
    @State private var hovering = false
    @State private var copied = false

    private var kindSymbol: String {
        entry.url != nil ? "link" : entry.looksLikeCode ? "chevron.left.forwardslash.chevron.right" : "text.alignleft"
    }

    var body: some View {
        Button {
            copy(entry.text)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 4) {
                    Image(systemName: copied ? "checkmark" : kindSymbol)
                        .foregroundStyle(copied ? Color.green : Color.gray)
                        .contentTransition(.symbolEffect(.replace))
                    Text(copied ? "Copied" : entry.copiedAt.formatted(.relative(presentation: .named)))
                        .foregroundStyle(.gray)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    if let lens = entry.lens {
                        ClipLensChip(lens: lens)
                    }
                    if hovering {
                        pinButton
                    }
                }
                .font(.system(.caption, weight: .medium))
                Text(entry.url.map { ($0.host() ?? "") + $0.path() } ?? entry.text)
                    .font(entry.looksLikeCode ? .system(.subheadline, design: .monospaced) : .system(.callout))
                    .foregroundStyle(.white)
                    .lineLimit(entry.looksLikeCode ? 4 : 3)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .padding(10)
            .frame(width: 150)
            .frame(maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.white.opacity(hovering ? 0.12 : 0.07)))
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(PlainButtonStyle())
        .onHover { hovering in withAnimation(.smooth(duration: 0.2)) { self.hovering = hovering } }
        .help("Click to copy")
        .accessibilityLabel(entry.url == nil ? "Copied text: \(entry.text)" : "Copied link: \(entry.text)")
        .accessibilityHint("Copies it again")
        .contextMenu {
            Button("Copy") { copy(entry.text) }
            if let url = entry.url {
                Button("Copy as Markdown Link") { copy(ClipText.markdownLink(url)) }
            }
            Button("Copy as Code Block") { copy(ClipText.codeBlock(entry.text)) }
            Divider()
            Button("Pin to Shelf") { ClipboardWatcher.shared.pin(entry) }
            Button("Remove") { ClipboardWatcher.shared.remove(entry) }
        }
    }

    private var pinButton: some View {
        Button {
            withAnimation(.smooth) { ClipboardWatcher.shared.pin(entry) }
        } label: {
            Image(systemName: "pin.fill").foregroundStyle(.white)
        }
        .buttonStyle(PlainButtonStyle())
        .help("Pin to shelf")
        .accessibilityLabel("Pin to shelf")
        .transition(.opacity)
    }

    private func copy(_ string: String) {
        ClipboardWatcher.shared.copy(string)
        withAnimation(.smooth) { copied = true }
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            withAnimation(.smooth) { copied = false }
        }
    }
}
