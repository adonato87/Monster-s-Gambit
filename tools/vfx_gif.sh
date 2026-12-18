#!/usr/bin/env bash
# Records one VFX scenario and writes docs/media/<name>.gif (docs/vfx-plan.md).
# Usage: tools/vfx_gif.sh <scenario> <gif-name> [scale-width]
set -euo pipefail
cd "$(dirname "$0")/.."
SCENE="$1"; NAME="$2"; WIDTH="${3:-520}"
TMP="$(mktemp -d)"
VFX_SCENE="$SCENE" VFX_OUT="$TMP" timeout 180 "${GODOT:-godot4}" --resolution 1280x720 --fixed-fps 30 --path . --script tools/vfx_capture.gd >/dev/null 2>&1 || true
mkdir -p docs/media
ffmpeg -loglevel error -y -framerate 30 -i "$TMP/f_%04d.png" -vf "scale=$WIDTH:-1:flags=neighbor,split[a][b];[a]palettegen=max_colors=128[p];[b][p]paletteuse=dither=none" "docs/media/$NAME.gif"
echo "frames: $(ls "$TMP" | wc -l)  gif: docs/media/$NAME.gif ($(du -h "docs/media/$NAME.gif" | cut -f1))"
rm -rf "$TMP"
