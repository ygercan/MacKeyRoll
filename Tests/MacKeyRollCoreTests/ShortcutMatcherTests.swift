import XCTest
@testable import MacKeyRollCore

final class ShortcutMatcherTests: XCTestCase {
    func testDefaultShortcutMatchesExactNonRepeat() {
        let shortcut = ToggleShortcut.defaultShortcut
        XCTAssertTrue(shortcut.isValid)
        XCTAssertTrue(
            ShortcutMatcher.matches(
                keyCode: .o,
                modifiers: [.control, .option, .command],
                shortcut: shortcut,
                isAutoRepeat: false
            )
        )
    }

    func testRejectsAutoRepeatAndMismatchedInput() {
        let shortcut = ToggleShortcut.defaultShortcut
        XCTAssertFalse(
            ShortcutMatcher.matches(
                keyCode: .o,
                modifiers: [.control, .option, .command],
                shortcut: shortcut,
                isAutoRepeat: true
            )
        )
        XCTAssertFalse(
            ShortcutMatcher.matches(
                keyCode: .o,
                modifiers: [.control, .command],
                shortcut: shortcut,
                isAutoRepeat: false
            )
        )
        XCTAssertFalse(
            ShortcutMatcher.matches(
                keyCode: .space,
                modifiers: [.control, .option, .command],
                shortcut: shortcut,
                isAutoRepeat: false
            )
        )
    }

    func testValidationRejectsSingleModifierOrModifierOnlyKeys() {
        XCTAssertFalse(ToggleShortcut(keyCode: .o, modifiers: [.command]).isValid)
        XCTAssertFalse(ToggleShortcut(keyCode: .o, modifiers: []).isValid)
        XCTAssertFalse(ToggleShortcut(keyCode: KeyCode(rawValue: 55), modifiers: [.control, .option]).isValid)
        XCTAssertTrue(ToggleShortcut(keyCode: .space, modifiers: [.option, .command]).isValid)
    }
}
