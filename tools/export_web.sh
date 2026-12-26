#!/bin/sh
# builds the browser version into build/web. needs Godot 4.7 with its export templates
#   GODOT=/path/to/godot tools/export_web.sh
set -e
cd "$(dirname "$0")/.."
out=build/web
rm -rf "$out"
mkdir -p "$out"
"${GODOT:-godot}" --headless --export-release Web "$out/index.html"
# web/shell.html unpacks this in the browser
gzip -9 -n < "$out/index.wasm" > "$out/index.wasm.bin"
rm "$out/index.wasm"
# the picture behind the loading message
cp images/web/cover.webp "$out/index.cover.webp"
du -sh "$out"
