import AppKit
import SwiftUI
import LANTransferCore

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var recordingAction: GlobalHotkeyAction?
    @State private var invalidShortcutAction: GlobalHotkeyAction?
    @State private var keyMonitor: Any?

    var body: some View {
        TabView {
            generalTab
                .tabItem {
                    Label(model.t(.settingsTabGeneral), systemImage: "gearshape")
                }

            shortcutsTab
                .tabItem {
                    Label(model.t(.settingsTabShortcuts), systemImage: "command")
                }

            statusBarTab
                .tabItem {
                    Label(model.t(.settingsTabStatusBar), systemImage: "menubar.rectangle")
                }

            networkStorageTab
                .tabItem {
                    Label(model.t(.settingsTabNetwork), systemImage: "network")
                }
        }
        .tint(BrandTheme.accent)
        .frame(width: 500, height: 410)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.willCloseNotification)) { _ in
            stopRecording()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
            stopRecording()
        }
        .onDisappear {
            stopRecording()
        }
    }

    // MARK: - General Tab

    private var generalTab: some View {
        Form {
            Section(model.t(.generalSection)) {
                Picker(model.t(.language), selection: $model.language) {
                    ForEach(AppLanguage.allCases) { lang in
                        Text(lang.fullLabel).tag(lang)
                    }
                }
                .pickerStyle(.segmented)

                VStack(alignment: .leading, spacing: 4) {
                    Picker(model.t(.dockVisibilityTitle), selection: $model.dockVisibilityMode) {
                        ForEach(DockVisibilityMode.allCases) { mode in
                            Text(model.t(mode.localizedKey)).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    Text(model.t(.dockVisibilityHint))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Toggle(model.t(.pinWindow), isOn: $model.isWindowPinned)
                    Text(model.t(.pinWindowHint))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Toggle(model.t(.autoAdd), isOn: $model.autoAddText)
                    Text(model.t(.autoAddHint))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Toggle(model.t(.launchAtLogin), isOn: $model.launchAtLogin)
                    Text(model.t(.launchAtLoginHint))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .onAppear { stopRecording() }
    }

    // MARK: - Global Shortcuts Tab

    private var shortcutsTab: some View {
        Form {
            Section(model.t(.shortcutsSection)) {
                VStack(alignment: .leading, spacing: 3) {
                    Toggle(
                        model.t(.enableGlobalHotkeys),
                        isOn: Binding(
                            get: { model.hotkeyConfig.isEnabled },
                            set: { newValue in
                                stopRecording()
                                model.hotkeyConfig.isEnabled = newValue
                            }
                        )
                    )
                    Text(model.t(.enableGlobalHotkeysHint))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                hotkeyRow(
                    action: .toggleWindow,
                    title: model.t(.hotkeyToggleWindow),
                    subtitle: model.t(.hotkeyToggleWindowHint)
                )

                hotkeyRow(
                    action: .shareClipboard,
                    title: model.t(.hotkeyShareClipboard),
                    subtitle: model.t(.hotkeyShareClipboardHint)
                )

                HStack {
                    Label {
                        Text(model.t(.hotkeyNoPermissionNote))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } icon: {
                        Image(systemName: "checkmark.shield")
                            .foregroundStyle(BrandTheme.signalText)
                    }

                    Spacer(minLength: 12)

                    Button(model.t(.hotkeyResetDefaults)) {
                        stopRecording()
                        invalidShortcutAction = nil
                        model.resetHotkeysToDefault()
                    }
                    .controlSize(.small)
                    .disabled(model.hotkeyConfig == .default)
                }
            }
        }
        .formStyle(.grouped)
        .onDisappear { stopRecording() }
    }

    private func hotkeyRow(action: GlobalHotkeyAction, title: String, subtitle: String) -> some View {
        let binding = model.hotkeyConfig.binding(for: action)
        let isRecording = recordingAction == action
        let isEnabled = model.hotkeyConfig.isEnabled
        let hasConflict = isEnabled && model.hotkeyConflictActions.contains(action)
        let isInvalid = invalidShortcutAction == action

        return VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.callout.weight(.medium))
                        .foregroundStyle(isEnabled ? .primary : .secondary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)

                HStack(spacing: 4) {
                    Button {
                        if isRecording {
                            stopRecording()
                        } else {
                            startRecording(for: action)
                        }
                    } label: {
                        Text(isRecording
                             ? model.t(.hotkeyRecordPrompt)
                             : (binding?.displayString ?? model.t(.hotkeyNotSet)))
                            .font(.caption.weight(.semibold).monospaced())
                            .foregroundStyle(
                                isRecording
                                    ? BrandTheme.onAccent
                                    : (binding != nil ? BrandTheme.textPrimary : BrandTheme.textTertiary)
                            )
                            .frame(minWidth: 96)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                isRecording ? BrandTheme.accent : BrandTheme.controlFill,
                                in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .stroke(
                                        isRecording
                                            ? BrandTheme.accent
                                            : (hasConflict ? BrandTheme.warning : BrandTheme.borderSubtle),
                                        lineWidth: isRecording ? 1.5 : 1
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(!isEnabled)

                    if binding != nil && !isRecording {
                        Button {
                            invalidShortcutAction = nil
                            model.setHotkeyBinding(nil, for: action)
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(BrandTheme.textTertiary)
                        }
                        .buttonStyle(.plain)
                        .disabled(!isEnabled)
                        .help(model.t(.hotkeyClear))
                    }
                }
            }

            if isInvalid {
                Text(model.t(.hotkeyInvalidHint))
                    .font(.caption2)
                    .foregroundStyle(BrandTheme.danger)
            } else if hasConflict {
                Label(model.t(.hotkeyConflictHint), systemImage: "exclamationmark.triangle.fill")
                    .font(.caption2)
                    .foregroundStyle(BrandTheme.warningOnSoft)
            }
        }
        .opacity(isEnabled ? 1.0 : 0.65)
    }

    private func startRecording(for action: GlobalHotkeyAction) {
        stopRecording()
        invalidShortcutAction = nil
        recordingAction = action
        model.setHotkeyRecordingActive(true)

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            // Escape cancels recording
            if event.keyCode == 53 {
                stopRecording()
                return nil
            }
            // Bare Delete / Forward Delete clears binding
            let modifiers = GlobalHotkeyBinding.carbonModifiers(from: event.modifierFlags)
            if (event.keyCode == 51 || event.keyCode == 117) && modifiers == 0 {
                model.setHotkeyBinding(nil, for: action)
                invalidShortcutAction = nil
                stopRecording()
                return nil
            }
            let candidate = GlobalHotkeyBinding.from(event: event)
            if candidate.isValid {
                model.setHotkeyBinding(candidate, for: action)
                invalidShortcutAction = nil
                stopRecording()
            } else {
                invalidShortcutAction = action
            }
            return nil
        }
    }

    private func stopRecording() {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
        if recordingAction != nil {
            recordingAction = nil
            model.setHotkeyRecordingActive(false)
        }
    }

    // MARK: - Status Bar Tab (Streamlined, Links to Main Window Zodiac & Custom Gallery)

    private var statusBarTab: some View {
        Form {
            Section(model.t(.statusBarSection)) {
                HStack(spacing: 12) {
                    AnimatedRunnerPreview(
                        kind: model.runnerKind,
                        palette: model.runnerPalette,
                        customStore: model.customRunnerStore,
                        customRevision: model.customRunnerRevision,
                        scale: 1.35
                    )
                    .frame(width: 44, height: 32)
                    .background(BrandTheme.controlFill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.t(.currentRunnerLabel))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("\(model.t(model.runnerKind.localizedKey)) · \(model.t(model.runnerPalette.localizedKey))")
                            .font(.callout.weight(.semibold))
                    }

                    Spacer()

                    Button(model.t(.openZodiacGallery)) {
                        model.openZodiacGallery()
                    }
                    .controlSize(.small)
                }

                Text(model.t(.openZodiacGalleryHint))
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Picker(model.t(.statusBarMetricTitle), selection: $model.statusBarMetricStyle) {
                    ForEach(StatusBarMetricStyle.allCases) { style in
                        Text(model.t(style.localizedKey)).tag(style)
                    }
                }
                .pickerStyle(.segmented)

                Picker(model.t(.runnerSpeedTitle), selection: $model.runnerSpeedMode) {
                    ForEach(RunnerSpeedMode.allCases) { mode in
                        Text(model.t(mode.localizedKey)).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                Label {
                    Text(model.t(.statusBarDropTip))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } icon: {
                    Image(systemName: "arrow.down.doc")
                        .foregroundStyle(BrandTheme.accent)
                }
            }
        }
        .formStyle(.grouped)
        .onAppear { stopRecording() }
    }

    // MARK: - Network & Storage Tab

    private var networkStorageTab: some View {
        Form {
            Section(model.t(.networkSection)) {
                LabeledContent(model.t(.localNetwork)) {
                    StatusPill(text: model.statusBadgeText, tone: model.statusTone)
                }

                LabeledContent(model.t(.serverPort)) {
                    Text(String(model.port))
                        .font(.body.monospacedDigit())
                }

                if model.addresses.count > 1 {
                    Picker(model.t(.networkInterfaces), selection: Binding(
                        get: { model.activeAddress?.id ?? "" },
                        set: { newID in
                            if let match = model.addresses.first(where: { $0.id == newID }) {
                                model.selectAddress(match)
                            }
                        }
                    )) {
                        ForEach(model.addresses) { address in
                            Text(address.displayLabel).tag(address.id)
                        }
                    }
                } else {
                    LabeledContent(model.t(.networkInterfaces)) {
                        Text(model.activeAddress?.displayLabel ?? model.t(.noLAN))
                            .foregroundStyle(model.activeAddress == nil ? .secondary : .primary)
                    }
                }

                HStack {
                    Button(model.t(.refreshNetwork), systemImage: "arrow.clockwise") {
                        model.refreshNetwork()
                    }
                    if case .failed = model.serverState {
                        Button(model.t(.retry), action: model.retryServer)
                    }
                }
            }

            Section(model.t(.storageSection)) {
                LabeledContent(model.t(.storagePath)) {
                    HStack(spacing: 8) {
                        Text(model.storagePathDisplay)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Button(model.t(.openStorageFolder)) {
                            model.openStorageFolder()
                        }
                        .controlSize(.small)
                    }
                }

                Text(model.t(.storageDescription))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .onAppear { stopRecording() }
    }
}
