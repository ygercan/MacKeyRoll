import AppKit
import MacKeyRollCore

private final class NonActivatingOverlayWindow: NSWindow {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Manages the single borderless, transparent, click-through `NSWindow` aligned directly above Logic Pro's Piano Roll.
/// Uses `normal + 1` (level 1) while Logic Pro is frontmost and unobstructed so clicking MIDI notes never buries
/// the overlay, while staying strictly below floating plugin windows (e.g. Serum at level 3), menus, and popovers.
@MainActor
final class ScaleOverlayWindowManager {
    private static let elevatedNormalLevel = NSWindow.Level(rawValue: NSWindow.Level.normal.rawValue + 1)

    var onOverlayWindowNumberChanged: ((Int) -> Void)?

    private var overlayWindow: NonActivatingOverlayWindow?
    private let canvasView = ScaleOverlayCanvasView(frame: .zero)

    private var isOverlayVisible = false
    private var currentLayerMode: OverlayWindowLayerMode?
    private var lastFrameRect: NSRect = .zero
    private var lastTargetWindowNumber: Int = 0
    private var lastDAWFrontmost: Bool = false
    private var reportedWindowNumber: Int = 0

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

        let desiredMode = OverlayPlacementPolicy.layerMode(
            isDAWFrontmost: frame.isDAWFrontmost,
            hasOccludingNormalWindow: frame.hasOccludingNormalWindow
        )

        switch desiredMode {
        case .elevatedAboveNormal:
            if currentLayerMode != .elevatedAboveNormal || !isOverlayVisible {
                window.level = Self.elevatedNormalLevel
                window.orderFrontRegardless()
                currentLayerMode = .elevatedAboveNormal
                isOverlayVisible = true
            }
        case .normalRelativeToTarget:
            if currentLayerMode != .normalRelativeToTarget {
                window.level = .normal
                currentLayerMode = .normalRelativeToTarget
            }
            if !isOverlayVisible
                || lastTargetWindowNumber != frame.targetWindowNumber
                || !frame.isOverlayAboveTarget
                || lastDAWFrontmost != frame.isDAWFrontmost {
                window.order(.above, relativeTo: frame.targetWindowNumber)
                isOverlayVisible = true
            }
        }

        lastTargetWindowNumber = frame.targetWindowNumber
        lastDAWFrontmost = frame.isDAWFrontmost
        reportWindowNumberIfChanged(window.windowNumber)
    }

    func hide() {
        guard isOverlayVisible || overlayWindow?.isVisible == true else { return }
        overlayWindow?.orderOut(nil)
        canvasView.update(state: nil)
        isOverlayVisible = false
        currentLayerMode = nil
        lastTargetWindowNumber = 0
        lastDAWFrontmost = false
        reportWindowNumberIfChanged(0)
    }

    func emergencyHide() {
        overlayWindow?.orderOut(nil)
        canvasView.update(state: nil)
        overlayWindow = nil
        isOverlayVisible = false
        currentLayerMode = nil
        lastFrameRect = .zero
        lastTargetWindowNumber = 0
        lastDAWFrontmost = false
        reportWindowNumberIfChanged(0)
    }

    func forceReorderNextRender() {
        isOverlayVisible = false
    }

    private func reportWindowNumberIfChanged(_ newNumber: Int) {
        guard newNumber != reportedWindowNumber else { return }
        reportedWindowNumber = newNumber
        onOverlayWindowNumberChanged?(newNumber)
    }

    private func ensureWindow(initialFrame: NSRect) -> NonActivatingOverlayWindow {
        if let overlayWindow {
            return overlayWindow
        }

        let window = NonActivatingOverlayWindow(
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
        window.animationBehavior = .none
        window.isExcludedFromWindowsMenu = true
        window.level = Self.elevatedNormalLevel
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
