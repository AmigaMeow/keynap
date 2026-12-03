<div align="center">

<img src="../Resources/keynap-appicon.svg" width="92" alt="Keynap アイコン" />

# Keynap

**キーボード清掃と休憩のためのネイティブ macOS メニューバーツール**

[![Release](https://img.shields.io/github/v/release/AmigaMeow/keynap?color=126B52&label=Download)](https://github.com/AmigaMeow/keynap/releases/latest)
[![Platform](https://img.shields.io/badge/macOS-13%2B%20Universal-18191B)](https://github.com/AmigaMeow/keynap/releases/latest)
[![License](https://img.shields.io/badge/License-MIT-22A06B)](../LICENSE)

[English](../README.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · **日本語** · [한국어](README.ko.md)

[**Universal DMG をダウンロード**](https://github.com/AmigaMeow/keynap/releases/latest) · [**Web 版清掃ツール (17nas.com)**](https://17nas.com/keyboard-clean.php)

</div>

---

**Keynap** は、Apple Silicon / Intel 両対応の軽量ネイティブ **SwiftUI + AppKit** macOS メニューバーアプリ（macOS 13+）です。ライト（セラミックホワイト）／ダーク（アノダイズドカーボン）およびシステム言語（日本語・英語・中国語・韓国語など 8 言語）に自動追従し、**キーボード＆ディスプレイ清掃ロック** と **休憩重視のポモドーロ集中タイマー** を 1 つにまとめました。

## 主な機能

- **ワンクリックで全キーボードをロック（マウスは操作可能）**：内蔵キーボードや外付け USB / Bluetooth キーボードの入力を 5 層保護（`hidutil` + デュアル `CGEventTap` + Kiosk 保護）で安全にブロック。マウス・トラックパッドはいつでも操作できます。
- **黒・白・灰 3 色フルスクリーン清掃**：マルチディスプレイ対応。黒でホコリ、白で指紋、灰で拭き跡を確認でき、清掃中も HUD から色切替＆スリープ防止が可能。
- **スライドでロック解除 + `Esc` 3 秒長押し緊急解除**：誤操作を防ぐ物理スライド解除と、いつでも強制復帰できる `Esc` 3 秒長押しに対応。
- **ポモドーロ集中＆休憩時キーボード／黒画面ロック**：`25/5`、`50/10`、`15/3`、`20-20-20` アイケア＆カスタム対応。デスクトップミニタイマー、環境音（ブラウンノイズ／雨音／カフェ）、7 日間統計、`keynap://` URL スキームを搭載。

## インストール方法

1. [GitHub Releases](https://github.com/AmigaMeow/keynap/releases/latest) から `Keynap-2.3.0-Universal.dmg` をダウンロードし、`Applications` にドラッグします。
2. 初回起動時に Gatekeeper の警告が出た場合は、`Keynap.app` を右クリック → **開く**、またはターミナルで次を実行してください：
   ```bash
   xattr -cr /Applications/Keynap.app
   ```
3. **システム設定 → プライバシーとセキュリティ → アクセシビリティ** で Keynap を許可してください。

[MIT ライセンス](../LICENSE) で公開されています。
