# EasyTier iOS 15（巨魔 TrollStore 适配版）

[简体中文](README_CN.md) | [English](README.md)

> 本仓库是 [EasyTier/EasyTier-iOS](https://github.com/EasyTier/EasyTier-iOS) 的**非官方 iOS 15 + TrollStore 适配分支**。  
> 上游官方客户端最低要求 iOS 16 且不计划支持 iOS 15。本项目将部署目标降至 **iOS 15.0**，并针对 **未越狱 iOS 15 + 巨魔（TrollStore）** 安装与 NetworkExtension（VPN 隧道）启动过程中的多个系统坑做了专门修复，实现**免越狱、免付费开发者账号、首次安装即直连**。

### 真机验证环境

- **设备与系统**：iPhone 11 Pro Max（A13）/ **iOS 15.4.1** / **TrollStore 2.1.1**（未越狱）
- **已验证通过**：全新冷态首次安装直接建连（无需覆盖重装）、本地 TOML 模式、Web 管理模式、MagicDNS、子网路由访问与桌面小组件状态展示。

### 截图

![截图](Assets/screenshots.jpg)

### 安装方式（TrollStore）

1. 前往本仓库 [Releases](https://github.com/xiaolong-chen/EasyTier-iOS15-TrollStore/releases) 下载 `Latest` 正式版 `.ipa`（由 GitHub Actions 自动编译，含完整 Network Extension 与 App Group ad-hoc 签名权限；`nightly` 为每次提交自动更新的预发布测试版）。
2. 通过 **TrollStore** 导入并安装（无需越狱，无需付费苹果开发者证书，无 7 天掉签限制）。
3. 打开 EasyTier，新建/导入配置（或使用 Web 管理模式），允许系统添加 VPN 配置后即可直接连接。

> iOS 16 及以上设备建议直接使用 App Store 官方版或上游 [EasyTier/EasyTier-iOS](https://github.com/EasyTier/EasyTier-iOS)。

### 主要适配与修复内容

- **iOS 15.0 编译与 SwiftUI 兼容层**：全 target `IPHONEOS_DEPLOYMENT_TARGET` 降至 `15.0`，补齐 iOS 15 缺失的 SwiftUI 视图兼容层，并对主 App 与小组件的 `AppIntents` 显式弱链接（`-weak_framework AppIntents`）。
- **彻底修复 TrollStore 首次安装连接秒断（`cfprefsd` 问题）**：TrollStore 首次注册应用/扩展后，`UserDefaults(suiteName:)` 跨进程共享可能尚未被 `cfprefsd` 刷新，导致扩展读到 `VPNConfig == nil` 立即退出。现改为 App Group 直接文件读写（`vpn-config.json` / `tunnel-last-error.txt`）+ `UserDefaults` 双写，并在 `startVPNTunnel(options:)` 中内联传递配置，彻底告别“首次安装秒断、必须覆盖重装一次”的体验问题。
- **修复 iOS 15.4.1 首次保存 VPN 配置崩溃**：为 `NEVPNManager.saveToPreferences` 增加先 `loadFromPreferences` 与一次性续体保护，规避 iOS 15.4.1 下 `swift_continuation_throwingResume` 触发 `SIGSEGV` 的问题。
- **修复 TrollStore 2.1.1 解析 IPA 崩溃**：改用 Python `zipfile` 生成纯 deflate、无目录条目、无 extra fields 的标准 IPA，规避 macOS `/usr/bin/zip` 产物在 iOS 15.4.1 TrollStore 2.1.1 解析阶段触发 `NSDateFormatter` 异常退出的问题。
- **自动化构建与 Rust 依赖修复**：GitHub Actions 使用 `xcode-27`（Xcode 27.2）自动构建发布，`CorePreview` 锁定 `libc 0.2.189` / `mio 1.2.4` 修复上游 `RTAX_MAX` 编译失败。

### iOS 15 上的已知功能降级

- 快捷指令（App Shortcuts）、交互式小组件开关、控制中心开关依赖 iOS 16+/18+，在 iOS 15 上不可用（小组件可正常显示状态，点击打开 App）。
- `excludeCellularServices`、`excludeAPNs`、`excludeDeviceCommunication` 等高版本系统隧道排除开关在 iOS 15 上无实际效果。
- 多行文本输入框在 iOS 15 上降级为单行输入。

### 致谢

特别感谢以下开源项目与作者：

- **[EasyTier/EasyTier](https://github.com/EasyTier/EasyTier)** & **[EasyTier/EasyTier-iOS](https://github.com/EasyTier/EasyTier-iOS)**：优秀的开源去中心化组网核心与官方 SwiftUI 客户端。
- **[ZeroNinx/EasyTier-iOS-Zero](https://github.com/ZeroNinx/EasyTier-iOS-Zero)**：提供了宝贵的 iOS 15 SwiftUI 兼容层改造思路与参考实现。
- **[syrr/EasyTier-iOS15](https://github.com/syrr/EasyTier-iOS15)**：验证了 iOS 15 + TrollStore 下 `NEPacketTunnelProvider` 的可行性，并在 `xcode-27` 构建、`-weak_framework AppIntents` 弱链接、`ToolbarContent` 编译适配及 NE 生命周期面包屑日志排查上提供了关键启发。

### 许可证

GNU General Public License v3.0 — 详见 [LICENSE](LICENSE) 文件。
