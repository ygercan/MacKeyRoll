import XCTest
@testable import MacKeyRollCore

final class ScaleResolutionEngineTests: XCTestCase {
    private let cMinor = ScaleCatalog.scale(id: ScaleCatalog.naturalMinorID)
    private let major = ScaleCatalog.scale(id: ScaleCatalog.majorID)
    private let dorian = ScaleCatalog.scale(id: "dorian")

    func testFollowLogicUsesDetectedScale() {
        let detected = DetectedLogicScale(
            key: .d,
            scale: dorian,
            rawKeyText: "D",
            rawScaleText: "Dorian",
            isInspectorVisible: true
        )
        let result = ScaleResolutionEngine.resolve(
            followLogic: true,
            detected: detected,
            manualRoot: .c,
            manualScale: cMinor,
            dawName: "Logic Pro"
        )
        XCTAssertEqual(result.root, .d)
        XCTAssertEqual(result.scale.id, "dorian")
        XCTAssertEqual(result.source, .followingLogic(dawName: "Logic Pro"))
    }

    func testScaleQuantizeOffFallsBackToManual() {
        let detected = DetectedLogicScale(
            key: nil,
            scale: nil,
            rawKeyText: "Off",
            rawScaleText: "Natural Minor (Aeolian)",
            isInspectorVisible: true
        )
        let result = ScaleResolutionEngine.resolve(
            followLogic: true,
            detected: detected,
            manualRoot: .fSharp,
            manualScale: major,
            dawName: "Logic Pro"
        )
        XCTAssertEqual(result.root, .fSharp)
        XCTAssertEqual(result.scale.id, major.id)
        XCTAssertEqual(result.source, .manualFallbackScaleQuantizeOff)
    }

    func testInspectorHiddenRetainsLastKnownOrFallsBack() {
        let retained = ScaleResolutionEngine.resolve(
            followLogic: true,
            detected: .inspectorHidden,
            manualRoot: .c,
            manualScale: cMinor,
            dawName: "Logic Pro",
            lastKnownLogic: (root: .g, scale: major)
        )
        XCTAssertEqual(retained.root, .g)
        XCTAssertEqual(retained.scale.id, major.id)
        XCTAssertEqual(retained.source, .followingLogic(dawName: "Logic Pro"))

        let fallback = ScaleResolutionEngine.resolve(
            followLogic: true,
            detected: .inspectorHidden,
            manualRoot: .a,
            manualScale: cMinor,
            dawName: "Logic Pro",
            lastKnownLogic: nil
        )
        XCTAssertEqual(fallback.root, .a)
        XCTAssertEqual(fallback.source, .manualFallbackInspectorHidden)
    }

    func testUnrecognizedScaleFallsBackWithLabel() {
        let detected = DetectedLogicScale(
            key: .e,
            scale: nil,
            rawKeyText: "E",
            rawScaleText: "Custom Maqam",
            isInspectorVisible: true
        )
        let result = ScaleResolutionEngine.resolve(
            followLogic: true,
            detected: detected,
            manualRoot: .c,
            manualScale: cMinor,
            dawName: "Logic Pro"
        )
        XCTAssertEqual(result.root, .c)
        XCTAssertEqual(result.source, .manualFallbackUnrecognizedScale("Custom Maqam"))
    }

    func testManualModeIgnoresLogicReading() {
        let detected = DetectedLogicScale(
            key: .d,
            scale: dorian,
            rawKeyText: "D",
            rawScaleText: "Dorian",
            isInspectorVisible: true
        )
        let result = ScaleResolutionEngine.resolve(
            followLogic: false,
            detected: detected,
            manualRoot: .b,
            manualScale: major,
            dawName: "Logic Pro"
        )
        XCTAssertEqual(result.root, .b)
        XCTAssertEqual(result.scale.id, major.id)
        XCTAssertEqual(result.source, .manual)
    }
}
