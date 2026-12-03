<div align="center">

<img src="../Resources/keynap-appicon.svg" width="92" alt="Keynap 아이콘" />

# Keynap

**키보드 청소와 휴식을 위한 네이티브 macOS 메뉴 막대 도구**

[![Release](https://img.shields.io/github/v/release/AmigaMeow/keynap?color=126B52&label=Download)](https://github.com/AmigaMeow/keynap/releases/latest)
[![Platform](https://img.shields.io/badge/macOS-13%2B%20Universal-18191B)](https://github.com/AmigaMeow/keynap/releases/latest)
[![License](https://img.shields.io/badge/License-MIT-22A06B)](../LICENSE)

[English](../README.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [日本語](README.ja.md) · **한국어**

[**Universal DMG 다운로드**](https://github.com/AmigaMeow/keynap/releases/latest) · [**웹 키보드 청소 도구 (17nas.com)**](https://17nas.com/keyboard-clean.php)

</div>

---

**Keynap**은 Apple Silicon 및 Intel Mac(macOS 13+)을 모두 지원하는 가벼운 네이티브 **SwiftUI + AppKit** 메뉴 막대 앱입니다. macOS 라이트/다크 모드 및 시스템 언어(한국어·영어·중국어·일본어 등 8개 언어)에 자동 적응하며, **키보드·화면 청소 잠금**과 **휴식 중심 뽀모도로 집중 타이머**를 하나로 제공합니다.

## 주요 기능

- **원클릭 전체 키보드 잠금 (마우스는 항상 활성)**：내장 및 외장 USB/블루투스 키보드 입력을 5단계 보호(`hidutil` + 이중 `CGEventTap` + Kiosk 보호)로 안전하게 차단하면서 마우스·트랙패드는 자유롭게 사용할 수 있습니다.
- **검은 화면 / 흰 화면 / 회색 화면 전체 청소 모드**：멀티 모니터를 지원하며 먼지·지문·얼룩 확인과 화면 잠자기 방지를 제공합니다.
- **밀어서 잠금 해제 + `Esc` 3초 길게 누르기 긴급 해제**：오작동을 막아주는 물리 슬라이드 해제와 언제든 즉시 복구할 수 있는 `Esc` 3초 긴급 해제를 지원합니다.
- **뽀모도로 집중 & 휴식 중 키보드/검은 화면 잠금**：`25/5`, `50/10`, `15/3`, `20-20-20` 눈 보호 및 사용자 설정 프리셋, 데스크톱 미니 타이머, 백색소음(브라운/빗소리/카페), 7일 통계, `keynap://` URL 스킴을 지원합니다.

## 설치 방법

1. [GitHub Releases](https://github.com/AmigaMeow/keynap/releases/latest)에서 `Keynap-2.3.0-Universal.dmg`를 다운로드해 `응용 프로그램` 폴더로 드래그하세요.
2. 처음 실행 시 macOS Gatekeeper 경고가 나타나면 `Keynap.app`을 우클릭 → **열기**하거나 터미널에서 아래 명령어를 실행하세요:
   ```bash
   xattr -cr /Applications/Keynap.app
   ```
3. **시스템 설정 → 개인정보 보호 및 보안 → 손쉬운 사용**에서 Keynap을 허용해 주세요.

[MIT 라이선스](../LICENSE)에 따라 배포됩니다.
