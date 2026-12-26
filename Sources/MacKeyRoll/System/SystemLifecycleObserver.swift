import AppKit
import Darwin
import Foundation

/// Observes sleep/wake, screen layout changes, DAW lifecycle events, and termination signals.
@MainActor
final class SystemLifecycleObserver {
    var onShouldHideOverlay: (() -> Void)?
    var onScreenConfigurationChanged: (() -> Void)?
    var onTargetDAWActivityChanged: (() -> Void)?

    private var workspaceObservers: [NSObjectProtocol] = []
    private var appObserver: NSObjectProtocol?
    private var signalSources: [DispatchSourceSignal] = []

    func start() {
        stop()

        let wsCenter = NSWorkspace.shared.notificationCenter

        let sleepObs = wsCenter.addObserver(
            forName: NSWorkspace.willSleepNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.onShouldHideOverlay?()
            }
        }

        let wakeObs = wsCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.onTargetDAWActivityChanged?()
            }
        }

        let launchObs = wsCenter.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            let bundleID = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.bundleIdentifier
            guard let bundleID, SupportedDAW.bundleIDs.contains(bundleID) else { return }
            Task { @MainActor in
                self?.onTargetDAWActivityChanged?()
            }
        }

        let terminateObs = wsCenter.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            let bundleID = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.bundleIdentifier
            guard let bundleID, SupportedDAW.bundleIDs.contains(bundleID) else { return }
            Task { @MainActor in
                self?.onTargetDAWActivityChanged?()
            }
        }

        let activateObs = wsCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.onTargetDAWActivityChanged?()
            }
        }

        let spaceObs = wsCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.onTargetDAWActivityChanged?()
            }
        }

        workspaceObservers = [sleepObs, wakeObs, launchObs, terminateObs, activateObs, spaceObs]

        appObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.onScreenConfigurationChanged?()
            }
        }

        installSignalHandler(for: SIGINT)
        installSignalHandler(for: SIGTERM)
    }

    func stop() {
        let wsCenter = NSWorkspace.shared.notificationCenter
        for observer in workspaceObservers {
            wsCenter.removeObserver(observer)
        }
        workspaceObservers.removeAll()

        if let appObserver {
            NotificationCenter.default.removeObserver(appObserver)
            self.appObserver = nil
        }

        for source in signalSources {
            source.cancel()
        }
        signalSources.removeAll()
    }

    private func installSignalHandler(for sig: Int32) {
        signal(sig, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: sig, queue: .main)
        source.setEventHandler { [weak self] in
            self?.onShouldHideOverlay?()
            NSApp.terminate(nil)
        }
        source.resume()
        signalSources.append(source)
    }
}
