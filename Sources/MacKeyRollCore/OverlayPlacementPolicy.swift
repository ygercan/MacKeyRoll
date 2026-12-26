import Foundation

/// Window layering mode for MacKeyRoll's click-through overlay relative to Logic Pro.
public enum OverlayWindowLayerMode: Equatable, Sendable {
    /// Placed at `normal + 1` (level 1): strictly above Logic Pro's main window (level 0)
    /// so clicking/dragging notes never buries the overlay, while remaining below floating
    /// plugin windows (e.g. Serum at level 3), menus, and popovers.
    case elevatedAboveNormal

    /// Placed at `.normal` (level 0) ordered immediately `.above` the target DAW window
    /// when another app/normal window overlaps or Logic Pro is not frontmost.
    case normalRelativeToTarget
}

/// Pure policy determining how to layer the overlay window without hiding floating plugins or other apps.
public enum OverlayPlacementPolicy {
    public static func layerMode(
        isDAWFrontmost: Bool,
        hasOccludingNormalWindow: Bool
    ) -> OverlayWindowLayerMode {
        if isDAWFrontmost && !hasOccludingNormalWindow {
            return .elevatedAboveNormal
        }
        return .normalRelativeToTarget
    }
}
