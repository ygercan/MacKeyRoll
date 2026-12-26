import Foundation

/// Visual style applied to Piano Roll rows.
public enum HighlightStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case tintInScale
    case dimOutOfScale
    case rootOnly

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .tintInScale: return "Tint In-Key"
        case .dimOutOfScale: return "Dim Out-of-Key"
        case .rootOnly: return "Root Only"
        }
    }

    public var shortLabel: String {
        switch self {
        case .tintInScale: return "Tint"
        case .dimOutOfScale: return "Dim"
        case .rootOnly: return "Root"
        }
    }
}

/// Pure Swift RGB color value (`0...1` per channel) with presets for zero-dependency persistence.
public struct RGBColor: Equatable, Hashable, Codable, Sendable {
    public var red: Double
    public var green: Double
    public var blue: Double

    public init(red: Double, green: Double, blue: Double) {
        self.red = min(1.0, max(0.0, red))
        self.green = min(1.0, max(0.0, green))
        self.blue = min(1.0, max(0.0, blue))
    }

    public init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0
        )
    }

    public var hexString: String {
        let r = Int((red * 255.0).rounded())
        let g = Int((green * 255.0).rounded())
        let b = Int((blue * 255.0).rounded())
        return String(format: "#%02X%02X%02X", r, g, b)
    }

    public static let logicBlue = RGBColor(hex: 0x0A84FF)
    public static let studioCyan = RGBColor(hex: 0x00B4D8)
    public static let emerald = RGBColor(hex: 0x30D158)
    public static let violet = RGBColor(hex: 0xBF5AF2)
    public static let warmAmber = RGBColor(hex: 0xFF9F0A)
    public static let coralRose = RGBColor(hex: 0xFF375F)
    public static let slate = RGBColor(hex: 0x8E8E93)

    public static let presets: [ColorPreset] = [
        ColorPreset(name: "Blue", color: .logicBlue),
        ColorPreset(name: "Cyan", color: .studioCyan),
        ColorPreset(name: "Emerald", color: .emerald),
        ColorPreset(name: "Violet", color: .violet),
        ColorPreset(name: "Amber", color: .warmAmber),
        ColorPreset(name: "Rose", color: .coralRose),
        ColorPreset(name: "Slate", color: .slate)
    ]
}

/// Named color swatch preset for Settings pickers (avoiding tuple KeyPaths in SwiftUI `ForEach`).
public struct ColorPreset: Identifiable, Equatable, Hashable, Sendable {
    public let name: String
    public let color: RGBColor

    public var id: String { name }

    public init(name: String, color: RGBColor) {
        self.name = name
        self.color = color
    }
}

/// Persisted user configuration for MacKeyRoll.
public struct AppSettings: Equatable, Codable, Sendable {
    public static let minIntensity: Double = 0.05
    public static let maxIntensity: Double = 0.75

    public var isEnabled: Bool = true
    public var followLogicScaleQuantize: Bool = true
    public var manualRoot: PitchClass = .c
    public var manualScaleID: String = ScaleCatalog.naturalMinorID

    public var highlightStyle: HighlightStyle = .tintInScale
    public var intensity: Double = 0.22

    public var inKeyColor: RGBColor = .logicBlue
    public var useDistinctRootColor: Bool = true
    public var rootColor: RGBColor = .warmAmber
    public var useDistinctBlackKeyColor: Bool = false
    public var blackKeyColor: RGBColor = .studioCyan

    public var preserveMIDINotes: Bool = true
    public var showRootEdgeAccent: Bool = true
    public var showKeyboardStripMarkers: Bool = true

    public var toggleShortcutEnabled: Bool = true
    public var toggleShortcut: ToggleShortcut = .defaultShortcut

    /// Opt-in weekly automatic update check (Manifesto v1.1: off by default).
    public var automaticUpdateChecksEnabled: Bool = false

    public init() {}

    public var manualScale: MusicalScale {
        ScaleCatalog.scale(id: manualScaleID)
    }

    public mutating func normalize() {
        intensity = min(Self.maxIntensity, max(Self.minIntensity, intensity))
        inKeyColor = RGBColor(red: inKeyColor.red, green: inKeyColor.green, blue: inKeyColor.blue)
        rootColor = RGBColor(red: rootColor.red, green: rootColor.green, blue: rootColor.blue)
        blackKeyColor = RGBColor(red: blackKeyColor.red, green: blackKeyColor.green, blue: blackKeyColor.blue)
        if !ScaleCatalog.allScales.contains(where: { $0.id == manualScaleID }) {
            manualScaleID = ScaleCatalog.naturalMinorID
        }
        if !toggleShortcut.isValid {
            toggleShortcut = .defaultShortcut
        }
    }

    public func normalized() -> AppSettings {
        var copy = self
        copy.normalize()
        return copy
    }

    public mutating func resetAppearanceToDefaults() {
        let defaults = AppSettings()
        highlightStyle = defaults.highlightStyle
        intensity = defaults.intensity
        inKeyColor = defaults.inKeyColor
        useDistinctRootColor = defaults.useDistinctRootColor
        rootColor = defaults.rootColor
        useDistinctBlackKeyColor = defaults.useDistinctBlackKeyColor
        blackKeyColor = defaults.blackKeyColor
        preserveMIDINotes = defaults.preserveMIDINotes
        showRootEdgeAccent = defaults.showRootEdgeAccent
        showKeyboardStripMarkers = defaults.showKeyboardStripMarkers
    }
}

/// Simple JSON-backed `UserDefaults` store for `AppSettings`.
public final class AppSettingsStore {
    public static let storageKey = "com.ygercan.mackeyroll.settings.v1"

    private let userDefaults: UserDefaults
    private let key: String

    public init(userDefaults: UserDefaults = .standard, key: String = AppSettingsStore.storageKey) {
        self.userDefaults = userDefaults
        self.key = key
    }

    public func load() -> AppSettings {
        guard let data = userDefaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode(AppSettings.self, from: data)
        else {
            return AppSettings()
        }
        return decoded.normalized()
    }

    public func save(_ settings: AppSettings) {
        let clean = settings.normalized()
        if let data = try? JSONEncoder().encode(clean) {
            userDefaults.set(data, forKey: key)
        }
    }
}
