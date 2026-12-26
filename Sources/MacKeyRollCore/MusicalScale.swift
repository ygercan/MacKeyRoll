import Foundation

/// Logical grouping of scales for organized menus and pickers.
public enum ScaleCategory: String, CaseIterable, Codable, Identifiable, Sendable {
    case diatonic = "Major & Minor"
    case modes = "Modes"
    case pentatonicAndBlues = "Pentatonic & Blues"
    case jazzAndBebop = "Jazz & Bebop"
    case symmetric = "Symmetric"
    case worldAndExotic = "World & Exotic"

    public var id: String { rawValue }
    public var title: String { rawValue }
}

/// Identifiable grouping of scales for SwiftUI pickers (avoiding tuple KeyPaths in `ForEach`).
public struct ScaleCategoryGroup: Identifiable, Hashable, Sendable {
    public let category: ScaleCategory
    public let scales: [MusicalScale]

    public var id: ScaleCategory { category }

    public init(category: ScaleCategory, scales: [MusicalScale]) {
        self.category = category
        self.scales = scales
    }
}

/// A musical scale defined by semitone intervals (`0...11`) relative to a root note.
public struct MusicalScale: Identifiable, Hashable, Codable, Sendable {
    public let id: String
    public let name: String
    public let category: ScaleCategory
    public let intervals: Set<Int>
    public let aliases: [String]

    public init(
        id: String,
        name: String,
        category: ScaleCategory,
        intervals: [Int],
        aliases: [String] = []
    ) {
        self.id = id
        self.name = name
        self.category = category
        var normalized = Set(intervals.map { (($0 % 12) + 12) % 12 })
        normalized.insert(0)
        self.intervals = normalized
        self.aliases = aliases
    }

    /// Sorted semitone offsets (`0...11`) ascending from root.
    public var sortedIntervals: [Int] {
        intervals.sorted()
    }

    /// Returns whether `midiNote` is the tonic (root) for `root`.
    public func isRoot(midiNote: Int, root: PitchClass) -> Bool {
        PitchClass.fromMIDINote(midiNote) == root
    }

    /// Returns whether `midiNote` belongs to this scale rooted at `root`.
    public func contains(midiNote: Int, root: PitchClass) -> Bool {
        let notePC = PitchClass.fromMIDINote(midiNote).rawValue
        let relative = ((notePC - root.rawValue) + 12) % 12
        return intervals.contains(relative)
    }

    /// Returns all in-scale pitch classes for `root` in ascending chromatic order starting at `root`.
    public func pitchClasses(for root: PitchClass) -> [PitchClass] {
        sortedIntervals.compactMap { PitchClass(rawValue: (root.rawValue + $0) % 12) }
    }
}

/// Complete catalog of all 28 Logic Pro scales plus alias matching across Logic versions and locales.
public enum ScaleCatalog {
    public static let majorID = "major"
    public static let naturalMinorID = "natural_minor"

    public static let allScales: [MusicalScale] = [
        // Major & Minor (5)
        MusicalScale(
            id: majorID,
            name: "Major (Ionian)",
            category: .diatonic,
            intervals: [0, 2, 4, 5, 7, 9, 11],
            aliases: ["major", "major scale", "ionian", "dur", "majeur", "majeure", "mayor", "maggiore", "maior", "majör", "メジャースケール", "メジャー", "장조", "大调"]
        ),
        MusicalScale(
            id: naturalMinorID,
            name: "Natural Minor (Aeolian)",
            category: .diatonic,
            intervals: [0, 2, 3, 5, 7, 8, 10],
            aliases: ["natural minor", "minor", "aeolian", "minor natural", "minor (natural)", "natürliches moll", "natuerliches moll", "mineur naturel", "menor natural", "minore naturale", "doğal minör", "ナチュラルマイナー", "자연단음계", "自然小调"]
        ),
        MusicalScale(
            id: "harmonic_minor",
            name: "Harmonic Minor",
            category: .diatonic,
            intervals: [0, 2, 3, 5, 7, 8, 11],
            aliases: ["minor harmonic", "harmonisches moll", "mineur harmonique", "menor armónica", "menor armonica", "minore armonica", "armonik minör", "ハーモニックマイナー", "화성단음계", "和声小调"]
        ),
        MusicalScale(
            id: "melodic_minor",
            name: "Melodic Minor",
            category: .diatonic,
            intervals: [0, 2, 3, 5, 7, 9, 11],
            aliases: ["minor melodic", "jazz minor", "melodisches moll", "mineur mélodique", "mineur melodique", "menor melódica", "menor melodica", "minore melodica", "melodik minör", "メロディックマイナー", "가락단음계", "旋律小调"]
        ),
        MusicalScale(
            id: "harmonic_major",
            name: "Harmonic Major",
            category: .diatonic,
            intervals: [0, 2, 4, 5, 7, 8, 11],
            aliases: ["harmonisches dur", "majeur harmonique", "mayor armónica", "armonik majör", "ハーモニックメジャー"]
        ),

        // Modes (5)
        MusicalScale(
            id: "dorian",
            name: "Dorian",
            category: .modes,
            intervals: [0, 2, 3, 5, 7, 9, 10],
            aliases: ["dorisch", "dorien", "dórico", "dorico", "doryen", "ドリアン", "도리안", "多利亚"]
        ),
        MusicalScale(
            id: "phrygian",
            name: "Phrygian",
            category: .modes,
            intervals: [0, 1, 3, 5, 7, 8, 10],
            aliases: ["phrygisch", "phrygien", "frigio", "frigyen", "フリジアン", "프리지안", "弗里几亚"]
        ),
        MusicalScale(
            id: "lydian",
            name: "Lydian",
            category: .modes,
            intervals: [0, 2, 4, 6, 7, 9, 11],
            aliases: ["lydisch", "lydien", "lidio", "lidyen", "リディアン", "리디안", "利底亚"]
        ),
        MusicalScale(
            id: "mixolydian",
            name: "Mixolydian",
            category: .modes,
            intervals: [0, 2, 4, 5, 7, 9, 10],
            aliases: ["mixolydisch", "mixolydien", "mixolidio", "miksolidyen", "ミクソリディアン", "믹솔리디안", "混合利底亚"]
        ),
        MusicalScale(
            id: "locrian",
            name: "Locrian",
            category: .modes,
            intervals: [0, 1, 3, 5, 6, 8, 10],
            aliases: ["lokrisch", "locrien", "locrio", "lokriyen", "ロクリアン", "로크리안", "洛克里亚"]
        ),

        // Pentatonic & Blues (4)
        MusicalScale(
            id: "major_pentatonic",
            name: "Major Pentatonic",
            category: .pentatonicAndBlues,
            intervals: [0, 2, 4, 7, 9],
            aliases: ["pentatonic major", "pentatonique majeur", "pentatónica mayor", "pentatonik dur", "メジャーペンタトニック", "majör pentatonik"]
        ),
        MusicalScale(
            id: "minor_pentatonic",
            name: "Minor Pentatonic",
            category: .pentatonicAndBlues,
            intervals: [0, 3, 5, 7, 10],
            aliases: ["pentatonic minor", "pentatonique mineur", "pentatónica menor", "pentatonik moll", "マイナーペンタトニック", "minör pentatonik"]
        ),
        MusicalScale(
            id: "major_blues",
            name: "Major Blues",
            category: .pentatonicAndBlues,
            intervals: [0, 2, 3, 4, 7, 9],
            aliases: ["blues major", "dur blues", "blues majeur", "メジャーブルース"]
        ),
        MusicalScale(
            id: "minor_blues",
            name: "Minor Blues",
            category: .pentatonicAndBlues,
            intervals: [0, 3, 5, 6, 7, 10],
            aliases: ["blues", "blues minor", "moll blues", "blues mineur", "マイナーブルース", "ブルース"]
        ),

        // Symmetric (3)
        MusicalScale(
            id: "whole_tone",
            name: "Whole Tone",
            category: .symmetric,
            intervals: [0, 2, 4, 6, 8, 10],
            aliases: ["wholetone", "ganzton", "tons entiers", "tonos enteros", "ホールトーン", "全音音阶"]
        ),
        MusicalScale(
            id: "half_whole_diminished",
            name: "Half-Whole Diminished",
            category: .symmetric,
            intervals: [0, 1, 3, 4, 6, 7, 9, 10],
            aliases: ["diminished (half-whole)", "diminished half-whole", "half whole diminished", "dominant diminished", "octatonic half-whole", "diminished"]
        ),
        MusicalScale(
            id: "whole_half_diminished",
            name: "Whole-Half Diminished",
            category: .symmetric,
            intervals: [0, 2, 3, 5, 6, 8, 9, 11],
            aliases: ["diminished (whole-half)", "diminished whole-half", "whole half diminished", "octatonic whole-half"]
        ),

        // Jazz & Bebop (5)
        MusicalScale(
            id: "bebop_major",
            name: "Bebop Major",
            category: .jazzAndBebop,
            intervals: [0, 2, 4, 5, 7, 8, 9, 11],
            aliases: ["major bebop"]
        ),
        MusicalScale(
            id: "bebop_minor",
            name: "Bebop Minor",
            category: .jazzAndBebop,
            intervals: [0, 2, 3, 4, 5, 7, 9, 10],
            aliases: ["minor bebop", "bebop dorian", "dorian bebop"]
        ),
        MusicalScale(
            id: "bebop_dominant",
            name: "Bebop Dominant",
            category: .jazzAndBebop,
            intervals: [0, 2, 4, 5, 7, 9, 10, 11],
            aliases: ["bebop", "dominant bebop", "mixolydian bebop"]
        ),
        MusicalScale(
            id: "altered",
            name: "Altered (Super Locrian)",
            category: .jazzAndBebop,
            intervals: [0, 1, 3, 4, 6, 8, 10],
            aliases: ["altered", "super locrian", "diminished whole tone", "pomeroy"]
        ),
        MusicalScale(
            id: "lydian_dominant",
            name: "Lydian Dominant",
            category: .jazzAndBebop,
            intervals: [0, 2, 4, 6, 7, 9, 10],
            aliases: ["lydian b7", "acoustic", "overtone", "mixolydian #4"]
        ),

        // World & Exotic (6)
        MusicalScale(
            id: "phrygian_dominant",
            name: "Phrygian Dominant",
            category: .worldAndExotic,
            intervals: [0, 1, 4, 5, 7, 8, 10],
            aliases: ["klezmer", "spanish gypsy", "spanish", "freygish", "hijaz", "hicaz", "dominant phrygian"]
        ),
        MusicalScale(
            id: "hungarian_minor",
            name: "Hungarian Minor",
            category: .worldAndExotic,
            intervals: [0, 2, 3, 6, 7, 8, 11],
            aliases: ["gypsy minor", "hungarian gypsy", "double harmonic minor"]
        ),
        MusicalScale(
            id: "double_harmonic_major",
            name: "Double Harmonic Major",
            category: .worldAndExotic,
            intervals: [0, 1, 4, 5, 7, 8, 11],
            aliases: ["byzantine", "arabic", "gypsy major", "double harmonic"]
        ),
        MusicalScale(
            id: "japanese",
            name: "Japanese (In Sen)",
            category: .worldAndExotic,
            intervals: [0, 1, 5, 7, 8],
            aliases: ["japanese", "in sen", "insen", "miyako-bushi", "hirajoshi"]
        ),
        MusicalScale(
            id: "southeast_asian",
            name: "South-East Asian (Pelog)",
            category: .worldAndExotic,
            intervals: [0, 1, 3, 7, 8],
            aliases: ["south-east asian", "southeast asian", "south east asian", "pelog", "balinese"]
        ),
        MusicalScale(
            id: "chromatic",
            name: "Chromatic",
            category: .symmetric,
            intervals: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11],
            aliases: ["chromatisch", "chromatique", "cromática", "cromatica", "kromatik", "クロマチック", "반음계", "半音阶"]
        )
    ]

    public static let defaultScale: MusicalScale = scale(id: naturalMinorID)

    /// Groups scales in canonical UI category order.
    public static var scalesByCategory: [ScaleCategoryGroup] {
        ScaleCategory.allCases.compactMap { category in
            let items = allScales.filter { $0.category == category }
            return items.isEmpty ? nil : ScaleCategoryGroup(category: category, scales: items)
        }
    }

    /// Looks up a scale by ID, falling back to Natural Minor (Aeolian).
    public static func scale(id: String) -> MusicalScale {
        allScales.first { $0.id == id } ?? allScales[1]
    }

    /// Parses a Logic Pro / GarageBand Scale Quantize scale pop-up label.
    public static func parse(logicName raw: String) -> MusicalScale? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if PitchClass.isOffValue(trimmed) {
            return nil
        }

        let normalized = normalizeKey(trimmed)
        if let exact = lookupTable[normalized] {
            return exact
        }

        // Try matching text outside parentheses (e.g. "Natural Minor (Aeolian)" -> "natural minor")
        if let parenIndex = trimmed.firstIndex(of: "(") {
            let prefix = normalizeKey(String(trimmed[..<parenIndex]))
            if let hit = lookupTable[prefix] {
                return hit
            }
            // Try matching text inside parentheses (e.g. "Ionian", "Aeolian")
            if let closeIndex = trimmed.firstIndex(of: ")"), closeIndex > parenIndex {
                let start = trimmed.index(after: parenIndex)
                let inside = normalizeKey(String(trimmed[start..<closeIndex]))
                if let hit = lookupTable[inside] {
                    return hit
                }
            }
        }

        // Final fuzzy pass: match if normalized input cleanly contains a distinct multi-word alias.
        if let match = allScales.first(where: { scale in
            let keyName = normalizeKey(scale.name)
            return normalized == keyName || (normalized.contains(keyName) && keyName.count >= 5)
        }) {
            return match
        }

        return nil
    }

    private static let lookupTable: [String: MusicalScale] = {
        var map: [String: MusicalScale] = [:]
        for scale in allScales {
            map[normalizeKey(scale.name)] = scale
            map[normalizeKey(scale.id.replacingOccurrences(of: "_", with: " "))] = scale
            for alias in scale.aliases {
                map[normalizeKey(alias)] = scale
            }
        }
        // Additional legacy/short Logic Quantize names
        if let major = allScales.first(where: { $0.id == majorID }) {
            map["canonic"] = major
        }
        return map
    }()

    private static func normalizeKey(_ value: String) -> String {
        value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased(with: Locale(identifier: "en_US_POSIX"))
            .replacingOccurrences(of: "–", with: "-")
            .replacingOccurrences(of: "—", with: "-")
            .components(separatedBy: .whitespaces)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}
