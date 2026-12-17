import AppKit
import SwiftUI
import UniformTypeIdentifiers
import LANTransferCore

struct ContentView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var model: AppModel
    @State private var showClearConfirm = false
    @State private var showQRZoom = false
    @State private var isDropTargeted = false

    private var clearConfirmMessage: String {
        let hasLocked = model.lockedItemCount(for: model.streamFilter) > 0
        switch model.streamFilter {
        case .all:
            return model.t(hasLocked ? .clearAllKeepLockedConfirm : .clearAllConfirm)
        case .files:
            return model.t(hasLocked ? .clearFilesKeepLockedConfirm : .clearFilesConfirm)
        case .text:
            return model.t(hasLocked ? .clearTextsKeepLockedConfirm : .clearTextsConfirm)
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            HStack(spacing: 0) {
                ConnectionRailView(showQRZoom: $showQRZoom)
                    .frame(width: 260)

                Rectangle()
                    .fill(BrandTheme.separator)
                    .frame(width: 1)

                TransferStudioView(
                    thumbnails: model.thumbnails,
                    monitor: model.monitor,
                    showClearConfirm: $showClearConfirm
                )
                .frame(minWidth: 360, maxWidth: .infinity)

                if model.isMonitorPanelOpen {
                    Rectangle()
                        .fill(BrandTheme.separator)
                        .frame(width: 1)

                    MonitorWorkbenchView(monitor: model.monitor)
                        .frame(width: 296)
                        .transition(reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity))
                }
            }

            if isDropTargeted {
                dropOverlay
                    .transition(.opacity)
            }

            if let toast = model.toast {
                InlineToastView(
                    toast: toast,
                    onAction: toast.isUndo ? { model.undoLastDeletion() } : nil
                )
                .padding(.bottom, 18)
                .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .tint(BrandTheme.accent)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: model.toast)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: isDropTargeted)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: model.isMonitorPanelOpen)
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            loadDroppedFiles(providers)
            return true
        }
        .sheet(isPresented: $showQRZoom) {
            QRZoomSheet()
                .environmentObject(model)
        }
        .alert(
            model.alertTitle ?? model.t(.errorTitle),
            isPresented: Binding(
                get: { model.isShowingAlert },
                set: { if !$0 { model.dismissAlert() } }
            )
        ) {
            Button("OK") { model.dismissAlert() }
        } message: {
            Text(model.alertMessage ?? "")
        }
        .confirmationDialog(
            clearConfirmMessage,
            isPresented: $showClearConfirm,
            titleVisibility: .visible
        ) {
            Button(model.t(.clearAction), role: .destructive) {
                switch model.streamFilter {
                case .all: model.clearAllItems()
                case .files: model.clearAllFiles()
                case .text: model.clearAllTexts()
                }
            }
            Button(model.t(.cancel), role: .cancel) {}
        }
    }

    private var dropOverlay: some View {
        ZStack {
            BrandTheme.canvas.opacity(0.84)
            VStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(BrandTheme.accentSoft)
                        .frame(width: 64, height: 64)
                    Image(systemName: "arrow.down.doc.fill")
                        .font(.title.weight(.semibold))
                        .foregroundStyle(BrandTheme.accent)
                }
                Text(model.t(.dropOverlayTitle))
                    .font(.title3.weight(.bold))
                    .foregroundStyle(BrandTheme.textPrimary)
                Text(model.t(.dropOverlayHint))
                    .font(.callout)
                    .foregroundStyle(BrandTheme.textSecondary)
            }
            .padding(32)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(BrandTheme.surface.opacity(0.94), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(BrandTheme.accent, style: StrokeStyle(lineWidth: 2.2, dash: [8, 6]))
            )
            .padding(16)
        }
        .allowsHitTesting(false)
    }

    private func loadDroppedFiles(_ providers: [NSItemProvider]) {
        let fileProviders = providers.filter { $0.canLoadObject(ofClass: URL.self) }
        guard !fileProviders.isEmpty else { return }

        let group = DispatchGroup()
        let lock = NSLock()
        var collected: [URL] = []

        for provider in fileProviders {
            group.enter()
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                if let url {
                    lock.lock()
                    collected.append(url)
                    lock.unlock()
                }
                group.leave()
            }
        }

        group.notify(queue: .main) {
            if !collected.isEmpty {
                model.addFiles(collected)
            }
        }
    }
}
