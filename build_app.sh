#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
BUILD="$ROOT/.build"
APP="$ROOT/dist/Paraiba.app"
BIN_NAME="ParaibaPomodoro"

mkdir -p "$BUILD/module-cache" "$ROOT/dist"

echo "==> Building icon (if needed)"
if [[ ! -f "$ROOT/Resources/AppIcon.icns" || "${REBUILD_ICON:-0}" == "1" ]]; then
    mkdir -p "$BUILD/AppIcon.iconset"
    rm -f "$BUILD/AppIcon.iconset"/*.png
    swiftc -swift-version 5 -target arm64-apple-macos14.0 \
        -module-cache-path "$BUILD/module-cache" \
        "$ROOT/Scripts/make_icon.swift" -o "$BUILD/make_icon"
    "$BUILD/make_icon" "$BUILD/icon-1024.png"

    while read -r pixels name; do
        sips -z "$pixels" "$pixels" "$BUILD/icon-1024.png" \
            --out "$BUILD/AppIcon.iconset/$name.png" >/dev/null
    done <<'ICONS'
16 icon_16x16
32 icon_16x16@2x
32 icon_32x32
64 icon_32x32@2x
128 icon_128x128
256 icon_128x128@2x
256 icon_256x256
512 icon_256x256@2x
512 icon_512x512
1024 icon_512x512@2x
ICONS

    iconutil -c icns "$BUILD/AppIcon.iconset" -o "$ROOT/Resources/AppIcon.icns"
fi

echo "==> Compiling app"
swiftc -O -swift-version 5 -target arm64-apple-macos14.0 \
    -module-cache-path "$BUILD/module-cache" \
    "$ROOT/Sources/Theme.swift" \
    "$ROOT/Sources/Models.swift" \
    "$ROOT/Sources/WindowSupport.swift" \
    "$ROOT/Sources/SettingsView.swift" \
    "$ROOT/Sources/FloatingPanelView.swift" \
    "$ROOT/Sources/AppCoordinator.swift" \
    "$ROOT/Sources/main.swift" \
    -o "$BUILD/$BIN_NAME"

echo "==> Assembling app bundle"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BUILD/$BIN_NAME" "$APP/Contents/MacOS/$BIN_NAME"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
printf 'APPL????' > "$APP/Contents/PkgInfo"

plutil -lint "$APP/Contents/Info.plist" >/dev/null
codesign --force --deep --sign - "$APP" >/dev/null
codesign --verify --deep --strict --verbose=2 "$APP" 2>&1 | tail -2

echo "==> Zipping"
ZIP="$ROOT/dist/Paraiba-v1.1.zip"
STAGE="$BUILD/package/Paraiba-v1.1"
rm -f "$ZIP"
rm -rf "$BUILD/package"
mkdir -p "$STAGE"
ditto "$APP" "$STAGE/Paraiba.app"
for doc in README.md README.zh-CN.md LICENSE; do
    if [[ -f "$ROOT/$doc" ]]; then
        cp "$ROOT/$doc" "$STAGE/$doc"
    fi
done
if [[ -d "$ROOT/docs" ]]; then
    cp -R "$ROOT/docs" "$STAGE/docs"
fi
ditto -c -k --sequesterRsrc --keepParent "$STAGE" "$ZIP"

echo "Built: $APP"
ls -lh "$APP/Contents/MacOS/$BIN_NAME" "$ZIP"
