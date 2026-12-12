import SwiftUI

/// The open notch while capturing a task: one field, the date and priority
/// read from it as you type, and what you were looking at, attached.
struct NotchCaptureView: View {
    @ObservedObject private var capture = QuickCapture.shared
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let added = capture.added {
                confirmation(added)
            } else {
                field
                chips
                Spacer(minLength: 0)
                hints
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 6)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear { focused = true }
        .onChange(of: capture.session?.id) { text = "" }
    }

    private var entry: QuickEntry { QuickEntry.parse(text) }

    private var field: some View {
        HStack(spacing: 10) {
            Image(systemName: "checklist")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color.effectiveAccent)
            TextField("What needs doing?", text: $text)
                .textFieldStyle(.plain)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(.white)
                .focused($focused)
                .onSubmit { capture.commit(text, openTasks: false) }
                .onExitCommand { capture.end() }
                .onKeyPress(.return, phases: .down) { press in
                    guard press.modifiers.contains(.command) else { return .ignored }
                    capture.commit(text, openTasks: true)
                    return .handled
                }
        }
        .padding(.horizontal, 12)
        .frame(height: 40)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.white.opacity(0.08)))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.effectiveAccent.opacity(focused ? 0.7 : 0), lineWidth: 1.5)
        }
    }

    private var chips: some View {
        HStack(spacing: 6) {
            let now = Date()
            if let deadline = entry.deadline {
                chip("wand.and.stars", TaskList.shortLabel(deadline, now: now), tint: Color.effectiveAccent)
            } else {
                chip(TaskList.inbox.systemImage, TaskList.inbox.title, tint: .gray)
            }
            if let raw = entry.priority, let priority = TodoPriority(rawValue: raw), priority != .low {
                chip("flag.fill", priority == .high ? String(localized: "High") : String(localized: "Medium"), tint: priority.color)
            }
            ForEach(capture.session?.context ?? [], id: \.note) { context in
                HStack(spacing: 4) {
                    Image(systemName: context.symbol)
                    Text(context.label)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(maxWidth: 200, alignment: .leading)
                    Button {
                        withAnimation(.smooth) { capture.drop(context) }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .buttonStyle(PlainButtonStyle())
                    .help("Don't attach this")
                    .accessibilityLabel("Remove \(context.label)")
                }
                .font(.system(.subheadline, weight: .medium))
                .foregroundStyle(.white.opacity(0.85))
                .padding(.horizontal, 8)
                .frame(height: 22)
                .background(Capsule().fill(.white.opacity(0.1)))
                .transition(.scale(scale: 0.8).combined(with: .opacity))
            }
        }
        .animation(.smooth, value: entry)
        .animation(.smooth, value: capture.session?.context)
    }

    private func chip(_ symbol: String, _ title: String, tint: Color) -> some View {
        Label(title, systemImage: symbol)
            .font(.system(.subheadline, weight: .semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .frame(height: 22)
            .background(Capsule().fill(tint.opacity(0.15)))
            .contentTransition(.numericText())
    }

    private var hints: some View {
        HStack(spacing: 14) {
            hint(["return"], "Add")
            hint(["command", "return"], "Add and open Tasks")
            hint(["escape"], "Cancel")
            Spacer()
            if let app = capture.session?.appName {
                Text("From \(app)")
            }
        }
        .font(.system(.caption, weight: .medium))
        .foregroundStyle(.gray)
    }

    private func hint(_ keys: [String], _ title: LocalizedStringKey) -> some View {
        HStack(spacing: 3) {
            ForEach(keys, id: \.self) { Image(systemName: $0) }
            Text(title)
        }
    }

    private func confirmation(_ item: TodoItem) -> some View {
        let list = TaskList.of(deadline: item.deadline, isDone: false, now: Date())
        return HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(.title))
                .foregroundStyle(.green)
                .symbolEffect(.bounce, value: item.id)
            VStack(alignment: .leading, spacing: 1) {
                Text("Added to \(list.title)")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                Text(item.title)
                    .font(.system(.callout))
                    .foregroundStyle(.gray)
                    .lineLimit(1)
            }
            Spacer()
            Button("Undo") {
                capture.undo()
                focused = true
            }
            .buttonStyle(PlainButtonStyle())
            .font(.system(.callout, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .frame(height: 26)
            .background(Capsule().fill(Color(nsColor: .secondarySystemFill)))
            .keyboardShortcut("z", modifiers: .command)
        }
        .frame(maxHeight: .infinity)
        .transition(.opacity.combined(with: .scale(scale: 0.95)))
    }
}
