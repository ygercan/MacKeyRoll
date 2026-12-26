import AppKit
import Combine
import MacKeyRollCore
import SwiftUI

/// Central `@MainActor` coordinator connecting settings, permissions, AX tracking, global shortcuts, updates, and the overlay window.
@MainActor
final class MacKeyRollCoordinator: ObservableObject {
    let settingsStore: AppSettingsStore
    let permissionService: AccessibilityPermissionService
    let launchAtLoginService: LaunchAtLoginService
    let updateChecker: GitHubUpdateChecker

    private let tracker = LogicPianoRollTracker()
    private let overlayManager = ScaleOverlayWindowManager()
    private let shortcutMonitor = GlobalShortcutMonitor()
    private let lifecycleObserver = SystemLifecycleObserver()

    @Published var settings: AppSettings {
        didSet {
            guard settings != oldValue else { return }
            let clean = settings.normalized()
            if clean != settings {
                settings = clean
                return
            }
            settingsStore.save(clean)
            handleSettingsChanged(oldValue: oldValue, newValue: clean)
        }
    }

    @Published private(set) var trackingState: PianoRollTrackingState = .noTargetDAWRunning
    @Published private(set) var resolvedScale: ResolvedScaleState
    @Published private(set) var lastDiagnosticsCopiedAt: Date?
    @Published private(set) var isRecordingShortcut = false

    private var lastKnownLogicScale: (root: PitchClass, scale: MusicalScale)?
    private var cancellables = Set<AnyCancellable>()
    private var hasStarted = false

    init(
        settingsStore: AppSettingsStore = AppSettingsStore(),
        permissionService: AccessibilityPermissionService? = nil,
        launchAtLoginService: LaunchAtLoginService? = nil,
        updateChecker: GitHubUpdateChecker? = nil
    ) {
        self.settingsStore = settingsStore
        self.permissionService = permissionService ?? AccessibilityPermissionService()
        self.launchAtLoginService = launchAtLoginService ?? LaunchAtLoginService()
        self.updateChecker = updateChecker ?? GitHubUpdateChecker()

        let loaded = settingsStore.load()
        self.settings = loaded
        self.resolvedScale = ScaleResolutionEngine.resolve(
            followLogic: loaded.followLogicScaleQuantize,
            detected: nil,
            manualRoot: loaded.manualRoot,
            manualScale: loaded.manualScale,
            dawName: "Logic Pro",
            lastKnownLogic: nil
        )
    }

    var currentVersionString: String {
        updateChecker.currentVersionString
    }

    var showsStalePermissionHint: Bool {
        !permissionService.isTrusted
    }

    var statusLabel: String {
        if !permissionService.isTrusted {
            return "Needs Permission"
        }
        if !settings.isEnabled {
            return "Paused"
        }
        switch trackingState {
        case .permissionRequired:
            return "Needs Permission"
        case .disabled:
            return "Paused"
        case .noTargetDAWRunning:
            return "Waiting for DAW"
        case .waitingForPianoRoll(let dawName, _):
            return "Open Piano Roll (\(dawName))"
        case .pausedCollapseMode:
            return "Paused · Collapse Mode"
        case .active:
            return "Active"
        }
    }

    var statusColor: Color {
        if !permissionService.isTrusted || !settings.isEnabled {
            return !permissionService.isTrusted ? .orange : .secondary
        }
        switch trackingState {
        case .active:
            return .green
        case .pausedCollapseMode:
            return .orange
        case .waitingForPianoRoll, .noTargetDAWRunning:
            return .secondary
        case .permissionRequired:
            return .orange
        case .disabled:
            return .secondary
        }
    }

    var isOverlayActive: Bool {
        if case .active = trackingState, settings.isEnabled, permissionService.isTrusted {
            return true
        }
        return false
    }

    func start() {
        guard !hasStarted else { return }
        hasStarted = true

        tracker.onStateChange = { [weak self] newState in
            Task { @MainActor in
                self?.applyTrackingState(newState)
            }
        }

        overlayManager.onOverlayWindowNumberChanged = { [weak self] windowNumber in
            self?.tracker.setOverlayWindowNumber(windowNumber)
        }

        lifecycleObserver.onShouldHideOverlay = { [weak self] in
            self?.overlayManager.hide()
        }
        lifecycleObserver.onScreenConfigurationChanged = { [weak self] in
            self?.overlayManager.forceReorderNextRender()
            self?.tracker.bumpResponsiveness()
        }
        lifecycleObserver.onTargetDAWActivityChanged = { [weak self] in
            self?.overlayManager.forceReorderNextRender()
            self?.tracker.bumpResponsiveness()
        }
        lifecycleObserver.start()

        permissionService.$isTrusted
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] trusted in
                self?.handlePermissionChanged(trusted: trusted)
            }
            .store(in: &cancellables)

        NSWorkspace.shared.notificationCenter
            .publisher(for: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.renderCurrentOverlay()
            }
            .store(in: &cancellables)

        configureShortcutMonitor()
        syncTrackerState()
        updateChecker.performAutomaticCheckIfNeeded(isEnabled: settings.automaticUpdateChecksEnabled)
    }

    func toggleOverlayEnabled() {
        settings.isEnabled.toggle()
    }

    func setRecordingShortcut(_ recording: Bool) {
        isRecordingShortcut = recording
        shortcutMonitor.setPaused(recording)
    }

    func resetAppearanceToDefaults() {
        var updated = settings
        updated.resetAppearanceToDefaults()
        settings = updated
    }

    func refreshPermissionStatus() {
        permissionService.refresh()
        launchAtLoginService.refresh()
    }

    func copyDiagnosticsSnapshot() {
        tracker.captureDiagnosticsDump { [weak self] dump in
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(dump, forType: .string)
            self?.lastDiagnosticsCopiedAt = Date()
        }
    }

    func emergencyCleanup() {
        tracker.stop()
        shortcutMonitor.stop()
        lifecycleObserver.stop()
        overlayManager.emergencyHide()
    }

    private func handlePermissionChanged(trusted: Bool) {
        if trusted {
            permissionService.stopPolling()
            configureShortcutMonitor()
        } else {
            overlayManager.hide()
            permissionService.startPolling()
        }
        syncTrackerState()
    }

    private func handleSettingsChanged(oldValue: AppSettings, newValue: AppSettings) {
        if oldValue.toggleShortcut != newValue.toggleShortcut || oldValue.toggleShortcutEnabled != newValue.toggleShortcutEnabled {
            configureShortcutMonitor()
        }

        if oldValue.isEnabled != newValue.isEnabled || oldValue.preserveMIDINotes != newValue.preserveMIDINotes {
            syncTrackerState()
        }

        if oldValue.followLogicScaleQuantize != newValue.followLogicScaleQuantize
            || oldValue.manualRoot != newValue.manualRoot
            || oldValue.manualScaleID != newValue.manualScaleID {
            recomputeResolvedScale()
        }

        if oldValue.automaticUpdateChecksEnabled == false && newValue.automaticUpdateChecksEnabled == true {
            updateChecker.performAutomaticCheckIfNeeded(isEnabled: true)
        }

        renderCurrentOverlay()
    }

    private func configureShortcutMonitor() {
        shortcutMonitor.stop()
        guard settings.toggleShortcutEnabled, settings.toggleShortcut.isValid else { return }
        shortcutMonitor.start(shortcut: settings.toggleShortcut) { [weak self] in
            Task { @MainActor in
                self?.toggleOverlayEnabled()
            }
        }
        shortcutMonitor.setPaused(isRecordingShortcut)
    }

    private func syncTrackerState() {
        let shouldRun = settings.isEnabled && permissionService.isTrusted
        tracker.setOptions(enabled: shouldRun, readMIDINotes: settings.preserveMIDINotes)
        if !shouldRun {
            overlayManager.hide()
            if !permissionService.isTrusted {
                trackingState = .permissionRequired
            } else {
                trackingState = .disabled
            }
        }
    }

    private func applyTrackingState(_ newState: PianoRollTrackingState) {
        trackingState = newState
        recomputeResolvedScale()
        renderCurrentOverlay()
    }

    private func recomputeResolvedScale() {
        let detected: DetectedLogicScale?
        let dawName: String

        switch trackingState {
        case .active(let frame):
            detected = frame.detectedScale
            dawName = frame.dawName
        case .pausedCollapseMode(let name, _, let scale):
            detected = scale
            dawName = name
        case .waitingForPianoRoll(let name, _):
            detected = nil
            dawName = name
        default:
            detected = nil
            dawName = "Logic Pro"
        }

        if let key = detected?.key, let scale = detected?.scale, detected?.isInspectorVisible == true {
            lastKnownLogicScale = (root: key, scale: scale)
        } else if let detected, detected.isInspectorVisible,
                  (detected.rawKeyText.map(PitchClass.isOffValue) == true
                    || detected.rawScaleText.map(PitchClass.isOffValue) == true) {
            lastKnownLogicScale = nil
        }

        resolvedScale = ScaleResolutionEngine.resolve(
            followLogic: settings.followLogicScaleQuantize,
            detected: detected,
            manualRoot: settings.manualRoot,
            manualScale: settings.manualScale,
            dawName: dawName,
            lastKnownLogic: lastKnownLogicScale
        )
    }

    private func renderCurrentOverlay() {
        guard settings.isEnabled, permissionService.isTrusted, case .active(let frame) = trackingState else {
            overlayManager.hide()
            return
        }
        overlayManager.render(
            frame: frame,
            root: resolvedScale.root,
            scale: resolvedScale.scale,
            settings: settings
        )
    }
}
