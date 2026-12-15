#!/usr/bin/env bash
# Launch the game. Optional: ./play.sh 1234   (fixed seed)   ./play.sh continue   (resume the saved run)
cd "$(dirname "$0")"
GODOT="${GODOT:-godot4}"
if [ "${1:-}" = "continue" ]; then
  exec "$GODOT" --path . -- --continue
elif [ -n "${1:-}" ]; then
  exec "$GODOT" --path . -- --seed="$1"
else
  exec "$GODOT" --path .
fi
