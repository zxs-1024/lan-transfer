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
    // Device monitor & status bar runner
    case cpu, cpuSystem, cpuUser, cpuIdle
    case memory, memoryPressure, memoryApp, memoryWired, memoryCompressed
    case storage, storageUsedSuffix
    case battery, batteryPowerSource, batterySourceBattery, batterySourceAdapter, batterySourceCharging
    case batteryMaxCapacity, batteryCycles, batteryTemperature, batteryNoBattery
    case network, networkWiFi, networkEthernet, networkOther, networkDisconnected
    case networkLocalIP, networkUpload, networkDownload, copiedLocalIP
    case actionActivityMonitor
    case tabMonitor, tabZodiac, tabCustom
    case showWorkbench, hideWorkbench, showMonitorButton
    case runnerPickerTitle, runnerSpeedTitle, runnerPaletteTitle
    case palettePaperCutRed, paletteMonochrome
    case speedCPUResponsive, speedSteady, speedPaused
    case statusBarMetricTitle, metricNone, metricCPU, metricMemory, metricNetwork
    case runnerRat, runnerOx, runnerTiger, runnerRabbit, runnerDragon, runnerSnake
    case runnerHorse, runnerGoat, runnerMonkey, runnerRooster, runnerDog, runnerPig
    case runnerClassic, runnerCustom
    case statusBarSection, statusBarRunner
    case customRunnerTitle, customRunnerHint, customRunnerEmpty, customRunnerImport, customRunnerReplace
    case customRunnerClear, customRunnerTemplateToggle, customRunnerOpaqueHint
    case customRunnerImportedToast, customRunnerClearedToast, customRunnerImportFailed
    // Transfer pin, lock & reorder
    case pinItem, unpinItem, pinnedSection, pinnedToast, unpinnedToast, dragToReorder, dragDisabledWhileSearching
    case lockItem, unlockItem, lockedBadge, lockedToast, unlockedToast, lockedCannotRemove, itemLockedError
    case allItemsLockedHint, clearAllKeepLockedConfirm, clearFilesKeepLockedConfirm, clearTextsKeepLockedConfirm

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
        case .statusBarHint: "Click the status bar zodiac icon anytime to open or hide"
        case .shortcutSubmitHint: "⌘↩"
        case .shortcutPasteHint: "⌘V"
        case .cpu: "CPU"
        case .cpuSystem: "System"
        case .cpuUser: "User"
        case .cpuIdle: "Idle"
        case .memory: "Memory"
        case .memoryPressure: "Pressure"
        case .memoryApp: "App"
        case .memoryWired: "Wired"
        case .memoryCompressed: "Compressed"
        case .storage: "Storage"
        case .storageUsedSuffix: "used"
        case .battery: "Battery"
        case .batteryPowerSource: "Power"
        case .batterySourceBattery: "Battery"
        case .batterySourceAdapter: "Adapter"
        case .batterySourceCharging: "Charging"
        case .batteryMaxCapacity: "Health"
        case .batteryCycles: "Cycles"
        case .batteryTemperature: "Temp"
        case .batteryNoBattery: "AC Power · No Battery"
        case .network: "Network"
        case .networkWiFi: "Wi-Fi"
        case .networkEthernet: "Ethernet"
        case .networkOther: "Connected"
        case .networkDisconnected: "Disconnected"
        case .networkLocalIP: "Local IP"
        case .networkUpload: "Upload"
        case .networkDownload: "Download"
        case .copiedLocalIP: "Local IP copied"
        case .actionActivityMonitor: "Activity Monitor"
        case .tabMonitor: "Monitor"
        case .tabZodiac: "Zodiac"
        case .tabCustom: "Custom"
        case .showWorkbench: "Show device monitor & zodiac panel"
        case .hideWorkbench: "Collapse device monitor panel"
        case .showMonitorButton: "Show Monitor"
        case .runnerPickerTitle: "Chinese Paper-Cut Zodiac"
        case .runnerSpeedTitle: "Animation Speed"
        case .runnerPaletteTitle: "Paper-Cut Style"
        case .palettePaperCutRed: "Paper-Cut Red"
        case .paletteMonochrome: "Monochrome"
        case .speedCPUResponsive: "CPU Load"
        case .speedSteady: "Steady"
        case .speedPaused: "Static"
        case .statusBarMetricTitle: "Menu Bar Readout"
        case .metricNone: "Off"
        case .metricCPU: "CPU"
        case .metricMemory: "Mem"
        case .metricNetwork: "Net"
        case .runnerRat: "Rat"
        case .runnerOx: "Ox"
        case .runnerTiger: "Tiger"
        case .runnerRabbit: "Rabbit"
        case .runnerDragon: "Dragon"
        case .runnerSnake: "Snake"
        case .runnerHorse: "Horse"
        case .runnerGoat: "Goat"
        case .runnerMonkey: "Monkey"
        case .runnerRooster: "Rooster"
        case .runnerDog: "Dog"
        case .runnerPig: "Pig"
        case .runnerClassic: "Classic"
        case .runnerCustom: "Custom"
        case .statusBarSection: "Status Bar & Zodiac Runner"
        case .statusBarRunner: "Icon Runner"
        case .customRunnerTitle: "Custom Runner"
        case .customRunnerHint: "Import an animated GIF or 1–24 PNG/JPG/WebP frames for your menu bar runner."
        case .customRunnerEmpty: "No custom icon imported yet"
        case .customRunnerImport: "Import GIF / Frames…"
        case .customRunnerReplace: "Replace GIF / Frames…"
        case .customRunnerClear: "Remove Custom Icon"
        case .customRunnerTemplateToggle: "Monochrome template (auto light/dark)"
        case .customRunnerOpaqueHint: "Opaque image detected — color mode kept by default. Transparent PNG/GIF works best for template silhouettes."
        case .customRunnerImportedToast: "Custom status bar runner updated"
        case .customRunnerClearedToast: "Custom runner removed"
        case .customRunnerImportFailed: "Could not read any valid image frames from the selected files."
        case .pinItem: "Pin to top"
        case .unpinItem: "Unpin"
        case .pinnedSection: "Pinned"
        case .pinnedToast: "Pinned to top"
        case .unpinnedToast: "Unpinned"
        case .dragToReorder: "Drag to reorder"
        case .dragDisabledWhileSearching: "Clear search to drag-reorder"
        case .lockItem: "Lock"
        case .unlockItem: "Unlock"
        case .lockedBadge: "Locked"
        case .lockedToast: "Locked — protected from deletion"
        case .unlockedToast: "Unlocked"
        case .lockedCannotRemove: "Locked — unlock before removing"
        case .itemLockedError: "This item is locked. Unlock it before removing."
        case .allItemsLockedHint: "All items are locked"
        case .clearAllKeepLockedConfirm: "Remove all unlocked files and text? Locked items will be kept, and original files on your Mac are not affected."
        case .clearFilesKeepLockedConfirm: "Remove all unlocked files? Locked files will be kept, and original files on your Mac are not affected."
        case .clearTextsKeepLockedConfirm: "Remove all unlocked text items? Locked items will be kept."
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
        case .statusBarHint: "点击顶部状态栏生肖图标可随时呼出或隐藏"
        case .shortcutSubmitHint: "⌘↩"
        case .shortcutPasteHint: "⌘V"
        case .cpu: "CPU"
        case .cpuSystem: "系统"
        case .cpuUser: "用户"
        case .cpuIdle: "闲置"
        case .memory: "内存"
        case .memoryPressure: "压力"
        case .memoryApp: "App 内存"
        case .memoryWired: "联动"
        case .memoryCompressed: "压缩"
        case .storage: "储存"
        case .storageUsedSuffix: "已使用"
        case .battery: "电池"
        case .batteryPowerSource: "电源"
        case .batterySourceBattery: "电池"
        case .batterySourceAdapter: "适配器"
        case .batterySourceCharging: "充电中"
        case .batteryMaxCapacity: "最大容量"
        case .batteryCycles: "循环"
        case .batteryTemperature: "温度"
        case .batteryNoBattery: "电源供电 · 无内置电池"
        case .network: "网络"
        case .networkWiFi: "Wi-Fi"
        case .networkEthernet: "以太网"
        case .networkOther: "已连接"
        case .networkDisconnected: "未连接"
        case .networkLocalIP: "本地 IP"
        case .networkUpload: "上传"
        case .networkDownload: "下载"
        case .copiedLocalIP: "已复制本地 IP"
        case .actionActivityMonitor: "打开活动监视器"
        case .tabMonitor: "监控"
        case .tabZodiac: "生肖"
        case .tabCustom: "自制"
        case .showWorkbench: "展开设备监控与生肖面板"
        case .hideWorkbench: "收起设备监控面板"
        case .showMonitorButton: "展开设备监控"
        case .runnerPickerTitle: "十二生肖剪纸跑者"
        case .runnerSpeedTitle: "奔跑速度"
        case .runnerPaletteTitle: "剪纸配色"
        case .palettePaperCutRed: "中国红剪纸"
        case .paletteMonochrome: "黑白镂空"
        case .speedCPUResponsive: "随 CPU"
        case .speedSteady: "恒定"
        case .speedPaused: "静止"
        case .statusBarMetricTitle: "状态栏数值"
        case .metricNone: "无"
        case .metricCPU: "CPU"
        case .metricMemory: "内存"
        case .metricNetwork: "网速"
        case .runnerRat: "子鼠"
        case .runnerOx: "丑牛"
        case .runnerTiger: "寅虎"
        case .runnerRabbit: "卯兔"
        case .runnerDragon: "辰龙"
        case .runnerSnake: "巳蛇"
        case .runnerHorse: "午马"
        case .runnerGoat: "未羊"
        case .runnerMonkey: "申猴"
        case .runnerRooster: "酉鸡"
        case .runnerDog: "戌狗"
        case .runnerPig: "亥猪"
        case .runnerClassic: "经典"
        case .runnerCustom: "自制"
        case .statusBarSection: "状态栏与生肖跑者"
        case .statusBarRunner: "状态栏图标"
        case .customRunnerTitle: "自制跑者"
        case .customRunnerHint: "导入动态 GIF 或 1–24 张 PNG/JPG/WebP 序列帧作为顶部状态栏动画。"
        case .customRunnerEmpty: "尚未导入自制图标"
        case .customRunnerImport: "导入 GIF / 序列帧…"
        case .customRunnerReplace: "替换 GIF / 序列帧…"
        case .customRunnerClear: "清除自制图标"
        case .customRunnerTemplateToggle: "单色模板（自动适配深浅色）"
        case .customRunnerOpaqueHint: "检测到不透明背景，已默认保留原色；透明背景 PNG/GIF 适配模板效果最佳。"
        case .customRunnerImportedToast: "已更新自制状态栏跑者"
        case .customRunnerClearedToast: "已清除自制跑者"
        case .customRunnerImportFailed: "未能从所选文件中读取有效图片帧。"
        case .pinItem: "置顶"
        case .unpinItem: "取消置顶"
        case .pinnedSection: "已置顶"
        case .pinnedToast: "已置顶到列表顶部"
        case .unpinnedToast: "已取消置顶"
        case .dragToReorder: "拖拽调整顺序"
        case .dragDisabledWhileSearching: "清空搜索词后可拖拽排序"
        case .lockItem: "锁定"
        case .unlockItem: "解锁"
        case .lockedBadge: "已锁定"
        case .lockedToast: "已锁定，不会被删除"
        case .unlockedToast: "已解锁"
        case .lockedCannotRemove: "已锁定，解锁后才能移除"
        case .itemLockedError: "该条目已锁定，请先解锁后再移除。"
        case .allItemsLockedHint: "当前列表条目均已锁定"
        case .clearAllKeepLockedConfirm: "清空全部未锁定的文件和文本？已锁定的条目将被保留，本机原文件不会受影响。"
        case .clearFilesKeepLockedConfirm: "清空全部未锁定的文件？已锁定的文件将被保留，本机原文件不会受影响。"
        case .clearTextsKeepLockedConfirm: "清空全部未锁定的文本？已锁定的文本将被保留。"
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

    public static func clearedKeepingLockedToast(
        files: Bool?,
        removed: Int,
        keptLocked: Int,
        language: AppLanguage
    ) -> String {
        guard keptLocked > 0 else {
            if let files {
                return clearedToast(files: files, count: removed, language: language)
            }
            return clearedAllToast(language: language)
        }
        if language == .zh {
            switch files {
            case true?:
                return "已清空 \(removed) 个未锁定文件（保留 \(keptLocked) 个已锁定）"
            case false?:
                return "已清空 \(removed) 条未锁定文本（保留 \(keptLocked) 条已锁定）"
            case nil:
                return "已清空 \(removed) 项未锁定内容（保留 \(keptLocked) 项已锁定）"
            }
        }
        switch files {
        case true?:
            let itemWord = removed == 1 ? "file" : "files"
            return "Cleared \(removed) unlocked \(itemWord) (\(keptLocked) locked kept)"
        case false?:
            let itemWord = removed == 1 ? "text" : "texts"
            return "Cleared \(removed) unlocked \(itemWord) (\(keptLocked) locked kept)"
        case nil:
            let itemWord = removed == 1 ? "item" : "items"
            return "Cleared \(removed) unlocked \(itemWord) (\(keptLocked) locked kept)"
        }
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

    public static func customRunnerFramesSummary(count: Int, language: AppLanguage) -> String {
        if language == .zh {
            return "已加载 \(count) 帧"
        }
        return count == 1 ? "1 frame loaded" : "\(count) frames loaded"
    }
}
