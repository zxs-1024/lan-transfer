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
