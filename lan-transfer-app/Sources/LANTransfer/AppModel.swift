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

struct ToastBanner: Equatable, Identifiable {
    let id: UUID
    let message: String
    let actionTitle: String?
    let isUndo: Bool

    init(
        id: UUID = UUID(),
        message: String,
        actionTitle: String? = nil,
        isUndo: Bool = false
    ) {
        self.id = id
        self.message = message
        self.actionTitle = actionTitle
        self.isUndo = isUndo
    }
}

enum TransferItem: Identifiable, Equatable {
    case file(SharedFile)
    case text(SharedText)

    var key: TransferItemKey {
        switch self {
        case .file(let f): .file(f.id)
        case .text(let t): .text(t.id)
        }
    }

    var id: String { key.storageID }

    var isPinned: Bool {
        switch self {
        case .file(let f): f.isPinned
        case .text(let t): t.isPinned
        }
    }

    var isLocked: Bool {
        switch self {
        case .file(let f): f.isLocked
        case .text(let t): t.isLocked
        }
    }

    var sortOrder: Int {
        switch self {
        case .file(let f): f.sortOrder
        case .text(let t): t.sortOrder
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
    @Published var runnerKind: RunnerKind {
        didSet {
            UserDefaults.standard.set(runnerKind.rawValue, forKey: "runnerKind")
            syncMonitorSamplingMode()
        }
    }
    @Published var runnerPalette: RunnerPalette {
        didSet { UserDefaults.standard.set(runnerPalette.rawValue, forKey: "runnerPalette") }
    }
    @Published var runnerSpeedMode: RunnerSpeedMode {
        didSet {
            UserDefaults.standard.set(runnerSpeedMode.rawValue, forKey: "runnerSpeedMode")
            syncMonitorSamplingMode()
        }
    }
    @Published var statusBarMetricStyle: StatusBarMetricStyle {
        didSet {
            UserDefaults.standard.set(statusBarMetricStyle.rawValue, forKey: "statusBarMetricStyle")
            syncMonitorSamplingMode()
        }
    }
    @Published var isMonitorPanelOpen: Bool {
        didSet {
            UserDefaults.standard.set(isMonitorPanelOpen, forKey: "isMonitorPanelOpen")
            onMonitorPanelToggled?(isMonitorPanelOpen)
            syncMonitorSamplingMode()
        }
    }
    @Published var isWindowPinned: Bool {
        didSet {
            UserDefaults.standard.set(isWindowPinned, forKey: "isWindowPinned")
        }
    }
    @Published var dockVisibilityMode: DockVisibilityMode {
        didSet {
            UserDefaults.standard.set(dockVisibilityMode.rawValue, forKey: "dockVisibilityMode")
        }
    }
    @Published var hotkeyConfig: GlobalHotkeyConfiguration {
        didSet {
            if let data = hotkeyConfig.encodedData() {
                UserDefaults.standard.set(data, forKey: "globalHotkeyConfig")
            }
        }
    }
    @Published var hotkeyConflictActions: Set<GlobalHotkeyAction> = []
    @Published var workbenchTab: WorkbenchTab = .monitor {
        didSet { syncMonitorSamplingMode() }
    }
    @Published var isMainWindowVisible: Bool = false {
        didSet { syncMonitorSamplingMode() }
    }
    @Published private(set) var customRunnerMetadata: CustomRunnerMetadata?
    @Published private(set) var customRunnerRevision: Int = 0
    @Published var streamFilter: StreamFilter = .all
    @Published var searchQuery = ""
    @Published var selectedItemKey: TransferItemKey?
    @Published var textDraft = ""
    @Published var isAddingText = false
    @Published var isAddingFiles = false
    @Published private(set) var copiedToken: String?
    @Published private(set) var canUndoDeletion = false
    @Published var toast: ToastBanner?
    @Published var alertTitle: String?
    @Published var alertMessage: String?

    let paths: AppPaths
    let thumbnails = ThumbnailCache()
    let monitor = SystemMonitorService()
    let customRunnerStore: CustomRunnerStore
    var onOpenSettings: (() -> Void)?
    var onOpenZodiacGallery: (() -> Void)?
    var onImportCustomRunnerPanel: (() -> Void)?
    var onPresentNativeAlert: ((String, String) -> Bool)?
    var onMonitorPanelToggled: ((Bool) -> Void)?
    var onQuickLookFile: ((SharedFile) -> Void)?
    var onSyncQuickLook: (() -> Void)?
    var onIncomingFromPhone: ((IncomingTransferItem) -> Void)?
    var onClipboardSharedFeedback: ((Int) -> Void)?
    var onHotkeyRecordingChanged: ((Bool) -> Void)?

    private enum PendingDeletion {
        case file(RemovedFileBackup)
        case text(RemovedTextBackup)
    }

    private let store: LocalStore
    private var server: LANServer?
    private var token = ""
    private var cachedQRURL: String?
    private var toastTask: Task<Void, Never>?
    private var copiedTask: Task<Void, Never>?
    private var undoExpiryTask: Task<Void, Never>?
    private var pendingDeletion: PendingDeletion?
    private var isSyncingLaunchAtLogin = false
    private var hasPendingReorder = false
    private var stateMutationGeneration: UInt64 = 0
    private var activeAddFilesCount = 0
    private var activeAddTextsCount = 0
    private var mutationTail: Task<Void, Never>?
    private let pathMonitor = NWPathMonitor()
    private let pathMonitorQueue = DispatchQueue(label: "com.lantransfer.pathmonitor")

    init(paths: AppPaths = .shared) {
        self.paths = paths
        let runnerStore = CustomRunnerStore(directoryURL: paths.customRunnerURL)
        self.customRunnerStore = runnerStore
        let loadedCustomMeta = runnerStore.loadValidatedMetadata()
        self.customRunnerMetadata = loadedCustomMeta

        language = AppLanguage(rawValue: UserDefaults.standard.string(forKey: "language") ?? "") ?? .en
        autoAddText = UserDefaults.standard.object(forKey: "autoAddText") as? Bool ?? true

        let storedRunner = RunnerKind.fromStoredRawValue(UserDefaults.standard.string(forKey: "runnerKind"))
        runnerKind = (storedRunner == .custom && loadedCustomMeta == nil) ? .rabbit : storedRunner
        runnerPalette = RunnerPalette(rawValue: UserDefaults.standard.string(forKey: "runnerPalette") ?? "") ?? .paperCutRed
        runnerSpeedMode = RunnerSpeedMode(rawValue: UserDefaults.standard.string(forKey: "runnerSpeedMode") ?? "") ?? .cpuResponsive
        statusBarMetricStyle = StatusBarMetricStyle(rawValue: UserDefaults.standard.string(forKey: "statusBarMetricStyle") ?? "") ?? .none
        isMonitorPanelOpen = UserDefaults.standard.object(forKey: "isMonitorPanelOpen") as? Bool ?? false
        isWindowPinned = UserDefaults.standard.object(forKey: "isWindowPinned") as? Bool ?? false
        dockVisibilityMode = DockVisibilityMode.fromStoredRawValue(UserDefaults.standard.string(forKey: "dockVisibilityMode"))
        hotkeyConfig = GlobalHotkeyConfiguration.decode(from: UserDefaults.standard.data(forKey: "globalHotkeyConfig"))

        isSyncingLaunchAtLogin = true
        launchAtLogin = SMAppService.mainApp.status == .enabled
        isSyncingLaunchAtLogin = false
        store = LocalStore(paths: paths)
        monitor.configurePreferredInterface { [weak self] in
            self?.activeAddress?.interface
        }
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

    func unlockedItemCount(for filter: StreamFilter) -> Int {
        switch filter {
        case .all:
            state.files.filter { !$0.isLocked }.count + state.texts.filter { !$0.isLocked }.count
        case .files:
            state.files.filter { !$0.isLocked }.count
        case .text:
            state.texts.filter { !$0.isLocked }.count
        }
    }

    func lockedItemCount(for filter: StreamFilter) -> Int {
        switch filter {
        case .all:
            state.files.filter(\.isLocked).count + state.texts.filter(\.isLocked).count
        case .files:
            state.files.filter(\.isLocked).count
        case .text:
            state.texts.filter(\.isLocked).count
        }
    }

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
        return items.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned { return lhs.isPinned && !rhs.isPinned }
            if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
            if lhs.createdAt != rhs.createdAt { return lhs.createdAt > rhs.createdAt }
            return lhs.id < rhs.id
        }
    }

    var visibleFiles: [SharedFile] {
        filteredItems.compactMap { item in
            if case .file(let file) = item { return file }
            return nil
        }
    }

    var selectedFileID: UUID? {
        if case .file(let id) = selectedItemKey {
            return id
        }
        return nil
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
            let loadedState = try await runSerializedStoreLoad()
            state = loadedState
            let newServer = LANServer(store: store, token: token) { [weak self] item in
                Task { @MainActor [weak self] in
                    self?.handleIncomingItemFromPhone(item)
                }
            }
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

    func addFiles(_ urls: [URL], onAdded: ((Int) -> Void)? = nil) {
        let uniqueURLs = Array(NSOrderedSet(array: urls).compactMap { $0 as? URL })
        guard !uniqueURLs.isEmpty else { return }
        let (generation, pendingOrder) = beginStoreMutation()
        activeAddFilesCount += 1
        isAddingFiles = true
        enqueueStoreMutation {
            if let pendingOrder {
                try? await self.store.applyOrder(pendingOrder)
            }
            var addedCount = 0
            var firstError: Error?
            for url in uniqueURLs {
                do {
                    _ = try await self.store.addFile(from: url)
                    addedCount += 1
                } catch {
                    if firstError == nil { firstError = error }
                }
            }
            await self.refresh(expectedGeneration: generation)
            self.activeAddFilesCount = max(0, self.activeAddFilesCount - 1)
            self.isAddingFiles = self.activeAddFilesCount > 0
            if addedCount > 0 {
                self.showToast(LocalizedKey.filesAddedToast(count: addedCount, language: self.language))
            }
            onAdded?(addedCount)
            if let firstError {
                self.presentAlert(title: self.t(.fileErrorTitle), message: self.localizedErrorMessage(firstError))
            }
        }
    }

    func addText() {
        submitText(textDraft, clearDraft: true)
    }

    private func submitText(_ text: String, clearDraft: Bool, onSucceeded: (() -> Void)? = nil) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            presentAlert(title: t(.noticeTitle), message: t(.emptyText))
            return
        }
        guard text.count <= LocalStore.maximumTextLength else {
            presentAlert(title: t(.noticeTitle), message: t(.textTooLong))
            return
        }
        let (generation, pendingOrder) = beginStoreMutation()
        activeAddTextsCount += 1
        isAddingText = true
        enqueueStoreMutation {
            do {
                if let pendingOrder {
                    try await self.store.applyOrder(pendingOrder)
                }
                _ = try await self.store.addText(text)
                if clearDraft {
                    self.textDraft = ""
                }
                await self.refresh(expectedGeneration: generation)
                self.showToast(self.t(.addedText))
                onSucceeded?()
            } catch {
                await self.refresh(expectedGeneration: generation)
                self.presentAlert(title: self.t(.errorTitle), message: self.localizedErrorMessage(error))
            }
            self.activeAddTextsCount = max(0, self.activeAddTextsCount - 1)
            self.isAddingText = self.activeAddTextsCount > 0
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
        shareClipboardSmart()
    }

    func shareClipboardSmart() {
        let pasteboard = NSPasteboard.general

        // 1. Finder-copied local files
        if let rawURLs = pasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL], !rawURLs.isEmpty {
            let fileURLs = rawURLs.filter { $0.isFileURL }
            if !fileURLs.isEmpty {
                addFiles(fileURLs) { [weak self] addedCount in
                    if addedCount > 0 {
                        self?.onClipboardSharedFeedback?(addedCount)
                    }
                }
                return
            }
        }

        // 2. Plain text
        if let text = pasteboard.string(forType: .string),
           !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            submitText(text, clearDraft: false) { [weak self] in
                self?.onClipboardSharedFeedback?(1)
            }
            return
        }

        // 3. Screenshot / image data (PNG or TIFF converted to PNG)
        if let pngData = extractClipboardPNGData(from: pasteboard) {
            shareClipboardImageData(pngData)
            return
        }

        showToast(t(.clipboardNoShareableContent))
    }

    private func extractClipboardPNGData(from pasteboard: NSPasteboard) -> Data? {
        if let png = pasteboard.data(forType: .png), !png.isEmpty {
            return png
        }
        if let tiff = pasteboard.data(forType: .tiff),
           !tiff.isEmpty,
           let bitmap = NSBitmapImageRep(data: tiff),
           let png = bitmap.representation(using: .png, properties: [:]) {
            return png
        }
        return nil
    }

    private func shareClipboardImageData(_ pngData: Data) {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let fileName = "Screenshot-\(formatter.string(from: Date())).png"

        let (generation, pendingOrder) = beginStoreMutation()
        activeAddFilesCount += 1
        isAddingFiles = true
        enqueueStoreMutation {
            do {
                if let pendingOrder {
                    try await self.store.applyOrder(pendingOrder)
                }
                try self.paths.prepare()
                try FileManager.default.createDirectory(at: self.paths.incomingTempURL, withIntermediateDirectories: true)
                let tempURL = self.paths.incomingTempURL.appendingPathComponent("clip-\(UUID().uuidString).png")
                try pngData.write(to: tempURL, options: .atomic)
                defer { try? FileManager.default.removeItem(at: tempURL) }

                _ = try await self.store.addUploadedFile(
                    fromTemporaryURL: tempURL,
                    originalName: fileName,
                    mimeTypeHint: "image/png",
                    source: .mac
                )
                await self.refresh(expectedGeneration: generation)
                self.showToast(self.t(.clipboardImageSharedToast))
                self.onClipboardSharedFeedback?(1)
            } catch {
                await self.refresh(expectedGeneration: generation)
                self.presentAlert(title: self.t(.fileErrorTitle), message: self.localizedErrorMessage(error))
            }
            self.activeAddFilesCount = max(0, self.activeAddFilesCount - 1)
            self.isAddingFiles = self.activeAddFilesCount > 0
        }
    }

    func setHotkeyBinding(_ binding: GlobalHotkeyBinding?, for action: GlobalHotkeyAction) {
        hotkeyConfig = hotkeyConfig.setting(binding, for: action)
    }

    func resetHotkeysToDefault() {
        hotkeyConfig = .default
    }

    func setHotkeyRecordingActive(_ recording: Bool) {
        onHotkeyRecordingChanged?(recording)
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

    func openZodiacGallery() {
        onOpenZodiacGallery?()
    }

    func quickLook(_ file: SharedFile) {
        selectedItemKey = .file(file.id)
        onQuickLookFile?(file)
    }

    func cleanupTransientDataOnQuit() {
        undoExpiryTask?.cancel()
        undoExpiryTask = nil
        pendingDeletion = nil
        canUndoDeletion = false
        try? FileManager.default.removeItem(at: paths.undoTrashURL)
        try? FileManager.default.removeItem(at: paths.previewCacheURL)
        try? FileManager.default.removeItem(at: paths.incomingTempURL)
    }

    private func handleIncomingItemFromPhone(_ item: IncomingTransferItem) {
        enqueueStoreMutation {
            await self.refresh()
        }
        switch item {
        case .file(let file):
            showToast(LocalizedKey.receivedFromPhoneFileToast(name: file.name, language: language))
        case .text:
            showToast(t(.receivedFromPhoneTextToast))
        }
        onIncomingFromPhone?(item)
    }

    func copyLocalIP(_ ip: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(ip, forType: .string)
        showToast(t(.copiedLocalIP))
    }

    func openCustomRunnerImporter() {
        onImportCustomRunnerPanel?()
    }

    func syncMonitorSamplingMode() {
        if isMainWindowVisible && isMonitorPanelOpen && workbenchTab == .monitor {
            monitor.setSamplingMode(.full)
        } else {
            monitor.setSamplingMode(computedBackgroundSamplingMode())
        }
    }

    func computedBackgroundSamplingMode() -> MonitorSamplingMode {
        let isStaticRunner: Bool
        switch runnerKind {
        case .classic:
            isStaticRunner = true
        case .custom:
            isStaticRunner = (customRunnerMetadata?.frameCount ?? 0) <= 1
        default:
            isStaticRunner = false
        }

        let needsCPUForAnimation = !isStaticRunner && runnerSpeedMode == .cpuResponsive
        if !needsCPUForAnimation && statusBarMetricStyle == .none {
            return .idle
        }
        return .lightweight(
            needMemory: statusBarMetricStyle == .memory,
            needNetwork: statusBarMetricStyle == .network
        )
    }

    func importCustomRunner(from urls: [URL], onComplete: (@MainActor () -> Void)? = nil) {
        guard !urls.isEmpty else { return }
        let store = customRunnerStore
        Task.detached(priority: .userInitiated) {
            do {
                let metadata = try store.importFrames(from: urls)
                await MainActor.run { [weak self] in
                    guard let self else { return }
                    RunnerLibrary.invalidateCustomCache()
                    self.customRunnerMetadata = metadata
                    self.customRunnerRevision &+= 1
                    self.runnerKind = .custom
                    self.showToast(self.t(.customRunnerImportedToast))
                    onComplete?()
                }
            } catch {
                await MainActor.run { [weak self] in
                    guard let self else { return }
                    self.presentAlert(title: self.t(.errorTitle), message: self.t(.customRunnerImportFailed))
                    onComplete?()
                }
            }
        }
    }

    func setCustomRunnerUseTemplate(_ enabled: Bool) {
        do {
            let updated = try customRunnerStore.updateUseTemplate(enabled)
            RunnerLibrary.invalidateCustomCache()
            customRunnerMetadata = updated
            customRunnerRevision &+= 1
        } catch {
            presentAlert(title: t(.errorTitle), message: error.localizedDescription)
        }
    }

    func clearCustomRunner() {
        do {
            try customRunnerStore.clear()
            RunnerLibrary.invalidateCustomCache()
            customRunnerMetadata = nil
            customRunnerRevision &+= 1
            if runnerKind == .custom {
                runnerKind = .rabbit
            }
            syncMonitorSamplingMode()
            showToast(t(.customRunnerClearedToast))
        } catch {
            presentAlert(title: t(.errorTitle), message: error.localizedDescription)
        }
    }

    func togglePin(_ item: TransferItem) {
        let nextPinned = !item.isPinned
        let key = item.key
        let (generation, pendingOrder) = beginStoreMutation()
        state = TransferOrdering.setPinned(state, key: key, isPinned: nextPinned)

        enqueueStoreMutation {
            do {
                if let pendingOrder {
                    try await self.store.applyOrder(pendingOrder)
                }
                switch key {
                case .file(let id):
                    try await self.store.setFilePinned(id: id, isPinned: nextPinned)
                case .text(let id):
                    try await self.store.setTextPinned(id: id, isPinned: nextPinned)
                }
                await self.refresh(expectedGeneration: generation)
                self.showToast(self.t(nextPinned ? .pinnedToast : .unpinnedToast))
            } catch {
                await self.refresh(expectedGeneration: generation)
                self.presentAlert(title: self.t(.errorTitle), message: self.localizedErrorMessage(error))
            }
        }
    }

    func toggleLock(_ item: TransferItem) {
        let nextLocked = !item.isLocked
        let key = item.key
        let (generation, pendingOrder) = beginStoreMutation()
        state = TransferOrdering.setLocked(state, key: key, isLocked: nextLocked)

        enqueueStoreMutation {
            do {
                if let pendingOrder {
                    try await self.store.applyOrder(pendingOrder)
                }
                switch key {
                case .file(let id):
                    try await self.store.setFileLocked(id: id, isLocked: nextLocked)
                case .text(let id):
                    try await self.store.setTextLocked(id: id, isLocked: nextLocked)
                }
                await self.refresh(expectedGeneration: generation)
                self.showToast(self.t(nextLocked ? .lockedToast : .unlockedToast))
            } catch {
                await self.refresh(expectedGeneration: generation)
                self.presentAlert(title: self.t(.errorTitle), message: self.localizedErrorMessage(error))
            }
        }
    }

    @discardableResult
    func previewMoveItem(source: TransferItemKey, target: TransferItemKey) -> Bool {
        guard source != target else { return false }
        let updated = TransferOrdering.reorder(state, moving: source, to: target)
        guard updated != state else { return false }
        stateMutationGeneration &+= 1
        state = updated
        hasPendingReorder = true
        return true
    }

    func commitReorderedState() {
        guard hasPendingReorder else { return }
        let (generation, pendingOrder) = beginStoreMutation()
        guard let orderedKeys = pendingOrder else { return }
        enqueueStoreMutation {
            do {
                try await self.store.applyOrder(orderedKeys)
                await self.refresh(expectedGeneration: generation)
            } catch {
                await self.refresh(expectedGeneration: generation)
                self.presentAlert(title: self.t(.errorTitle), message: self.localizedErrorMessage(error))
            }
        }
    }

    func removeFile(_ file: SharedFile) {
        guard !file.isLocked else {
            showToast(t(.lockedCannotRemove))
            return
        }
        let previousBackup = replacePendingDeletion(with: nil)
        let (generation, pendingOrder) = beginStoreMutation()
        enqueueStoreMutation {
            if let previousBackup, case .file(let oldFileBackup) = previousBackup {
                await self.store.purgeUndoBackup(oldFileBackup)
            }
            do {
                if let pendingOrder {
                    try await self.store.applyOrder(pendingOrder)
                }
                let backup = try await self.store.removeFileForUndo(id: file.id)
                if self.selectedItemKey == .file(file.id) {
                    self.selectedItemKey = nil
                }
                await self.refresh(expectedGeneration: generation)
                if let backup {
                    self.registerUndoableDeletion(.file(backup), message: self.t(.removedFileToast))
                }
            } catch {
                await self.refresh(expectedGeneration: generation)
                self.presentAlert(title: self.t(.errorTitle), message: self.localizedErrorMessage(error))
            }
        }
    }

    func removeText(_ item: SharedText) {
        guard !item.isLocked else {
            showToast(t(.lockedCannotRemove))
            return
        }
        let previousBackup = replacePendingDeletion(with: nil)
        let (generation, pendingOrder) = beginStoreMutation()
        enqueueStoreMutation {
            if let previousBackup, case .file(let oldFileBackup) = previousBackup {
                await self.store.purgeUndoBackup(oldFileBackup)
            }
            do {
                if let pendingOrder {
                    try await self.store.applyOrder(pendingOrder)
                }
                let backup = try await self.store.removeTextForUndo(id: item.id)
                if self.selectedItemKey == .text(item.id) {
                    self.selectedItemKey = nil
                }
                await self.refresh(expectedGeneration: generation)
                if let backup {
                    self.registerUndoableDeletion(.text(backup), message: self.t(.removedTextToast))
                }
            } catch {
                await self.refresh(expectedGeneration: generation)
                self.presentAlert(title: self.t(.errorTitle), message: self.localizedErrorMessage(error))
            }
        }
    }

    func undoLastDeletion() {
        guard let pending = replacePendingDeletion(with: nil) else { return }
        if toast?.isUndo == true {
            toastTask?.cancel()
            toast = nil
        }
        let (generation, pendingOrder) = beginStoreMutation()
        enqueueStoreMutation {
            do {
                if let pendingOrder {
                    try await self.store.applyOrder(pendingOrder)
                }
                let restoredKey: TransferItemKey
                switch pending {
                case .file(let backup):
                    try await self.store.restoreRemovedFile(backup)
                    restoredKey = .file(backup.file.id)
                case .text(let backup):
                    try await self.store.restoreRemovedText(backup)
                    restoredKey = .text(backup.text.id)
                }
                await self.refresh(expectedGeneration: generation)
                self.selectedItemKey = restoredKey
                self.showToast(self.t(.restoredItemToast))
            } catch {
                await self.refresh(expectedGeneration: generation)
                self.presentAlert(title: self.t(.errorTitle), message: self.localizedErrorMessage(error))
            }
        }
    }

    func clearAllFiles() {
        guard !state.files.isEmpty else { return }
        let previousBackup = replacePendingDeletion(with: nil)
        let (generation, pendingOrder) = beginStoreMutation()
        enqueueStoreMutation {
            if let previousBackup, case .file(let oldFileBackup) = previousBackup {
                await self.store.purgeUndoBackup(oldFileBackup)
            }
            do {
                if let pendingOrder {
                    try await self.store.applyOrder(pendingOrder)
                }
                let removed = try await self.store.clearAllFiles()
                await self.refresh(expectedGeneration: generation)
                let keptLocked = self.state.files.filter(\.isLocked).count
                if removed > 0 {
                    self.showToast(
                        LocalizedKey.clearedKeepingLockedToast(
                            files: true,
                            removed: removed,
                            keptLocked: keptLocked,
                            language: self.language
                        )
                    )
                } else if keptLocked > 0 {
                    self.showToast(self.t(.allItemsLockedHint))
                }
            } catch {
                await self.refresh(expectedGeneration: generation)
                self.presentAlert(title: self.t(.errorTitle), message: self.localizedErrorMessage(error))
            }
        }
    }

    func clearAllTexts() {
        guard !state.texts.isEmpty else { return }
        let previousBackup = replacePendingDeletion(with: nil)
        let (generation, pendingOrder) = beginStoreMutation()
        enqueueStoreMutation {
            if let previousBackup, case .file(let oldFileBackup) = previousBackup {
                await self.store.purgeUndoBackup(oldFileBackup)
            }
            do {
                if let pendingOrder {
                    try await self.store.applyOrder(pendingOrder)
                }
                let removed = try await self.store.clearAllTexts()
                await self.refresh(expectedGeneration: generation)
                let keptLocked = self.state.texts.filter(\.isLocked).count
                if removed > 0 {
                    self.showToast(
                        LocalizedKey.clearedKeepingLockedToast(
                            files: false,
                            removed: removed,
                            keptLocked: keptLocked,
                            language: self.language
                        )
                    )
                } else if keptLocked > 0 {
                    self.showToast(self.t(.allItemsLockedHint))
                }
            } catch {
                await self.refresh(expectedGeneration: generation)
                self.presentAlert(title: self.t(.errorTitle), message: self.localizedErrorMessage(error))
            }
        }
    }

    func clearAllItems() {
        guard hasContent else { return }
        let previousBackup = replacePendingDeletion(with: nil)
        let (generation, pendingOrder) = beginStoreMutation()
        enqueueStoreMutation {
            if let previousBackup, case .file(let oldFileBackup) = previousBackup {
                await self.store.purgeUndoBackup(oldFileBackup)
            }
            do {
                if let pendingOrder {
                    try await self.store.applyOrder(pendingOrder)
                }
                let removedFiles = try await self.store.clearAllFiles()
                let removedTexts = try await self.store.clearAllTexts()
                let removedTotal = removedFiles + removedTexts
                await self.refresh(expectedGeneration: generation)
                let keptLocked = self.lockedItemCount(for: .all)
                if removedTotal > 0 {
                    self.showToast(
                        LocalizedKey.clearedKeepingLockedToast(
                            files: nil,
                            removed: removedTotal,
                            keptLocked: keptLocked,
                            language: self.language
                        )
                    )
                } else if keptLocked > 0 {
                    self.showToast(self.t(.allItemsLockedHint))
                }
            } catch {
                await self.refresh(expectedGeneration: generation)
                self.presentAlert(title: self.t(.errorTitle), message: self.localizedErrorMessage(error))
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

    func showToast(_ message: String, durationNanoseconds: UInt64 = 2_200_000_000) {
        showToastBanner(ToastBanner(message: message), durationNanoseconds: durationNanoseconds)
    }

    private func showToastBanner(_ banner: ToastBanner, durationNanoseconds: UInt64) {
        toast = banner
        toastTask?.cancel()
        toastTask = Task {
            try? await Task.sleep(nanoseconds: durationNanoseconds)
            if !Task.isCancelled, toast?.id == banner.id {
                toast = nil
            }
        }
    }

    private func replacePendingDeletion(with next: PendingDeletion?) -> PendingDeletion? {
        undoExpiryTask?.cancel()
        undoExpiryTask = nil
        let previous = pendingDeletion
        pendingDeletion = next
        canUndoDeletion = next != nil
        return previous
    }

    private func registerUndoableDeletion(_ pending: PendingDeletion, message: String) {
        _ = replacePendingDeletion(with: pending)
        let banner = ToastBanner(
            message: message,
            actionTitle: t(.undoAction),
            isUndo: true
        )
        showToastBanner(banner, durationNanoseconds: 5_800_000_000)
        undoExpiryTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 5_800_000_000)
            guard let self, !Task.isCancelled else { return }
            let expired = self.replacePendingDeletion(with: nil)
            if case .file(let backup)? = expired {
                self.enqueueStoreMutation {
                    await self.store.purgeUndoBackup(backup)
                }
            }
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
        if onPresentNativeAlert?(title, message) == true {
            return
        }
        alertTitle = title
        alertMessage = message
    }

    private func localizedErrorMessage(_ error: Error) -> String {
        if let storeError = error as? StoreError {
            return t(storeError.localizedKey)
        }
        return error.localizedDescription
    }

    private func beginStoreMutation() -> (generation: UInt64, pendingOrder: [TransferItemKey]?) {
        let pendingOrder = hasPendingReorder ? TransferOrdering.unifiedKeys(in: state) : nil
        hasPendingReorder = false
        stateMutationGeneration &+= 1
        return (stateMutationGeneration, pendingOrder)
    }

    private func runSerializedStoreLoad() async throws -> SharedState {
        let previous = mutationTail
        var result: Result<SharedState, Error> = .success(SharedState())
        let task = Task { @MainActor in
            await previous?.value
            do {
                result = .success(try await self.store.load())
            } catch {
                result = .failure(error)
            }
        }
        mutationTail = task
        await task.value
        return try result.get()
    }

    private func enqueueStoreMutation(_ operation: @escaping @MainActor () async -> Void) {
        let previous = mutationTail
        let next = Task { @MainActor in
            await previous?.value
            await operation()
        }
        mutationTail = next
    }

    private func refresh(expectedGeneration: UInt64? = nil) async {
        guard !hasPendingReorder else { return }
        if let expectedGeneration, expectedGeneration != stateMutationGeneration {
            return
        }
        let updated = await store.currentState()
        guard !hasPendingReorder else { return }
        if let expectedGeneration, expectedGeneration != stateMutationGeneration {
            return
        }
        state = updated
        thumbnails.prune(keeping: Set(updated.files.map(\.id)))
        onSyncQuickLook?()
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
