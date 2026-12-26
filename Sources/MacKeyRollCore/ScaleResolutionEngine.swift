import Foundation

/// Scale Quantize reading observed from Logic Pro / GarageBand's Piano Roll local inspector.
public struct DetectedLogicScale: Equatable, Sendable {
    public let key: PitchClass?
    public let scale: MusicalScale?
    public let rawKeyText: String?
    public let rawScaleText: String?
    public let isInspectorVisible: Bool

    public init(
        key: PitchClass?,
        scale: MusicalScale?,
        rawKeyText: String?,
        rawScaleText: String?,
        isInspectorVisible: Bool
    ) {
        self.key = key
        self.scale = scale
        self.rawKeyText = rawKeyText
        self.rawScaleText = rawScaleText
        self.isInspectorVisible = isInspectorVisible
    }

    public static let inspectorHidden = DetectedLogicScale(
        key: nil,
        scale: nil,
        rawKeyText: nil,
        rawScaleText: nil,
        isInspectorVisible: false
    )
}

/// Describes where the currently highlighted key and scale came from.
public enum ActiveScaleSource: Equatable, Sendable {
    case followingLogic(dawName: String)
    case manualFallbackScaleQuantizeOff
    case manualFallbackInspectorHidden
    case manualFallbackUnrecognizedScale(String)
    case manual

    public var badgeText: String {
        switch self {
        case let .followingLogic(dawName):
            return "From \(dawName)"
        case .manualFallbackScaleQuantizeOff:
            return "Fallback · Quantize Off"
        case .manualFallbackInspectorHidden:
            return "Fallback · Inspector Hidden"
        case .manualFallbackUnrecognizedScale:
            return "Fallback · Unknown Scale"
        case .manual:
            return "Manual"
        }
    }

    public var isFallback: Bool {
        switch self {
        case .manualFallbackScaleQuantizeOff,
             .manualFallbackInspectorHidden,
             .manualFallbackUnrecognizedScale:
            return true
        default:
            return false
        }
    }
}

/// Final resolved key, scale, and provenance displayed in the UI and rendered on the Piano Roll.
public struct ResolvedScaleState: Equatable, Sendable {
    public let root: PitchClass
    public let scale: MusicalScale
    public let source: ActiveScaleSource

    public init(root: PitchClass, scale: MusicalScale, source: ActiveScaleSource) {
        self.root = root
        self.scale = scale
        self.source = source
    }

    public var badgeText: String { source.badgeText }

    public var displayTitle: String {
        "\(root.sharpName) \(scale.name)"
    }
}

/// Pure resolver combining Logic Pro Scale Quantize readings with user manual settings and fallback rules.
public enum ScaleResolutionEngine {
    public static func resolve(
        followLogic: Bool,
        detected: DetectedLogicScale?,
        manualRoot: PitchClass,
        manualScale: MusicalScale,
        dawName: String,
        lastKnownLogic: (root: PitchClass, scale: MusicalScale)? = nil
    ) -> ResolvedScaleState {
        guard followLogic else {
            return ResolvedScaleState(root: manualRoot, scale: manualScale, source: .manual)
        }

        guard let detected, detected.isInspectorVisible else {
            if let lastKnownLogic {
                return ResolvedScaleState(
                    root: lastKnownLogic.root,
                    scale: lastKnownLogic.scale,
                    source: .followingLogic(dawName: dawName)
                )
            }
            return ResolvedScaleState(
                root: manualRoot,
                scale: manualScale,
                source: .manualFallbackInspectorHidden
            )
        }

        if let rawKey = detected.rawKeyText, PitchClass.isOffValue(rawKey) {
            return ResolvedScaleState(
                root: manualRoot,
                scale: manualScale,
                source: .manualFallbackScaleQuantizeOff
            )
        }

        if let rawScale = detected.rawScaleText, PitchClass.isOffValue(rawScale) {
            return ResolvedScaleState(
                root: manualRoot,
                scale: manualScale,
                source: .manualFallbackScaleQuantizeOff
            )
        }

        guard let key = detected.key else {
            return ResolvedScaleState(
                root: manualRoot,
                scale: manualScale,
                source: .manualFallbackScaleQuantizeOff
            )
        }

        guard let scale = detected.scale else {
            let label = detected.rawScaleText?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "Unknown"
            return ResolvedScaleState(
                root: manualRoot,
                scale: manualScale,
                source: .manualFallbackUnrecognizedScale(label)
            )
        }

        return ResolvedScaleState(
            root: key,
            scale: scale,
            source: .followingLogic(dawName: dawName)
        )
    }
}
