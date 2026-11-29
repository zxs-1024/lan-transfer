# LAN Transfer

LAN Transfer (邻传) is a native macOS menu bar app for sharing files and text with phones on the same Wi-Fi network. It replaces the separate Chrome extension and local Node.js helper with one app that starts its own LAN server.

## Requirements

- macOS 14 or newer
- Swift 5.10 or newer
- For an Xcode workflow: Xcode 15.3 or newer

The current Command Line Tools installation can build the app with `swift build`.

## Run

```bash
./scripts/dev.sh
```

Or build a Finder-launchable app:

```bash
./scripts/build-app.sh
open "build/LAN Transfer.app"
```

The app stays available from the menu bar after the main window closes. Closing the app stops the local server.

## Features

- Share local files from Finder or drag and drop.
- Scan a QR code to download files on a phone.
- Stream large files with HTTP Range support.
- Paste text and share it instantly from the computer, then copy it on the phone.
- Toggle **Auto add**. When enabled, pasting shares text immediately and hides the Add button. When disabled, pasted text stays in the editor until you click Add.
- Switch between English and Chinese. English is the default.
- Store the language, auto-add preference, and launch-at-login preference.
- Remove shared copies without deleting the original file.

## Storage

Shared copies, text, and the share token are stored in:

```text
~/Library/Application Support/LAN Transfer/
```

The app generates a random share token and only exposes the token-protected phone page. There are no file-management endpoints on the LAN; managing files and text happens in the native app.

## Network

The app listens on port `34567` by default and tries a nearby port if it is unavailable. It excludes loopback, link-local, VPN, and virtual interfaces when selecting the QR code address. Phones and the Mac must be on the same Wi-Fi or LAN.

On first launch, macOS may ask for Local Network access. Allow it so the phone can connect. The app also provides a login-at-launch toggle in Settings.

## Signing

`build-app.sh` produces an ad-hoc-signed app for local testing. For distribution to others, sign with a Developer ID certificate, enable Hardened Runtime, notarize with `notarytool`, and staple the notarization ticket to the final DMG.

## Project Checks

```bash
swift run LANTransferChecks
swift build
./scripts/build-app.sh
```

`LANTransferChecks` is an executable check suite because this machine's Command Line Tools installation does not include XCTest. The checks cover HTTP Range parsing, shared text ordering and deletion, and phone-page script escaping. A full Xcode installation can add UI tests and an XCTest target later.

## 中文说明

邻传（LAN Transfer）是一个原生 macOS 菜单栏应用，用于在同一 Wi-Fi 网络中与手机共享文件和文本。它将原来的 Chrome 扩展和 Node.js 本机助手合并为一个应用，应用启动后会自动启动局域网服务。

### 运行要求

- macOS 14 或更高版本
- Swift 5.10 或更高版本
- 使用 Xcode 工作流时需要 Xcode 15.3 或更高版本

当前的 Command Line Tools 环境可以直接通过 `swift build` 编译。

### 运行

```bash
./scripts/dev.sh
```

或打包为 Finder 可启动的应用：

```bash
./scripts/build-app.sh
open "build/LAN Transfer.app"
```

关闭主窗口后，应用仍会在菜单栏继续运行。退出应用后本地服务停止。

### 功能

- 从 Finder 选择文件，或直接拖入文件。
- 手机扫描二维码下载文件。
- 支持 HTTP Range 和大文件流式下载。
- 在电脑端粘贴文本后共享，并在手机端复制。
- 支持“自动添加”开关：开启时粘贴后立即共享并隐藏“添加”按钮；关闭时内容保留在编辑器中，点击“添加”后提交。
- 支持中英文切换，默认英文。
- 保存语言、自动添加和登录时启动设置。
- 移除共享副本不会删除本机原文件。

### 数据目录

共享文件、文本和分享令牌保存在：

```text
~/Library/Application Support/LAN Transfer/
```

应用会生成随机分享令牌，手机只能访问令牌保护下的分享页。局域网内没有文件管理接口，文件与文本管理都在原生应用中完成。

### 网络

应用默认监听 `34567` 端口，被占用时会尝试附近端口。二维码地址会排除回环、链路本地、VPN 和虚拟网卡。手机和 Mac 必须连接同一 Wi-Fi 或局域网。

第一次启动时 macOS 可能请求本地网络权限，请允许手机访问。设置中可以开启“登录时启动”。

### 签名与发布

`build-app.sh` 生成的是用于本地测试的临时签名应用。对外分发时需要使用 Developer ID 证书签名、开启 Hardened Runtime，并使用 `notarytool` 公证，再打包为 DMG。

### 项目检查

```bash
swift run LANTransferChecks
swift build
./scripts/build-app.sh
```

由于当前机器的 Command Line Tools 没有 XCTest，项目使用可执行自检程序 `LANTransferChecks`。它会检查 HTTP Range 解析、共享文本排序和删除，以及手机页的脚本转义。使用完整 Xcode 后可再增加 UI 测试和 XCTest target。
