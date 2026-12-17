import AppKit
import Quartz
import LANTransferCore

private final class QuickLookPreviewItem: NSObject, QLPreviewItem {
    let fileID: UUID
    let previewItemURL: URL
    let previewItemTitle: String

    init(fileID: UUID, url: URL, title: String) {
        self.fileID = fileID
        self.previewItemURL = url
        self.previewItemTitle = title
        super.init()
    }
}

@MainActor
final class QuickLookController: NSObject, QLPreviewPanelDataSource, QLPreviewPanelDelegate {
    private let previewCacheURL: URL
    private var items: [QuickLookPreviewItem] = []
    private var currentIndex: Int = 0
    private var activePanel: QLPreviewPanel?

    init(previewCacheURL: URL) {
        self.previewCacheURL = previewCacheURL
        super.init()
    }

    var isVisible: Bool {
        QLPreviewPanel.sharedPreviewPanelExists() && QLPreviewPanel.shared().isVisible
    }

    func preview(
        files: [SharedFile],
        selectedID: UUID,
        storedURLProvider: (SharedFile) -> URL,
        toggleIfSame: Bool = false
    ) {
        guard !files.isEmpty else { return }

        if toggleIfSame,
           isVisible,
           items.indices.contains(currentIndex),
           items[currentIndex].fileID == selectedID {
            QLPreviewPanel.shared().orderOut(nil)
            return
        }

        let built = buildPreviewItems(from: files, storedURLProvider: storedURLProvider)
        guard !built.isEmpty else { return }

        items = built
        currentIndex = built.firstIndex(where: { $0.fileID == selectedID }) ?? 0

        let panel = QLPreviewPanel.shared()!
        if panel.isVisible {
            panel.reloadData()
            panel.currentPreviewItemIndex = currentIndex
            panel.makeKeyAndOrderFront(nil)
        } else {
            panel.makeKeyAndOrderFront(nil)
        }
    }

    func toggle(
        files: [SharedFile],
        selectedID: UUID?,
        storedURLProvider: (SharedFile) -> URL
    ) -> Bool {
        if isVisible {
            QLPreviewPanel.shared().orderOut(nil)
            return true
        }
        guard let targetID = selectedID ?? files.first?.id,
              files.contains(where: { $0.id == targetID }) else {
            return false
        }
        preview(files: files, selectedID: targetID, storedURLProvider: storedURLProvider, toggleIfSame: false)
        return true
    }

    func syncOpenPanel(files: [SharedFile], storedURLProvider: (SharedFile) -> URL) {
        guard isVisible, let panel = QLPreviewPanel.shared() else { return }
        let previousID = items.indices.contains(panel.currentPreviewItemIndex)
            ? items[panel.currentPreviewItemIndex].fileID
            : nil
        let built = buildPreviewItems(from: files, storedURLProvider: storedURLProvider)
        guard !built.isEmpty else {
            items = []
            currentIndex = 0
            panel.orderOut(nil)
            return
        }
        items = built
        if let previousID, let matched = built.firstIndex(where: { $0.fileID == previousID }) {
            currentIndex = matched
        } else {
            currentIndex = min(currentIndex, built.count - 1)
        }
        panel.reloadData()
        panel.currentPreviewItemIndex = currentIndex
    }

    func close() {
        if isVisible {
            QLPreviewPanel.shared().orderOut(nil)
        }
    }

    func cleanupCache() {
        try? FileManager.default.removeItem(at: previewCacheURL)
    }

    // MARK: - QLPreviewPanelControl Forwarding

    func beginControl(of panel: QLPreviewPanel) {
        activePanel = panel
        panel.dataSource = self
        panel.delegate = self
        panel.reloadData()
        if items.indices.contains(currentIndex) {
            panel.currentPreviewItemIndex = currentIndex
        }
    }

    func endControl(of panel: QLPreviewPanel) {
        if activePanel === panel {
            activePanel = nil
        }
        panel.dataSource = nil
        panel.delegate = nil
    }

    // MARK: - QLPreviewPanelDataSource

    nonisolated func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int {
        MainActor.assumeIsolated { items.count }
    }

    nonisolated func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> (any QLPreviewItem)! {
        MainActor.assumeIsolated {
            guard items.indices.contains(index) else { return nil }
            currentIndex = index
            return items[index]
        }
    }

    // MARK: - QLPreviewPanelDelegate

    nonisolated func previewPanel(_ panel: QLPreviewPanel!, handle event: NSEvent!) -> Bool {
        guard let event, event.type == .keyDown else { return false }
        // Close on Spacebar inside Quick Look panel if not consumed natively
        if event.keyCode == 49 {
            MainActor.assumeIsolated {
                panel.orderOut(nil)
            }
            return true
        }
        return false
    }

    // MARK: - Hardlink Preview Aliasing (Preserves Real File Extensions for Quick Look UTIs)

    private func buildPreviewItems(
        from files: [SharedFile],
        storedURLProvider: (SharedFile) -> URL
    ) -> [QuickLookPreviewItem] {
        var result: [QuickLookPreviewItem] = []
        result.reserveCapacity(files.count)
        for file in files {
            let storedURL = storedURLProvider(file)
            guard FileManager.default.fileExists(atPath: storedURL.path) else { continue }
            let resolvedURL = preparedPreviewURL(for: file, storedURL: storedURL) ?? storedURL
            result.append(QuickLookPreviewItem(fileID: file.id, url: resolvedURL, title: file.name))
        }
        return result
    }

    private func preparedPreviewURL(for file: SharedFile, storedURL: URL) -> URL? {
        let fm = FileManager.default
        let itemDir = previewCacheURL.appendingPathComponent(file.id.uuidString, isDirectory: true)
        let safeName = sanitizedPreviewFileName(file.name)
        let aliasURL = itemDir.appendingPathComponent(safeName)

        if fm.fileExists(atPath: aliasURL.path) {
            return aliasURL
        }

        do {
            try fm.createDirectory(at: itemDir, withIntermediateDirectories: true)
            try? fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: previewCacheURL.path)
            try? fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: itemDir.path)
            do {
                try fm.linkItem(at: storedURL, to: aliasURL)
            } catch {
                try fm.copyItem(at: storedURL, to: aliasURL)
            }
            return aliasURL
        } catch {
            return nil
        }
    }

    private func sanitizedPreviewFileName(_ rawName: String) -> String {
        let stripped = rawName
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .replacingOccurrences(of: "\0", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if stripped.isEmpty || stripped == "." || stripped == ".." {
            return "file"
        }
        if stripped.hasPrefix(".") {
            return "_" + stripped
        }
        return stripped
    }
}
