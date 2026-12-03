<div align="center">

<img src="../Resources/keynap-appicon.svg" width="92" alt="Keynap 圖示" />

# Keynap

**讓鍵盤小睡一會兒的原生 macOS 選單列工具**

[![Release](https://img.shields.io/github/v/release/AmigaMeow/keynap?color=126B52&label=下載)](https://github.com/AmigaMeow/keynap/releases/latest)
[![Platform](https://img.shields.io/badge/macOS-13%2B%20Universal-18191B)](https://github.com/AmigaMeow/keynap/releases/latest)
[![License](https://img.shields.io/badge/License-MIT-22A06B)](../LICENSE)

[English](../README.md) · [简体中文](README.zh-CN.md) · **繁體中文** · [日本語](README.ja.md) · [한국어](README.ko.md)

[**下載 Universal DMG**](https://github.com/AmigaMeow/keynap/releases/latest) · [**網頁版清潔工具 (17nas.com)**](https://17nas.com/keyboard-clean.php)

</div>

---

**Keynap** 是一款輕量、原生的 **SwiftUI + AppKit** macOS 選單列工具（支援 Apple Silicon 與 Intel 通用架構，macOS 13+），採用精密硬體工業風設計（淺色暖白陶瓷／深色霧面陽極炭黑），自動跟隨系統淺／深色與全球 8 種語言，結合 **全鍵盤與螢幕清潔鎖定** 以及 **休息優先的番茄專注節律**。

## 核心功能

- **一鍵鎖定鍵盤，滑鼠始終自由**：五層底層鍵盤攔截（含 114 個功能鍵／媒體鍵／亮度／Caps Lock／指揮中心），支援內建與外接 USB／藍牙鍵盤，滑鼠與觸控板保持正常操作。
- **黑白灰三色全螢幕清潔**：多顯示器同步純色遮罩（黑底看灰塵、白底看指紋、灰底查條紋），底部 HUD 可即時切換顏色並防止休眠。
- **物理滑動解鎖 + 長按 `Esc` 3 秒雙保險**：清潔鎖定、休息鎖鍵盤與結束專注確認皆配備彈簧滑塊，休眠或退出時自動恢復全部輸入。
- **專注節律與休息黑屏遮罩**：提供 `25/5`、`50/10`、`15/3`、`20-20-20` 護眼與自訂方案；內建桌面懸浮膠囊、環境白噪音、7 日統計與 `keynap://` URL Scheme。

## 安裝方式

1. 從 [GitHub Releases](https://github.com/AmigaMeow/keynap/releases/latest) 下載 `Keynap-2.3.0-Universal.dmg` 並拖入「應用程式」。
2. 首次開啟若出現 Gatekeeper 提示，請右鍵點擊 `Keynap.app` → **打開**，或於終端機執行：`xattr -cr /Applications/Keynap.app`
3. 前往 **系統設定 → 隱私權與安全性 → 輔助使用** 勾選 Keynap 即可使用。

採用 [MIT 授權條款](../LICENSE)。
