import MacKeyRollCore
import SwiftUI

/// Concise first-run onboarding guiding the user through Accessibility permission and optional Launch at Login.
struct PermissionOnboardingView: View {
    @ObservedObject var permissionService: AccessibilityPermissionService
    @ObservedObject var launchAtLoginService: LaunchAtLoginService
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: "pianokeys")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(MacSignatureStyle.accent)
                    .frame(width: 48, height: 48)
                    .adaptiveCardSurface(tint: MacSignatureStyle.accent, fillOpacity: 0.14, strokeOpacity: 0.28)

                VStack(alignment: .leading, spacing: 3) {
                    Text("Welcome to MacKeyRoll")
                        .font(.title3.weight(.semibold))
                    Text("Live scale highlighting for Logic Pro and GarageBand.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: permissionService.isTrusted ? "checkmark.circle.fill" : "hand.raised.fill")
                        .foregroundStyle(permissionService.isTrusted ? .green : .orange)
                    Text(permissionService.isTrusted ? "Accessibility Access Granted" : "Grant Accessibility Access")
                        .font(.headline)
                }

                Text("MacKeyRoll uses macOS Accessibility strictly on your Mac to locate Logic Pro's Piano Roll rows, MIDI notes, and Scale Quantize pop-ups. Your clicks pass straight through the overlay.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    Button("Request Permission") {
                        permissionService.requestPermissionPrompt()
                    }
                    .adaptiveSecondaryButtonStyle()
                    .disabled(permissionService.isTrusted)

                    Button("Open System Settings") {
                        permissionService.openSystemSettings()
                    }
                    .adaptivePrimaryButtonStyle()
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .adaptiveCardSurface(tint: permissionService.isTrusted ? .green : .orange, fillOpacity: 0.09, strokeOpacity: 0.24)

            VStack(alignment: .leading, spacing: 4) {
                Text("Just updated MacKeyRoll?")
                    .font(.caption.weight(.semibold))
                Text("Ad-hoc updates can confuse macOS permissions. If highlighting does not start after replacing the app, remove MacKeyRoll (−) in Accessibility settings and add it again (+).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .adaptiveCardSurface(fillOpacity: 0.06, strokeOpacity: 0.14)

            Toggle(
                "Launch MacKeyRoll at Login (optional)",
                isOn: Binding(
                    get: { launchAtLoginService.isEnabled },
                    set: { launchAtLoginService.setEnabled($0) }
                )
            )
            .controlSize(.small)

            if let error = launchAtLoginService.lastError {
                Text(error)
                    .font(.caption2)
                    .foregroundStyle(.orange)
            }

            Spacer(minLength: 0)

            HStack {
                Text("Zero telemetry · Works offline")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Button(permissionService.isTrusted ? "Start Using MacKeyRoll" : "Continue for Now") {
                    onDismiss()
                }
                .adaptivePrimaryButtonStyle()
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 460, height: 390)
        .onAppear {
            permissionService.refresh()
            if !permissionService.isTrusted {
                permissionService.startPolling()
            }
            launchAtLoginService.refresh()
        }
    }
}
