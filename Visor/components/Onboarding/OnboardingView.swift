//
//  OnboardingView.swift
//  
//
//

import SwiftUI
import AVFoundation
import Defaults

enum OnboardingStep {
    case welcome
    case cameraPermission
    case calendarPermission
    case remindersPermission
    case accessibilityPermission
    case musicPermission
    case finished
}

struct OnboardingView: View {
    @State private var step: OnboardingStep = .welcome
    @State private var waitingForAccessibility = false
    let onFinish: () -> Void
    let onOpenSettings: () -> Void

    var body: some View {
        ZStack {
            switch step {
            case .welcome:
                WelcomeView { go(.cameraPermission) }
                .transition(.opacity)

            case .cameraPermission:
                PermissionRequestView(
                    icon: Image(systemName: "camera.fill"),
                    title: "Enable Camera Access",
                    // Kept on one line: the literal is its own localization key.
                    // swiftlint:disable:next line_length
                    description: "Visor includes a mirror feature that lets you quickly check your appearance using your camera, right from the notch. Camera access is required only to show this live preview. You can turn the mirror feature on or off at any time in the app.",
                    privacyNote: "Your camera is never used without your consent, and nothing is recorded or stored.",
                    onAllow: {
                        Task {
                            _ = await AVCaptureDevice.requestAccess(for: .video)
                            go(.calendarPermission)
                        }
                    },
                    onSkip: { go(.calendarPermission) }
                )
                .transition(.opacity)

            case .calendarPermission:
                PermissionRequestView(
                    icon: Image(systemName: "calendar"),
                    title: "Enable Calendar Access",
                    description: "Visor can show all your upcoming events in one place. Access to your calendar is needed to display your schedule.",
                    privacyNote: "Your calendar data is only used to show your events and is never shared.",
                    onAllow: {
                        Task {
                            await CalendarManager.shared.checkAuthorization(for: .event)
                            go(.remindersPermission)
                        }
                    },
                    onSkip: { go(.remindersPermission) }
                )
                .transition(.opacity)

            case .remindersPermission:
                PermissionRequestView(
                    icon: Image(systemName: "checklist"),
                    title: "Enable Reminders Access",
                    // swiftlint:disable:next line_length
                    description: "Visor can show your scheduled reminders alongside your calendar events. Access to Reminders is needed to display your reminders.",
                    privacyNote: "Your reminders data is only used to show your reminders and is never shared.",
                    onAllow: {
                        Task {
                            await CalendarManager.shared.checkAuthorization(for: .reminder)
                            go(.accessibilityPermission)
                        }
                    },
                    onSkip: { go(.accessibilityPermission) }
                )
                .transition(.opacity)

            case .accessibilityPermission:
                PermissionRequestView(
                    icon: Image(systemName: "hand.raised.fill"),
                    title: "Enable Accessibility Access",
                    // swiftlint:disable:next line_length
                    description: "Accessibility access is required to replace system notifications with the Visor HUD. This allows the app to intercept media and brightness events to display custom HUD overlays.",
                    privacyNote: "Accessibility access is used only to improve media and brightness notifications. No data is collected or shared.",
                    waitingMessage: waitingForAccessibility
                        ? "Switch on Visor in System Settings › Privacy & Security › Accessibility. This page moves on by itself."
                        : nil,
                    onAllow: {
                        guard !AXIsProcessTrusted() else {
                            Defaults[.hudReplacement] = true
                            return go(.musicPermission)
                        }
                        // The prompt puts Visor in the Accessibility list; the switch itself is only in System Settings.
                        AccessibilityPermission.shared.request()
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                            NSWorkspace.shared.open(url)
                        }
                        waitingForAccessibility = true
                    },
                    onSkip: {
                        waitingForAccessibility = false
                        go(.musicPermission)
                    }
                )
                .transition(.opacity)
                .task(id: waitingForAccessibility) {
                    guard waitingForAccessibility else { return }
                    while !AXIsProcessTrusted() {
                        guard (try? await Task.sleep(for: .seconds(1))) != nil else { return }
                    }
                    waitingForAccessibility = false
                    // The step promises the HUD, and the grant alone doesn't switch it on.
                    Defaults[.hudReplacement] = true
                    NSApp.activate()
                    go(.musicPermission)
                }

            case .musicPermission:
                MusicControllerSelectionView(
                    onContinue: {
                        withAnimation(.smooth(duration: 0.6)) {
                            VisorViewCoordinator.shared.firstLaunch = false
                            step = .finished
                        }
                    }
                )
                .transition(.opacity)

            case .finished:
                OnboardingFinishView(onFinish: onFinish, onOpenSettings: onOpenSettings)
            }
        }
        .frame(width: 400, height: 600)
    }

    private func go(_ next: OnboardingStep) {
        withAnimation(.smooth(duration: 0.6)) {
            step = next
        }
    }
}
