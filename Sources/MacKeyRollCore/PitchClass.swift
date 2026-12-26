import Foundation

/// Chromatic pitch class (`C = 0` through `B = 11`).
public enum PitchClass: Int, CaseIterable, Codable, Identifiable, Sendable {
    case c = 0
    case cSharp = 1
    case d = 2
    case dSharp = 3
    case e = 4
    case f = 5
    case fSharp = 6
    case g = 7
    case gSharp = 8
    case a = 9
    case aSharp = 10
    case b = 11

    public var id: Int { rawValue }

    /// Concise sharp note name matching Logic Pro's Scale Quantize menu.
    public var sharpName: String {
        switch self {
        case .c: return "C"
        case .cSharp: return "C♯"
        case .d: return "D"
        case .dSharp: return "D♯"
        case .e: return "E"
        case .f: return "F"
        case .fSharp: return "F♯"
        case .g: return "G"
        case .gSharp: return "G♯"
        case .a: return "A"
        case .aSharp: return "A♯"
        case .b: return "B"
        }
    }

    /// Flat note name for enharmonic display.
    public var flatName: String {
        switch self {
        case .c: return "C"
        case .cSharp: return "D♭"
        case .d: return "D"
        case .dSharp: return "E♭"
        case .e: return "E"
        case .f: return "F"
        case .fSharp: return "G♭"
        case .g: return "G"
        case .gSharp: return "A♭"
        case .a: return "A"
        case .aSharp: return "B♭"
        case .b: return "B"
        }
    }

    /// Full label showing enharmonic spellings for accidentals.
    public var displayName: String {
        switch self {
        case .cSharp, .dSharp, .fSharp, .gSharp, .aSharp:
            return "\(sharpName) / \(flatName)"
        default:
            return sharpName
        }
    }

    /// Whether this pitch class corresponds to a black key on a piano keyboard.
    public var isBlackKey: Bool {
        switch self {
        case .cSharp, .dSharp, .fSharp, .gSharp, .aSharp:
            return true
        default:
            return false
        }
    }

    /// Returns the pitch class for any MIDI note number (`0...127`, or negative safely wrapped).
    public static func fromMIDINote(_ midi: Int) -> PitchClass {
        let mod = ((midi % 12) + 12) % 12
        return PitchClass(rawValue: mod) ?? .c
    }

    /// Returns a human-readable Logic-style note name (where MIDI 60 is `C3` by default).
    public static func noteLabel(forMIDINote midi: Int, middleCOctave: Int = 3) -> String {
        let pc = fromMIDINote(midi)
        let octave = (midi / 12) - (5 - middleCOctave)
        return "\(pc.sharpName)\(octave)"
    }

    /// Whether a Logic Pro Scale Quantize key pop-up string represents "Off".
    public static func isOffValue(_ raw: String) -> Bool {
        let normalized = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased(with: Locale(identifier: "en_US_POSIX"))

        if normalized.isEmpty || normalized == "-" || normalized == "—" {
            return true
        }

        let offTokens: Set<String> = [
            "off",
            "none",
            "aus",
            "désactivé",
            "desactive",
            "desactivado",
            "spento",
            "desativado",
            "uit",
            "オフ",
            "关闭",
            "關閉",
            "끔",
            "kapalı",
            "kapali",
            "выкл"
        ]
        return offTokens.contains(normalized)
    }

    /// Parses a Logic Pro / GarageBand Scale Quantize key pop-up string (ASCII or Unicode sharps/flats).
    public static func parse(_ raw: String) -> PitchClass? {
        if isOffValue(raw) { return nil }

        var cleaned = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "♯", with: "#")
            .replacingOccurrences(of: "♭", with: "b")
            .replacingOccurrences(of: " ", with: "")

        // Handle rare cases like "C/Db" or "C# (Db)" by taking the leading token.
        if let parenIndex = cleaned.firstIndex(of: "(") {
            cleaned = String(cleaned[..<parenIndex])
        }
        if let slashIndex = cleaned.firstIndex(of: "/") {
            cleaned = String(cleaned[..<slashIndex])
        }

        let lower = cleaned.lowercased(with: Locale(identifier: "en_US_POSIX"))
        switch lower {
        case "c", "b#", "do":
            return .c
        case "c#", "db", "do#", "reb":
            return .cSharp
        case "d", "re":
            return .d
        case "d#", "eb", "re#", "mib":
            return .dSharp
        case "e", "fb", "mi":
            return .e
        case "f", "e#", "fa":
            return .f
        case "f#", "gb", "fa#", "solb":
            return .fSharp
        case "g", "sol":
            return .g
        case "g#", "ab", "sol#", "lab":
            return .gSharp
        case "a", "la":
            return .a
        case "a#", "bb", "la#", "sib":
            return .aSharp
        case "b", "cb", "h", "si":
            return .b
        default:
            return nil
        }
    }
}
