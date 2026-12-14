#!/usr/bin/env bash
# Balance simulator: ./simulate.sh [runs] [simple|strong] [seed]
cd "$(dirname "$0")"
"${GODOT:-godot4}" --headless --path . --script res://tools/simulate.gd -- runs="${1:-200}" bot="${2:-simple}" seed="${3:-1}" 2>&1 | grep -v "^Godot Engine"
