import Foundation

/// Pure matcher for global shortcut events.
public enum ShortcutMatcher {
    public static func matches(
        keyCode: KeyCode,
        modifiers: ModifierFlags,
        shortcut: ToggleShortcut,
        isAutoRepeat: Bool
    ) -> Bool {
        guard !isAutoRepeat, shortcut.isValid else { return false }
        return keyCode == shortcut.keyCode && modifiers == shortcut.modifiers
    }
}
