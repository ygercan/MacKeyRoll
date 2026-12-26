import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let coordinator = MacKeyRollCoordinator()
    let windowController = AppWindowController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        coordinator.start()

        if !coordinator.permissionService.isTrusted {
            windowController.openOnboarding(coordinator: coordinator)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        coordinator.emergencyCleanup()
    }
}

@main
struct MacKeyRollApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuBarView(
                coordinator: appDelegate.coordinator,
                onOpenSettings: {
                    appDelegate.windowController.openSettings(coordinator: appDelegate.coordinator)
                },
                onOpenOnboarding: {
                    appDelegate.windowController.openOnboarding(coordinator: appDelegate.coordinator)
                }
            )
        } label: {
            MenuBarIconView(coordinator: appDelegate.coordinator)
        }
        .menuBarExtraStyle(.window)
    }
}

private struct MenuBarIconView: View {
    @ObservedObject var coordinator: MacKeyRollCoordinator

    var body: some View {
        Image(systemName: coordinator.isOverlayActive ? "pianokeys.inverse" : "pianokeys")
            .symbolRenderingMode(.monochrome)
            .accessibilityLabel("MacKeyRoll")
    }
}
