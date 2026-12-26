import Combine
import Foundation
import ServiceManagement

/// Manages macOS Launch at Login via `SMAppService.mainApp` (off by default).
@MainActor
final class LaunchAtLoginService: ObservableObject {
    @Published private(set) var isEnabled: Bool = false
    @Published var lastError: String?

    init() {
        refresh()
    }

    func refresh() {
        isEnabled = SMAppService.mainApp.status == .enabled
    }

    func setEnabled(_ enabled: Bool) {
        lastError = nil
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            refresh()
        } catch {
            lastError = "Launch at Login requires running MacKeyRoll from the /Applications folder."
            refresh()
        }
    }
}
