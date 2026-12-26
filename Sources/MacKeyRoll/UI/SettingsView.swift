import AppKit
import MacKeyRollCore
import SwiftUI

enum SettingsSection: String, CaseIterable, Identifiable, Hashable {
    case general = "General"
    case appearance = "Appearance"
    case permissions = "Permissions"
    case updates = "Updates & Privacy"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .general: return "gearshape"
        case .appearance: return "paintbrush"
        case .permissions: return "hand.raised"
        case .updates: return "arrow.triangle.2.circlepath"
        }
    }
}

/// Manifesto v1.1 Settings architecture: `NavigationSplitView` left sidebar + `.formStyle(.grouped)` detail pane.
struct SettingsView: View {
    @ObservedObject var coordinator: MacKeyRollCoordinator
    @ObservedObject private var permissionService: AccessibilityPermissionService
    @ObservedObject private var launchAtLoginService: LaunchAtLoginService
    @ObservedObject private var updateChecker: GitHubUpdateChecker

    @State private var selectedSection: SettingsSection? = .general

    init(coordinator: MacKeyRollCoordinator) {
        self.coordinator = coordinator
        self._permissionService = ObservedObject(wrappedValue: coordinator.permissionService)
        self._launchAtLoginService = ObservedObject(wrappedValue: coordinator.launchAtLoginService)
        self._updateChecker = ObservedObject(wrappedValue: coordinator.updateChecker)
    }

    var body: some View {
        NavigationSplitView {
            List(SettingsSection.allCases, selection: $selectedSection) { section in
                Label(section.rawValue, systemImage: section.symbolName)
                    .tag(section)
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 185, ideal: 200, max: 215)
            .toolbar(removing: .sidebarToggle)
        } detail: {
            detailContent
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .navigationSplitViewStyle(.balanced)
        .frame(width: 660, height: 500)
        .onAppear {
            coordinator.refreshPermissionStatus()
        }
    }

    @ViewBuilder
    private var detailContent: some View {
        switch selectedSection ?? .general {
        case .general:
            generalPane
        case .appearance:
            appearancePane
        case .permissions:
            permissionsPane
        case .updates:
            updatesPane
        }
    }

    private var generalPane: some View {
        Form {
            Section("Overlay") {
                Toggle("Enable scale overlay", isOn: $coordinator.settings.isEnabled)
                Toggle("Follow Logic's Scale Quantize automatically", isOn: $coordinator.settings.followLogicScaleQuantize)
                LabeledContent("Active Scale") {
                    HStack(spacing: 6) {
                        Text(coordinator.resolvedScale.displayTitle)
                            .fontWeight(.medium)
                        Text(coordinator.resolvedScale.badgeText)
                            .font(.caption)
                            .foregroundStyle(coordinator.resolvedScale.source.isFallback ? Color.orange : MacSignatureStyle.accent)
                    }
                }
            }

            Section("Manual & Fallback Scale") {
                Picker("Key", selection: $coordinator.settings.manualRoot) {
                    ForEach(PitchClass.allCases) { pc in
                        Text(pc.displayName).tag(pc)
                    }
                }
                Picker("Scale", selection: $coordinator.settings.manualScaleID) {
                    ForEach(ScaleCatalog.scalesByCategory) { group in
                        Section(group.category.title) {
                            ForEach(group.scales) { scale in
                                Text(scale.name).tag(scale.id)
                            }
                        }
                    }
                }
            }

            Section("Global Shortcut") {
                Toggle("Enable toggle shortcut", isOn: $coordinator.settings.toggleShortcutEnabled)
                LabeledContent("Toggle Overlay") {
                    ShortcutRecorderView(
                        shortcut: $coordinator.settings.toggleShortcut,
                        onRecordingChange: { recording in
                            coordinator.setRecordingShortcut(recording)
                        }
                    )
                }
                .disabled(!coordinator.settings.toggleShortcutEnabled)
            }

            Section("Startup") {
                Toggle(
                    "Launch at Login",
                    isOn: Binding(
                        get: { launchAtLoginService.isEnabled },
                        set: { launchAtLoginService.setEnabled($0) }
                    )
                )
                if let error = launchAtLoginService.lastError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.orange)
                } else {
                    Text("Off by default. Requires MacKeyRoll to reside in /Applications.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }

    private var appearancePane: some View {
        Form {
            Section {
                PianoRollPreviewView(
                    settings: coordinator.settings,
                    root: coordinator.resolvedScale.root,
                    scale: coordinator.resolvedScale.scale
                )
            }

            Section("Style & Intensity") {
                Picker("Highlight style", selection: $coordinator.settings.highlightStyle) {
                    ForEach(HighlightStyle.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }
                .pickerStyle(.segmented)

                LabeledContent("Intensity") {
                    HStack(spacing: 10) {
                        Slider(
                            value: $coordinator.settings.intensity,
                            in: AppSettings.minIntensity...AppSettings.maxIntensity
                        )
                        .frame(width: 190)
                        Text("\(Int((coordinator.settings.intensity * 100).rounded()))%")
                            .font(.body.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 40, alignment: .trailing)
                    }
                }
            }

            Section("Colors") {
                colorControlRow(title: "In-Key Tint", selection: $coordinator.settings.inKeyColor)
                Toggle("Use distinct root color", isOn: $coordinator.settings.useDistinctRootColor)
                if coordinator.settings.useDistinctRootColor {
                    colorControlRow(title: "Root Note Color", selection: $coordinator.settings.rootColor)
                }
                Toggle("Use distinct black-key color", isOn: $coordinator.settings.useDistinctBlackKeyColor)
                if coordinator.settings.useDistinctBlackKeyColor {
                    colorControlRow(title: "Black-Key Tint", selection: $coordinator.settings.blackKeyColor)
                }
            }

            Section("Markers & Notes") {
                Toggle("Preserve MIDI notes (cutouts)", isOn: $coordinator.settings.preserveMIDINotes)
                Toggle("Show root left-edge accent bar", isOn: $coordinator.settings.showRootEdgeAccent)
                Toggle("Show markers on piano keyboard strip", isOn: $coordinator.settings.showKeyboardStripMarkers)
                HStack {
                    Spacer()
                    Button("Reset Appearance to Defaults") {
                        coordinator.resetAppearanceToDefaults()
                    }
                    .adaptiveSecondaryButtonStyle()
                    .controlSize(.small)
                }
            }
        }
        .formStyle(.grouped)
    }

    private var permissionsPane: some View {
        Form {
            Section("Accessibility Permission") {
                LabeledContent("Status") {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(permissionService.isTrusted ? Color.green : Color.orange)
                            .frame(width: 8, height: 8)
                        Text(permissionService.isTrusted ? "Granted" : "Not Granted")
                            .fontWeight(.medium)
                    }
                }

                Text("MacKeyRoll reads Logic Pro and GarageBand's Piano Roll window geometry locally using macOS Accessibility so it can draw a click-through overlay.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack(spacing: 8) {
                    Button("Request Prompt") {
                        permissionService.requestPermissionPrompt()
                    }
                    .adaptiveSecondaryButtonStyle()
                    .controlSize(.small)
                    .disabled(permissionService.isTrusted)

                    Button("Open System Settings") {
                        permissionService.openSystemSettings()
                    }
                    .adaptivePrimaryButtonStyle()
                    .controlSize(.small)

                    Button("Refresh") {
                        coordinator.refreshPermissionStatus()
                    }
                    .adaptiveSecondaryButtonStyle()
                    .controlSize(.small)
                }
            }

            Section("Just Updated MacKeyRoll?") {
                Text("Because MacKeyRoll is ad-hoc signed, macOS can keep a stale Accessibility entry after replacing the app. Remove MacKeyRoll (−) in System Settings → Privacy & Security → Accessibility, then add it back (+).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Supported DAWs") {
                LabeledContent("Logic Pro", value: "com.apple.logic10")
                LabeledContent("Logic Pro (Creator Studio)", value: "com.apple.mobilelogic")
                LabeledContent("GarageBand", value: "com.apple.garageband10")
            }

            Section("Diagnostics") {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Copy Logic AX Snapshot")
                            .font(.body)
                        Text("Copies local frame coordinates and Scale Quantize status to your clipboard. Nothing is sent over the network.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Copy Snapshot") {
                        coordinator.copyDiagnosticsSnapshot()
                    }
                    .adaptiveSecondaryButtonStyle()
                    .controlSize(.small)
                }
                if let copiedAt = coordinator.lastDiagnosticsCopiedAt {
                    Text("Copied to clipboard at \(copiedAt.formatted(date: .omitted, time: .standard)).")
                        .font(.caption2)
                        .foregroundStyle(.green)
                }
            }
        }
        .formStyle(.grouped)
    }

    private var updatesPane: some View {
        Form {
            Section("Version & Updates") {
                LabeledContent("Installed Version", value: "v\(coordinator.currentVersionString)")
                LabeledContent("Status") {
                    updateStatusLabel
                }

                Toggle(
                    "Check for updates weekly (opt-in)",
                    isOn: $coordinator.settings.automaticUpdateChecksEnabled
                )

                HStack(spacing: 8) {
                    Button("Check for Updates…") {
                        updateChecker.checkForUpdates()
                    }
                    .adaptivePrimaryButtonStyle()
                    .controlSize(.small)
                    .disabled(updateChecker.state == .checking)

                    Button("Open GitHub Releases") {
                        NSWorkspace.shared.open(GitHubUpdateChecker.repositoryURL.appendingPathComponent("releases"))
                    }
                    .adaptiveSecondaryButtonStyle()
                    .controlSize(.small)
                }

                Text("Update checks send a single anonymous HEAD request to GitHub Releases. No API tokens or analytics are used.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Privacy") {
                Label("Zero telemetry, crash reporting, or analytics", systemImage: "checkmark.shield")
                Label("Zero network requests unless you check for updates", systemImage: "wifi.slash")
                Label("Never modifies Logic Pro projects, plugins, or MIDI files", systemImage: "doc.badge.gearshape")
            }
        }
        .formStyle(.grouped)
    }

    @ViewBuilder
    private var updateStatusLabel: some View {
        switch updateChecker.state {
        case .idle:
            Text("Idle")
                .foregroundStyle(.secondary)
        case .checking:
            HStack(spacing: 6) {
                ProgressView()
                    .controlSize(.small)
                Text("Checking…")
                    .foregroundStyle(.secondary)
            }
        case .upToDate(let current):
            Text("Up to date (v\(current))")
                .foregroundStyle(.green)
        case .updateAvailable(let latest, let url):
            HStack(spacing: 6) {
                Text("v\(latest) available")
                    .foregroundStyle(MacSignatureStyle.accent)
                Button("Download") {
                    NSWorkspace.shared.open(url)
                }
                .buttonStyle(.link)
            }
        case .failed(let message):
            Text(message)
                .foregroundStyle(.orange)
        }
    }

    private func colorControlRow(title: String, selection: Binding<MacKeyRollCore.RGBColor>) -> some View {
        LabeledContent(title) {
            HStack(spacing: 6) {
                ForEach(MacKeyRollCore.RGBColor.presets) { preset in
                    let isSelected = preset.color == selection.wrappedValue
                    Button {
                        selection.wrappedValue = preset.color
                    } label: {
                        Circle()
                            .fill(Color(.sRGB, red: preset.color.red, green: preset.color.green, blue: preset.color.blue, opacity: 1.0))
                            .frame(width: 16, height: 16)
                            .overlay(
                                Circle()
                                    .strokeBorder(Color.primary.opacity(isSelected ? 0.9 : 0.2), lineWidth: isSelected ? 2 : 0.75)
                            )
                    }
                    .buttonStyle(.plain)
                    .help(preset.name)
                    .accessibilityLabel("\(title) preset \(preset.name)")
                }

                ColorPicker(
                    "",
                    selection: Binding(
                        get: {
                            Color(.sRGB, red: selection.wrappedValue.red, green: selection.wrappedValue.green, blue: selection.wrappedValue.blue, opacity: 1.0)
                        },
                        set: { newColor in
                            if let rgb = rgbColor(from: newColor) {
                                selection.wrappedValue = rgb
                            }
                        }
                    ),
                    supportsOpacity: false
                )
                .labelsHidden()
                .frame(width: 28)
            }
        }
    }

    private func rgbColor(from color: Color) -> MacKeyRollCore.RGBColor? {
        let nsColor = NSColor(color)
        guard let converted = nsColor.usingColorSpace(.sRGB) else { return nil }
        return MacKeyRollCore.RGBColor(
            red: Double(converted.redComponent),
            green: Double(converted.greenComponent),
            blue: Double(converted.blueComponent)
        )
    }
}
