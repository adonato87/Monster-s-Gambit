#!/usr/bin/env bash
# Runs the headless unit-test suite. Optional first arg filters test files by substring.
set -euo pipefail
cd "$(dirname "$0")"
GODOT="${GODOT:-godot4}"
# First run imports resources and registers class_names.
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . --script res://tests/run_tests.gd -- "${1:-}"
