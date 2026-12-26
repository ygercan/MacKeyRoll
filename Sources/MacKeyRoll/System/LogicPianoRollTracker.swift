import AppKit
import ApplicationServices
import CoreGraphics
import Foundation
import MacKeyRollCore

/// Supported DAW bundle identifiers.
enum SupportedDAW: String, CaseIterable, Sendable {
    case logicPro = "com.apple.logic10"
    case logicProCreatorStudio = "com.apple.mobilelogic"
    case garageBand = "com.apple.garageband10"

    static let bundleIDs: Set<String> = Set(allCases.map(\.rawValue))

    var displayName: String {
        switch self {
        case .logicPro: return "Logic Pro"
        case .logicProCreatorStudio: return "Logic Pro"
        case .garageBand: return "GarageBand"
        }
    }

    var detailedName: String {
        switch self {
        case .logicPro: return "Logic Pro"
        case .logicProCreatorStudio: return "Logic Pro (Creator Studio)"
        case .garageBand: return "GarageBand"
        }
    }
}

/// Complete tracking snapshot emitted to the coordinator for overlay placement and rendering.
struct ActivePianoRollFrame: Equatable, Sendable {
    let daw: SupportedDAW
    let dawName: String
    let dawVersion: String
    let targetPID: pid_t
    let targetWindowNumber: Int
    let isDAWFrontmost: Bool
    let hasOccludingNormalWindow: Bool
    let isOverlayAboveTarget: Bool
    let metrics: PianoRollGridMetrics
    let detectedScale: DetectedLogicScale?
    let windowTitle: String
}

/// High-level state of the live Piano Roll tracker.
enum PianoRollTrackingState: Equatable, Sendable {
    case permissionRequired
    case disabled
    case noTargetDAWRunning
    case waitingForPianoRoll(dawName: String, dawVersion: String)
    case pausedCollapseMode(dawName: String, dawVersion: String, detectedScale: DetectedLogicScale?)
    case active(ActivePianoRollFrame)
}

/// Tracks Logic Pro, Logic Pro Creator Studio, and GarageBand's Piano Roll geometry and Scale Quantize state
/// via macOS Accessibility without modifying any project files or sending any network traffic.
final class LogicPianoRollTracker {
    var onStateChange: ((PianoRollTrackingState) -> Void)?

    private let queue = DispatchQueue(label: "com.ygercan.mackeyroll.ax-tracker", qos: .userInteractive)
    private var timer: DispatchSourceTimer?

    private var isTrackingActive = false
    private var readMIDINotes = true
    private var overlayWindowNumber: Int = 0

    // Cached AX state strictly accessed on `queue`
    private var cachedPID: pid_t = 0
    private var cachedDAW: SupportedDAW?
    private var cachedDAWVersion = "?"
    private var cachedElements: CachedPianoRollElements?
    private var lastDiscoveryTime: CFAbsoluteTime = 0
    private var lastNoteReadTime: CFAbsoluteTime = 0
    private var lastScaleReadTime: CFAbsoluteTime = 0
    private var lastNoteRects: [Rect2D] = []
    private var lastDetectedScale: DetectedLogicScale?
    private var lastGeometrySignature: GeometrySignature?
    private var highFrequencyUntil: CFAbsoluteTime = 0
    private var currentIntervalMs: Int = 0
    private var lastPublishedState: PianoRollTrackingState?

    // Main-runloop AXObserver state
    private var axObserver: AXObserver?
    private var observedPID: pid_t = 0

    private struct GeometrySignature: Equatable {
        let viewport: Rect2D
        let canvas: Rect2D
        let keyboard: Rect2D?
        let windowNumber: Int
    }

    private struct CachedPianoRollElements {
        let window: AXUIElement
        let windowTitle: String
        let windowFrame: Rect2D
        let viewportScrollArea: AXUIElement
        let layoutArea: AXUIElement
        let keyboardScrollArea: AXUIElement?
        let verticalScrollBar: AXUIElement?
        let horizontalScrollBar: AXUIElement?
        let collapseModeToggle: AXUIElement?
        let keyPopUp: AXUIElement?
        let scalePopUp: AXUIElement?
        let scaleGroupPresent: Bool
    }

    private struct CGWindowEntry {
        let windowID: Int
        let bounds: Rect2D
        let zIndex: Int
    }

    private struct NormalWindowEntry {
        let windowID: Int
        let ownerPID: pid_t
        let bounds: Rect2D
        let zIndex: Int
    }

    private struct WindowSnapshot {
        let dawWindows: [CGWindowEntry]
        let allNormalWindows: [NormalWindowEntry]
        let overlayZIndex: Int?
    }

    private static let pianoRollKeywords = [
        "piano roll", "piyano", "klavier", "ピアノロール", "피아노 롤", "钢琴卷帘", "pianoroll"
    ]
    private static let keyboardKeywords = [
        "keyboard", "klavye", "tastatur", "clavier", "キーボード", "키보드", "键盘"
    ]
    private static let scaleQuantizeKeywords = [
        "scale quantize", "gam nicemleme", "tonleiter-quantisierung", "quantification de gamme",
        "cuantización de escala", "スケールクオンタイズ", "스케일 퀀타이즈", "音阶量化"
    ]
    private static let collapseModeKeywords = [
        "collapse mode", "daraltma", "reduzierter modus", "mode réduit", "modo contraer",
        "コラプスモード", "축소 모드", "折叠模式"
    ]
    private static let skipContainerKeywords = [
        "tracks contents", "tracks header", "mixer", "mikser", "library", "kütüphane",
        "loop browser", "smart controls", "control bar"
    ]

    deinit {
        stop()
    }

    func setOptions(enabled: Bool, readMIDINotes: Bool) {
        queue.async { [weak self] in
            guard let self else { return }
            self.readMIDINotes = readMIDINotes
            if !readMIDINotes {
                self.lastNoteRects = []
            }
            if enabled {
                if !self.isTrackingActive {
                    self.isTrackingActive = true
                    self.highFrequencyUntil = CFAbsoluteTimeGetCurrent() + 0.8
                    self.scheduleTimer(intervalMs: 16)
                } else {
                    self.highFrequencyUntil = CFAbsoluteTimeGetCurrent() + 0.5
                    self.performPoll()
                }
            } else {
                self.stopInternal()
                self.publish(.disabled)
            }
        }
    }

    func setOverlayWindowNumber(_ windowNumber: Int) {
        queue.async { [weak self] in
            self?.overlayWindowNumber = windowNumber
        }
    }

    func bumpResponsiveness() {
        queue.async { [weak self] in
            guard let self, self.isTrackingActive else { return }
            self.highFrequencyUntil = CFAbsoluteTimeGetCurrent() + 0.8
            self.lastDiscoveryTime = 0
            self.scheduleTimer(intervalMs: 16)
            self.performPoll()
        }
    }

    func stop() {
        queue.sync {
            stopInternal()
        }
    }

    private func stopInternal() {
        isTrackingActive = false
        timer?.cancel()
        timer = nil
        currentIntervalMs = 0
        cachedElements = nil
        cachedPID = 0
        cachedDAW = nil
        lastPublishedState = nil
        DispatchQueue.main.async { [weak self] in
            self?.detachAXObserver()
        }
    }

    private func scheduleTimer(intervalMs: Int) {
        guard isTrackingActive else { return }
        if timer != nil && currentIntervalMs == intervalMs {
            return
        }
        timer?.cancel()
        currentIntervalMs = intervalMs

        let source = DispatchSource.makeTimerSource(queue: queue)
        source.schedule(
            deadline: .now() + .milliseconds(intervalMs),
            repeating: .milliseconds(intervalMs),
            leeway: .milliseconds(max(2, intervalMs / 5))
        )
        source.setEventHandler { [weak self] in
            self?.performPoll()
        }
        source.resume()
        timer = source
    }

    private func publish(_ state: PianoRollTrackingState) {
        guard state != lastPublishedState else { return }
        lastPublishedState = state
        DispatchQueue.main.async { [weak self] in
            self?.onStateChange?(state)
        }
    }

    // MARK: - Core Poll Loop

    private func performPoll() {
        guard isTrackingActive else { return }

        guard AXIsProcessTrusted() else {
            cachedElements = nil
            publish(.permissionRequired)
            scheduleTimer(intervalMs: 500)
            return
        }

        guard let targetApp = pickTargetDAW() else {
            if cachedPID != 0 {
                cachedPID = 0
                cachedDAW = nil
                cachedElements = nil
                lastDetectedScale = nil
                lastNoteRects = []
                DispatchQueue.main.async { [weak self] in
                    self?.detachAXObserver()
                }
            }
            publish(.noTargetDAWRunning)
            scheduleTimer(intervalMs: 750)
            return
        }

        let pid = targetApp.app.processIdentifier
        let now = CFAbsoluteTimeGetCurrent()
        let isFrontmost = NSWorkspace.shared.frontmostApplication?.processIdentifier == pid

        if pid != cachedPID {
            cachedPID = pid
            cachedDAW = targetApp.daw
            cachedDAWVersion = Self.readBundleVersion(for: targetApp.app)
            cachedElements = nil
            lastDetectedScale = nil
            lastNoteRects = []
            lastDiscoveryTime = 0
            highFrequencyUntil = now + 1.0
            DispatchQueue.main.async { [weak self] in
                self?.attachAXObserver(for: pid)
            }
        }

        let snapshot = Self.onScreenWindowSnapshot(for: pid, overlayWindowNumber: overlayWindowNumber)
        let cgWindows = snapshot.dawWindows
        if cgWindows.isEmpty {
            publish(.waitingForPianoRoll(dawName: targetApp.daw.displayName, dawVersion: cachedDAWVersion))
            scheduleTimer(intervalMs: isFrontmost ? 250 : 500)
            return
        }

        // Rediscover hierarchy if cache missing, stale, or periodically every 1.2s.
        let needsDiscovery = cachedElements == nil || (now - lastDiscoveryTime) >= 1.2
        if needsDiscovery {
            lastDiscoveryTime = now
            let discovered = discoverPianoRoll(pid: pid, cgWindows: cgWindows)
            if discovered == nil {
                cachedElements = nil
            } else {
                cachedElements = discovered
            }
        }

        guard let elements = cachedElements else {
            publish(.waitingForPianoRoll(dawName: targetApp.daw.displayName, dawVersion: cachedDAWVersion))
            scheduleTimer(intervalMs: isFrontmost ? 220 : 500)
            return
        }

        // Validate cached window & layout area frames are still alive.
        guard let windowFrame = Self.readFrame(elements.window),
              let scrollFrame = Self.readFrame(elements.viewportScrollArea),
              let layoutFrame = Self.readFrame(elements.layoutArea),
              layoutFrame.height >= 256,
              scrollFrame.width >= 40,
              scrollFrame.height >= 40
        else {
            cachedElements = nil
            lastDiscoveryTime = 0
            publish(.waitingForPianoRoll(dawName: targetApp.daw.displayName, dawVersion: cachedDAWVersion))
            scheduleTimer(intervalMs: 120)
            return
        }

        // Read Collapse Mode status.
        if let collapseToggle = elements.collapseModeToggle,
           Self.readBoolValue(collapseToggle) == true {
            let scale = readScaleState(from: elements, now: now, force: false)
            publish(.pausedCollapseMode(
                dawName: targetApp.daw.displayName,
                dawVersion: cachedDAWVersion,
                detectedScale: scale
            ))
            scheduleTimer(intervalMs: isFrontmost ? 150 : 400)
            return
        }

        // Match AXWindow to its exact CGWindowID for precise Z-ordering.
        guard let matchedCG = Self.matchCGWindow(for: windowFrame, in: cgWindows) else {
            publish(.waitingForPianoRoll(dawName: targetApp.daw.displayName, dawVersion: cachedDAWVersion))
            scheduleTimer(intervalMs: 300)
            return
        }

        let vBarFrame = elements.verticalScrollBar.flatMap { Self.readFrame($0) }
        let vBarHidden = elements.verticalScrollBar.map { Self.readBoolAttr($0, "AXHidden") } ?? true
        let hBarFrame = elements.horizontalScrollBar.flatMap { Self.readFrame($0) }
        let hBarHidden = elements.horizontalScrollBar.map { Self.readBoolAttr($0, "AXHidden") } ?? true

        let viewportRect = PianoRollGridMetrics.effectiveViewportRect(
            scrollArea: scrollFrame,
            verticalScrollBar: vBarFrame,
            verticalScrollBarHidden: vBarHidden,
            horizontalScrollBar: hBarFrame,
            horizontalScrollBarHidden: hBarHidden
        )

        guard !viewportRect.isEmpty else {
            publish(.waitingForPianoRoll(dawName: targetApp.daw.displayName, dawVersion: cachedDAWVersion))
            scheduleTimer(intervalMs: 250)
            return
        }

        let keyboardRect = elements.keyboardScrollArea.flatMap { Self.readFrame($0) }
        let currentRowHeight = layoutFrame.height / Double(PianoRollGridMetrics.totalMIDINotes)

        let sig = GeometrySignature(
            viewport: viewportRect,
            canvas: layoutFrame,
            keyboard: keyboardRect,
            windowNumber: matchedCG.windowID
        )
        let geometryChanged = sig != lastGeometrySignature
        if geometryChanged {
            lastGeometrySignature = sig
            highFrequencyUntil = now + 0.8
        }

        // Throttle note cutout scans (~100ms) during steady state, refresh promptly when geometry changes.
        if readMIDINotes {
            let noteInterval = geometryChanged ? 0.05 : 0.12
            if (now - lastNoteReadTime) >= noteInterval {
                lastNoteReadTime = now
                lastNoteRects = Self.readMIDINoteRects(
                    from: elements.layoutArea,
                    clipRect: viewportRect,
                    maxRowHeight: currentRowHeight,
                    maxCount: 300
                )
            }
        } else {
            lastNoteRects = []
        }

        let detectedScale = readScaleState(from: elements, now: now, force: geometryChanged)

        let metrics = PianoRollGridMetrics(
            viewportRect: viewportRect,
            layoutCanvasRect: layoutFrame,
            keyboardStripRect: keyboardRect,
            midiNoteRects: lastNoteRects
        )

        let overlayAXRect = metrics.overlayFrameRect
        let hasOccludingNormalWindow = snapshot.allNormalWindows.contains { entry in
            entry.zIndex < matchedCG.zIndex
                && entry.windowID != matchedCG.windowID
                && entry.windowID != overlayWindowNumber
                && entry.bounds.intersection(overlayAXRect) != nil
        }
        let isOverlayAboveTarget = snapshot.overlayZIndex.map { $0 < matchedCG.zIndex } ?? false

        let frame = ActivePianoRollFrame(
            daw: targetApp.daw,
            dawName: targetApp.daw.displayName,
            dawVersion: cachedDAWVersion,
            targetPID: pid,
            targetWindowNumber: matchedCG.windowID,
            isDAWFrontmost: isFrontmost,
            hasOccludingNormalWindow: hasOccludingNormalWindow,
            isOverlayAboveTarget: isOverlayAboveTarget,
            metrics: metrics,
            detectedScale: detectedScale,
            windowTitle: elements.windowTitle
        )
        publish(.active(frame))

        // Adaptive polling: 60Hz active motion, 12Hz steady foreground, 4Hz background visible.
        if now < highFrequencyUntil {
            scheduleTimer(intervalMs: 16)
        } else if isFrontmost {
            scheduleTimer(intervalMs: 83)
        } else {
            scheduleTimer(intervalMs: 250)
        }
    }

    private func readScaleState(from elements: CachedPianoRollElements, now: CFAbsoluteTime, force: Bool) -> DetectedLogicScale? {
        guard force || (now - lastScaleReadTime) >= 0.15 else {
            return lastDetectedScale
        }
        lastScaleReadTime = now

        guard elements.scaleGroupPresent,
              let keyPopUp = elements.keyPopUp,
              let scalePopUp = elements.scalePopUp
        else {
            lastDetectedScale = .inspectorHidden
            return .inspectorHidden
        }

        let rawKey = Self.readString(keyPopUp, kAXValueAttribute as String)
        let rawScale = Self.readString(scalePopUp, kAXValueAttribute as String)
        let parsedKey = rawKey.flatMap { PitchClass.parse($0) }
        let parsedScale = rawScale.flatMap { ScaleCatalog.parse(logicName: $0) }

        let detected = DetectedLogicScale(
            key: parsedKey,
            scale: parsedScale,
            rawKeyText: rawKey,
            rawScaleText: rawScale,
            isInspectorVisible: true
        )
        lastDetectedScale = detected
        return detected
    }

    // MARK: - AX Discovery

    private func pickTargetDAW() -> (daw: SupportedDAW, app: NSRunningApplication)? {
        let running = NSWorkspace.shared.runningApplications.compactMap { app -> (SupportedDAW, NSRunningApplication)? in
            guard let bid = app.bundleIdentifier, let daw = SupportedDAW(rawValue: bid), !app.isTerminated else {
                return nil
            }
            return (daw, app)
        }
        guard !running.isEmpty else { return nil }
        if let frontPID = NSWorkspace.shared.frontmostApplication?.processIdentifier,
           let frontMatch = running.first(where: { $0.1.processIdentifier == frontPID }) {
            return frontMatch
        }
        return running.first
    }

    private func discoverPianoRoll(pid: pid_t, cgWindows: [CGWindowEntry]) -> CachedPianoRollElements? {
        let axApp = AXUIElementCreateApplication(pid)
        guard let axWindows = Self.readElementArray(axApp, kAXWindowsAttribute as String), !axWindows.isEmpty else {
            return nil
        }

        // Order AX windows by CGWindowList front-to-back order (detached Piano Roll wins when above main window).
        let rankedWindows: [(element: AXUIElement, title: String, frame: Rect2D, zIndex: Int)] = axWindows.compactMap { win in
            guard !Self.readBoolAttr(win, kAXMinimizedAttribute as String),
                  let frame = Self.readFrame(win),
                  frame.width >= 200,
                  frame.height >= 150
            else {
                return nil
            }
            let title = Self.readString(win, kAXTitleAttribute as String) ?? ""
            let zIndex = Self.matchCGWindow(for: frame, in: cgWindows)?.zIndex ?? Int.max
            return (win, title, frame, zIndex)
        }.sorted { lhs, rhs in
            if lhs.zIndex != rhs.zIndex { return lhs.zIndex < rhs.zIndex }
            let lhsDetached = Self.containsAny(lhs.title, Self.pianoRollKeywords)
            let rhsDetached = Self.containsAny(rhs.title, Self.pianoRollKeywords)
            return lhsDetached && !rhsDetached
        }

        for candidate in rankedWindows {
            if let hit = findPianoRollElements(in: candidate.element, windowTitle: candidate.title, windowFrame: candidate.frame) {
                return hit
            }
        }
        return nil
    }

    private func findPianoRollElements(
        in window: AXUIElement,
        windowTitle: String,
        windowFrame: Rect2D
    ) -> CachedPianoRollElements? {
        // Locate Piano Roll container group (docked editor pane or detached window root).
        let searchRoots = findPianoRollRoots(in: window, isDetached: Self.containsAny(windowTitle, Self.pianoRollKeywords))
        guard !searchRoots.isEmpty else { return nil }

        for root in searchRoots {
            guard let gridPair = findGridScrollAreaAndLayoutArea(in: root, maxDepth: 8) else {
                continue
            }

            let keyboardArea = findKeyboardScrollArea(in: root, gridScrollAreaFrame: gridPair.scrollFrame, maxDepth: 7)
            let vBar = Self.readElement(gridPair.scrollArea, kAXVerticalScrollBarAttribute as String)
            let hBar = Self.readElement(gridPair.scrollArea, kAXHorizontalScrollBarAttribute as String)

            let scalePopUps = findScaleQuantizePopUps(in: root, maxDepth: 8)
            let collapseToggle = findCollapseModeToggle(in: window, near: gridPair.scrollFrame, maxDepth: 6)

            return CachedPianoRollElements(
                window: window,
                windowTitle: windowTitle,
                windowFrame: windowFrame,
                viewportScrollArea: gridPair.scrollArea,
                layoutArea: gridPair.layoutArea,
                keyboardScrollArea: keyboardArea,
                verticalScrollBar: vBar,
                horizontalScrollBar: hBar,
                collapseModeToggle: collapseToggle,
                keyPopUp: scalePopUps?.key,
                scalePopUp: scalePopUps?.scale,
                scaleGroupPresent: scalePopUps != nil
            )
        }

        return nil
    }

    private func findPianoRollRoots(in window: AXUIElement, isDetached: Bool) -> [AXUIElement] {
        if isDetached {
            return [window]
        }
        var candidates: [AXUIElement] = []
        var queue: [(AXUIElement, Int)] = [(window, 0)]

        while !queue.isEmpty {
            let (el, depth) = queue.removeFirst()
            if depth > 4 { continue }

            let role = Self.readString(el, kAXRoleAttribute as String) ?? ""
            let rdesc = Self.readString(el, kAXRoleDescriptionAttribute as String) ?? ""
            let desc = Self.readString(el, kAXDescriptionAttribute as String) ?? ""

            if role == (kAXGroupRole as String),
               rdesc.lowercased() != "toolbar",
               Self.containsAny(desc, Self.pianoRollKeywords) {
                candidates.append(el)
                continue
            }

            if depth > 0 && Self.containsAny(desc, Self.skipContainerKeywords) {
                continue
            }

            if let kids = Self.readElementArray(el, kAXChildrenAttribute as String) {
                for kid in kids {
                    let kidRole = Self.readString(kid, kAXRoleAttribute as String) ?? ""
                    if kidRole == (kAXGroupRole as String) || kidRole == (kAXSplitGroupRole as String) {
                        queue.append((kid, depth + 1))
                    }
                }
            }
        }

        // Fallback for localized/newer layouts where the group lacks "Piano Roll" description.
        if candidates.isEmpty {
            candidates.append(window)
        }
        return candidates
    }

    private func findGridScrollAreaAndLayoutArea(
        in root: AXUIElement,
        maxDepth: Int
    ) -> (scrollArea: AXUIElement, scrollFrame: Rect2D, layoutArea: AXUIElement)? {
        var queue: [(AXUIElement, Int)] = [(root, 0)]

        while !queue.isEmpty {
            let (el, depth) = queue.removeFirst()
            if depth > maxDepth { continue }

            let role = Self.readString(el, kAXRoleAttribute as String) ?? ""
            let desc = Self.readString(el, kAXDescriptionAttribute as String) ?? ""

            if depth > 0 && Self.containsAny(desc, Self.skipContainerKeywords) {
                continue
            }

            if role == (kAXScrollAreaRole as String),
               let kids = Self.readElementArray(el, kAXChildrenAttribute as String) {
                for kid in kids {
                    let kidRole = Self.readString(kid, kAXRoleAttribute as String) ?? ""
                    guard kidRole == (kAXLayoutAreaRole as String) else { continue }
                    let kidDesc = Self.readString(kid, kAXDescriptionAttribute as String) ?? ""
                    guard let layoutFrame = Self.readFrame(kid),
                          let scrollFrame = Self.readFrame(el),
                          layoutFrame.height >= 256,
                          scrollFrame.width >= 40,
                          scrollFrame.height >= 40
                    else {
                        continue
                    }

                    // Match explicitly named Piano Roll canvas, or wide/tall 128-note grid scroll area.
                    if Self.containsAny(kidDesc, Self.pianoRollKeywords) || (layoutFrame.height >= 512 && layoutFrame.width >= 1000) {
                        if Self.containsAny(kidDesc, ["mixer", "mikser"]) { continue }
                        return (el, scrollFrame, kid)
                    }
                }
            }

            if let kids = Self.readElementArray(el, kAXChildrenAttribute as String) {
                for kid in kids {
                    let kidRole = Self.readString(kid, kAXRoleAttribute as String) ?? ""
                    if kidRole == (kAXGroupRole as String)
                        || kidRole == (kAXSplitGroupRole as String)
                        || kidRole == (kAXScrollAreaRole as String) {
                        queue.append((kid, depth + 1))
                    }
                }
            }
        }
        return nil
    }

    private func findKeyboardScrollArea(
        in root: AXUIElement,
        gridScrollAreaFrame: Rect2D,
        maxDepth: Int
    ) -> AXUIElement? {
        var queue: [(AXUIElement, Int)] = [(root, 0)]
        var bestFallback: AXUIElement?

        while !queue.isEmpty {
            let (el, depth) = queue.removeFirst()
            if depth > maxDepth { continue }

            let role = Self.readString(el, kAXRoleAttribute as String) ?? ""
            let desc = Self.readString(el, kAXDescriptionAttribute as String) ?? ""

            if role == (kAXScrollAreaRole as String), let frame = Self.readFrame(el) {
                // Must sit immediately left of the grid viewport with matching vertical band.
                let isLeftAdjacent = abs(frame.maxX - gridScrollAreaFrame.minX) <= 12
                    && abs(frame.minY - gridScrollAreaFrame.minY) <= 12
                    && frame.width >= 16 && frame.width <= 120
                if isLeftAdjacent {
                    if Self.containsAny(desc, Self.pianoRollKeywords) || Self.containsAny(desc, Self.keyboardKeywords) {
                        return el
                    }
                    bestFallback = el
                }
            }

            if let kids = Self.readElementArray(el, kAXChildrenAttribute as String) {
                for kid in kids {
                    let kidRole = Self.readString(kid, kAXRoleAttribute as String) ?? ""
                    if kidRole == (kAXGroupRole as String) || kidRole == (kAXSplitGroupRole as String) || kidRole == (kAXScrollAreaRole as String) {
                        queue.append((kid, depth + 1))
                    }
                }
            }
        }
        return bestFallback
    }

    private func findScaleQuantizePopUps(in root: AXUIElement, maxDepth: Int) -> (key: AXUIElement, scale: AXUIElement)? {
        var queue: [(AXUIElement, Int)] = [(root, 0)]
        var fallbackPair: (key: AXUIElement, scale: AXUIElement)?

        while !queue.isEmpty {
            let (el, depth) = queue.removeFirst()
            if depth > maxDepth { continue }

            let role = Self.readString(el, kAXRoleAttribute as String) ?? ""
            if role == (kAXGroupRole as String), let kids = Self.readElementArray(el, kAXChildrenAttribute as String) {
                let popUps = kids.filter { Self.readString($0, kAXRoleAttribute as String) == (kAXPopUpButtonRole as String) }
                if popUps.count >= 2 {
                    let hasScaleLabel = kids.contains { child in
                        let title = Self.readString(child, kAXTitleAttribute as String) ?? ""
                        let val = Self.readString(child, kAXValueAttribute as String) ?? ""
                        let help = Self.readString(child, kAXHelpAttribute as String) ?? ""
                        return Self.containsAny(title, Self.scaleQuantizeKeywords)
                            || Self.containsAny(val, Self.scaleQuantizeKeywords)
                            || Self.containsAny(help, Self.scaleQuantizeKeywords)
                    }

                    let sorted = popUps.compactMap { p -> (AXUIElement, Rect2D)? in
                        guard let f = Self.readFrame(p) else { return nil }
                        return (p, f)
                    }.sorted { $0.1.minX < $1.1.minX }

                    if sorted.count >= 2 {
                        let left = sorted[0]
                        let right = sorted[1]
                        let sameRow = abs((left.1.minY + left.1.height * 0.5) - (right.1.minY + right.1.height * 0.5)) <= 12
                        if sameRow && hasScaleLabel {
                            return (left.0, right.0)
                        }
                        if sameRow && fallbackPair == nil {
                            let lVal = Self.readString(left.0, kAXValueAttribute as String) ?? ""
                            let rVal = Self.readString(right.0, kAXValueAttribute as String) ?? ""
                            let lOk = PitchClass.parse(lVal) != nil || PitchClass.isOffValue(lVal)
                            let rOk = ScaleCatalog.parse(logicName: rVal) != nil || PitchClass.isOffValue(rVal)
                            if lOk && rOk {
                                fallbackPair = (left.0, right.0)
                            }
                        }
                    }
                }
            }

            if let kids = Self.readElementArray(el, kAXChildrenAttribute as String) {
                for kid in kids {
                    let kidRole = Self.readString(kid, kAXRoleAttribute as String) ?? ""
                    if kidRole == (kAXGroupRole as String)
                        || kidRole == (kAXSplitGroupRole as String)
                        || kidRole == (kAXScrollAreaRole as String)
                        || kidRole == "AXUnknown" {
                        queue.append((kid, depth + 1))
                    }
                }
            }
        }
        return fallbackPair
    }

    private func findCollapseModeToggle(in window: AXUIElement, near gridFrame: Rect2D, maxDepth: Int) -> AXUIElement? {
        var queue: [(AXUIElement, Int)] = [(window, 0)]

        while !queue.isEmpty {
            let (el, depth) = queue.removeFirst()
            if depth > maxDepth { continue }

            let role = Self.readString(el, kAXRoleAttribute as String) ?? ""
            let rdesc = Self.readString(el, kAXRoleDescriptionAttribute as String) ?? ""
            let desc = Self.readString(el, kAXDescriptionAttribute as String) ?? ""
            let help = Self.readString(el, kAXHelpAttribute as String) ?? ""

            if role == (kAXCheckBoxRole as String) {
                if Self.containsAny(desc, Self.collapseModeKeywords) || Self.containsAny(help, Self.collapseModeKeywords) {
                    if let f = Self.readFrame(el), f.minY <= gridFrame.minY {
                        return el
                    }
                }
                continue
            }

            if rdesc.lowercased() == "toolbar" && !Self.containsAny(desc, Self.pianoRollKeywords) {
                continue
            }
            if depth > 0 && Self.containsAny(desc, Self.skipContainerKeywords) {
                continue
            }

            if let kids = Self.readElementArray(el, kAXChildrenAttribute as String) {
                for kid in kids {
                    let kidRole = Self.readString(kid, kAXRoleAttribute as String) ?? ""
                    if kidRole == (kAXGroupRole as String)
                        || kidRole == (kAXSplitGroupRole as String)
                        || kidRole == (kAXCheckBoxRole as String) {
                        queue.append((kid, depth + 1))
                    }
                }
            }
        }
        return nil
    }

    private static func readMIDINoteRects(
        from layoutArea: AXUIElement,
        clipRect: Rect2D,
        maxRowHeight: Double,
        maxCount: Int
    ) -> [Rect2D] {
        guard let kids = readElementArray(layoutArea, kAXChildrenAttribute as String) else {
            return []
        }

        let maxAllowedHeight = maxRowHeight > 0 ? max(maxRowHeight * 1.6, 4.0) : Double.greatestFiniteMagnitude
        var rects: [Rect2D] = []
        rects.reserveCapacity(min(kids.count, maxCount))

        for child in kids {
            if rects.count >= maxCount { break }
            let role = readString(child, kAXRoleAttribute as String) ?? ""
            guard role == (kAXLayoutItemRole as String) else { continue }
            guard let frame = readFrame(child) else { continue }
            guard frame.height <= maxAllowedHeight else { continue }
            guard frame.intersection(clipRect) != nil else { continue }
            rects.append(frame)
        }
        return rects
    }

    // MARK: - Diagnostics Snapshot (Local Clipboard Only, Zero Telemetry)

    func captureDiagnosticsDump(completion: @escaping (String) -> Void) {
        let readScreens: () -> String = {
            NSScreen.screens.map {
                String(format: "(%.0f,%.0f %.0fx%.0f)@%.0fx", $0.frame.origin.x, $0.frame.origin.y, $0.frame.width, $0.frame.height, $0.backingScaleFactor)
            }.joined(separator: ", ")
        }
        let screens = Thread.isMainThread ? readScreens() : DispatchQueue.main.sync(execute: readScreens)

        queue.async { [weak self] in
            guard let self else {
                DispatchQueue.main.async { completion("Tracker unavailable.") }
                return
            }

            var lines: [String] = []
            let osVer = ProcessInfo.processInfo.operatingSystemVersionString
            lines.append("=== MacKeyRoll AX Snapshot ===")
            lines.append("macOS: \(osVer) | locale: \(Locale.current.identifier) | AXTrusted: \(AXIsProcessTrusted())")
            lines.append("Screens: \(screens)")

            guard AXIsProcessTrusted() else {
                lines.append("Status: Accessibility permission not granted.")
                let text = lines.joined(separator: "\n")
                DispatchQueue.main.async { completion(text) }
                return
            }

            guard let target = self.pickTargetDAW() else {
                lines.append("Status: No Logic Pro or GarageBand process running.")
                let text = lines.joined(separator: "\n")
                DispatchQueue.main.async { completion(text) }
                return
            }

            let pid = target.app.processIdentifier
            let ver = Self.readBundleVersion(for: target.app)
            lines.append("DAW: \(target.daw.detailedName) (\(target.daw.rawValue)) v\(ver) pid=\(pid)")

            let snapshot = Self.onScreenWindowSnapshot(for: pid, overlayWindowNumber: self.overlayWindowNumber)
            let cgWins = snapshot.dawWindows
            lines.append("On-screen CGWindows: \(cgWins.count)")
            for w in cgWins.prefix(6) {
                lines.append(String(format: "  win#%d z=%d frame=(%.1f,%.1f %.1fx%.1f)", w.windowID, w.zIndex, w.bounds.x, w.bounds.y, w.bounds.width, w.bounds.height))
            }

            if let found = self.discoverPianoRoll(pid: pid, cgWindows: cgWins) {
                let sf = Self.readFrame(found.viewportScrollArea) ?? .zero
                let lf = Self.readFrame(found.layoutArea) ?? .zero
                let kf = found.keyboardScrollArea.flatMap { Self.readFrame($0) }
                let rowH = lf.height / 128.0
                let collapseVal = found.collapseModeToggle.flatMap { Self.readBoolValue($0) }
                let rawKey = found.keyPopUp.flatMap { Self.readString($0, kAXValueAttribute as String) } ?? "nil"
                let rawScale = found.scalePopUp.flatMap { Self.readString($0, kAXValueAttribute as String) } ?? "nil"
                let notesCount = Self.readMIDINoteRects(from: found.layoutArea, clipRect: sf, maxRowHeight: rowH, maxCount: 300).count

                lines.append("PianoRoll Window: \"\(found.windowTitle)\"")
                lines.append(String(format: "  Viewport: (%.1f,%.1f %.1fx%.1f)", sf.x, sf.y, sf.width, sf.height))
                lines.append(String(format: "  Canvas:   (%.1f,%.1f %.1fx%.1f) | rowHeight=%.3f pt", lf.x, lf.y, lf.width, lf.height, rowH))
                if let kf {
                    lines.append(String(format: "  Keyboard: (%.1f,%.1f %.1fx%.1f)", kf.x, kf.y, kf.width, kf.height))
                } else {
                    lines.append("  Keyboard: not found")
                }
                lines.append("  Collapse Mode: \(collapseVal.map { $0 ? "ON" : "OFF" } ?? "not found")")
                lines.append("  Scale Quantize Inspector: \(found.scaleGroupPresent ? "visible" : "hidden") | Key=\"\(rawKey)\" | Scale=\"\(rawScale)\"")
                lines.append("  Visible MIDI Note Cutouts: \(notesCount)")
            } else {
                lines.append("PianoRoll: Not detected in any on-screen window.")
            }

            let text = lines.joined(separator: "\n")
            DispatchQueue.main.async { completion(text) }
        }
    }

    // MARK: - AXObserver (Runs on Main RunLoop)

    private func attachAXObserver(for pid: pid_t) {
        if observedPID == pid && axObserver != nil { return }
        detachAXObserver()

        var observer: AXObserver?
        let callback: AXObserverCallback = { _, _, _, refcon in
            guard let refcon else { return }
            let tracker = Unmanaged<LogicPianoRollTracker>.fromOpaque(refcon).takeUnretainedValue()
            tracker.bumpResponsiveness()
        }

        let err = AXObserverCreate(pid, callback, &observer)
        guard err == .success, let observer else { return }

        let appElement = AXUIElementCreateApplication(pid)
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        let notifications: [String] = [
            kAXMovedNotification as String,
            kAXResizedNotification as String,
            kAXFocusedWindowChangedNotification as String,
            kAXMainWindowChangedNotification as String,
            kAXWindowMiniaturizedNotification as String,
            kAXWindowDeminiaturizedNotification as String,
            kAXUIElementDestroyedNotification as String
        ]

        for name in notifications {
            AXObserverAddNotification(observer, appElement, name as CFString, refcon)
        }

        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        self.axObserver = observer
        self.observedPID = pid
    }

    private func detachAXObserver() {
        guard let observer = axObserver else { return }
        CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        axObserver = nil
        observedPID = 0
    }

    // MARK: - CoreGraphics & AX Helpers

    private static func onScreenWindowSnapshot(for pid: pid_t, overlayWindowNumber: Int) -> WindowSnapshot {
        guard let rawList = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return WindowSnapshot(dawWindows: [], allNormalWindows: [], overlayZIndex: nil)
        }

        var dawEntries: [CGWindowEntry] = []
        var normalEntries: [NormalWindowEntry] = []
        var overlayZIndex: Int?

        for (idx, dict) in rawList.enumerated() {
            guard let wid = dict[kCGWindowNumber as String] as? Int else { continue }
            if overlayWindowNumber > 0 && wid == overlayWindowNumber {
                overlayZIndex = idx
            }

            let layer = dict[kCGWindowLayer as String] as? Int ?? -1
            guard layer == 0 else { continue }

            guard let ownerPID = dict[kCGWindowOwnerPID as String] as? pid_t,
                  let boundsDict = dict[kCGWindowBounds as String] as? [String: Any],
                  let cgRect = CGRect(dictionaryRepresentation: boundsDict as CFDictionary)
            else {
                continue
            }

            let rect = Rect2D(
                x: Double(cgRect.origin.x),
                y: Double(cgRect.origin.y),
                width: Double(cgRect.size.width),
                height: Double(cgRect.size.height)
            )

            if ownerPID == pid {
                dawEntries.append(CGWindowEntry(windowID: wid, bounds: rect, zIndex: idx))
            }

            let alpha = dict[kCGWindowAlpha as String] as? Double ?? 1.0
            if alpha >= 0.05 && rect.width >= 60 && rect.height >= 60 {
                normalEntries.append(NormalWindowEntry(windowID: wid, ownerPID: ownerPID, bounds: rect, zIndex: idx))
            }
        }

        return WindowSnapshot(
            dawWindows: dawEntries,
            allNormalWindows: normalEntries,
            overlayZIndex: overlayZIndex
        )
    }

    private static func matchCGWindow(for axFrame: Rect2D, in windows: [CGWindowEntry]) -> CGWindowEntry? {
        var best: (entry: CGWindowEntry, score: Double)?
        for entry in windows {
            let delta = abs(entry.bounds.x - axFrame.x)
                + abs(entry.bounds.y - axFrame.y)
                + abs(entry.bounds.width - axFrame.width)
                + abs(entry.bounds.height - axFrame.height)
            if delta <= 24.0 {
                if let current = best {
                    if delta < current.score { best = (entry, delta) }
                } else {
                    best = (entry, delta)
                }
            }
        }
        return best?.entry
    }

    private static func readBundleVersion(for app: NSRunningApplication) -> String {
        guard let url = app.bundleURL,
              let bundle = Bundle(url: url),
              let short = bundle.infoDictionary?["CFBundleShortVersionString"] as? String
        else {
            return "?"
        }
        return short
    }

    private static func containsAny(_ text: String, _ needles: [String]) -> Bool {
        let lower = text.lowercased()
        return needles.contains { lower.contains($0) }
    }

    private static func readAttr(_ element: AXUIElement, _ name: String) -> AnyObject? {
        var value: AnyObject?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else {
            return nil
        }
        return value
    }

    private static func readString(_ element: AXUIElement, _ name: String) -> String? {
        readAttr(element, name) as? String
    }

    private static func readBoolAttr(_ element: AXUIElement, _ name: String) -> Bool {
        if let num = readAttr(element, name) as? NSNumber {
            return num.boolValue
        }
        return false
    }

    private static func readBoolValue(_ element: AXUIElement) -> Bool? {
        if let num = readAttr(element, kAXValueAttribute as String) as? NSNumber {
            return num.intValue != 0
        }
        if let str = readAttr(element, kAXValueAttribute as String) as? String {
            return str == "1" || str.lowercased() == "true"
        }
        return nil
    }

    private static func readElement(_ element: AXUIElement, _ name: String) -> AXUIElement? {
        guard let raw = readAttr(element, name), CFGetTypeID(raw) == AXUIElementGetTypeID() else {
            return nil
        }
        return (raw as! AXUIElement)
    }

    private static func readElementArray(_ element: AXUIElement, _ name: String) -> [AXUIElement]? {
        readAttr(element, name) as? [AXUIElement]
    }

    private static func readFrame(_ element: AXUIElement) -> Rect2D? {
        guard let rawPos = readAttr(element, kAXPositionAttribute as String),
              let rawSize = readAttr(element, kAXSizeAttribute as String),
              CFGetTypeID(rawPos) == AXValueGetTypeID(),
              CFGetTypeID(rawSize) == AXValueGetTypeID()
        else {
            return nil
        }
        var pt = CGPoint.zero
        var sz = CGSize.zero
        guard AXValueGetValue(rawPos as! AXValue, .cgPoint, &pt),
              AXValueGetValue(rawSize as! AXValue, .cgSize, &sz)
        else {
            return nil
        }
        return Rect2D(x: Double(pt.x), y: Double(pt.y), width: Double(sz.width), height: Double(sz.height))
    }
}
