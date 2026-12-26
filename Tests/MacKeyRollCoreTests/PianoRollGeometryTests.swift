import XCTest
@testable import MacKeyRollCore

final class PianoRollGeometryTests: XCTestCase {
    // Ground-truth frames from Logic Pro 13.0.1 (com.apple.mobilelogic) AX dump.
    private let scrollArea = Rect2D(x: 566, y: 343, width: 874, height: 492)
    private let vBar = Rect2D(x: 1422, y: 342, width: 19, height: 486)
    private let hBar = Rect2D(x: 565, y: 817, width: 868, height: 19)
    private let keyboard = Rect2D(x: 528, y: 343, width: 38, height: 492)
    private let canvas = Rect2D(x: -561, y: -585, width: 19028, height: 2048)

    func testExactRowAlignmentAgainstLogicPro13Dump() {
        let metrics = PianoRollGridMetrics(
            viewportRect: scrollArea,
            layoutCanvasRect: canvas,
            keyboardStripRect: keyboard
        )

        XCTAssertEqual(metrics.rowHeight, 16.0, accuracy: 0.001)
        XCTAssertEqual(metrics.screenRowRect(forMIDI: 127).minY, -585.0, accuracy: 0.001) // G8
        XCTAssertEqual(metrics.screenRowRect(forMIDI: 62).minY, 455.0, accuracy: 0.001)   // D3
        XCTAssertEqual(metrics.screenRowRect(forMIDI: 60).minY, 487.0, accuracy: 0.001)   // C3
        XCTAssertEqual(metrics.screenRowRect(forMIDI: 58).minY, 519.0, accuracy: 0.001)   // A#2
        XCTAssertEqual(metrics.screenRowRect(forMIDI: 0).maxY, 1463.0, accuracy: 0.001)   // C-2 bottom
    }

    func testScrollbarTrimmingWhenVisibleVsHidden() {
        let trimmed = PianoRollGridMetrics.effectiveViewportRect(
            scrollArea: scrollArea,
            verticalScrollBar: vBar,
            verticalScrollBarHidden: false,
            horizontalScrollBar: hBar,
            horizontalScrollBarHidden: false
        )
        XCTAssertEqual(trimmed, Rect2D(x: 566, y: 343, width: 856, height: 474))

        let untrimmed = PianoRollGridMetrics.effectiveViewportRect(
            scrollArea: scrollArea,
            verticalScrollBar: vBar,
            verticalScrollBarHidden: true,
            horizontalScrollBar: hBar,
            horizontalScrollBarHidden: true
        )
        XCTAssertEqual(untrimmed, scrollArea)
    }

    func testOverlayUnionAndLocalCoordinateOffsets() {
        let metrics = PianoRollGridMetrics(
            viewportRect: scrollArea,
            layoutCanvasRect: canvas,
            keyboardStripRect: keyboard
        )

        XCTAssertEqual(metrics.overlayFrameRect, Rect2D(x: 528, y: 343, width: 912, height: 492))
        XCTAssertEqual(metrics.localGridRect, Rect2D(x: 38, y: 0, width: 874, height: 492))
        XCTAssertEqual(metrics.localKeyboardRect, Rect2D(x: 0, y: 0, width: 38, height: 492))
    }

    func testVisibleRowsAreClampedToViewport() {
        let metrics = PianoRollGridMetrics(viewportRect: scrollArea, layoutCanvasRect: canvas, keyboardStripRect: keyboard)
        let rows = metrics.visibleRows()

        XCTAssertFalse(rows.isEmpty)
        XCTAssertGreaterThanOrEqual(rows.first!.localY, 0.0)
        XCTAssertLessThanOrEqual(rows.last!.localY + rows.last!.height, scrollArea.height + 0.001)

        // Ensure real MIDI notes from dump are present inside visible slice.
        XCTAssertTrue(rows.contains(where: { $0.midiNote == 62 }))
        XCTAssertTrue(rows.contains(where: { $0.midiNote == 60 }))
        XCTAssertTrue(rows.contains(where: { $0.midiNote == 58 }))
    }

    func testNoteCutoutsClipAndRespectCap() {
        var notes: [Rect2D] = [
            Rect2D(x: 621, y: 519, width: 512, height: 16), // visible A#2
            Rect2D(x: 200, y: 519, width: 100, height: 16), // offscreen left
            Rect2D(x: 1300, y: 487, width: 300, height: 16) // partially clipped right
        ]
        for i in 0..<320 {
            notes.append(Rect2D(x: 600 + Double(i % 10), y: 487, width: 20, height: 16))
        }

        let metrics = PianoRollGridMetrics(
            viewportRect: scrollArea,
            layoutCanvasRect: canvas,
            keyboardStripRect: keyboard,
            midiNoteRects: notes
        )

        let cutouts = metrics.localNoteCutouts(maxCount: 300)
        XCTAssertEqual(cutouts.count, 300)
        // First note: x=621 - overlayOriginX(528) = 93, y=519 - 343 = 176
        XCTAssertEqual(cutouts[0], Rect2D(x: 93, y: 176, width: 512, height: 16))
        // Second visible note (clipped right to viewport maxX 1440): width = 140
        XCTAssertEqual(cutouts[1], Rect2D(x: 772, y: 144, width: 140, height: 16))
    }

    func testAXToCocoaConversion() {
        let overlay = Rect2D(x: 528, y: 343, width: 912, height: 492)
        let cocoa = PianoRollGridMetrics.axRectToCocoa(axRect: overlay, primaryScreenHeight: 900)
        XCTAssertEqual(cocoa, Rect2D(x: 528, y: 65, width: 912, height: 492))
    }
}
