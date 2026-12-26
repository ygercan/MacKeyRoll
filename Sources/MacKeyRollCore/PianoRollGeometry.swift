import Foundation

/// Framework-independent 2D rectangle in Accessibility top-left screen coordinates (`+Y` down).
public struct Rect2D: Equatable, Hashable, Codable, Sendable {
    public let x: Double
    public let y: Double
    public let width: Double
    public let height: Double

    public static let zero = Rect2D(x: 0, y: 0, width: 0, height: 0)

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = max(0, width)
        self.height = max(0, height)
    }

    public var minX: Double { x }
    public var maxX: Double { x + width }
    public var minY: Double { y }
    public var maxY: Double { y + height }
    public var isEmpty: Bool { width <= 0.0 || height <= 0.0 }

    public func intersection(_ other: Rect2D) -> Rect2D? {
        let left = max(minX, other.minX)
        let top = max(minY, other.minY)
        let right = min(maxX, other.maxX)
        let bottom = min(maxY, other.maxY)
        guard right > left, bottom > top else { return nil }
        return Rect2D(x: left, y: top, width: right - left, height: bottom - top)
    }

    public func union(_ other: Rect2D) -> Rect2D {
        guard !isEmpty else { return other }
        guard !other.isEmpty else { return self }
        let left = min(minX, other.minX)
        let top = min(minY, other.minY)
        let right = max(maxX, other.maxX)
        let bottom = max(maxY, other.maxY)
        return Rect2D(x: left, y: top, width: right - left, height: bottom - top)
    }

    public func insetBy(dx: Double, dy: Double) -> Rect2D {
        Rect2D(
            x: x + dx,
            y: y + dy,
            width: max(0, width - dx * 2),
            height: max(0, height - dy * 2)
        )
    }

    public func translated(dx: Double, dy: Double) -> Rect2D {
        Rect2D(x: x + dx, y: y + dy, width: width, height: height)
    }
}

/// One visible MIDI pitch row clipped to the overlay viewport in local top-left coordinates.
public struct VisibleRowSlice: Equatable, Sendable {
    public let midiNote: Int
    public let pitchClass: PitchClass
    public let localY: Double
    public let height: Double
    public let isBlackKey: Bool

    public init(midiNote: Int, pitchClass: PitchClass, localY: Double, height: Double, isBlackKey: Bool) {
        self.midiNote = midiNote
        self.pitchClass = pitchClass
        self.localY = localY
        self.height = height
        self.isBlackKey = isBlackKey
    }
}

/// Exact Piano Roll geometry read from Logic Pro / GarageBand Accessibility frames.
///
/// Verified against Logic Pro 13.0.1 (`com.apple.mobilelogic`) AX dump:
/// - `AXLayoutArea` height spans all 128 MIDI notes (`G8 = 127` at top, `C-2 = 0` at bottom).
/// - `rowHeight = layoutCanvasRect.height / 128.0` (e.g. `2048 / 128 = 16.0 pt`).
/// - `rowTopScreenY(midi) = layoutCanvasRect.minY + Double(127 - midi) * rowHeight`.
public struct PianoRollGridMetrics: Equatable, Sendable {
    public static let totalMIDINotes = 128

    /// Visible grid viewport rect in AX top-left screen coordinates (scrollbars already trimmed).
    public let viewportRect: Rect2D

    /// Full 128-note `AXLayoutArea` canvas rect in AX top-left screen coordinates.
    public let layoutCanvasRect: Rect2D

    /// Optional left piano keyboard strip `AXScrollArea` rect in AX top-left screen coordinates.
    public let keyboardStripRect: Rect2D?

    /// Visible MIDI note `AXLayoutItem` rects in AX top-left screen coordinates.
    public let midiNoteRects: [Rect2D]

    public init(
        viewportRect: Rect2D,
        layoutCanvasRect: Rect2D,
        keyboardStripRect: Rect2D? = nil,
        midiNoteRects: [Rect2D] = []
    ) {
        self.viewportRect = viewportRect
        self.layoutCanvasRect = layoutCanvasRect
        self.keyboardStripRect = keyboardStripRect
        self.midiNoteRects = midiNoteRects
    }

    /// Exact height of one semitone row in screen points.
    public var rowHeight: Double {
        guard layoutCanvasRect.height > 0 else { return 0 }
        return layoutCanvasRect.height / Double(Self.totalMIDINotes)
    }

    /// Combined overlay window frame covering the grid viewport (and optional keyboard strip).
    public var overlayFrameRect: Rect2D {
        guard let keyboardStripRect, !keyboardStripRect.isEmpty else {
            return viewportRect
        }
        return viewportRect.union(keyboardStripRect)
    }

    /// Grid viewport rect relative to `overlayFrameRect`.
    public var localGridRect: Rect2D {
        let origin = overlayFrameRect
        return viewportRect.translated(dx: -origin.x, dy: -origin.y)
    }

    /// Keyboard strip rect relative to `overlayFrameRect`, if present.
    public var localKeyboardRect: Rect2D? {
        guard let keyboardStripRect, !keyboardStripRect.isEmpty else { return nil }
        let origin = overlayFrameRect
        return keyboardStripRect.translated(dx: -origin.x, dy: -origin.y)
    }

    /// Computes the screen-space AX row rect for a MIDI note (`0...127`).
    public func screenRowRect(forMIDI midi: Int) -> Rect2D {
        let clampedMIDI = min(127, max(0, midi))
        let h = rowHeight
        let topY = layoutCanvasRect.minY + Double(127 - clampedMIDI) * h
        return Rect2D(
            x: viewportRect.minX,
            y: topY,
            width: viewportRect.width,
            height: h
        )
    }

    /// Returns only the MIDI rows (`0...127`) intersecting `viewportRect`, clipped in `overlayFrameRect`-local coordinates.
    public func visibleRows() -> [VisibleRowSlice] {
        let h = rowHeight
        guard h > 0.5, !viewportRect.isEmpty else { return [] }

        let originY = overlayFrameRect.minY
        let clipTop = viewportRect.minY
        let clipBottom = viewportRect.maxY

        // Solve layoutCanvasRect.minY + (127 - midi) * h in [clipTop, clipBottom]
        let topIndex = Int(floor((clipTop - layoutCanvasRect.minY) / h))
        let bottomIndex = Int(ceil((clipBottom - layoutCanvasRect.minY) / h))

        let highestMIDI = min(127, max(0, 127 - topIndex))
        let lowestMIDI = min(127, max(0, 127 - bottomIndex))
        guard highestMIDI >= lowestMIDI else { return [] }

        var rows: [VisibleRowSlice] = []
        rows.reserveCapacity(highestMIDI - lowestMIDI + 1)

        for midi in stride(from: highestMIDI, through: lowestMIDI, by: -1) {
            let rawTop = layoutCanvasRect.minY + Double(127 - midi) * h
            let rawBottom = rawTop + h
            let clampedTop = max(rawTop, clipTop)
            let clampedBottom = min(rawBottom, clipBottom)
            let sliceHeight = clampedBottom - clampedTop
            guard sliceHeight > 0.1 else { continue }

            let pc = PitchClass.fromMIDINote(midi)
            rows.append(
                VisibleRowSlice(
                    midiNote: midi,
                    pitchClass: pc,
                    localY: clampedTop - originY,
                    height: sliceHeight,
                    isBlackKey: pc.isBlackKey
                )
            )
        }
        return rows
    }

    /// Converts visible MIDI note rects into `overlayFrameRect`-local cutouts clipped to `viewportRect`.
    public func localNoteCutouts(maxCount: Int = 300) -> [Rect2D] {
        guard !midiNoteRects.isEmpty, !viewportRect.isEmpty else { return [] }
        let origin = overlayFrameRect
        let h = rowHeight
        let maxNoteHeight = h > 0 ? max(h * 1.6, 4.0) : Double.greatestFiniteMagnitude
        var result: [Rect2D] = []
        result.reserveCapacity(min(midiNoteRects.count, maxCount))

        for noteRect in midiNoteRects {
            if result.count >= maxCount { break }
            guard noteRect.height <= maxNoteHeight else { continue }
            guard let clipped = noteRect.intersection(viewportRect) else { continue }
            guard clipped.width >= 1.0, clipped.height >= 1.0 else { continue }
            result.append(clipped.translated(dx: -origin.x, dy: -origin.y))
        }
        return result
    }

    /// Trims visible scrollbar tracks from the right/bottom edges of a scroll area frame.
    public static func effectiveViewportRect(
        scrollArea: Rect2D,
        verticalScrollBar: Rect2D?,
        verticalScrollBarHidden: Bool,
        horizontalScrollBar: Rect2D?,
        horizontalScrollBarHidden: Bool
    ) -> Rect2D {
        var right = scrollArea.maxX
        var bottom = scrollArea.maxY

        if !verticalScrollBarHidden, let vBar = verticalScrollBar, !vBar.isEmpty, vBar.width < 40 {
            if vBar.minX > scrollArea.minX && vBar.minX < right {
                right = vBar.minX
            }
        }

        if !horizontalScrollBarHidden, let hBar = horizontalScrollBar, !hBar.isEmpty, hBar.height < 40 {
            if hBar.minY > scrollArea.minY && hBar.minY < bottom {
                bottom = hBar.minY
            }
        }

        return Rect2D(
            x: scrollArea.minX,
            y: scrollArea.minY,
            width: max(0, right - scrollArea.minX),
            height: max(0, bottom - scrollArea.minY)
        )
    }

    /// Converts an AX top-left screen rect into Cocoa bottom-left screen coordinates.
    public static func axRectToCocoa(axRect: Rect2D, primaryScreenHeight: Double) -> Rect2D {
        Rect2D(
            x: axRect.x,
            y: primaryScreenHeight - axRect.y - axRect.height,
            width: axRect.width,
            height: axRect.height
        )
    }
}
