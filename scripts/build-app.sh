#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."

APP_NAME="Vitals"
CONFIG="release"
APP_DIR="build/$APP_NAME.app"
UNIVERSAL="${1:-}"

if [ "$UNIVERSAL" = "--universal" ]; then
    swift build -c "$CONFIG" --arch arm64 --arch x86_64
else
    swift build -c "$CONFIG"
fi

BIN_DIR="$(swift build -c "$CONFIG" --show-bin-path)"
BIN="$BIN_DIR/$APP_NAME"

if [ ! -f "Resources/icon-1024.png" ]; then
    swift scripts/make-icon.swift
fi

if [ ! -f "Resources/AppIcon.icns" ] || [ "Resources/icon-1024.png" -nt "Resources/AppIcon.icns" ]; then
    rm -rf "build/AppIcon.iconset"
    mkdir -p "build/AppIcon.iconset"

    for size in 16 32 128 256 512; do
        sips -z "$size" "$size" "Resources/icon-1024.png" \
            --out "build/AppIcon.iconset/icon_${size}x${size}.png" >/dev/null
        double=$((size * 2))
        sips -z "$double" "$double" "Resources/icon-1024.png" \
            --out "build/AppIcon.iconset/icon_${size}x${size}@2x.png" >/dev/null
    done

    iconutil -c icns "build/AppIcon.iconset" -o "Resources/AppIcon.icns"
fi

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"

cp "$BIN" "$APP_DIR/Contents/MacOS/$APP_NAME"
cp "Resources/Info.plist" "$APP_DIR/Contents/Info.plist"
cp "Resources/AppIcon.icns" "$APP_DIR/Contents/Resources/AppIcon.icns"
printf 'APPL????' > "$APP_DIR/Contents/PkgInfo"

codesign --force --sign - "$APP_DIR"
codesign --verify --deep --strict "$APP_DIR"
rm -rf "build/AppIcon.iconset"

echo "Built $APP_DIR and verified its signature"
