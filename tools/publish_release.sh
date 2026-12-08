#!/usr/bin/env bash
set -euo pipefail

# Local cross-platform Godot 4.3 export & GitHub Release publisher (uses 0 GitHub Actions minutes).
# Usage: bash tools/publish_release.sh v0.2.0

TAG="${1:-}"
if [ -z "$TAG" ]; then
	echo "Usage: bash tools/publish_release.sh <tag>  (e.g. v0.2.0)"
	exit 1
fi

GODOT_BIN="/Applications/Godot.app/Contents/MacOS/Godot"
GODOT_VERSION="4.3"
GODOT_RELEASE="stable"
TEMPLATE_DIR="$HOME/Library/Application Support/Godot/export_templates/${GODOT_VERSION}.${GODOT_RELEASE}"

if [ ! -x "$GODOT_BIN" ]; then
	echo "ERROR: Godot binary not found at $GODOT_BIN"
	exit 1
fi

if ! command -v gh >/dev/null 2>&1; then
	echo "ERROR: GitHub CLI (gh) is not installed."
	exit 1
fi

# 1. Ensure Godot 4.3.stable export templates are installed locally
if [ ! -d "$TEMPLATE_DIR" ] || [ -z "$(ls -A "$TEMPLATE_DIR" 2>/dev/null)" ]; then
	echo "▶ Downloading Godot ${GODOT_VERSION}-${GODOT_RELEASE} export templates (one-time)..."
	mkdir -p "$TEMPLATE_DIR"
	TMP_TPZ="/tmp/Godot_v${GODOT_VERSION}-${GODOT_RELEASE}_export_templates.tpz"
	TMP_DIR="/tmp/godot_templates_raw"
	rm -rf "$TMP_DIR"
	curl -fL "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-${GODOT_RELEASE}/Godot_v${GODOT_VERSION}-${GODOT_RELEASE}_export_templates.tpz" -o "$TMP_TPZ"
	unzip -q "$TMP_TPZ" -d "$TMP_DIR"
	mv "$TMP_DIR/templates/"* "$TEMPLATE_DIR/"
	rm -rf "$TMP_TPZ" "$TMP_DIR"
	echo "✓ Installed export templates to $TEMPLATE_DIR"
fi

# 2. Export Windows, macOS, and Linux portable binaries
echo "▶ Exporting portable binaries for Windows, macOS, and Linux..."
rm -rf build dist
mkdir -p build/windows build/macos build/linux dist

"$GODOT_BIN" --headless --path . --export-release "Windows Desktop" build/windows/Overclock.exe
"$GODOT_BIN" --headless --path . --export-release "macOS" build/macos/Overclock-macOS.zip
"$GODOT_BIN" --headless --path . --export-release "Linux" build/linux/Overclock.x86_64

chmod +x build/linux/Overclock.x86_64
(cd build/windows && zip -q -r ../../dist/Overclock-Windows.zip Overclock.exe)
cp build/macos/Overclock-macOS.zip dist/Overclock-macOS.zip
(cd build/linux && zip -q -r ../../dist/Overclock-Linux.zip Overclock.x86_64)

echo "✓ Exported archives:"
ls -lh dist/

# 3. Create tag & publish GitHub Release directly via gh CLI
NOTES_BODY="## Portable Downloads (No Installer Required)

- **macOS (Apple Silicon & Intel):** Download \`Overclock-macOS.zip\`, unzip, and open \`Overclock.app\`.
  *(If macOS Gatekeeper warns about an unsigned app, right-click \`Overclock.app\` → **Open**, or run \`xattr -cr Overclock.app\`.)*
- **Windows (64-bit):** Download \`Overclock-Windows.zip\`, unzip, and run \`Overclock.exe\`.
- **Linux (x86_64):** Download \`Overclock-Linux.zip\`, unzip, and run \`./Overclock.x86_64\`."

echo "▶ Publishing GitHub Release ${TAG}..."
gh release create "$TAG" \
	dist/Overclock-macOS.zip \
	dist/Overclock-Windows.zip \
	dist/Overclock-Linux.zip \
	--title "OVERCLOCK ${TAG}" \
	--notes "$NOTES_BODY" \
	--generate-notes

echo "✓ Published GitHub Release ${TAG}!"
