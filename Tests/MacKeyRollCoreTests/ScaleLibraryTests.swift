import XCTest
@testable import MacKeyRollCore

final class ScaleLibraryTests: XCTestCase {
    func testCatalogHas28UniqueScalesContainingRoot() {
        let scales = ScaleCatalog.allScales
        XCTAssertEqual(scales.count, 28)

        let ids = Set(scales.map(\.id))
        let names = Set(scales.map(\.name))
        XCTAssertEqual(ids.count, 28)
        XCTAssertEqual(names.count, 28)

        for scale in scales {
            XCTAssertTrue(scale.intervals.contains(0), "\(scale.name) must include root interval 0")
            XCTAssertTrue(scale.intervals.allSatisfy { (0...11).contains($0) })
        }
    }

    func testMembershipAcrossAllTwelveKeys() {
        for scale in ScaleCatalog.allScales {
            for root in PitchClass.allCases {
                let matches = (0..<12).filter { offset in
                    scale.contains(midiNote: 60 + offset, root: root)
                }
                XCTAssertEqual(matches.count, scale.intervals.count, "\(root.sharpName) \(scale.name)")
                XCTAssertTrue(scale.contains(midiNote: 60 + root.rawValue, root: root))
                XCTAssertTrue(scale.isRoot(midiNote: 60 + root.rawValue, root: root))
            }
        }
    }

    func testLogicScaleParsingAndAliases() {
        XCTAssertEqual(ScaleCatalog.parse(logicName: "Natural Minor (Aeolian)")?.id, ScaleCatalog.naturalMinorID)
        XCTAssertEqual(ScaleCatalog.parse(logicName: "Major")?.id, ScaleCatalog.majorID)
        XCTAssertEqual(ScaleCatalog.parse(logicName: "Major (Ionian)")?.id, ScaleCatalog.majorID)
        XCTAssertEqual(ScaleCatalog.parse(logicName: "Japanese")?.id, "japanese")
        XCTAssertEqual(ScaleCatalog.parse(logicName: "Klezmer")?.id, "phrygian_dominant")
        XCTAssertEqual(ScaleCatalog.parse(logicName: "South-East Asian")?.id, "southeast_asian")
        XCTAssertEqual(ScaleCatalog.parse(logicName: "Diminished (Half-Whole)")?.id, "half_whole_diminished")
        XCTAssertEqual(ScaleCatalog.parse(logicName: "Altered")?.id, "altered")
        XCTAssertEqual(ScaleCatalog.parse(logicName: "doğal minör")?.id, ScaleCatalog.naturalMinorID)
        XCTAssertNil(ScaleCatalog.parse(logicName: "Off"))
        XCTAssertNil(ScaleCatalog.parse(logicName: "Kapalı"))
        XCTAssertNil(ScaleCatalog.parse(logicName: "Unknown Custom Scale"))
    }

    func testPitchClassParsingAndLabels() {
        XCTAssertEqual(PitchClass.parse("C"), .c)
        XCTAssertEqual(PitchClass.parse("C♯"), .cSharp)
        XCTAssertEqual(PitchClass.parse("Db"), .cSharp)
        XCTAssertEqual(PitchClass.parse("F#"), .fSharp)
        XCTAssertEqual(PitchClass.parse("B♭"), .aSharp)
        XCTAssertEqual(PitchClass.parse("Sol"), .g)
        XCTAssertEqual(PitchClass.parse("H"), .b)
        XCTAssertNil(PitchClass.parse("Off"))
        XCTAssertNil(PitchClass.parse("Aus"))
        XCTAssertNil(PitchClass.parse("Kapalı"))
        XCTAssertNil(PitchClass.parse(""))

        XCTAssertEqual(PitchClass.noteLabel(forMIDINote: 60), "C3")
        XCTAssertEqual(PitchClass.noteLabel(forMIDINote: 62), "D3")
        XCTAssertEqual(PitchClass.noteLabel(forMIDINote: 58), "A♯2")
        XCTAssertEqual(PitchClass.noteLabel(forMIDINote: 127), "G8")
    }

    func testUnknownScaleIDFallsBackToNaturalMinor() {
        XCTAssertEqual(ScaleCatalog.scale(id: "nonexistent_id").id, ScaleCatalog.naturalMinorID)
    }
}
