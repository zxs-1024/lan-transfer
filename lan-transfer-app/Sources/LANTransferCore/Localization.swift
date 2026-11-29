import Foundation

public enum LocalizedKey: CaseIterable, Sendable {
    case appName, tagline
    case phoneAccess, shareHintEmpty, shareHintReady, waitingNetwork, waitingServer
    case notConnected, copyLink, copied, preview, sameWiFi, noLAN
    case qrZoomTitle, qrZoomHint, clickToZoom, close
    case text, textHint, autoAdd, pasteToAdd, pasteToReview, textPlaceholder, paste
    case add, noText, noTextHint, showMore, showLess, clickToCopyHint
    case files, filesHint, addFiles, dropFiles, dropDockTitle, dropDockSubtitle
    case dropOverlayTitle, dropOverlayHint
    case noFiles, noFilesHint, saveCopy, reveal, openFile, quickPreview, remove, copy
    case clearAll, clearAllConfirm, clearFilesConfirm, clearTextsConfirm, clearAction
    case filterAll, filterFiles, filterText
    case searchPlaceholder, noMatches, noMatchesHint, clearSearch
    case emptyStudioTitle, emptyStudioHint
    case statusStarting, statusReady, statusFailed, statusDetail, statusNoLAN
    case readyBadge, startingBadge, offlineBadge, localOnlyBadge
    case refresh, refreshNetwork, networkRefreshed, retry
    case copiedLink, copiedText, clipboardEmpty, addedText, savedCopy
    case settings, generalSection, networkSection, storageSection
    case launchAtLogin, launchAtLoginHint, autoAddHint, language
    case showWindow, hideWindow, hideToStatusBar, openApp, openSettings, shareClipboard, quit
    case removeTextConfirm, removeFileConfirm, removeAction, cancel
    case textTooLong, emptyText, unsupportedFileType
    case noticeTitle, errorTitle, fileErrorTitle
    case fileCount, textCount, charactersUnit, serverPort, localNetwork, networkInterfaces
    case storagePath, openStorageFolder, storageDescription, statusBarHint
    case shortcutSubmitHint, shortcutPasteHint

    public var english: String {
        switch self {
        case .appName: "LAN Transfer"
        case .tagline: "Instant Mac ↔ Phone LAN transfer"
        case .phoneAccess: "Phone Connect"
        case .shareHintEmpty: "Scan now or drop content — refreshes live."
        case .shareHintReady: "Scan with your phone camera to view."
        case .waitingNetwork: "No Wi-Fi or Ethernet"
        case .waitingServer: "Starting server..."
        case .notConnected: "Server is not running"
        case .copyLink: "Copy link"
        case .copied: "Copied"
        case .preview: "Preview"
        case .sameWiFi: "Keep Mac and phone on the same Wi-Fi"
        case .noLAN: "No Wi-Fi or Ethernet address detected."
        case .qrZoomTitle: "Scan to Connect"
        case .qrZoomHint: "Point your phone camera at this QR code on the same Wi-Fi."
        case .clickToZoom: "Click to enlarge QR"
        case .close: "Close"
        case .text: "Text"
        case .textHint: "Paste text to share instantly with your phone."
        case .autoAdd: "Auto add"
        case .pasteToAdd: "Paste shares immediately · ⌘↩ to send"
        case .pasteToReview: "Edit before sending · ⌘↩ to add"
        case .textPlaceholder: "Paste or type text to send to your phone..."
        case .paste: "Paste"
        case .add: "Add"
        case .noText: "No shared text yet"
        case .noTextHint: "Paste text above or click Paste from clipboard."
        case .showMore: "Show more"
        case .showLess: "Show less"
        case .clickToCopyHint: "Click to copy"
        case .files: "Files"
        case .filesHint: "Choose files or drop them anywhere in this window."
        case .addFiles: "Add files"
        case .dropFiles: "Drop files anywhere to share"
        case .dropDockTitle: "Drop files here"
        case .dropDockSubtitle: "or click to browse · originals stay untouched"
        case .dropOverlayTitle: "Drop files to share"
        case .dropOverlayHint: "Copies stay on your local network; originals remain untouched."
        case .noFiles: "No shared files yet"
        case .noFilesHint: "Add files or drag them anywhere in this window."
        case .saveCopy: "Save a copy…"
        case .reveal: "Show in Finder"
        case .openFile: "Open"
        case .quickPreview: "Preview image"
        case .remove: "Remove"
        case .copy: "Copy"
        case .clearAll: "Clear all"
        case .clearAllConfirm: "Remove all shared files and text? Original files on your Mac are not affected."
        case .clearFilesConfirm: "Remove all shared files? Original files on your Mac are not affected."
        case .clearTextsConfirm: "Remove all shared text items?"
        case .clearAction: "Clear all"
        case .filterAll: "All"
        case .filterFiles: "Files"
        case .filterText: "Text"
        case .searchPlaceholder: "Search files & text..."
        case .noMatches: "No matching items"
        case .noMatchesHint: "Try a different keyword or clear the search filter."
        case .clearSearch: "Clear search"
        case .emptyStudioTitle: "Ready to beam"
        case .emptyStudioHint: "Drop files anywhere or paste text above — your phone can grab them right away."
        case .statusStarting: "Starting local server"
        case .statusReady: "Phone sharing is ready"
        case .statusFailed: "Local server could not start"
        case .statusDetail: "This Mac · Local network"
        case .statusNoLAN: "Waiting for Wi-Fi or Ethernet"
        case .readyBadge: "Ready"
        case .startingBadge: "Starting"
        case .offlineBadge: "Offline"
        case .localOnlyBadge: "No LAN"
        case .refresh: "Refresh"
        case .refreshNetwork: "Refresh network"
        case .networkRefreshed: "Network interfaces refreshed"
        case .retry: "Retry"
        case .copiedLink: "Share link copied"
        case .copiedText: "Copied to clipboard"
        case .clipboardEmpty: "Clipboard has no text"
        case .addedText: "Text shared to phone page"
        case .savedCopy: "Saved copy to chosen folder"
        case .settings: "Settings"
        case .generalSection: "General"
        case .networkSection: "Local Network"
        case .storageSection: "Storage"
        case .launchAtLogin: "Launch at login"
        case .launchAtLoginHint: "Automatically start LAN Transfer in the status bar when you sign in."
        case .autoAddHint: "Immediately share pasted text without clicking Add."
        case .language: "Language"
        case .showWindow: "Show LAN Transfer"
        case .hideWindow: "Hide to Status Bar"
        case .hideToStatusBar: "Hide to Status Bar"
        case .openApp: "Open LAN Transfer"
        case .openSettings: "Settings…"
        case .shareClipboard: "Share Clipboard Now"
        case .quit: "Quit LAN Transfer"
        case .removeTextConfirm: "Remove this text from the shared list?"
        case .removeFileConfirm: "Remove this file from the shared list? The original file is not affected."
        case .removeAction: "Remove"
        case .cancel: "Cancel"
        case .textTooLong: "Text cannot exceed 20,000 characters."
        case .emptyText: "Enter or paste some text first."
        case .unsupportedFileType: "Folders and packages cannot be shared directly. Compress them into a ZIP file first."
        case .noticeTitle: "Notice"
        case .errorTitle: "Action Failed"
        case .fileErrorTitle: "Could Not Add File"
        case .fileCount: "files"
        case .textCount: "texts"
        case .charactersUnit: "chars"
        case .serverPort: "Server port"
        case .localNetwork: "Active address"
        case .networkInterfaces: "Detected interfaces"
        case .storagePath: "Folder"
        case .openStorageFolder: "Show in Finder"
        case .storageDescription: "Shared copies are stored locally in Application Support. Removing a shared file never deletes your original."
        case .statusBarHint: "Close or minimize hides to the status bar"
        case .shortcutSubmitHint: "⌘↩"
        case .shortcutPasteHint: "⌘V"
        }
    }

    public var chinese: String {
        switch self {
        case .appName: "邻传"
        case .tagline: "Mac ↔ 手机 局域网极速互传"
        case .phoneAccess: "手机扫码连接"
        case .shareHintEmpty: "现在即可扫码，添加内容后在手机刷新查看。"
        case .shareHintReady: "手机相机扫码或打开链接即可取用。"
        case .waitingNetwork: "未检测到局域网"
        case .waitingServer: "正在启动服务..."
        case .notConnected: "服务尚未启动"
        case .copyLink: "复制链接"
        case .copied: "已复制"
        case .preview: "预览页面"
        case .sameWiFi: "Mac 与手机需连接同一 Wi-Fi"
        case .noLAN: "未检测到 Wi-Fi 或以太网地址。"
        case .qrZoomTitle: "手机扫码连接"
        case .qrZoomHint: "请在同一 Wi-Fi 下使用手机相机或浏览器扫码打开。"
        case .clickToZoom: "点击放大二维码"
        case .close: "关闭"
        case .text: "文本"
        case .textHint: "粘贴文本后即可在手机上取用。"
        case .autoAdd: "自动添加"
        case .pasteToAdd: "粘贴即刻共享 · ⌘↩ 发送"
        case .pasteToReview: "编辑确认后发送 · ⌘↩ 添加"
        case .textPlaceholder: "粘贴或输入文本，立即传给手机..."
        case .paste: "粘贴"
        case .add: "添加"
        case .noText: "暂无共享文本"
        case .noTextHint: "在上方粘贴文本，或点击粘贴按钮导入剪贴板。"
        case .showMore: "展开全文"
        case .showLess: "收起"
        case .clickToCopyHint: "点击复制"
        case .files: "文件"
        case .filesHint: "选择文件，或拖放到窗口任意位置。"
        case .addFiles: "添加文件"
        case .dropFiles: "拖入文件即可共享"
        case .dropDockTitle: "拖入文件共享"
        case .dropDockSubtitle: "或点击选择 · 不会影响原文件"
        case .dropOverlayTitle: "松开以共享文件"
        case .dropOverlayHint: "副本保存在局域网本机，原文件保持不变。"
        case .noFiles: "暂无共享文件"
        case .noFilesHint: "添加文件或拖拽到窗口任意位置即可传给手机。"
        case .saveCopy: "另存副本…"
        case .reveal: "在 Finder 中显示"
        case .openFile: "打开"
        case .quickPreview: "预览图片"
        case .remove: "移除"
        case .copy: "复制"
        case .clearAll: "清空"
        case .clearAllConfirm: "清空全部共享文件和文本？本机原文件不会受影响。"
        case .clearFilesConfirm: "清空全部共享文件？本机原文件不会受影响。"
        case .clearTextsConfirm: "清空全部共享文本？"
        case .clearAction: "全部清空"
        case .filterAll: "全部"
        case .filterFiles: "文件"
        case .filterText: "文本"
        case .searchPlaceholder: "搜索文件或文本..."
        case .noMatches: "没有匹配的内容"
        case .noMatchesHint: "试试其他关键词，或清空搜索条件。"
        case .clearSearch: "清空搜索"
        case .emptyStudioTitle: "准备就绪"
        case .emptyStudioHint: "拖入文件或在上方粘贴文本，手机即可立即获取。"
        case .statusStarting: "正在启动本地服务"
        case .statusReady: "手机分享已就绪"
        case .statusFailed: "本地服务启动失败"
        case .statusDetail: "本机 · 局域网"
        case .statusNoLAN: "等待 Wi-Fi 或以太网连接"
        case .readyBadge: "已就绪"
        case .startingBadge: "启动中"
        case .offlineBadge: "未运行"
        case .localOnlyBadge: "无局域网"
        case .refresh: "刷新"
        case .refreshNetwork: "刷新网络"
        case .networkRefreshed: "已刷新局域网地址"
        case .retry: "重试"
        case .copiedLink: "分享链接已复制"
        case .copiedText: "已复制到剪贴板"
        case .clipboardEmpty: "剪贴板中没有文本"
        case .addedText: "文本已同步到手机分享页"
        case .savedCopy: "已将副本保存到所选文件夹"
        case .settings: "设置"
        case .generalSection: "通用"
        case .networkSection: "局域网"
        case .storageSection: "存储"
        case .launchAtLogin: "登录时启动"
        case .launchAtLoginHint: "登录 macOS 时自动在状态栏启动邻传。"
        case .autoAddHint: "粘贴文本后立即共享，无需手动点击添加。"
        case .language: "语言"
        case .showWindow: "显示邻传主窗口"
        case .hideWindow: "隐藏到状态栏"
        case .hideToStatusBar: "隐藏到状态栏"
        case .openApp: "打开邻传"
        case .openSettings: "设置…"
        case .shareClipboard: "立即分享剪贴板文本"
        case .quit: "退出邻传"
        case .removeTextConfirm: "从共享列表中移除这条文本？"
        case .removeFileConfirm: "从共享列表中移除这个文件？本机原文件不会受影响。"
        case .removeAction: "移除"
        case .cancel: "取消"
        case .textTooLong: "文本不能超过 20,000 个字符。"
        case .emptyText: "请先输入或粘贴文本。"
        case .unsupportedFileType: "暂不支持直接共享文件夹或包，请先压缩为 ZIP 文件。"
        case .noticeTitle: "提示"
        case .errorTitle: "操作失败"
        case .fileErrorTitle: "无法添加文件"
        case .fileCount: "个文件"
        case .textCount: "条文本"
        case .charactersUnit: "字符"
        case .serverPort: "服务端口"
        case .localNetwork: "当前地址"
        case .networkInterfaces: "检测到的网卡"
        case .storagePath: "目录"
        case .openStorageFolder: "在 Finder 中显示"
        case .storageDescription: "共享副本保存在 Application Support 中。移除共享文件不会删除你的原文件。"
        case .statusBarHint: "关闭或最小化后自动收起到状态栏"
        case .shortcutSubmitHint: "⌘↩"
        case .shortcutPasteHint: "⌘V"
        }
    }

    public func localized(for language: AppLanguage) -> String {
        language == .zh ? chinese : english
    }

    public static func filesAddedToast(count: Int, language: AppLanguage) -> String {
        if language == .zh {
            return "已添加 \(count) 个文件"
        }
        return count == 1 ? "Added 1 file" : "Added \(count) files"
    }

    public static func clearedToast(files: Bool, count: Int, language: AppLanguage) -> String {
        if language == .zh {
            return files ? "已清空 \(count) 个共享文件" : "已清空 \(count) 条共享文本"
        }
        if files {
            return count == 1 ? "Cleared 1 shared file" : "Cleared \(count) shared files"
        }
        return count == 1 ? "Cleared 1 shared text" : "Cleared \(count) shared texts"
    }

    public static func clearedAllToast(language: AppLanguage) -> String {
        language == .zh ? "已清空全部共享内容" : "Cleared all shared items"
    }

    public static func countLabel(count: Int, files: Bool, language: AppLanguage) -> String {
        if language == .zh {
            return files ? "\(count) 个文件" : "\(count) 条文本"
        }
        if files {
            return count == 1 ? "1 file" : "\(count) files"
        }
        return count == 1 ? "1 text" : "\(count) texts"
    }
}
