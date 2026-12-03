<div align="center">

<img src="Resources/keynap-appicon.svg" width="92" alt="Keynap App Icon" />

# Keynap

**让键盘小睡一会儿的原生 macOS 菜单栏工具**  
*Let your keyboard take a nap while you clean or rest.*

[![Release](https://img.shields.io/github/v/release/AmigaMeow/keynap?color=126B52&label=Download)](https://github.com/AmigaMeow/keynap/releases/latest)
[![Platform](https://img.shields.io/badge/macOS-13%2B%20Universal-18191B)](https://github.com/AmigaMeow/keynap/releases/latest)
[![Swift](https://img.shields.io/badge/Swift-6%20Native-0D7490)](#build-from-source)
[![License](https://img.shields.io/badge/License-MIT-22A06B)](LICENSE)

[**Download DMG (GitHub Releases)**](https://github.com/AmigaMeow/keynap/releases/latest) · [**Official Page (17nas.com)**](https://17nas.com/keynap.php)

</div>

---

**Keynap** is a lightweight, native **SwiftUI + AppKit** macOS menu bar app (Universal `Apple Silicon + Intel`, macOS 13+) crafted in a **Tactile Hardware Industrial** aesthetic (warm ceramic alabaster in Light Mode, matte anodized carbon in Dark Mode). It brings together **universal keyboard & screen cleaning lock** and a **rest-first Pomodoro focus timer** in one calm desktop instrument.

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
- **Multi-Layer System Protection**:
  - Kernel HID top-row & system key suppression via `/usr/bin/hidutil` (114 usages: F1–F24, Brightness, Mission Control, Show Desktop, Caps Lock LED/IME, Media/Volume — preserves your existing `UserKeyMapping` and never remaps `Esc`).
  - Dual `CGEventTap` (`.cghidEventTap` + `.cgSessionEventTap`) strictly keyboard-only with 1-second health watchdog.
  - WindowServer Kiosk Presentation Lock + focus guard + Carbon `PushSymbolicHotKeyMode`.
- **Black / White / Gray Screen Cleaning**: Full-screen multi-monitor overlays (black for dust, white for smudges, gray for streaks) with live color switching from the bottom HUD and `IOPMAssertion` display-sleep prevention.
- **Tactile Slide-to-Unlock + Hold `Esc` 3s Emergency Release**:
  - Bencho-inspired spring-physics slide-to-unlock handle that unfurls into confirmation with haptic feedback.
  - Hold physical `Esc` for 3 seconds anytime with a live fill progress bar.
  - Automatic unlock on sleep, lock screen, permission revocation, tap disable, or app exit/crash recovery.

### 2. Focus Rhythm & Break Keyboard Lock
- **5 Focus Presets**: `25/5`, `50/10`, `15/3`, `20-20-20` eye care (20 min focus / 20s look-away), and Custom 3-stepper.
- **Desktop Floating Focus Pill**: Compact, draggable, non-activating mini timer pill floating gently while focusing, paired with a 1-click ambient sound switcher (`Brown Noise` / `Rain` / `Cafe`).
- **Break Lock & Anti-Misclick Slide Controls**: Optionally lock your keyboard during breaks so your hands genuinely leave the keyboard — unlock with Slide-to-End-Break (`+1 min` up to 3x) or Hold `Esc` 3s; End Focus confirmation also uses slide-to-confirm to prevent accidental resets.
- **Local-Only Stats & Studio Audio**: 7-day bar chart, streak counter, recent tasks, `-3 dBFS` mastered chimes, seamless ambient loops, quiet hours (23:00–07:00), and idle auto-pause.
- **Native System Integration**: Menu bar countdown, actionable notifications, global hotkeys (`⌥⌘K` / `⌥⌘P` / `⌥⌘E`), Launch at Login (`SMAppService`), bilingual ZH/EN, automatic update notifications (17nas.com + GitHub Releases fallback), and `keynap://` URL scheme.

---

## Installation

1. Download **`Keynap-2.3.0-Universal.dmg`** from [GitHub Releases](https://github.com/AmigaMeow/keynap/releases/latest) (supports both Apple Silicon `arm64` and Intel `x86_64`).
2. Drag **Keynap.app** into your **Applications** folder.
3. **First-Time Open (Open-Source Self-Signed Build)**:  
   Since Keynap is a free, community open-source build without a paid Apple Developer notarization certificate, macOS Gatekeeper may ask for confirmation on first launch:
   - **Option A**: Right-click `Keynap.app` in `/Applications` → click **Open** → **Open**.
   - **Option B**: Run in Terminal:
     ```bash
     xattr -cr /Applications/Keynap.app
     ```
4. Grant **Accessibility** permission in *System Settings → Privacy & Security → Accessibility* so Keynap can safely intercept keystrokes during cleaning.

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

This runs all **85 unit tests** and outputs:
- `dist/Keynap.app` (Universal `arm64 + x86_64`)
- `dist/Keynap-<version>-Universal.dmg` + `.sha256`
- `dist/latest.json`

---

## License & Credits
- Licensed under the [MIT License](LICENSE).
- Tactile Slide-to-Unlock physics & morph geometry inspired by Bencho's `SlideToConfirm` (MIT).
- Audio assets & provenance documented in [AUDIO_CREDITS.md](AUDIO_CREDITS.md).
