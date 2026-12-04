import SwiftUI
import LANTransferCore

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Form {
            Section(model.t(.generalSection)) {
                Picker(model.t(.language), selection: $model.language) {
                    ForEach(AppLanguage.allCases) { lang in
                        Text(lang.fullLabel).tag(lang)
                    }
                }
                .pickerStyle(.segmented)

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

            Section(model.t(.statusBarSection)) {
                let availableRunners: [RunnerKind] = model.customRunnerMetadata != nil
                    ? RunnerKind.allCases
                    : RunnerKind.allCases.filter { $0 != .custom }

                HStack(spacing: 10) {
                    Picker(model.t(.statusBarRunner), selection: $model.runnerKind) {
                        ForEach(availableRunners) { kind in
                            Text(model.t(kind.localizedKey)).tag(kind)
                        }
                    }

                    AnimatedRunnerPreview(
                        kind: model.runnerKind,
                        palette: model.runnerPalette,
                        customStore: model.customRunnerStore,
                        customRevision: model.customRunnerRevision,
                        scale: 1.25
                    )
                    .frame(width: 38, height: 26)
                    .background(BrandTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(BrandTheme.border, lineWidth: 1)
                    )
                }

                Picker(model.t(.runnerPaletteTitle), selection: $model.runnerPalette) {
                    ForEach(RunnerPalette.allCases) { palette in
                        Text(model.t(palette.localizedKey)).tag(palette)
                    }
                }
                .pickerStyle(.segmented)

                Picker(model.t(.runnerSpeedTitle), selection: $model.runnerSpeedMode) {
                    ForEach(RunnerSpeedMode.allCases) { mode in
                        Text(model.t(mode.localizedKey)).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                Picker(model.t(.statusBarMetricTitle), selection: $model.statusBarMetricStyle) {
                    ForEach(StatusBarMetricStyle.allCases) { style in
                        Text(model.t(style.localizedKey)).tag(style)
                    }
                }
                .pickerStyle(.segmented)

                LabeledContent(model.t(.customRunnerTitle)) {
                    HStack(spacing: 8) {
                        if let meta = model.customRunnerMetadata {
                            Text(LocalizedKey.customRunnerFramesSummary(count: meta.frameCount, language: model.language))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Button(model.t(model.customRunnerMetadata == nil ? .customRunnerImport : .customRunnerReplace)) {
                            model.openCustomRunnerImporter()
                        }
                        .controlSize(.small)
                        if model.customRunnerMetadata != nil {
                            Button(model.t(.clearAction), role: .destructive) {
                                model.clearCustomRunner()
                            }
                            .controlSize(.small)
                        }
                    }
                }

                if let meta = model.customRunnerMetadata {
                    Toggle(
                        model.t(.customRunnerTemplateToggle),
                        isOn: Binding(
                            get: { meta.useTemplate },
                            set: { model.setCustomRunnerUseTemplate($0) }
                        )
                    )
                    if !meta.hasOriginalAlpha {
                        Text(model.t(.customRunnerOpaqueHint))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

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
        .tint(BrandTheme.accent)
        .frame(width: 470)
        .fixedSize(horizontal: false, vertical: true)
    }
}
