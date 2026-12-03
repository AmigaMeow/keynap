<div align="center">

<img src="../Resources/keynap-appicon.svg" width="92" alt="Keynap 图标" />

# Keynap

**让键盘小睡一会儿的原生 macOS 菜单栏工具**

[![Release](https://img.shields.io/github/v/release/AmigaMeow/keynap?color=126B52&label=下载)](https://github.com/AmigaMeow/keynap/releases/latest)
[![Platform](https://img.shields.io/badge/macOS-13%2B%20Universal-18191B)](https://github.com/AmigaMeow/keynap/releases/latest)
[![License](https://img.shields.io/badge/License-MIT-22A06B)](../LICENSE)

[English](../README.md) · **简体中文** · [繁體中文](README.zh-TW.md) · [日本語](README.ja.md) · [한국어](README.ko.md)

[**下载 Universal DMG**](https://github.com/AmigaMeow/keynap/releases/latest) · [**网页版清洁工具 (17nas.com)**](https://17nas.com/keyboard-clean.php)

</div>

---

**Keynap** 是一款轻量、原生的 **SwiftUI + AppKit** macOS 菜单栏工具（支持 Apple Silicon 与 Intel 通用架构，macOS 13+），采用精密硬件工业风设计（浅色暖白陶瓷 / 深色哑光阳极炭黑，自动跟随系统浅/深色与 8 国系统语言），将 **全键盘/屏幕清洁锁定** 与 **休息优先的番茄专注节律** 融为一体。

## 核心特性

- **一键锁定键盘，鼠标始终自由**：点击「开始清洁」瞬间拦截内置与外接 USB/蓝牙键盘（五层拦截覆盖 114 个功能/媒体/亮度/Caps Lock/调度中心键，绝不锁鼠标触控板，也绝不劫持 `Esc`）。
- **黑白灰三色全屏清洁**：多显示器同步纯色遮罩（黑底查灰尘、白底看指纹、灰底查条纹），底部 HUD 支持中途切换颜色并防止息屏。
- **Bencho 物理滑动解锁 + 长按 `Esc` 3 秒双保险**：清洁解锁、休息锁键盘与结束专注确认均采用弹簧滑动确认；休眠、锁屏、权限失效或退出自动释放拦截。
- **专注节律与休息锁键盘 / 黑屏遮罩**：内置 `25/5`、`50/10`、`15/3`、`20-20-20` 护眼及自定义预设；支持桌面迷你悬浮胶囊、棕噪声/雨声/咖啡馆无缝白噪音、7 日专注统计、开机自启与 `keynap://` 快捷调用。
- **全球多语言自动适配**：自动跟随 macOS 系统语言（支持 English、简体中文、繁體中文、日本語、한국어、Español、Français、Deutsch），也可在设置内手动切换。

## 安装与首次打开

1. 前往 [GitHub Releases](https://github.com/AmigaMeow/keynap/releases/latest) 下载 `Keynap-2.3.0-Universal.dmg`，拖入「应用程序」文件夹。
2. 首次打开如遇 macOS Gatekeeper 提示「无法验证开发者」：
   - 右键 `Keynap.app` → 点击 **打开**，或在终端执行：`xattr -cr /Applications/Keynap.app`
3. 前往 **系统设置 → 隐私与安全性 → 辅助功能** 勾选 Keynap 即可生效。

## 从源码构建

```bash
./build.sh
```

遵循 [MIT 开源协议](../LICENSE)。
