#!/usr/bin/env bash
# Launch the game. Optional: ./play.sh 1234   (fixed seed)   ./play.sh continue   (resume the saved run)
#   ./play.sh act2 [seed] / act3 [seed]   (playtest: a fresh run starting at that Act; not saved)
#   ./play.sh combo <hand> [auto]   (Trophy test fight: straight_flush|three|flush|straight|pair|none|all)
cd "$(dirname "$0")"
GODOT="${GODOT:-godot4}"
if [ "${1:-}" = "continue" ]; then
  exec "$GODOT" --path . -- --continue
elif [ "${1:-}" = "act2" ] || [ "${1:-}" = "act3" ]; then
  exec "$GODOT" --path . -- --goto="$1" ${2:+--seed="$2"}
elif [ "${1:-}" = "combo" ]; then
  exec "$GODOT" --path . -- --combo="${2:-all}" ${3:+--combo-auto}
elif [ -n "${1:-}" ]; then
  exec "$GODOT" --path . -- --seed="$1"
else
  exec "$GODOT" --path .
fi
