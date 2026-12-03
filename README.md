<div align="center">

<img src="Resources/keynap-appicon.svg" width="92" alt="Keynap App Icon" />

# Keynap

**Let your keyboard take a nap while you clean or rest.**

[![Release](https://img.shields.io/github/v/release/AmigaMeow/keynap?color=126B52&label=Download)](https://github.com/AmigaMeow/keynap/releases/latest)
[![Platform](https://img.shields.io/badge/macOS-13%2B%20Universal-18191B)](https://github.com/AmigaMeow/keynap/releases/latest)
[![Swift](https://img.shields.io/badge/Swift-6%20Native-0D7490)](#build-from-source)
[![License](https://img.shields.io/badge/License-MIT-22A06B)](LICENSE)

**English** · [简体中文](docs/README.zh-CN.md) · [繁體中文](docs/README.zh-TW.md) · [日本語](docs/README.ja.md) · [한국어](docs/README.ko.md)

[**Download DMG (GitHub Releases)**](https://github.com/AmigaMeow/keynap/releases/latest) · [**Web Version (17nas.com)**](https://17nas.com/keyboard-clean.php)

</div>

---

**Keynap** is a lightweight, native **SwiftUI + AppKit** macOS menu bar app (Universal `Apple Silicon + Intel`, macOS 13+) crafted in a **Tactile Hardware Industrial** aesthetic (warm ceramic alabaster in Light Mode, matte anodized carbon in Dark Mode). It automatically adapts to your macOS appearance and system language (**English, 简体中文, 繁體中文, 日本語, 한국어, Español, Français, Deutsch**).

## Preview

| Clean Mode (Light Ceramic) | Clean Mode (Dark Carbon) | Active Lock · Slide-to-Unlock |
| :---: | :---: | :---: |
| <img src="docs/screenshots/clean-light.png" width="250" alt="Keynap Clean Light" /> | <img src="docs/screenshots/clean-dark.png" width="250" alt="Keynap Clean Dark" /> | <img src="docs/screenshots/clean-active-dark.png" width="250" alt="Keynap Active Lock Dark" /> |

| Focus Mode (Light Ceramic) | Focus Mode (Dark Carbon) | Break Lock · Rest & Wipe |
| :---: | :---: | :---: |
| <img src="docs/screenshots/focus-light.png" width="250" alt="Keynap Focus Light" /> | <img src="docs/screenshots/focus-dark.png" width="250" alt="Keynap Focus Dark" /> | <img src="docs/screenshots/focus-break-dark.png" width="250" alt="Keynap Break Lock Dark" /> |

---

## Core Features

### 1. Universal Keyboard & Screen Cleaning Lock
- **Instant Lock, Mouse Always Free**: One click locks built-in and external USB/Bluetooth keyboards immediately while keeping your mouse/trackpad active to unlock.
- **5-Layer System Protection**:
  - Kernel HID top-row & system key suppression via `/usr/bin/hidutil` (114 usages: F1–F24, Brightness, Mission Control, Show Desktop, Caps Lock LED/IME, Media/Volume — preserves your existing `UserKeyMapping` and never remaps `Esc`).
  - Dual `CGEventTap` (`.cghidEventTap` + `.cgSessionEventTap`) strictly keyboard-only with a 1-second health watchdog.
  - WindowServer Kiosk Presentation Lock + focus guard + Carbon `PushSymbolicHotKeyMode`.
- **Black / White / Gray Full-Screen Cleaning**: Multi-monitor solid overlays (black for dust, white for smudges, gray for streaks) with live HUD switching and `IOPMAssertion` display-sleep prevention.
- **Spring-Physics Slide-to-Unlock + Hold `Esc` 3s Escape Hatch**:
  - Bencho-inspired slide-to-unlock handle that morphs into confirmation with haptic feedback.
  - Hold physical `Esc` for 3 seconds anytime with a live fill progress bar.
  - Automatic unlock on sleep, lock screen, permission revocation, tap disable, or app exit/crash recovery.

### 2. Focus Rhythm & Break Keyboard Lock
- **5 Focus Presets**: `25/5`, `50/10`, `15/3`, `20-20-20` eye care (20 min focus / 20s look-away), and Custom 3-stepper.
- **Desktop Floating Focus Pill**: Compact, draggable, non-activating mini timer pill floating gently while focusing, paired with 1-click ambient sound switching (`Brown Noise` / `Rain` / `Cafe`).
- **Optional Break Lock & Black Screen Overlay**: Automatically lock your keyboard or cover your display with a calm black overlay when a break starts so your hands and eyes truly step away — unlock anytime via Slide-to-End-Break or Hold `Esc` 3s.
- **Local-Only Stats & Studio Audio**: 7-day bar chart, streak counter, recent tasks, `-3 dBFS` mastered chimes, seamless ambient loops, quiet hours (23:00–07:00), and idle auto-pause.
- **Global & Native Integration**: Automatic macOS Light/Dark + 8-language detection, menu bar countdown, actionable notifications, global hotkeys (`⌥⌘K` / `⌥⌘P` / `⌥⌘E`), Launch at Login (`SMAppService`), automatic update notifications, and `keynap://` URL scheme.

---

## Installation

1. Download **`Keynap-2.3.0-Universal.dmg`** from [GitHub Releases](https://github.com/AmigaMeow/keynap/releases/latest) (Universal Apple Silicon `arm64` + Intel `x86_64`).
2. Drag **Keynap.app** into your **Applications** folder.
3. **First-Time Open (Community Open-Source Build)**:  
   Since Keynap is a free open-source build without paid Apple notarization, macOS Gatekeeper may ask for confirmation on first launch:
   - **Option A**: Right-click `Keynap.app` in `/Applications` → **Open** → **Open**.
   - **Option B**: Run in Terminal:
     ```bash
     xattr -cr /Applications/Keynap.app
     ```
4. Grant **Accessibility** permission in *System Settings → Privacy & Security → Accessibility* so Keynap can safely intercept keystrokes while cleaning.

---

## URL Scheme Automation

Trigger Keynap from Raycast, Alfred, Apple Shortcuts, or scripts:

```bash
open "keynap://start?mode=focus&task=DeepWork"
open "keynap://start?mode=clean&screen=gray"   # keyboard | black | white | gray
open "keynap://pause"
open "keynap://resume"
open "keynap://unlock"
```

---

## Build from Source

Requires macOS 13+ with Xcode Command Line Tools (`swiftc`, `lipo`, `iconutil`, `hdiutil`), `librsvg` (`rsvg-convert`), and Python `Pillow`:

```bash
./build.sh
```

Runs all **92 unit tests** and builds:
- `dist/Keynap.app` (Universal `arm64 + x86_64`)
- `dist/Keynap-<version>-Universal.dmg` + `.sha256`
- `dist/latest.json`

---

## License & Credits
- Licensed under the [MIT License](LICENSE).
- Tactile Slide-to-Unlock physics & morph geometry inspired by Bencho's `SlideToConfirm` (MIT).
- Audio assets & provenance documented in [AUDIO_CREDITS.md](AUDIO_CREDITS.md).
