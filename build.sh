#!/bin/zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="Writing Tools Everywhere.app"
BUILD_DIR="$ROOT_DIR/build"
APP_DIR="$BUILD_DIR/$APP_NAME"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
ICONSET_DIR="$BUILD_DIR/AppIcon.iconset"

rm -rf "$APP_DIR" "$ICONSET_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

echo "Compiling WritingToolsEverywhere..."
swiftc \
  -O \
  -target arm64-apple-macos15.2 \
  -framework Cocoa \
  -framework Carbon \
  -framework ApplicationServices \
  "$ROOT_DIR"/Sources/*.swift \
  -o "$MACOS_DIR/WritingToolsEverywhere"

echo "Generating AppIcon.icns..."
swift "$ROOT_DIR/make_icon.swift" "$ICONSET_DIR"
python3 - "$ICONSET_DIR" "$RESOURCES_DIR/AppIcon.icns" << 'PY'
import pathlib, struct, sys

iconset = pathlib.Path(sys.argv[1])
out_file = pathlib.Path(sys.argv[2])

chunks = [
    (b"icp4", "icon_16x16.png"),
    (b"ic11", "icon_16x16@2x.png"),
    (b"icp5", "icon_32x32.png"),
    (b"ic12", "icon_32x32@2x.png"),
    (b"ic07", "icon_128x128.png"),
    (b"ic13", "icon_128x128@2x.png"),
    (b"ic08", "icon_256x256.png"),
    (b"ic14", "icon_256x256@2x.png"),
    (b"ic09", "icon_512x512.png"),
    (b"ic10", "icon_512x512@2x.png"),
]

body = bytearray()
for ostype, fname in chunks:
    data = (iconset / fname).read_bytes()
    body += ostype + struct.pack(">I", len(data) + 8) + data

icns = b"icns" + struct.pack(">I", len(body) + 8) + bytes(body)
out_file.write_bytes(icns)
PY
rm -rf "$ICONSET_DIR"

cp "$ROOT_DIR/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"
cp -R "$ROOT_DIR/Resources/en.lproj" "$RESOURCES_DIR/"
cp -R "$ROOT_DIR/Resources/de.lproj" "$RESOURCES_DIR/"
printf 'APPL????' > "$CONTENTS_DIR/PkgInfo"

echo "Signing app bundle (ad-hoc with stable identifier)..."
codesign --force --deep --sign - --identifier "com.local.WritingToolsEverywhere" "$APP_DIR"
codesign --verify --verbose "$APP_DIR"

echo "Built: $APP_DIR"
