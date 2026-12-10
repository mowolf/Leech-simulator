#!/bin/bash
set -euo pipefail
# Keep editor and export templates on the exact same engine build.
version=4.7.2
root="$RUNNER_TEMP/godot"
mkdir -p "$root"
base="https://github.com/godotengine/godot/releases/download/${version}-stable"
curl --fail --location --retry 3 "$base/Godot_v${version}-stable_macos.universal.zip" -o "$root/editor.zip"
unzip -q "$root/editor.zip" -d "$root"
curl --fail --location --retry 3 "$base/Godot_v${version}-stable_export_templates.tpz" -o "$root/templates.tpz"
unzip -q "$root/templates.tpz" 'templates/ios.zip' -d "$root"
templates="$HOME/Library/Application Support/Godot/export_templates/${version}.stable"
mkdir -p "$templates"
cp "$root/templates/ios.zip" "$templates/ios.zip"
echo "GODOT=$root/Godot.app/Contents/MacOS/Godot" >> "$GITHUB_ENV"
"$root/Godot.app/Contents/MacOS/Godot" --headless --version
