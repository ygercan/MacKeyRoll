import Foundation

/// Customizable global shortcut used to toggle scale highlighting on and off (`⌃⌥⌘O` by default).
public struct ToggleShortcut: Codable, Equatable, Hashable, Sendable {
    public let keyCode: KeyCode
    public let modifiers: ModifierFlags

    public init(keyCode: KeyCode, modifiers: ModifierFlags) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    /// Default shortcut: `⌃⌥⌘O`.
    public static let defaultShortcut = ToggleShortcut(
        keyCode: .o,
        modifiers: [.control, .option, .command]
    )

    /// Manifesto v1.1 rule: global shortcuts must require at least 2 modifiers and 1 non-modifier key.
    public var isValid: Bool {
        modifiers.count >= 2 && !keyCode.isModifier
    }

    /// Formatted display string (e.g. `⌃⌥⌘O`).
    public var displayString: String {
        "\(modifiers.symbols)\(keyCode.displayName)"
    }
}
