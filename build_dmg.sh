#!/bin/zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="Writing Tools Everywhere.app"
VERSION="${1:-1.0.0}"
BUILD_DIR="$ROOT_DIR/build"
APP_DIR="$BUILD_DIR/$APP_NAME"
STAGING_DIR="$BUILD_DIR/dmg_staging"
DMG_NAME="Writing-Tools-Everywhere-${VERSION}.dmg"
DMG_PATH="$BUILD_DIR/$DMG_NAME"

if [ ! -d "$APP_DIR" ]; then
  "$ROOT_DIR/build.sh"
fi

rm -rf "$STAGING_DIR" "$DMG_PATH"
mkdir -p "$STAGING_DIR"

ditto "$APP_DIR" "$STAGING_DIR/$APP_NAME"
ln -s /Applications "$STAGING_DIR/Applications"
cp "$ROOT_DIR/Resources/ReadMe.txt" "$STAGING_DIR/ReadMe.txt"

echo "Creating compressed DMG at $DMG_PATH..."
hdiutil create \
  -volname "Writing Tools Everywhere" \
  -srcfolder "$STAGING_DIR" \
  -ov \
  -format UDZO \
  "$DMG_PATH"

rm -rf "$STAGING_DIR"

echo "Verifying DMG..."
hdiutil verify "$DMG_PATH"
echo "DMG ready: $DMG_PATH"
