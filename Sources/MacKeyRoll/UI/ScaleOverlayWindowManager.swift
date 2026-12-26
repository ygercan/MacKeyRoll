import AppKit
import MacKeyRollCore

/// Manages the single borderless, transparent, click-through `NSWindow` aligned directly above Logic Pro's Piano Roll.
/// Uses `.normal` window level ordered `.above` the target DAW window so floating plugin windows (e.g. Serum) remain on top.
@MainActor
final class ScaleOverlayWindowManager {
    private var overlayWindow: NSWindow?
    private let canvasView = ScaleOverlayCanvasView(frame: .zero)

    private var isOverlayVisible = false
    private var lastFrameRect: NSRect = .zero
    private var lastTargetWindowNumber: Int = 0
    private var lastDAWFrontmost: Bool = false

    func render(
        frame: ActivePianoRollFrame,
        root: PitchClass,
        scale: MusicalScale,
        settings: AppSettings
    ) {
        let overlayAXRect = frame.metrics.overlayFrameRect
        guard !overlayAXRect.isEmpty else {
            hide()
            return
        }

        let primaryScreenHeight = Double(NSScreen.screens.first?.frame.height ?? 0)
        guard primaryScreenHeight > 0 else {
            hide()
            return
        }

        let cocoaRect = PianoRollGridMetrics.axRectToCocoa(
            axRect: overlayAXRect,
            primaryScreenHeight: primaryScreenHeight
        )
        let targetNSRect = NSRect(
            x: cocoaRect.x,
            y: cocoaRect.y,
            width: cocoaRect.width,
            height: cocoaRect.height
        )

        let window = ensureWindow(initialFrame: targetNSRect)
        let frameChanged = !rectsApproximatelyEqual(targetNSRect, lastFrameRect)
        if frameChanged {
            window.setFrame(targetNSRect, display: false)
            canvasView.frame = NSRect(origin: .zero, size: targetNSRect.size)
            lastFrameRect = targetNSRect
        }

        let reduceTransparency = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        let increaseContrast = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast

        canvasView.update(
            state: ScaleOverlayCanvasView.RenderState(
                metrics: frame.metrics,
                root: root,
                scale: scale,
                settings: settings,
                reduceTransparency: reduceTransparency,
                increaseContrast: increaseContrast
            )
        )

        let needsReorder = !isOverlayVisible
            || lastTargetWindowNumber != frame.targetWindowNumber
            || lastDAWFrontmost != frame.isDAWFrontmost

        if needsReorder {
            window.order(.above, relativeTo: frame.targetWindowNumber)
            isOverlayVisible = true
            lastTargetWindowNumber = frame.targetWindowNumber
            lastDAWFrontmost = frame.isDAWFrontmost
        }
    }

    func hide() {
        guard isOverlayVisible || overlayWindow?.isVisible == true else { return }
        overlayWindow?.orderOut(nil)
        canvasView.update(state: nil)
        isOverlayVisible = false
        lastTargetWindowNumber = 0
        lastDAWFrontmost = false
    }

    func emergencyHide() {
        overlayWindow?.orderOut(nil)
        canvasView.update(state: nil)
        overlayWindow = nil
        isOverlayVisible = false
        lastFrameRect = .zero
        lastTargetWindowNumber = 0
        lastDAWFrontmost = false
    }

    func forceReorderNextRender() {
        isOverlayVisible = false
    }

    private func ensureWindow(initialFrame: NSRect) -> NSWindow {
        if let overlayWindow {
            return overlayWindow
        }

        let window = NSWindow(
            contentRect: initialFrame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.title = "MacKeyRoll Overlay"
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.isReleasedWhenClosed = false
        window.hidesOnDeactivate = false
        window.level = .normal
        window.collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .transient,
            .ignoresCycle
        ]
        canvasView.frame = NSRect(origin: .zero, size: initialFrame.size)
        canvasView.autoresizingMask = [.width, .height]
        window.contentView = canvasView
        overlayWindow = window
        return window
    }

    private func rectsApproximatelyEqual(_ lhs: NSRect, _ rhs: NSRect) -> Bool {
        abs(lhs.origin.x - rhs.origin.x) < 0.25
            && abs(lhs.origin.y - rhs.origin.y) < 0.25
            && abs(lhs.size.width - rhs.size.width) < 0.25
            && abs(lhs.size.height - rhs.size.height) < 0.25
    }
}
