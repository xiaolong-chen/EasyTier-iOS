# EasyTier iOS 15 (TrollStore Edition)

[简体中文](README_CN.md) | [English](README.md)

> **Unofficial iOS 15 + TrollStore fork** of [EasyTier/EasyTier-iOS](https://github.com/EasyTier/EasyTier-iOS).  
> Upstream requires iOS 16+ and does not plan to support iOS 15. This fork lowers the deployment target to **iOS 15.0** and fixes iOS 15 / TrollStore compatibility issues so non-jailbroken iOS 15 devices can install and run EasyTier VPN directly via TrollStore.

### Verified Environment

- **Device**: iPhone 11 Pro Max (A13) / **iOS 15.4.1** / **TrollStore 2.1.1** (non-jailbroken)
- **Verified**: First-install direct VPN connection (no overwrite-install workaround needed), Local TOML mode, Web Management mode, MagicDNS, subnet routing, and Widget status display.

### Screenshots

![Screenshots](Assets/screenshots.jpg)

### Installation (TrollStore)

1. Download the `Latest` release `.ipa` from [Releases](https://github.com/xiaolong-chen/EasyTier-iOS15-TrollStore/releases) (or use the `nightly` pre-release for the latest automated CI build).
2. Share/open the `.ipa` with **TrollStore** and tap **Install** (no jailbreak and no paid Apple Developer account required).
3. Open EasyTier, add or import your network config (or connect via Web Management), allow the VPN configuration prompt, and connect.

> For iOS 16+ devices, please use the official App Store release or upstream [EasyTier/EasyTier-iOS](https://github.com/EasyTier/EasyTier-iOS).

### Key iOS 15 & TrollStore Adaptations

- **iOS 15.0 Deployment Target & SwiftUI Shims**: Lowered `IPHONEOS_DEPLOYMENT_TARGET` to `15.0` across all targets, added SwiftUI compatibility wrappers (`CompatNavigationStack`, `LabeledContent`, etc.), and weak-linked `AppIntents` (`-weak_framework AppIntents`).
- **TrollStore First-Install `cfprefsd` Fix**: Persists `VPNConfig` and `TunnelLastError` to direct App Group files (`vpn-config.json` / `tunnel-last-error.txt`) alongside `UserDefaults`, and passes `VPNConfig` inline via `startVPNTunnel(options:)`. This eliminates the instant-disconnect (`options is nil`) bug caused by `cfprefsd` not sharing App Group `UserDefaults` on TrollStore first install.
- **iOS 15.4.1 `saveToPreferences` Crash Fix**: Loads a new `NETunnelProviderManager` before saving and wraps `saveToPreferences` with a one-shot continuation guard to avoid `swift_continuation_throwingResume` `SIGSEGV` on iOS 15.4.1.
- **TrollStore 2.1.1 IPA Packaging Fix**: Packages the IPA with Python's `zipfile` (plain deflate, no directory entries or zip extra fields) to avoid the `NSDateFormatter` abort in TrollStore 2.1.1 when parsing macOS `/usr/bin/zip` archives on iOS 15.4.1.
- **CI & Rust Build**: Builds automatically via GitHub Actions (`xcode-27` / Xcode 27.2) with ad-hoc NetworkExtension + App Group entitlements, and pins `CorePreview` (`libc = 0.2.189`, `mio = 1.2.4`) to fix the `RTAX_MAX` iOS build failure.

### Known Degradations on iOS 15

- App Shortcuts (App Intents), interactive Widget toggles, and Control Center toggles require iOS 16+ / 18+ and are unavailable on iOS 15 (the Widget displays status and opens the app on tap).
- iOS 16.4+ / 17.4+ tunnel exclusion flags (`excludeCellularServices`, `excludeAPNs`, `excludeDeviceCommunication`) have no effect on iOS 15.
- Multi-line text inputs fall back to single-line inputs on iOS 15.

### Acknowledgements

- **[EasyTier/EasyTier](https://github.com/EasyTier/EasyTier)** & **[EasyTier/EasyTier-iOS](https://github.com/EasyTier/EasyTier-iOS)** — Upstream EasyTier core and official SwiftUI iOS/macOS client.
- **[ZeroNinx/EasyTier-iOS-Zero](https://github.com/ZeroNinx/EasyTier-iOS-Zero)** — Valuable reference for iOS 15 SwiftUI compatibility shims and adaptation ideas.
- **[syrr/EasyTier-iOS15](https://github.com/syrr/EasyTier-iOS15)** — Proved iOS 15 + TrollStore `NEPacketTunnelProvider` feasibility and inspired the `xcode-27` workflow, `-weak_framework AppIntents` weak linkage, Xcode 27 `ToolbarContent` compatibility fix, and NE lifecycle breadcrumb diagnostics.

### License

GNU General Public License v3.0 — See [LICENSE](LICENSE) file.
