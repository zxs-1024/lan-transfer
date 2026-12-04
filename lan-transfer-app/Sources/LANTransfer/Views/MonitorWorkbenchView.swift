import AppKit
import SwiftUI
import LANTransferCore

enum WorkbenchTab: String, CaseIterable, Identifiable {
    case monitor
    case zodiac
    case custom

    var id: String { rawValue }

    var localizedKey: LocalizedKey {
        switch self {
        case .monitor: .tabMonitor
        case .zodiac: .tabZodiac
        case .custom: .tabCustom
        }
    }
}

struct MonitorWorkbenchView: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var monitor: SystemMonitorService

    private var paperCutAccent: Color {
        Color(nsColor: RunnerLibrary.paperCutRedColor)
    }

    private var activeRunnerAccent: Color {
        model.runnerPalette == .paperCutRed ? paperCutAccent : BrandTheme.accent
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            workbenchHeader

            Group {
                switch model.workbenchTab {
                case .monitor:
                    monitorTabContent
                case .zodiac:
                    zodiacTabContent
                case .custom:
                    customTabContent
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(.horizontal, 14)
        .padding(.top, 18)
        .padding(.bottom, 14)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background(BrandTheme.surfaceElevated)
        .animation(.easeOut(duration: 0.15), value: model.workbenchTab)
    }

    // MARK: - Top Tab Bar & Collapse Control

    private var workbenchHeader: some View {
        HStack(spacing: 8) {
            HStack(spacing: 2) {
                ForEach(WorkbenchTab.allCases) { tab in
                    let isSelected = model.workbenchTab == tab
                    Button {
                        withAnimation(.easeOut(duration: 0.15)) {
                            model.workbenchTab = tab
                        }
                    } label: {
                        Text(model.t(tab.localizedKey))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(isSelected ? BrandTheme.onAccent : BrandTheme.textSecondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 24)
                            .background(
                                isSelected ? tabHighlightColor(for: tab) : .clear,
                                in: Capsule()
                            )
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .frame(height: 30)
            .background(BrandTheme.surface, in: Capsule())
            .overlay(Capsule().stroke(BrandTheme.border, lineWidth: 1))

            Button {
                withAnimation(.easeOut(duration: 0.18)) {
                    model.isMonitorPanelOpen = false
                }
            } label: {
                Image(systemName: "sidebar.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(BrandTheme.textSecondary)
                    .frame(width: 28, height: 28)
                    .background(BrandTheme.surface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(BrandTheme.border, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .help(model.t(.hideWorkbench))
        }
    }

    private func tabHighlightColor(for tab: WorkbenchTab) -> Color {
        if tab == .zodiac && model.runnerPalette == .paperCutRed {
            return paperCutAccent
        }
        return BrandTheme.accent
    }

    // MARK: - 1. Live Device Monitor Tab

    private var monitorTabContent: some View {
        let snap = monitor.snapshot
        return ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 10) {
                cpuCard(snap.cpu)
                memoryCard(snap.memory)
                storageCard(snap.storage)
                batteryCard(snap.battery)
                networkCard(snap.network)

                Button(action: openActivityMonitor) {
                    HStack(spacing: 6) {
                        Image(systemName: "waveform.path.ecg")
                            .font(.caption.weight(.semibold))
                        Text(model.t(.actionActivityMonitor))
                            .font(.caption.weight(.semibold))
                    }
                }
                .buttonStyle(StudioButtonStyle(role: .secondary, height: 30, cornerRadius: 8, horizontalPadding: 12, fullWidth: true))
                .padding(.top, 2)
            }
            .padding(.bottom, 4)
        }
    }

    private func cpuCard(_ cpu: CPUMetrics) -> some View {
        let valueColor: Color = cpu.totalPercent >= 90
            ? BrandTheme.danger
            : (cpu.totalPercent >= 70 ? BrandTheme.warning : BrandTheme.textPrimary)

        return SurfaceCard(padding: 11) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    metricBadgeIcon("cpu", tint: BrandTheme.accent)
                    Text(model.t(.cpu))
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(BrandTheme.textPrimary)
                    Spacer(minLength: 4)
                    Text(TelemetryFormatter.percent(cpu.totalPercent))
                        .font(.system(size: 15, weight: .bold).monospacedDigit())
                        .foregroundStyle(valueColor)
                }

                HStack(spacing: 6) {
                    miniStatPill(label: model.t(.cpuSystem), value: TelemetryFormatter.percent(cpu.systemPercent))
                    miniStatPill(label: model.t(.cpuUser), value: TelemetryFormatter.percent(cpu.userPercent))
                    miniStatPill(label: model.t(.cpuIdle), value: TelemetryFormatter.percent(cpu.idlePercent))
                }

                CPUSparklineView(samples: monitor.cpuHistory)
                    .frame(height: 30)
            }
        }
    }

    private func memoryCard(_ mem: MemoryMetrics) -> some View {
        let pressureTone: (fg: Color, bg: Color, border: Color) = {
            if mem.pressurePercent >= 85 {
                return (BrandTheme.danger, BrandTheme.dangerSoft, BrandTheme.dangerBorder)
            } else if mem.pressurePercent >= 60 {
                return (BrandTheme.warningOnSoft, BrandTheme.warningSoft, BrandTheme.warningBorder)
            }
            return (BrandTheme.textSecondary, BrandTheme.surfaceElevated, BrandTheme.border)
        }()

        return SurfaceCard(padding: 11) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    metricBadgeIcon("memorychip", tint: BrandTheme.accent)
                    Text(model.t(.memory))
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(BrandTheme.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text("\(model.t(.memoryPressure)) \(TelemetryFormatter.wholePercent(mem.pressurePercent))")
                        .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                        .foregroundStyle(pressureTone.fg)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(pressureTone.bg, in: Capsule())
                        .overlay(Capsule().stroke(pressureTone.border, lineWidth: 1))
                    Text(TelemetryFormatter.percent(mem.usedPercent))
                        .font(.system(size: 14, weight: .bold).monospacedDigit())
                        .foregroundStyle(BrandTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }

                HStack(spacing: 6) {
                    miniStatPill(label: model.t(.memoryApp), value: TelemetryFormatter.memorySize(mem.appBytes))
                    miniStatPill(label: model.t(.memoryWired), value: TelemetryFormatter.memorySize(mem.wiredBytes))
                    miniStatPill(label: model.t(.memoryCompressed), value: TelemetryFormatter.memorySize(mem.compressedBytes))
                }
            }
        }
    }

    private func storageCard(_ storage: StorageMetrics) -> some View {
        SurfaceCard(padding: 11) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 8) {
                    metricBadgeIcon("internaldrive", tint: BrandTheme.accent)
                    Text(model.t(.storage))
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(BrandTheme.textPrimary)
                    Spacer(minLength: 4)
                    Text("\(TelemetryFormatter.percent(storage.usedPercent)) \(model.t(.storageUsedSuffix))")
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundStyle(storage.usedPercent >= 90 ? BrandTheme.danger : BrandTheme.textPrimary)
                }

                GeometryReader { proxy in
                    let ratio = min(1.0, max(0.0, storage.usedPercent / 100.0))
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(BrandTheme.surfaceElevated)
                        Capsule()
                            .fill(storage.usedPercent >= 90 ? BrandTheme.danger : BrandTheme.accent)
                            .frame(width: max(4, proxy.size.width * ratio))
                    }
                    .overlay(Capsule().stroke(BrandTheme.border, lineWidth: 1))
                }
                .frame(height: 8)

                HStack {
                    Text("\(TelemetryFormatter.decimalStorage(storage.usedBytes)) / \(TelemetryFormatter.decimalStorage(storage.totalBytes))")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(BrandTheme.textSecondary)
                    Spacer()
                }
            }
        }
    }

    private func batteryCard(_ battery: BatteryMetrics?) -> some View {
        SurfaceCard(padding: 11) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    metricBadgeIcon(batterySymbol(battery), tint: battery?.powerSource == .charging ? BrandTheme.signal : BrandTheme.accent)
                    Text(model.t(.battery))
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(BrandTheme.textPrimary)
                    Spacer(minLength: 4)
                    if let battery {
                        Text(batteryPowerSourceLabel(battery.powerSource))
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(battery.powerSource == .charging ? BrandTheme.signalText : BrandTheme.textSecondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(
                                battery.powerSource == .charging ? BrandTheme.signalSoft : BrandTheme.surfaceElevated,
                                in: Capsule()
                            )
                        Text(TelemetryFormatter.percent(battery.chargePercent))
                            .font(.system(size: 14, weight: .bold).monospacedDigit())
                            .foregroundStyle(BrandTheme.textPrimary)
                    }
                }

                if let battery {
                    let hasDetail = battery.maxCapacityPercent != nil || battery.cycleCount != nil || battery.temperatureCelsius != nil
                    if hasDetail {
                        HStack(spacing: 6) {
                            if let health = battery.maxCapacityPercent {
                                miniStatPill(label: model.t(.batteryMaxCapacity), value: TelemetryFormatter.percent(health))
                            }
                            if let cycles = battery.cycleCount {
                                miniStatPill(label: model.t(.batteryCycles), value: "\(cycles)")
                            }
                            if let temp = battery.temperatureCelsius {
                                miniStatPill(label: model.t(.batteryTemperature), value: TelemetryFormatter.temperature(temp))
                            }
                        }
                    }
                } else {
                    Text(model.t(.batteryNoBattery))
                        .font(.caption)
                        .foregroundStyle(BrandTheme.textSecondary)
                }
            }
        }
    }

    private func networkCard(_ net: NetworkMetrics) -> some View {
        let resolvedIP = net.localIP ?? model.activeAddress?.address
        return SurfaceCard(padding: 11) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    metricBadgeIcon(networkSymbol(net.connectionKind), tint: net.connectionKind == .disconnected ? BrandTheme.warning : BrandTheme.signal)
                    Text(model.t(.network))
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(BrandTheme.textPrimary)
                    Spacer(minLength: 4)
                    Text(networkKindLabel(net.connectionKind))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(BrandTheme.textSecondary)
                }

                Button {
                    if let resolvedIP {
                        model.copyLocalIP(resolvedIP)
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(model.t(.networkLocalIP))
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(BrandTheme.textTertiary)
                        Spacer(minLength: 4)
                        Text(resolvedIP ?? "--")
                            .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(BrandTheme.textPrimary)
                        if resolvedIP != nil {
                            Image(systemName: "doc.on.doc")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(BrandTheme.textTertiary)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(BrandTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .stroke(BrandTheme.border, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .disabled(resolvedIP == nil)

                HStack(spacing: 6) {
                    speedPill(
                        arrow: "arrow.up",
                        color: BrandTheme.accent,
                        label: model.t(.networkUpload),
                        value: TelemetryFormatter.transferRate(net.uploadBytesPerSecond)
                    )
                    speedPill(
                        arrow: "arrow.down",
                        color: BrandTheme.signal,
                        label: model.t(.networkDownload),
                        value: TelemetryFormatter.transferRate(net.downloadBytesPerSecond)
                    )
                }
            }
        }
    }

    private func metricBadgeIcon(_ symbol: String, tint: Color) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(tint.opacity(0.13))
                .frame(width: 24, height: 24)
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(tint)
        }
    }

    private func miniStatPill(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(BrandTheme.textTertiary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                .foregroundStyle(BrandTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BrandTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    private func speedPill(arrow: String, color: Color, label: String, value: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: arrow)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(color)
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(BrandTheme.textTertiary)
                Text(value)
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                    .foregroundStyle(BrandTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity)
        .background(BrandTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    // MARK: - 2. 12 Chinese Zodiac Paper-Cut Gallery Tab

    private var zodiacTabContent: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 10) {
                // Hero preview stage
                SurfaceCard(padding: 11) {
                    VStack(spacing: 9) {
                        HStack(spacing: 10) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(model.runnerPalette == .paperCutRed ? paperCutAccent.opacity(0.09) : BrandTheme.surfaceElevated)
                                    .frame(width: 78, height: 54)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .stroke(
                                                model.runnerPalette == .paperCutRed ? paperCutAccent.opacity(0.28) : BrandTheme.border,
                                                lineWidth: 1
                                            )
                                    )
                                AnimatedRunnerPreview(
                                    kind: model.runnerKind,
                                    palette: model.runnerPalette,
                                    customStore: model.customRunnerStore,
                                    customRevision: model.customRunnerRevision,
                                    scale: 2.3
                                )
                            }

                            VStack(alignment: .leading, spacing: 3) {
                                Text(model.t(model.runnerKind.localizedKey))
                                    .font(.headline.weight(.bold))
                                    .foregroundStyle(BrandTheme.textPrimary)
                                Text(model.runnerKind.isZodiac ? model.t(.runnerPickerTitle) : model.t(.statusBarRunner))
                                    .font(.caption2)
                                    .foregroundStyle(BrandTheme.textSecondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }

                        Picker("", selection: $model.runnerPalette) {
                            ForEach(RunnerPalette.allCases) { palette in
                                Text(model.t(palette.localizedKey)).tag(palette)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                    }
                }

                // 3 x 4 Chinese Zodiac Paper-Cut Grid
                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 7),
                        GridItem(.flexible(), spacing: 7),
                        GridItem(.flexible(), spacing: 7)
                    ],
                    spacing: 7
                ) {
                    ForEach(RunnerKind.zodiacCases) { kind in
                        ZodiacRunnerTile(
                            kind: kind,
                            palette: model.runnerPalette,
                            title: model.t(kind.localizedKey),
                            selected: model.runnerKind == kind,
                            accentColor: activeRunnerAccent,
                            customStore: model.customRunnerStore,
                            customRevision: model.customRunnerRevision
                        ) {
                            model.runnerKind = kind
                        }
                    }
                }

                // Classic + Custom quick buttons
                HStack(spacing: 7) {
                    ZodiacRunnerTile(
                        kind: .classic,
                        palette: model.runnerPalette,
                        title: model.t(.runnerClassic),
                        selected: model.runnerKind == .classic,
                        accentColor: BrandTheme.accent,
                        customStore: model.customRunnerStore,
                        customRevision: model.customRunnerRevision
                    ) {
                        model.runnerKind = .classic
                    }

                    if model.customRunnerMetadata != nil {
                        ZodiacRunnerTile(
                            kind: .custom,
                            palette: model.runnerPalette,
                            title: model.t(.runnerCustom),
                            selected: model.runnerKind == .custom,
                            accentColor: BrandTheme.accent,
                            customStore: model.customRunnerStore,
                            customRevision: model.customRunnerRevision
                        ) {
                            model.runnerKind = .custom
                        }
                    } else {
                        Button {
                            withAnimation(.easeOut(duration: 0.15)) {
                                model.workbenchTab = .custom
                            }
                        } label: {
                            VStack(spacing: 4) {
                                Image(systemName: "plus.circle")
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundStyle(BrandTheme.textSecondary)
                                    .frame(height: 24)
                                Text(model.t(.runnerCustom))
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(BrandTheme.textSecondary)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(BrandTheme.surface, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .stroke(BrandTheme.border, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Speed & Menu Bar Readout controls
                SurfaceCard(padding: 10) {
                    VStack(alignment: .leading, spacing: 9) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(model.t(.runnerSpeedTitle))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(BrandTheme.textSecondary)
                            Picker("", selection: $model.runnerSpeedMode) {
                                ForEach(RunnerSpeedMode.allCases) { mode in
                                    Text(model.t(mode.localizedKey)).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                        }

                        VStack(alignment: .leading, spacing: 5) {
                            Text(model.t(.statusBarMetricTitle))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(BrandTheme.textSecondary)
                            Picker("", selection: $model.statusBarMetricStyle) {
                                ForEach(StatusBarMetricStyle.allCases) { style in
                                    Text(model.t(style.localizedKey)).tag(style)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                        }
                    }
                }
            }
            .padding(.bottom, 4)
        }
    }

    // MARK: - 3. Custom Runner Tab

    private var customTabContent: some View {
        let meta = model.customRunnerMetadata
        return ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 11) {
                SurfaceCard(padding: 14) {
                    VStack(spacing: 10) {
                        if let meta {
                            AnimatedRunnerPreview(
                                kind: .custom,
                                palette: model.runnerPalette,
                                customStore: model.customRunnerStore,
                                customRevision: model.customRunnerRevision,
                                scale: 2.35
                            )
                            .frame(height: 54)

                            Text(LocalizedKey.customRunnerFramesSummary(count: meta.frameCount, language: model.language))
                                .font(.caption.weight(.medium))
                                .foregroundStyle(BrandTheme.textSecondary)
                        } else {
                            Image(systemName: "photo.on.rectangle.angled")
                                .font(.system(size: 28))
                                .foregroundStyle(BrandTheme.textTertiary)
                            Text(model.t(.customRunnerEmpty))
                                .font(.caption.weight(.medium))
                                .foregroundStyle(BrandTheme.textSecondary)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(BrandTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .stroke(BrandTheme.border, style: StrokeStyle(lineWidth: 1, dash: meta == nil ? [5, 4] : []))
                    )
                }

                Text(model.t(.customRunnerHint))
                    .font(.caption)
                    .foregroundStyle(BrandTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    model.openCustomRunnerImporter()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "square.and.arrow.down")
                            .font(.caption.weight(.semibold))
                        Text(model.t(meta == nil ? .customRunnerImport : .customRunnerReplace))
                            .font(.caption.weight(.semibold))
                    }
                }
                .buttonStyle(StudioButtonStyle(role: .primary, height: 32, cornerRadius: 8, horizontalPadding: 12, fullWidth: true))

                if let meta {
                    SurfaceCard(padding: 11) {
                        VStack(alignment: .leading, spacing: 8) {
                            Toggle(
                                model.t(.customRunnerTemplateToggle),
                                isOn: Binding(
                                    get: { meta.useTemplate },
                                    set: { model.setCustomRunnerUseTemplate($0) }
                                )
                            )
                            .toggleStyle(.switch)
                            .controlSize(.small)
                            .font(.caption)

                            if !meta.hasOriginalAlpha {
                                Text(model.t(.customRunnerOpaqueHint))
                                    .font(.caption2)
                                    .foregroundStyle(BrandTheme.warningOnSoft)
                                    .padding(8)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(BrandTheme.warningSoft, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .stroke(BrandTheme.warningBorder, lineWidth: 1)
                                    )
                            }
                        }
                    }

                    Button {
                        model.clearCustomRunner()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "trash")
                                .font(.caption.weight(.semibold))
                            Text(model.t(.customRunnerClear))
                                .font(.caption.weight(.semibold))
                        }
                        .foregroundStyle(BrandTheme.danger)
                        .frame(maxWidth: .infinity)
                        .frame(height: 30)
                        .background(BrandTheme.dangerSoft, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(BrandTheme.dangerBorder, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.bottom, 4)
        }
    }

    // MARK: - Helpers

    private func openActivityMonitor() {
        let url = URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app")
        let config = NSWorkspace.OpenConfiguration()
        NSWorkspace.shared.openApplication(at: url, configuration: config, completionHandler: nil)
    }

    private func batterySymbol(_ battery: BatteryMetrics?) -> String {
        guard let battery else { return "powerplug" }
        if battery.powerSource == .charging { return "battery.100.bolt" }
        switch battery.chargePercent {
        case 80...: return "battery.100"
        case 55..<80: return "battery.75"
        case 30..<55: return "battery.50"
        case 10..<30: return "battery.25"
        default: return "battery.0"
        }
    }

    private func batteryPowerSourceLabel(_ source: BatteryPowerSource) -> String {
        switch source {
        case .battery: model.t(.batterySourceBattery)
        case .acPower: model.t(.batterySourceAdapter)
        case .charging: model.t(.batterySourceCharging)
        }
    }

    private func networkSymbol(_ kind: NetworkConnectionKind) -> String {
        switch kind {
        case .wifi: "wifi"
        case .ethernet: "cable.connector"
        case .other: "globe"
        case .disconnected: "wifi.slash"
        }
    }

    private func networkKindLabel(_ kind: NetworkConnectionKind) -> String {
        switch kind {
        case .wifi: model.t(.networkWiFi)
        case .ethernet: model.t(.networkEthernet)
        case .other: model.t(.networkOther)
        case .disconnected: model.t(.networkDisconnected)
        }
    }
}

// MARK: - CPU Sparkline Canvas

private struct CPUSparklineView: View {
    let samples: [Double]

    var body: some View {
        Canvas { context, size in
            let width = size.width
            let height = size.height
            guard width > 2, height > 2 else { return }

            // Subtle 50% dashed midpoint + bottom baseline
            var midPath = Path()
            midPath.move(to: CGPoint(x: 0, y: height * 0.5))
            midPath.addLine(to: CGPoint(x: width, y: height * 0.5))
            context.stroke(
                midPath,
                with: .color(BrandTheme.border.opacity(0.65)),
                style: StrokeStyle(lineWidth: 0.75, dash: [3, 3])
            )

            var basePath = Path()
            basePath.move(to: CGPoint(x: 0, y: height - 0.5))
            basePath.addLine(to: CGPoint(x: width, y: height - 0.5))
            context.stroke(basePath, with: .color(BrandTheme.border.opacity(0.9)), lineWidth: 1)

            let maxCount = 60
            let plotted = samples.suffix(maxCount)
            guard !plotted.isEmpty else { return }

            let points: [CGPoint]
            if plotted.count == 1, let only = plotted.first {
                let y = height - CGFloat(min(100, max(0, only)) / 100.0) * (height - 3) - 1.5
                points = [CGPoint(x: 0, y: y), CGPoint(x: width, y: y)]
            } else {
                let stepX = width / CGFloat(maxCount - 1)
                let startOffset = CGFloat(maxCount - plotted.count) * stepX
                points = plotted.enumerated().map { idx, value in
                    let clamped = min(100.0, max(0.0, value))
                    let x = startOffset + CGFloat(idx) * stepX
                    let y = height - CGFloat(clamped / 100.0) * (height - 3) - 1.5
                    return CGPoint(x: x, y: y)
                }
            }

            var line = Path()
            line.move(to: points[0])
            for pt in points.dropFirst() {
                line.addLine(to: pt)
            }

            var fill = line
            if let last = points.last, let first = points.first {
                fill.addLine(to: CGPoint(x: last.x, y: height))
                fill.addLine(to: CGPoint(x: first.x, y: height))
                fill.closeSubpath()
            }

            context.fill(
                fill,
                with: .linearGradient(
                    Gradient(colors: [BrandTheme.accent.opacity(0.42), BrandTheme.accent.opacity(0.05)]),
                    startPoint: CGPoint(x: 0, y: 0),
                    endPoint: CGPoint(x: 0, y: height)
                )
            )
            context.stroke(
                line,
                with: .color(BrandTheme.accent),
                style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)
            )
        }
    }
}

// MARK: - Zodiac Runner Tile & Live Animated Preview

private struct ZodiacRunnerTile: View {
    let kind: RunnerKind
    let palette: RunnerPalette
    let title: String
    let selected: Bool
    let accentColor: Color
    let customStore: CustomRunnerStore
    let customRevision: Int
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                AnimatedRunnerPreview(
                    kind: kind,
                    palette: palette,
                    customStore: customStore,
                    customRevision: customRevision,
                    scale: 1.32
                )
                .frame(height: 26)

                HStack(spacing: 3) {
                    if selected {
                        Circle()
                            .fill(accentColor)
                            .frame(width: 5, height: 5)
                    }
                    Text(title)
                        .font(.caption2.weight(selected ? .bold : .medium))
                        .foregroundStyle(selected ? BrandTheme.textPrimary : BrandTheme.textSecondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .padding(.horizontal, 4)
            .background(
                selected ? accentColor.opacity(0.13) : (isHovered ? BrandTheme.surface : BrandTheme.surface.opacity(0.75)),
                in: RoundedRectangle(cornerRadius: 9, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(selected ? accentColor : BrandTheme.border, lineWidth: selected ? 1.5 : 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

struct AnimatedRunnerPreview: View {
    let kind: RunnerKind
    let palette: RunnerPalette
    let customStore: CustomRunnerStore
    let customRevision: Int
    var scale: CGFloat = 1.6

    var body: some View {
        let _ = customRevision
        let frames = RunnerLibrary.frames(for: kind, palette: palette, customStore: customStore).frames
        if frames.count <= 1 {
            renderImage(frames.first ?? StatusBarIcon.templateImage())
        } else {
            TimelineView(.periodic(from: .now, by: 0.16)) { context in
                let step = Int(context.date.timeIntervalSinceReferenceDate / 0.16)
                let idx = abs(step) % frames.count
                renderImage(frames[idx])
            }
        }
    }

    @ViewBuilder
    private func renderImage(_ image: NSImage) -> some View {
        let base = Image(nsImage: image)
            .renderingMode(image.isTemplate ? .template : .original)
            .interpolation(.high)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(width: image.size.width * scale, height: image.size.height * scale)

        if image.isTemplate {
            base.foregroundStyle(BrandTheme.textPrimary)
        } else {
            base
        }
    }
}
