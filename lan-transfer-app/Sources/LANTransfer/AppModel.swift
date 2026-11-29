import AppKit
import Foundation
import Network
import ServiceManagement
import SwiftUI
import LANTransferCore

enum StreamFilter: String, CaseIterable, Identifiable {
    case all
    case files
    case text

    var id: String { rawValue }
}

enum TransferItem: Identifiable, Equatable {
    case file(SharedFile)
    case text(SharedText)

    var id: String {
        switch self {
        case .file(let f): "file-\(f.id.uuidString)"
        case .text(let t): "text-\(t.id.uuidString)"
        }
    }

    var createdAt: Date {
        switch self {
        case .file(let f): f.createdAt
        case .text(let t): t.createdAt
        }
    }
}

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var state = SharedState()
    @Published private(set) var serverState: ServerState = .starting
    @Published private(set) var addresses: [LANAddress] = []
    @Published var selectedAddressID: String? {
        didSet { updateQRCache() }
    }
    @Published private(set) var qrImage: NSImage?
    @Published var language: AppLanguage {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: "language") }
    }
    @Published var autoAddText: Bool {
        didSet { UserDefaults.standard.set(autoAddText, forKey: "autoAddText") }
    }
    @Published var launchAtLogin: Bool {
        didSet {
            guard !isSyncingLaunchAtLogin else { return }
            configureLaunchAtLogin()
        }
    }
    @Published var streamFilter: StreamFilter = .all
    @Published var searchQuery = ""
    @Published var textDraft = ""
    @Published var isAddingText = false
    @Published var isAddingFiles = false
    @Published private(set) var copiedToken: String?
    @Published var toast: String?
    @Published var alertTitle: String?
    @Published var alertMessage: String?

    let paths: AppPaths
    let thumbnails = ThumbnailCache()
    var onOpenSettings: (() -> Void)?

    private let store: LocalStore
    private var server: LANServer?
    private var token = ""
    private var cachedQRURL: String?
    private var toastTask: Task<Void, Never>?
    private var copiedTask: Task<Void, Never>?
    private var isSyncingLaunchAtLogin = false
    private let pathMonitor = NWPathMonitor()
    private let pathMonitorQueue = DispatchQueue(label: "com.lantransfer.pathmonitor")

    init(paths: AppPaths = .shared) {
        self.paths = paths
        language = AppLanguage(rawValue: UserDefaults.standard.string(forKey: "language") ?? "") ?? .en
        autoAddText = UserDefaults.standard.object(forKey: "autoAddText") as? Bool ?? true
        isSyncingLaunchAtLogin = true
        launchAtLogin = SMAppService.mainApp.status == .enabled
        isSyncingLaunchAtLogin = false
        store = LocalStore(paths: paths)
        refreshAddresses(silent: true)
        startNetworkMonitoring()
        Task { await start() }
    }

    deinit {
        pathMonitor.cancel()
        server?.stop()
    }

    var activeAddress: LANAddress? {
        if let selectedAddressID,
           let matched = addresses.first(where: { $0.id == selectedAddressID }) {
            return matched
        }
        return addresses.first
    }

    var primaryAddress: LANAddress? { activeAddress }

    var port: UInt16 {
        if case .running(let port) = serverState { return port }
        return LANServer.defaultPort
    }

    var shareURL: URL? {
        guard case .running = serverState, let address = activeAddress, !token.isEmpty else { return nil }
        return URL(string: "http://\(address.address):\(port)/s/\(token)/")
    }

    var hasContent: Bool { !state.files.isEmpty || !state.texts.isEmpty }
    var totalItemCount: Int { state.files.count + state.texts.count }

    var totalFilesSize: Int64 {
        state.files.reduce(0) { $0 + $1.size }
    }

    var filteredItems: [TransferItem] {
        let needle = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var items: [TransferItem] = []

        if streamFilter == .all || streamFilter == .files {
            for file in state.files {
                if needle.isEmpty || file.name.lowercased().contains(needle) {
                    items.append(.file(file))
                }
            }
        }
        if streamFilter == .all || streamFilter == .text {
            for text in state.texts {
                if needle.isEmpty || text.text.lowercased().contains(needle) {
                    items.append(.text(text))
                }
            }
        }
        return items.sorted { $0.createdAt > $1.createdAt }
    }

    var statusTone: StatusTone {
        switch serverState {
        case .starting: .warning
        case .running: activeAddress == nil ? .warning : .ready
        case .failed: .error
        }
    }

    var statusBadgeText: String {
        switch serverState {
        case .starting:
            return t(.startingBadge)
        case .running:
            if let address = activeAddress {
                return "\(t(.readyBadge)) · \(address.interface)"
            }
            return t(.localOnlyBadge)
        case .failed:
            return t(.offlineBadge)
        }
    }

    var statusTitle: String {
        switch serverState {
        case .starting: t(.statusStarting)
        case .running: activeAddress == nil ? t(.statusNoLAN) : t(.statusReady)
        case .failed: t(.statusFailed)
        }
    }

    var statusDetail: String {
        switch serverState {
        case .starting: t(.statusDetail)
        case .running: activeAddress.map { "\($0.interface) · \($0.address):\(port)" } ?? t(.noLAN)
        case .failed(let message): message
        }
    }

    var shareURLText: String {
        if let shareURL { return shareURL.absoluteString }
        switch serverState {
        case .starting: return t(.waitingServer)
        case .running: return t(.noLAN)
        case .failed: return t(.notConnected)
        }
    }

    var storagePathDisplay: String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let raw = paths.rootURL.path
        if raw.hasPrefix(home) {
            return "~" + raw.dropFirst(home.count)
        }
        return raw
    }

    var isShowingAlert: Bool {
        alertMessage != nil
    }

    func dismissAlert() {
        alertTitle = nil
        alertMessage = nil
    }

    func start() async {
        serverState = .starting
        updateQRCache()
        do {
            try paths.prepare()
            token = try paths.loadOrCreateToken()
            state = try await store.load()
            let newServer = LANServer(store: store, token: token)
            server?.stop()
            server = newServer
            let boundPort = try await newServer.start()
            serverState = .running(port: boundPort)
            refreshAddresses(silent: true)
            NSLog("LAN Transfer listening on port \(boundPort), LAN addresses: \(addresses.map { "\($0.interface)=\($0.address)" })")
        } catch {
            NSLog("LAN Transfer server failed: \(error.localizedDescription)")
            serverState = .failed(error.localizedDescription)
            updateQRCache()
            presentAlert(title: t(.statusFailed), message: error.localizedDescription)
        }
    }

    func retryServer() {
        Task { await start() }
    }

    func selectAddress(_ address: LANAddress) {
        selectedAddressID = address.id
    }

    func refreshNetwork() {
        refreshAddresses(silent: false)
    }

    private func refreshAddresses(silent: Bool) {
        let detected = LANAddressResolver.addresses()
        addresses = detected
        if let currentID = selectedAddressID, detected.contains(where: { $0.id == currentID }) {
            // Keep user selection
        } else {
            selectedAddressID = detected.first?.id
        }
        updateQRCache()
        if !silent {
            showToast(t(.networkRefreshed))
        }
    }

    private func startNetworkMonitoring() {
        pathMonitor.pathUpdateHandler = { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshAddresses(silent: true)
            }
        }
        pathMonitor.start(queue: pathMonitorQueue)
    }

    private func updateQRCache() {
        let nextURL = shareURL?.absoluteString
        guard nextURL != cachedQRURL else { return }
        cachedQRURL = nextURL
        if let nextURL {
            qrImage = QRCode.image(from: nextURL, size: 320)
        } else {
            qrImage = nil
        }
    }

    func storedFileURL(for file: SharedFile) -> URL {
        paths.filesURL.appendingPathComponent(file.storedFileName)
    }

    func chooseFiles() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.prompt = t(.addFiles)
        if panel.runModal() == .OK {
            addFiles(panel.urls)
        }
    }

    func addFiles(_ urls: [URL]) {
        let uniqueURLs = Array(NSOrderedSet(array: urls).compactMap { $0 as? URL })
        guard !uniqueURLs.isEmpty else { return }
        isAddingFiles = true
        Task {
            var addedCount = 0
            var firstError: Error?
            for url in uniqueURLs {
                do {
                    _ = try await store.addFile(from: url)
                    addedCount += 1
                } catch {
                    if firstError == nil { firstError = error }
                }
            }
            await refresh()
            isAddingFiles = false
            if addedCount > 0 {
                showToast(LocalizedKey.filesAddedToast(count: addedCount, language: language))
            }
            if let firstError {
                presentAlert(title: t(.fileErrorTitle), message: localizedErrorMessage(firstError))
            }
        }
    }

    func addText() {
        submitText(textDraft, clearDraft: true)
    }

    private func submitText(_ text: String, clearDraft: Bool) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            presentAlert(title: t(.noticeTitle), message: t(.emptyText))
            return
        }
        guard text.count <= LocalStore.maximumTextLength else {
            presentAlert(title: t(.noticeTitle), message: t(.textTooLong))
            return
        }
        isAddingText = true
        Task {
            do {
                _ = try await store.addText(text)
                if clearDraft {
                    textDraft = ""
                }
                await refresh()
                showToast(t(.addedText))
            } catch {
                presentAlert(title: t(.errorTitle), message: localizedErrorMessage(error))
            }
            isAddingText = false
        }
    }

    func pasteFromClipboard() {
        guard let text = NSPasteboard.general.string(forType: .string),
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            showToast(t(.clipboardEmpty))
            return
        }
        if autoAddText {
            submitText(text, clearDraft: true)
        } else if textDraft.isEmpty {
            textDraft = text
        } else {
            textDraft += text
        }
    }

    func shareClipboardText() {
        guard let text = NSPasteboard.general.string(forType: .string),
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            showToast(t(.clipboardEmpty))
            return
        }
        submitText(text, clearDraft: false)
    }

    func handleAutoAddPaste(_ pasted: String) {
        guard autoAddText else { return }
        submitText(pasted, clearDraft: true)
    }

    func copyText(_ text: String, itemID: UUID? = nil) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        if let itemID {
            flashCopiedToken(itemID.uuidString)
        }
        showToast(t(.copiedText))
    }

    func copyShareLink() {
        guard let shareURL else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(shareURL.absoluteString, forType: .string)
        flashCopiedToken("share-link")
        showToast(t(.copiedLink))
    }

    func openSharePage() {
        if let shareURL {
            NSWorkspace.shared.open(shareURL)
        }
    }

    func openExternalURL(_ url: URL) {
        NSWorkspace.shared.open(url)
    }

    func openStorageFolder() {
        try? paths.prepare()
        NSWorkspace.shared.open(paths.rootURL)
    }

    func openSettings() {
        onOpenSettings?()
    }

    func removeFile(_ file: SharedFile) {
        Task {
            do {
                try await store.removeFile(id: file.id)
                await refresh()
            } catch {
                presentAlert(title: t(.errorTitle), message: localizedErrorMessage(error))
            }
        }
    }

    func removeText(_ item: SharedText) {
        Task {
            do {
                try await store.removeText(id: item.id)
                await refresh()
            } catch {
                presentAlert(title: t(.errorTitle), message: localizedErrorMessage(error))
            }
        }
    }

    func clearAllFiles() {
        let count = state.files.count
        guard count > 0 else { return }
        Task {
            do {
                try await store.clearAllFiles()
                await refresh()
                showToast(LocalizedKey.clearedToast(files: true, count: count, language: language))
            } catch {
                presentAlert(title: t(.errorTitle), message: localizedErrorMessage(error))
            }
        }
    }

    func clearAllTexts() {
        let count = state.texts.count
        guard count > 0 else { return }
        Task {
            do {
                try await store.clearAllTexts()
                await refresh()
                showToast(LocalizedKey.clearedToast(files: false, count: count, language: language))
            } catch {
                presentAlert(title: t(.errorTitle), message: localizedErrorMessage(error))
            }
        }
    }

    func clearAllItems() {
        guard hasContent else { return }
        Task {
            do {
                try await store.clearAllFiles()
                try await store.clearAllTexts()
                await refresh()
                showToast(LocalizedKey.clearedAllToast(language: language))
            } catch {
                presentAlert(title: t(.errorTitle), message: localizedErrorMessage(error))
            }
        }
    }

    func saveCopy(_ file: SharedFile) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = t(.saveCopy)
        guard panel.runModal() == .OK, let directory = panel.url else { return }
        Task {
            do {
                let source = await store.fileURL(for: file)
                let destination = directory.appendingPathComponent(file.name)
                if FileManager.default.fileExists(atPath: destination.path) {
                    try FileManager.default.removeItem(at: destination)
                }
                try FileManager.default.copyItem(at: source, to: destination)
                showToast(t(.savedCopy))
            } catch {
                presentAlert(title: t(.errorTitle), message: localizedErrorMessage(error))
            }
        }
    }

    func reveal(_ file: SharedFile) {
        NSWorkspace.shared.activateFileViewerSelecting([storedFileURL(for: file)])
    }

    func openFile(_ file: SharedFile) {
        NSWorkspace.shared.open(storedFileURL(for: file))
    }

    func showToast(_ message: String) {
        toast = message
        toastTask?.cancel()
        toastTask = Task {
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            if !Task.isCancelled { toast = nil }
        }
    }

    private func flashCopiedToken(_ token: String) {
        copiedToken = token
        copiedTask?.cancel()
        copiedTask = Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            if !Task.isCancelled { copiedToken = nil }
        }
    }

    private func presentAlert(title: String, message: String) {
        alertTitle = title
        alertMessage = message
    }

    private func localizedErrorMessage(_ error: Error) -> String {
        if let storeError = error as? StoreError {
            return t(storeError.localizedKey)
        }
        return error.localizedDescription
    }

    private func refresh() async {
        let updated = await store.currentState()
        state = updated
        thumbnails.prune(keeping: Set(updated.files.map(\.id)))
    }

    private func configureLaunchAtLogin() {
        do {
            if launchAtLogin, SMAppService.mainApp.status != .enabled {
                try SMAppService.mainApp.register()
            } else if !launchAtLogin, SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            isSyncingLaunchAtLogin = true
            launchAtLogin = SMAppService.mainApp.status == .enabled
            isSyncingLaunchAtLogin = false
            presentAlert(title: t(.errorTitle), message: error.localizedDescription)
        }
    }

    func t(_ key: LocalizedKey) -> String {
        key.localized(for: language)
    }
}
