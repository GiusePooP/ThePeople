#!/usr/bin/env bash
# Prepara i file da allegare a una release GitHub.
#   tools/prepara_release.sh
# Richiede Godot 4.7 nel PATH (comando "godot") e i modelli di esportazione.
set -euo pipefail
cd "$(dirname "$0")/.."
V=$(grep -oP 'config/version="\K[^"]+' project.godot)
OUT="build/release-$V"
rm -rf "$OUT" && mkdir -p "$OUT/windows" "$OUT/linux" "$OUT/macos"
godot --headless --path . --import >/dev/null 2>&1 || true
godot --headless --path . --export-release "Windows" "$OUT/windows/ThePeople.exe"
godot --headless --path . --export-release "Linux" "$OUT/linux/ThePeople.x86_64"
godot --headless --path . --export-release "macOS" "$OUT/ThePeople-v$V-macos.zip"
godot --headless --path . --export-pack "Linux" "$OUT/ThePeople-update.pck"
(cd "$OUT/windows" && zip -q "../ThePeople-v$V-windows.zip" ThePeople.exe)
(cd "$OUT/linux" && zip -q "../ThePeople-v$V-linux.zip" ThePeople.x86_64)
echo "Pronti in $OUT:"
ls -la "$OUT"/*.zip "$OUT"/*.pck
echo "Tag della release: v$V  (allega i tre .zip e ThePeople-update.pck)"
