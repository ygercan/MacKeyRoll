import AppKit
import MacKeyRollCore
import SwiftUI

/// Compact Control Center-style menu bar popover (`~296pt` wide) for quick scale and overlay control.
struct MenuBarView: View {
    @ObservedObject var coordinator: MacKeyRollCoordinator
    @ObservedObject private var permissionService: AccessibilityPermissionService
    @ObservedObject private var updateChecker: GitHubUpdateChecker

    let onOpenSettings: () -> Void
    let onOpenOnboarding: () -> Void

    init(
        coordinator: MacKeyRollCoordinator,
        onOpenSettings: @escaping () -> Void,
        onOpenOnboarding: @escaping () -> Void
    ) {
        self.coordinator = coordinator
        self._permissionService = ObservedObject(wrappedValue: coordinator.permissionService)
        self._updateChecker = ObservedObject(wrappedValue: coordinator.updateChecker)
        self.onOpenSettings = onOpenSettings
        self.onOpenOnboarding = onOpenOnboarding
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            headerSection

            if !permissionService.isTrusted {
                permissionWarningCard
            }

            activeScaleCard

            controlsSection

            if updateBannerVisible {
                updateBanner
            }

            Divider()

            footerSection
        }
        .padding(14)
        .frame(width: 296)
    }

    private var headerSection: some View {
        HStack(spacing: 10) {
            Image(systemName: "pianokeys")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(MacSignatureStyle.accent)
                .frame(width: 28, height: 28)
                .adaptiveCardSurface(tint: MacSignatureStyle.accent, fillOpacity: 0.16, strokeOpacity: 0.25)

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    Text("MacKeyRoll")
                        .font(.system(size: 13.5, weight: .semibold))
                    Text("v\(coordinator.currentVersionString)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 5) {
                    Circle()
                        .fill(coordinator.statusColor)
                        .frame(width: 6.5, height: 6.5)
                    Text(coordinator.statusLabel)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            Toggle("Enable Overlay", isOn: $coordinator.settings.isEnabled)
                .toggleStyle(.switch)
                .labelsHidden()
                .controlSize(.small)
                .accessibilityLabel("Enable Piano Roll scale overlay")
        }
    }

    private var permissionWarningCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "hand.raised.fill")
                    .foregroundStyle(.orange)
                Text("Accessibility Required")
                    .font(.caption.weight(.semibold))
            }
            Text("Grant Accessibility access so MacKeyRoll can align highlights with Logic Pro's Piano Roll.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                Button("Open Setup") {
                    onOpenOnboarding()
                }
                .adaptivePrimaryButtonStyle()
                .controlSize(.small)

                Button("System Settings") {
                    permissionService.openSystemSettings()
                }
                .adaptiveSecondaryButtonStyle()
                .controlSize(.small)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .adaptiveCardSurface(tint: .orange, fillOpacity: 0.12, strokeOpacity: 0.28)
    }

    private var activeScaleCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(coordinator.resolvedScale.displayTitle)
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
                Spacer()
                if coordinator.settings.toggleShortcutEnabled {
                    Text(coordinator.settings.toggleShortcut.displayString)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                }
            }

            HStack(spacing: 6) {
                Text(coordinator.resolvedScale.badgeText)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(coordinator.resolvedScale.source.isFallback ? Color.orange : MacSignatureStyle.accent)
                Spacer()
                Text(coordinator.resolvedScale.scale.pitchClasses(for: coordinator.resolvedScale.root).map(\.sharpName).joined(separator: " "))
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .adaptiveCardSurface(tint: MacSignatureStyle.accent, fillOpacity: 0.08, strokeOpacity: 0.18)
    }

    private var controlsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: $coordinator.settings.followLogicScaleQuantize) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Follow Logic's Scale Quantize")
                        .font(.caption.weight(.medium))
                    Text("Uses manual scale below when off or hidden")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .toggleStyle(.switch)
            .controlSize(.small)

            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Key")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Picker("Key", selection: $coordinator.settings.manualRoot) {
                        ForEach(PitchClass.allCases) { pc in
                            Text(pc.displayName).tag(pc)
                        }
                    }
                    .labelsHidden()
                    .controlSize(.small)
                }
                .frame(width: 88)

                VStack(alignment: .leading, spacing: 3) {
                    Text("Scale")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Picker("Scale", selection: $coordinator.settings.manualScaleID) {
                        ForEach(ScaleCatalog.scalesByCategory, id: \.category) { group in
                            Section(group.category.title) {
                                ForEach(group.scales) { scale in
                                    Text(scale.name).tag(scale.id)
                                }
                            }
                        }
                    }
                    .labelsHidden()
                    .controlSize(.small)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Style")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Picker("Highlight Style", selection: $coordinator.settings.highlightStyle) {
                    ForEach(HighlightStyle.allCases) { style in
                        Text(style.shortLabel).tag(style)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .controlSize(.small)
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("Intensity")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(Int((coordinator.settings.intensity * 100).rounded()))%")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Slider(
                    value: $coordinator.settings.intensity,
                    in: AppSettings.minIntensity...AppSettings.maxIntensity
                )
                .controlSize(.small)
            }
        }
    }

    private var updateBannerVisible: Bool {
        switch updateChecker.state {
        case .idle: return false
        default: return true
        }
    }

    @ViewBuilder
    private var updateBanner: some View {
        switch updateChecker.state {
        case .idle:
            EmptyView()
        case .checking:
            HStack(spacing: 6) {
                ProgressView()
                    .controlSize(.small)
                Text("Checking for updates…")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(8)
            .adaptiveCardSurface(fillOpacity: 0.08, strokeOpacity: 0.14)
        case .upToDate(let current):
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .font(.caption)
                Text("Up to date (v\(current))")
                    .font(.caption2)
                Spacer()
                Button("Dismiss") {
                    updateChecker.clearStatus()
                }
                .buttonStyle(.borderless)
                .font(.caption2)
            }
            .padding(8)
            .adaptiveCardSurface(tint: .green, fillOpacity: 0.09, strokeOpacity: 0.22)
        case .updateAvailable(let latest, let url):
            HStack(spacing: 6) {
                Image(systemName: "arrow.down.circle.fill")
                    .foregroundStyle(MacSignatureStyle.accent)
                    .font(.caption)
                Text("v\(latest) available")
                    .font(.caption2.weight(.medium))
                Spacer()
                Button("Download") {
                    NSWorkspace.shared.open(url)
                }
                .adaptivePrimaryButtonStyle()
                .controlSize(.mini)
            }
            .padding(8)
            .adaptiveCardSurface(tint: MacSignatureStyle.accent, fillOpacity: 0.12, strokeOpacity: 0.25)
        case .failed(let message):
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .font(.caption)
                Text(message)
                    .font(.caption2)
                    .lineLimit(2)
                Spacer()
                Button("Dismiss") {
                    updateChecker.clearStatus()
                }
                .buttonStyle(.borderless)
                .font(.caption2)
            }
            .padding(8)
            .adaptiveCardSurface(tint: .orange, fillOpacity: 0.10, strokeOpacity: 0.22)
        }
    }

    private var footerSection: some View {
        HStack(spacing: 6) {
            Button {
                onOpenSettings()
            } label: {
                Label("Settings…", systemImage: "gearshape")
            }
            .buttonStyle(.borderless)
            .font(.caption)
            .keyboardShortcut(",", modifiers: .command)

            Spacer()

            Button("Check Updates") {
                updateChecker.checkForUpdates()
            }
            .buttonStyle(.borderless)
            .font(.caption)
            .disabled(updateChecker.state == .checking)

            Button("Quit") {
                NSApp.terminate(nil)
            }
            .buttonStyle(.borderless)
            .font(.caption)
            .keyboardShortcut("q", modifiers: .command)
        }
        .foregroundStyle(.secondary)
    }
}
