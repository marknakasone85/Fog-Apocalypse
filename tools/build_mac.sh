#!/bin/zsh
# Build the double-clickable macOS app (universal: Apple Silicon + Intel, ad-hoc signed)
# and a zip of it for GitHub Releases / AirDrop.
#
#   tools/build_mac.sh
#
# Needs Godot 4.8 (brew install --cask godot) and its export templates in
# ~/Library/Application Support/Godot/export_templates/4.8.stable/ (at least macos.zip and version.txt).
# Output: builds/Fog Apocalypse.app and builds/FogApocalypse-mac.zip
# BUILD_DIR=builds/next tools/build_mac.sh builds somewhere else (an app that is running must not be replaced:
# the game reads its files from the app while it plays).
set -euo pipefail

PROJECT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${BUILD_DIR:-$PROJECT/builds}"
[[ "$OUT" = /* ]] || OUT="$PROJECT/$OUT"
APP_NAME="Fog Apocalypse"
APP="$OUT/$APP_NAME.app"
ZIP="$OUT/FogApocalypse-mac.zip"

GODOT="$(command -v godot || true)"
if [[ -z "$GODOT" && -x "/Applications/Godot.app/Contents/MacOS/Godot" ]]; then
  GODOT="/Applications/Godot.app/Contents/MacOS/Godot"
fi
if [[ -z "$GODOT" ]]; then
  echo "Godot not found. Install it with: brew install --cask godot" >&2
  exit 1
fi

TEMPLATES="$HOME/Library/Application Support/Godot/export_templates/4.8.stable"
if [[ ! -f "$TEMPLATES/macos.zip" ]]; then
  echo "Missing macOS export template: $TEMPLATES/macos.zip" >&2
  echo "Get Godot_v4.8-stable_export_templates.tpz from https://github.com/godotengine/godot/releases/tag/4.8-stable" >&2
  echo "and unzip templates/macos.zip + templates/version.txt into that folder." >&2
  exit 1
fi

echo "Using $("$GODOT" --version) at $GODOT"

mkdir -p "$PROJECT/builds" "$OUT"
# Keep Godot from scanning previous builds as project files.
touch "$PROJECT/builds/.gdignore" "$OUT/.gdignore"
rm -rf "$APP" "$ZIP"

echo "==> Importing assets"
"$GODOT" --headless --path "$PROJECT" --import

echo "==> Exporting $APP_NAME.app"
"$GODOT" --headless --path "$PROJECT" --export-release "macOS" "$APP"

# the program inside is named after the project ("Fog Apocalypse")
BIN="$(ls -1 "$APP/Contents/MacOS/" 2>/dev/null | head -1)"
if [[ -z "$BIN" || ! -x "$APP/Contents/MacOS/$BIN" ]]; then
  echo "Export failed: nothing in $APP/Contents/MacOS" >&2
  exit 1
fi

# Its own program ID (Mach-O UUID): every Godot game is the same program file with the same ID, and macOS then gets
# its Local Network permission wrong (never asks, and blocks the game from the Wi-Fi). See tools/own_uuid.py.
echo "==> Giving it its own program ID, and signing it again"
ID="$(defaults read "$APP/Contents/Info.plist" CFBundleIdentifier)"
VER="$(defaults read "$APP/Contents/Info.plist" CFBundleShortVersionString)"
PCK="$(shasum -a 256 "$APP/Contents/Resources/"*.pck | head -1 | cut -c1-16)"
python3 "$PROJECT/tools/own_uuid.py" "$APP/Contents/MacOS/$BIN" "$ID/$VER/$PCK"
codesign --force --sign - --options runtime --timestamp=none "$APP"
codesign --verify --deep --strict "$APP"
if [[ "$(dwarfdump --uuid "$APP/Contents/MacOS/$BIN" | grep -c '4C4C44')" != 0 ]]; then
  echo "The program still has Godot's own ID." >&2
  exit 1
fi

echo "==> Zipping"
ditto -c -k --keepParent "$APP" "$ZIP"

echo
echo "App: $APP ($(du -sh "$APP" | cut -f1))"
echo "Zip: $ZIP ($(du -h "$ZIP" | cut -f1))"
lipo -info "$APP/Contents/MacOS/$BIN"
codesign -dv "$APP" 2>&1 | grep -E '^(Identifier|Format|Signature)='
