import Foundation

/// Platform-independent virtual key code matching macOS Carbon/AppKit hardware key codes.
public struct KeyCode: RawRepresentable, Codable, Hashable, Sendable {
    public let rawValue: UInt16

    public init(rawValue: UInt16) {
        self.rawValue = rawValue
    }

    public static let escape = KeyCode(rawValue: 53)
    public static let space = KeyCode(rawValue: 49)
    public static let returnKey = KeyCode(rawValue: 36)
    public static let delete = KeyCode(rawValue: 51)
    public static let tab = KeyCode(rawValue: 48)
    public static let o = KeyCode(rawValue: 31)

    /// Raw macOS modifier key codes (Command, Shift, Option, Control, Caps Lock, Fn).
    public static let modifierKeyCodes: Set<UInt16> = [
        54, 55, 56, 57, 58, 59, 60, 61, 62, 63
    ]

    public var isModifier: Bool {
        Self.modifierKeyCodes.contains(rawValue)
    }

    /// Human-readable English key label used in UI hints and shortcut badges.
    public var displayName: String {
        switch rawValue {
        case 53: return "Esc"
        case 49: return "Space"
        case 36: return "Return"
        case 51: return "Delete"
        case 117: return "Fwd Del"
        case 48: return "Tab"

        case 0: return "A"
        case 1: return "S"
        case 2: return "D"
        case 3: return "F"
        case 4: return "H"
        case 5: return "G"
        case 6: return "Z"
        case 7: return "X"
        case 8: return "C"
        case 9: return "V"
        case 11: return "B"
        case 12: return "Q"
        case 13: return "W"
        case 14: return "E"
        case 15: return "R"
        case 16: return "Y"
        case 17: return "T"
        case 31: return "O"
        case 32: return "U"
        case 34: return "I"
        case 35: return "P"
        case 37: return "L"
        case 38: return "J"
        case 40: return "K"
        case 45: return "N"
        case 46: return "M"

        case 29: return "0"
        case 18: return "1"
        case 19: return "2"
        case 20: return "3"
        case 21: return "4"
        case 23: return "5"
        case 22: return "6"
        case 26: return "7"
        case 28: return "8"
        case 25: return "9"

        case 24: return "="
        case 27: return "-"
        case 30: return "]"
        case 33: return "["
        case 39: return "'"
        case 41: return ";"
        case 42: return "\\"
        case 43: return ","
        case 44: return "/"
        case 47: return "."
        case 50: return "`"

        case 122: return "F1"
        case 120: return "F2"
        case 99: return "F3"
        case 118: return "F4"
        case 96: return "F5"
        case 97: return "F6"
        case 98: return "F7"
        case 100: return "F8"
        case 101: return "F9"
        case 109: return "F10"
        case 103: return "F11"
        case 111: return "F12"

        case 123: return "←"
        case 124: return "→"
        case 125: return "↓"
        case 126: return "↑"

        default: return "Key \(rawValue)"
        }
    }
}
