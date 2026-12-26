import AppKit
import MacKeyRollCore

/// High-frequency, click-through CoreGraphics renderer for scale highlights on top of Logic Pro's Piano Roll.
final class ScaleOverlayCanvasView: NSView {
    struct RenderState: Equatable {
        let metrics: PianoRollGridMetrics
        let root: PitchClass
        let scale: MusicalScale
        let settings: AppSettings
        let reduceTransparency: Bool
        let increaseContrast: Bool
    }

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }

    private var renderState: RenderState?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.isOpaque = false
        layer?.drawsAsynchronously = false
        layer?.contentsScale = NSScreen.main?.backingScaleFactor ?? 2.0
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(state: RenderState?) {
        if let backing = window?.backingScaleFactor, layer?.contentsScale != backing {
            layer?.contentsScale = backing
        }
        guard renderState != state else { return }
        renderState = state
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let state = renderState, let context = NSGraphicsContext.current?.cgContext else {
            return
        }

        let metrics = state.metrics
        let settings = state.settings
        let gridRect = metrics.localGridRect.toCGRect()
        guard gridRect.width > 1, gridRect.height > 1 else { return }

        let rows = metrics.visibleRows()
        guard !rows.isEmpty else { return }

        let baseAlpha = effectiveAlpha(
            intensity: settings.intensity,
            reduceTransparency: state.reduceTransparency
        )
        let inKeyNS = nsColor(settings.inKeyColor, alpha: baseAlpha)
        let rootRGB = settings.useDistinctRootColor ? settings.rootColor : settings.inKeyColor
        let rootFillAlpha = min(0.85, baseAlpha * (settings.highlightStyle == .dimOutOfScale ? 0.78 : 1.12))
        let rootNS = nsColor(rootRGB, alpha: rootFillAlpha)
        let blackKeyNS = nsColor(settings.blackKeyColor, alpha: baseAlpha)
        let dimAlpha = min(0.86, baseAlpha * (state.reduceTransparency ? 1.55 : 1.35))
        let dimNS = NSColor(srgbRed: 0.03, green: 0.03, blue: 0.04, alpha: dimAlpha)
        let rootEdgeAlpha = state.increaseContrast ? 1.0 : min(0.95, max(0.72, baseAlpha * 2.6))
        let rootEdgeNS = nsColor(rootRGB, alpha: rootEdgeAlpha)

        // Draw grid rows clipped to the viewport with optional MIDI note cutouts.
        context.saveGState()
        if settings.preserveMIDINotes {
            let cutouts = metrics.localNoteCutouts(maxCount: 300)
            if !cutouts.isEmpty {
                let clipPath = CGMutablePath()
                clipPath.addRect(gridRect)
                for cutout in cutouts {
                    let rect = cutout.toCGRect().insetBy(dx: -0.5, dy: -0.25)
                    let radius = min(2.5, rect.width * 0.5, rect.height * 0.5)
                    if radius < 0.5 {
                        clipPath.addRect(rect)
                    } else {
                        clipPath.addRoundedRect(in: rect, cornerWidth: radius, cornerHeight: radius)
                    }
                }
                context.addPath(clipPath)
                context.clip(using: .evenOdd)
            } else {
                context.clip(to: gridRect)
            }
        } else {
            context.clip(to: gridRect)
        }

        let contrastBorderAlpha: CGFloat = state.increaseContrast ? 0.42 : 0.14
        let rootBorderColor = nsColor(rootRGB, alpha: state.increaseContrast ? 0.85 : 0.35).cgColor

        for row in rows {
            let rowRect = CGRect(
                x: gridRect.minX,
                y: row.localY,
                width: gridRect.width,
                height: row.height
            )
            let isRoot = state.scale.isRoot(midiNote: row.midiNote, root: state.root)
            let isInScale = state.scale.contains(midiNote: row.midiNote, root: state.root)

            switch settings.highlightStyle {
            case .tintInScale:
                if isRoot && settings.useDistinctRootColor {
                    context.setFillColor(rootNS.cgColor)
                    context.fill(rowRect)
                } else if isInScale {
                    if row.isBlackKey && settings.useDistinctBlackKeyColor {
                        context.setFillColor(blackKeyNS.cgColor)
                    } else {
                        context.setFillColor(inKeyNS.cgColor)
                    }
                    context.fill(rowRect)
                }

            case .dimOutOfScale:
                if !isInScale {
                    context.setFillColor(dimNS.cgColor)
                    context.fill(rowRect)
                } else if isRoot && settings.useDistinctRootColor {
                    context.setFillColor(rootNS.cgColor)
                    context.fill(rowRect)
                }

            case .rootOnly:
                if isRoot {
                    context.setFillColor(rootNS.cgColor)
                    context.fill(rowRect)
                }
            }

            if state.increaseContrast && isInScale && row.height >= 6 {
                context.setStrokeColor(isRoot ? rootBorderColor : nsColor(settings.inKeyColor, alpha: contrastBorderAlpha).cgColor)
                context.setLineWidth(isRoot ? 1.0 : 0.5)
                context.stroke(rowRect.insetBy(dx: 0, dy: 0.25))
            }
        }

        // Crisp 3pt left-edge tonic indicator bar (stays visible outside note cutouts along the edge).
        context.restoreGState()

        if settings.showRootEdgeAccent {
            context.saveGState()
            context.clip(to: gridRect)
            context.setFillColor(rootEdgeNS.cgColor)
            let accentWidth: CGFloat = state.increaseContrast ? 4.0 : 3.0
            for row in rows where state.scale.isRoot(midiNote: row.midiNote, root: state.root) {
                let bar = CGRect(x: gridRect.minX, y: row.localY, width: accentWidth, height: row.height)
                context.fill(bar)
            }
            context.restoreGState()
        }

        // Optional right-edge keyboard strip dots aligned with each in-scale pitch row.
        if settings.showKeyboardStripMarkers,
           let keyboardRect = metrics.localKeyboardRect?.toCGRect(),
           keyboardRect.width >= 10 {
            context.saveGState()
            context.clip(to: keyboardRect)
            for row in rows where row.height >= 5.5 {
                let isRoot = state.scale.isRoot(midiNote: row.midiNote, root: state.root)
                let isInScale = state.scale.contains(midiNote: row.midiNote, root: state.root)

                if settings.highlightStyle == .rootOnly && !isRoot {
                    continue
                }
                guard isInScale else { continue }

                let diameter = min(isRoot ? 5.5 : 4.2, max(2.6, row.height - 2.4))
                let dotX = keyboardRect.maxX - diameter - 3.5
                let dotY = row.localY + (row.height - diameter) * 0.5
                let dotRect = CGRect(x: dotX, y: dotY, width: diameter, height: diameter)

                let dotColor: NSColor
                if isRoot {
                    dotColor = nsColor(rootRGB, alpha: 0.96)
                } else if row.isBlackKey && settings.useDistinctBlackKeyColor {
                    dotColor = nsColor(settings.blackKeyColor, alpha: 0.90)
                } else {
                    dotColor = nsColor(settings.inKeyColor, alpha: 0.88)
                }

                context.setFillColor(dotColor.cgColor)
                context.fillEllipse(in: dotRect)

                if state.increaseContrast || isRoot {
                    context.setStrokeColor(NSColor.black.withAlphaComponent(0.45).cgColor)
                    context.setLineWidth(0.6)
                    context.strokeEllipse(in: dotRect)
                }
            }
            context.restoreGState()
        }
    }

    private func effectiveAlpha(intensity: Double, reduceTransparency: Bool) -> CGFloat {
        let clamped = min(AppSettings.maxIntensity, max(AppSettings.minIntensity, intensity))
        if reduceTransparency {
            return CGFloat(min(0.82, clamped * 1.25 + 0.06))
        }
        return CGFloat(clamped)
    }

    private func nsColor(_ color: MacKeyRollCore.RGBColor, alpha: CGFloat) -> NSColor {
        NSColor(srgbRed: color.red, green: color.green, blue: color.blue, alpha: alpha)
    }
}

private extension Rect2D {
    func toCGRect() -> CGRect {
        CGRect(x: x, y: y, width: width, height: height)
    }
}
