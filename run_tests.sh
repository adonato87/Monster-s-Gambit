#!/usr/bin/env bash
# Runs the headless unit-test suite. Optional first arg filters test files by substring.
# Fails if any test fails OR if Godot reports any script error (a runtime error aborts a test
# method silently, so the log is the only reliable signal).
set -uo pipefail
cd "$(dirname "$0")"
GODOT="${GODOT:-godot4}"
# First run imports resources and registers class_names.
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
LOG="$(mktemp)"
"$GODOT" --headless --path . --script res://tests/run_tests.gd -- "${1:-}" 2>&1 | tee "$LOG"
STATUS=${PIPESTATUS[0]}
ERRORS=$(grep -c -E "SCRIPT ERROR|Parse Error|Failed to load script" "$LOG" || true)
rm -f "$LOG"
if [ "$ERRORS" -gt 0 ]; then
  echo "SCRIPT ERRORS: $ERRORS (treated as failure)"
  exit 1
fi
exit "$STATUS"
