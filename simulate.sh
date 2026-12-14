#!/usr/bin/env bash
# Balance simulator: ./simulate.sh [runs] [simple|strong] [seed] [config.path=value ...]
cd "$(dirname "$0")"
runs="${1:-200}"; bot="${2:-simple}"; seed="${3:-1}"
shift $(( $# < 3 ? $# : 3 ))
"${GODOT:-godot4}" --headless --path . --script res://tools/simulate.gd -- runs="$runs" bot="$bot" seed="$seed" "$@" 2>&1 | grep -v "^Godot Engine"
