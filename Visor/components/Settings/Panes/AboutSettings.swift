import AVFoundation
import Defaults
import EventKit
import KeyboardShortcuts
import SwiftUI

struct About: View {
    @State private var showBuildNumber: Bool = false
    @ObservedObject private var updates = UpdateChecker.shared
    var body: some View {
        VStack {
            Form {
                Section {
                    HStack {
                        Text("Release name")
                        Spacer()
                        // Visor: the releaseName key was never written, so it always read "Visor".
                        Text(verbatim: "Visor")
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Version")
                        Spacer()
                        if showBuildNumber {
                            Text("(\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""))")
                                .foregroundStyle(.secondary)
                        }
                        Text(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unkown")
                            .foregroundStyle(.secondary)
                    }
                    .onTapGesture {
                        withAnimation {
                            showBuildNumber.toggle()
                        }
                    }
                } header: {
                    Text("Version info")
                }

                if !WhatsNew.notes.isEmpty {
                    Section {
                        ForEach(WhatsNew.notes, id: \.self) { note in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(note.headline).fontWeight(.semibold)
                                Text(note.detail).foregroundStyle(.secondary)
                            }
                        }
                    } header: {
                        Text("New in \(WhatsNew.version)")
                    }
                    .id("whatsNew")
                }

                Section {
                    Defaults.Toggle(key: .checkForUpdates) {
                        Text("Check for updates automatically")
                    }
                    .onChange { enabled in
                        if enabled {
                            UpdateChecker.shared.startAutomaticChecks()
                        } else {
                            UpdateChecker.shared.stopAutomaticChecks()
                        }
                    }
                    .settingAnchor("checkForUpdates")
                    HStack {
                        if let release = updates.available {
                            Text("Visor \(release.version) is available.")
                            Spacer()
                            Button("Download") { NSWorkspace.shared.open(release.url) }
                        } else {
                            Text(updates.lastError.map { "Couldn't check: \($0)" } ?? "Asks GitHub once a day.")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("Check Now") { Task { await updates.check() } }
                                .disabled(updates.isChecking)
                        }
                    }
                } header: {
                    Text("Updates")
                }

                HStack(spacing: 30) {
                    Spacer(minLength: 0)
                    Button {
                        if let url = URL(string: "https://github.com/apurvamukherjee/visor-macos") {
                            NSWorkspace.shared.open(url)
                        }
                    } label: {
                        VStack(spacing: 5) {
                            Image("Github")
                                .resizable().scaledToFit()
                                .frame(width: 18)
                            Text("GitHub")
                        }
                        .contentShape(Rectangle())
                    }
                    Spacer(minLength: 0)
                }
                .buttonStyle(PlainButtonStyle())
            }
            VStack(spacing: 0) {
                Divider()
                Text("Made with 🫶🏻 by Apurva")
                    .foregroundStyle(.secondary)
                    .padding(.top, 5)
                    .padding(.bottom, 7)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 10)
            }
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .navigationTitle("About")
    }
}
