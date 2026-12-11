# LAN Transfer / 邻传

同一局域网（Wi-Fi）下的电脑与手机文件、文本跨端互传工具。本仓库为 Monorepo，包含两套可独立运行的客户端方案，并共享一致的移动端扫码分享页体验。

## 子项目与文档

| 项目 | 形态与运行环境 | 特点摘要 | 详细文档 |
| --- | --- | --- | --- |
| [`lan-transfer-app/`](./lan-transfer-app/) | macOS 14+ 原生桌面应用（Swift / SwiftUI） | 开箱即用、内置局域网服务（无需 Node.js）；支持十二生肖中国剪纸风状态栏动画、右侧可折叠设备监控工作台、传输列表置顶/锁定/拖拽重排与大文件 Range 流式下载 | [lan-transfer-app/README.md](./lan-transfer-app/README.md) |
| [`lan-transfer-chrome/`](./lan-transfer-chrome/) | Chrome MV3 扩展 + 本地 Node.js 18+ 助手 | 零外部 npm 依赖，适合跨平台桌面 Chrome 使用；支持弹窗扫码/拖入上传、文本快捷共享、多网卡切换与大文件 Range 下载 | [lan-transfer-chrome/README.md](./lan-transfer-chrome/README.md) |

## 目录结构

```text
lan-transfer/
├── README.md                  # 仓库总览（本文档）
├── lan-transfer-app/          # macOS 原生应用（Swift Package）
│   └── README.md              # macOS 应用运行、打包与校验说明
└── lan-transfer-chrome/       # Chrome 扩展 + 零依赖 Node.js 本地助手
    └── README.md              # Chrome 扩展安装、启动与测试说明
```

## 快速开始

- **直接下载安装包**：前往 [GitHub Releases](https://github.com/zxs-1024/lan-transfer/releases) 获取预构建的 macOS 应用与 Chrome 扩展压缩包。
- **源码运行 macOS 原生应用**：进入 `lan-transfer-app/`，详见 [macOS 应用文档](./lan-transfer-app/README.md)。
- **源码运行 Chrome 扩展**：进入 `lan-transfer-chrome/`，详见 [Chrome 扩展文档](./lan-transfer-chrome/README.md)。

---

## English

**LAN Transfer (邻传)** is a monorepo for sharing files and text between desktop computers and phones over the same local Wi-Fi network. It provides two standalone desktop implementations with a consistent phone share page:

- **macOS Native App** ([`lan-transfer-app/`](./lan-transfer-app/)) — Standalone Swift / SwiftUI menu bar app for macOS 14+ with a built-in LAN server (no Node.js required), 12 Chinese zodiac paper-cut status bar animations, a collapsible system monitor workbench, and pin/lock/drag-to-reorder transfer management. See [lan-transfer-app/README.md](./lan-transfer-app/README.md).
- **Chrome Extension + Node.js Helper** ([`lan-transfer-chrome/`](./lan-transfer-chrome/)) — Chrome Manifest V3 extension paired with a zero-dependency Node.js 18+ local helper. See [lan-transfer-chrome/README.md](./lan-transfer-chrome/README.md).

Prebuilt packages are available on [GitHub Releases](https://github.com/zxs-1024/lan-transfer/releases).
