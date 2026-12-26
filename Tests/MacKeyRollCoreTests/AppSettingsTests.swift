import XCTest
@testable import MacKeyRollCore

final class AppSettingsTests: XCTestCase {
    func testDefaultsRespectManifestoConstraints() {
        let settings = AppSettings()
        XCTAssertTrue(settings.isEnabled)
        XCTAssertTrue(settings.followLogicScaleQuantize)
        XCTAssertTrue(settings.preserveMIDINotes)
        XCTAssertEqual(settings.toggleShortcut, .defaultShortcut)
        XCTAssertEqual(settings.toggleShortcut.displayString, "⌃⌥⌘O")
        XCTAssertFalse(settings.automaticUpdateChecksEnabled)
    }

    func testUserDefaultsRoundTripAndNormalization() {
        let suiteName = "com.ygercan.mackeyroll.tests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            XCTFail("Failed to create test UserDefaults suite")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = AppSettingsStore(userDefaults: defaults, key: "settings")
        var settings = AppSettings()
        settings.manualRoot = .gSharp
        settings.manualScaleID = "dorian"
        settings.highlightStyle = .dimOutOfScale
        settings.intensity = 9.0
        settings.automaticUpdateChecksEnabled = true
        store.save(settings)

        let loaded = store.load()
        XCTAssertEqual(loaded.manualRoot, .gSharp)
        XCTAssertEqual(loaded.manualScaleID, "dorian")
        XCTAssertEqual(loaded.highlightStyle, .dimOutOfScale)
        XCTAssertEqual(loaded.intensity, AppSettings.maxIntensity, accuracy: 0.0001)
        XCTAssertTrue(loaded.automaticUpdateChecksEnabled)
    }

    func testInvalidScaleAndShortcutNormalizeSafely() {
        var settings = AppSettings()
        settings.intensity = -1.0
        settings.manualScaleID = "invalid_scale"
        settings.toggleShortcut = ToggleShortcut(keyCode: .o, modifiers: [.command])
        settings.normalize()

        XCTAssertEqual(settings.intensity, AppSettings.minIntensity, accuracy: 0.0001)
        XCTAssertEqual(settings.manualScaleID, ScaleCatalog.naturalMinorID)
        XCTAssertEqual(settings.toggleShortcut, .defaultShortcut)
    }

    func testResetAppearancePreservesBehaviorSettings() {
        var settings = AppSettings()
        settings.followLogicScaleQuantize = false
        settings.manualRoot = .f
        settings.manualScaleID = "lydian"
        settings.automaticUpdateChecksEnabled = true
        settings.highlightStyle = .rootOnly
        settings.intensity = 0.65
        settings.preserveMIDINotes = false
        settings.showKeyboardStripMarkers = false

        settings.resetAppearanceToDefaults()

        XCTAssertFalse(settings.followLogicScaleQuantize)
        XCTAssertEqual(settings.manualRoot, .f)
        XCTAssertEqual(settings.manualScaleID, "lydian")
        XCTAssertTrue(settings.automaticUpdateChecksEnabled)
        XCTAssertEqual(settings.highlightStyle, .tintInScale)
        XCTAssertEqual(settings.intensity, AppSettings().intensity, accuracy: 0.0001)
        XCTAssertTrue(settings.preserveMIDINotes)
        XCTAssertTrue(settings.showKeyboardStripMarkers)
    }
}
