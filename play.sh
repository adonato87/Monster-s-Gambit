#!/usr/bin/env bash
# Launch the game. Optional: ./play.sh 1234   (fixed seed)
cd "$(dirname "$0")"
GODOT="${GODOT:-godot4}"
if [ -n "${1:-}" ]; then
  exec "$GODOT" --path . -- --seed="$1"
else
  exec "$GODOT" --path .
fi
