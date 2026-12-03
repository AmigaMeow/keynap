#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="Keynap"
EXEC_NAME="Keynap"
BUNDLE_ID="com.17nas.keynap"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$ROOT_DIR/Resources/Info.plist")"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
DMG_NAME="$APP_NAME-$VERSION-Universal.dmg"
DMG_PATH="$DIST_DIR/$DMG_NAME"
INSTALLED_BUNDLE="/Applications/$APP_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RES_DIR="$CONTENTS_DIR/Resources"

FRAMEWORKS=(
    -framework AppKit
    -framework SwiftUI
    -framework AVFoundation
    -framework CoreGraphics
    -framework ApplicationServices
    -framework Carbon
    -framework IOKit
    -framework ServiceManagement
    -framework UserNotifications
)

APP_SOURCES=(
    "$ROOT_DIR/Sources/DesignSystem/DesignTokens.swift"
    "$ROOT_DIR/Sources/DesignSystem/L10n.swift"
    "$ROOT_DIR/Sources/State/CleaningState.swift"
    "$ROOT_DIR/Sources/Services/SoundEngine.swift"
    "$ROOT_DIR/Sources/Services/UpdateChecker.swift"
    "$ROOT_DIR/Sources/State/FocusModels.swift"
    "$ROOT_DIR/Sources/State/UserPreferences.swift"
    "$ROOT_DIR/Sources/Services/KeyboardInterceptionService.swift"
    "$ROOT_DIR/Sources/Services/SystemSafetyObserver.swift"
    "$ROOT_DIR/Sources/Services/SystemUtilities.swift"
    "$ROOT_DIR/Sources/State/CleaningViewModel.swift"
    "$ROOT_DIR/Sources/State/FocusViewModel.swift"
    "$ROOT_DIR/Sources/Components/BrandArt.swift"
    "$ROOT_DIR/Sources/Components/PrimaryActionButton.swift"
    "$ROOT_DIR/Sources/Components/SlideToUnlockControl.swift"
    "$ROOT_DIR/Sources/Components/DesignComponents.swift"
    "$ROOT_DIR/Sources/Components/DraggableAppChip.swift"
    "$ROOT_DIR/Sources/Components/PermissionDemoView.swift"
    "$ROOT_DIR/Sources/Views/ReadyControlsView.swift"
    "$ROOT_DIR/Sources/Views/CleaningSessionView.swift"
    "$ROOT_DIR/Sources/Views/ScreenOverlayHUDView.swift"
    "$ROOT_DIR/Sources/Views/FocusTabView.swift"
    "$ROOT_DIR/Sources/Views/SettingsView.swift"
    "$ROOT_DIR/Sources/Views/PermissionGuideView.swift"
    "$ROOT_DIR/Sources/Views/MenuBarRootView.swift"
    "$ROOT_DIR/Sources/Windows/WindowCoordinator.swift"
    "$ROOT_DIR/Sources/GallerySnapshotter.swift"
    "$ROOT_DIR/Sources/AppMain.swift"
)

echo "==> 1. Running Cleaning + Pomodoro + Audio + Update State Machine Unit Tests..."
TEST_BIN="$(mktemp -d)/StateMachineTests"
swiftc \
    -parse-as-library \
    -target arm64-apple-macosx13.0 \
    "${FRAMEWORKS[@]}" \
    "$ROOT_DIR/Sources/DesignSystem/L10n.swift" \
    "$ROOT_DIR/Sources/State/CleaningState.swift" \
    "$ROOT_DIR/Sources/Services/SoundEngine.swift" \
    "$ROOT_DIR/Sources/Services/UpdateChecker.swift" \
    "$ROOT_DIR/Sources/State/FocusModels.swift" \
    "$ROOT_DIR/Sources/State/UserPreferences.swift" \
    "$ROOT_DIR/Sources/Services/KeyboardInterceptionService.swift" \
    "$ROOT_DIR/Sources/Services/SystemUtilities.swift" \
    "$ROOT_DIR/Sources/State/CleaningViewModel.swift" \
    "$ROOT_DIR/Sources/State/FocusViewModel.swift" \
    "$ROOT_DIR/Tests/StateMachineTests.swift" \
    -o "$TEST_BIN"
"$TEST_BIN"
rm -rf "$(dirname "$TEST_BIN")"

echo "==> 2. Cleaning previous .app bundles..."
rm -rf "$APP_BUNDLE" "$DIST_DIR/17NAS Keyboard Lock.app" "$DMG_PATH" "$DMG_PATH.sha256"
mkdir -p "$MACOS_DIR" "$RES_DIR/Audio"

echo "==> 3. Generating native AppIcon.icns & KeynapMark.png from Resources/keynap-appicon.svg..."
ICONSET_DIR="$(mktemp -d)/AppIcon.iconset"
mkdir -p "$ICONSET_DIR"
for sz in 16 32 128 256 512; do
    sz2=$((sz * 2))
    rsvg-convert -w "$sz" -h "$sz" "$ROOT_DIR/Resources/keynap-appicon.svg" -o "$ICONSET_DIR/icon_${sz}x${sz}.png"
    rsvg-convert -w "$sz2" -h "$sz2" "$ROOT_DIR/Resources/keynap-appicon.svg" -o "$ICONSET_DIR/icon_${sz}x${sz}@2x.png"
done
iconutil -c icns "$ICONSET_DIR" -o "$RES_DIR/AppIcon.icns"

python3 - "$ICONSET_DIR/icon_512x512@2x.png" "$RES_DIR/KeynapMark.png" <<'PYEOF'
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGBA")
cropped = im.crop((72, 72, 952, 952)).resize((128, 128), Image.LANCZOS)
cropped.save(sys.argv[2], "PNG")
PYEOF
rm -rf "$(dirname "$ICONSET_DIR")"

echo "==> 4. Copying Info.plist and normalized Audio resources..."
cp "$ROOT_DIR/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"
if [ -d "$ROOT_DIR/Resources/Audio" ]; then
    cp -R "$ROOT_DIR/Resources/Audio/"* "$RES_DIR/Audio/"
fi

echo "==> 5. Compiling Universal (arm64 + x86_64) Swift 6 Keynap v$VERSION native binary..."
ARCH_TMP="$(mktemp -d)"
swiftc -O -parse-as-library -target arm64-apple-macosx13.0 "${FRAMEWORKS[@]}" "${APP_SOURCES[@]}" -o "$ARCH_TMP/${EXEC_NAME}-arm64"
swiftc -O -parse-as-library -target x86_64-apple-macosx13.0 "${FRAMEWORKS[@]}" "${APP_SOURCES[@]}" -o "$ARCH_TMP/${EXEC_NAME}-x86_64"
lipo -create "$ARCH_TMP/${EXEC_NAME}-arm64" "$ARCH_TMP/${EXEC_NAME}-x86_64" -output "$MACOS_DIR/$EXEC_NAME"
rm -rf "$ARCH_TMP"
lipo -info "$MACOS_DIR/$EXEC_NAME"

# Resolve persistent local code-signing identity so macOS Accessibility TCC persists across rebuilds
SIGN_IDENTITY="${KEYNAP_SIGN_IDENTITY:-}"
if [ -z "$SIGN_IDENTITY" ]; then
    IDENTITIES="$(security find-identity -v -p codesigning 2>/dev/null || true)"
    if echo "$IDENTITIES" | grep -q "Keynap Local Dev"; then
        SIGN_IDENTITY="Keynap Local Dev"
    elif echo "$IDENTITIES" | grep -q "VoiceBridge Local Dev"; then
        SIGN_IDENTITY="VoiceBridge Local Dev"
    else
        SIGN_IDENTITY="-"
    fi
fi

echo "==> 6. Code signing bundle ($BUNDLE_ID) with identity: $SIGN_IDENTITY ..."
codesign --force --deep --sign "$SIGN_IDENTITY" --identifier "$BUNDLE_ID" "$APP_BUNDLE"
codesign --verify --verbose "$APP_BUNDLE"
codesign -d -r - "$APP_BUNDLE" 2>&1 || true

echo "==> 7. Packaging drag-to-Applications Universal DMG ($DMG_NAME)..."
DMG_STAGE="$(mktemp -d)"
ditto "$APP_BUNDLE" "$DMG_STAGE/$APP_NAME.app"
ln -s /Applications "$DMG_STAGE/Applications"
hdiutil create \
    -volname "$APP_NAME $VERSION" \
    -srcfolder "$DMG_STAGE" \
    -ov \
    -format UDZO \
    "$DMG_PATH" >/dev/null
rm -rf "$DMG_STAGE"

SHA256="$(shasum -a 256 "$DMG_PATH" | awk '{print $1}')"
echo "$SHA256  $DMG_NAME" > "$DMG_PATH.sha256"

cat > "$DIST_DIR/latest.json" <<JSONEOF
{
  "version": "${VERSION}",
  "downloadURL": "https://17nas.com/downloads/keynap/${DMG_NAME}",
  "notes": "Keynap v${VERSION}：Universal (Apple Silicon + Intel) 通用版，新增桌面悬浮专注胶囊、快捷白噪音栏、三色屏幕清洁、20-20-20 护眼模式、多态小方脸吉祥物与 keynap:// 快捷调用。",
  "sha256": "${SHA256}"
}
JSONEOF

if [ -w "/Applications" ]; then
    echo "==> 8. Installing signed Keynap.app to $INSTALLED_BUNDLE ..."
    rm -rf "$INSTALLED_BUNDLE"
    ditto "$APP_BUNDLE" "$INSTALLED_BUNDLE"
    codesign --verify --verbose "$INSTALLED_BUNDLE"
fi

echo "==> Build Keynap v$VERSION Universal complete!"
ls -lh "$MACOS_DIR/$EXEC_NAME" "$DMG_PATH" "$DIST_DIR/latest.json"
du -sh "$APP_BUNDLE"
