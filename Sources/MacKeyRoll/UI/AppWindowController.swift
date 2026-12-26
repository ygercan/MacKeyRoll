import AppKit
import SwiftUI

/// Singleton AppKit window controller for MacKeyRoll's Settings and Onboarding windows.
@MainActor
final class AppWindowController {
    private var settingsWindow: NSWindow?
    private var onboardingWindow: NSWindow?

    func openSettings(coordinator: MacKeyRollCoordinator) {
        if let existing = settingsWindow {
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate()
            return
        }

        let contentView = SettingsView(coordinator: coordinator)
        let hostingController = NSHostingController(rootView: contentView)
        let window = NSWindow(contentViewController: hostingController)
        window.title = "MacKeyRoll Settings"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.toolbarStyle = .unified
        window.isReleasedWhenClosed = false
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
        settingsWindow = window
    }

    func openOnboarding(coordinator: MacKeyRollCoordinator) {
        if let existing = onboardingWindow {
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate()
            return
        }

        let contentView = PermissionOnboardingView(
            permissionService: coordinator.permissionService,
            launchAtLoginService: coordinator.launchAtLoginService,
            onDismiss: { [weak self] in
                self?.onboardingWindow?.close()
            }
        )
        let hostingController = NSHostingController(rootView: contentView)
        let window = NSWindow(contentViewController: hostingController)
        window.title = "MacKeyRoll Setup"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
        onboardingWindow = window
    }
}
