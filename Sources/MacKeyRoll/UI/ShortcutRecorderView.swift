import AppKit
import MacKeyRollCore
import SwiftUI

/// Accessible shortcut recorder enforcing Manifesto v1.1 (>= 2 modifiers + 1 non-modifier key).
struct ShortcutRecorderView: View {
    @Binding var shortcut: ToggleShortcut
    var onRecordingChange: ((Bool) -> Void)?

    @State private var isRecording = false
    @State private var feedbackMessage: String?
    @State private var localEventMonitor: Any?

    var body: some View {
        VStack(alignment: .trailing, spacing: 4) {
            HStack(spacing: 8) {
                Button {
                    if isRecording {
                        stopRecording()
                    } else {
                        startRecording()
                    }
                } label: {
                    HStack(spacing: 6) {
                        if isRecording {
                            Image(systemName: "record.circle")
                                .foregroundStyle(.red)
                            Text("Press Shortcut…")
                                .foregroundStyle(.primary)
                        } else {
                            Text(shortcut.displayString)
                                .font(.system(.body, design: .monospaced).weight(.medium))
                                .foregroundStyle(.primary)
                        }
                    }
                    .frame(minWidth: 122)
                }
                .adaptiveSecondaryButtonStyle()
                .controlSize(.small)
                .accessibilityLabel(isRecording ? "Recording shortcut. Press Escape to cancel." : "Current shortcut \(shortcut.displayString). Click to change.")

                if shortcut != .defaultShortcut && !isRecording {
                    Button("Reset") {
                        shortcut = .defaultShortcut
                        feedbackMessage = nil
                    }
                    .buttonStyle(.borderless)
                    .controlSize(.small)
                    .foregroundStyle(.secondary)
                }
            }

            if let feedbackMessage {
                Text(feedbackMessage)
                    .font(.caption2)
                    .foregroundStyle(.orange)
            } else if isRecording {
                Text("Use at least 2 modifiers + 1 key. Press Esc to cancel.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .onDisappear {
            stopRecording()
        }
    }

    private func startRecording() {
        stopRecording()
        feedbackMessage = nil
        isRecording = true
        onRecordingChange?(true)

        localEventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let keyCode = KeyCode(rawValue: event.keyCode)
            if keyCode == .escape {
                stopRecording()
                return nil
            }

            if keyCode.isModifier {
                feedbackMessage = "Add a regular key along with modifiers."
                return nil
            }

            let modifiers = GlobalShortcutMonitor.modifierFlags(from: event.modifierFlags)
            let candidate = ToggleShortcut(keyCode: keyCode, modifiers: modifiers)

            guard candidate.isValid else {
                feedbackMessage = "Include at least 2 modifiers (⌃, ⌥, ⇧, or ⌘)."
                return nil
            }

            shortcut = candidate
            stopRecording()
            return nil
        }
    }

    private func stopRecording() {
        if let localEventMonitor {
            NSEvent.removeMonitor(localEventMonitor)
            self.localEventMonitor = nil
        }
        if isRecording {
            isRecording = false
            onRecordingChange?(false)
        }
    }
}
