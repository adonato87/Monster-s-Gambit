#!/usr/bin/env bash
# Start a task: sync merged PRs, check the task is TO DO, create its branch, mark it IN PROGRESS,
# and push that board change right away so the board shows what is being worked on.
# Usage: tools/start_task.sh KAN-xxx slug    (needs gh, or GH=ghx)
set -euo pipefail
cd "$(dirname "$0")/.."
ID="$1"; SLUG="$2"
BRANCH="feature/$ID-$SLUG"
STATUS=$(python3 -c "import json,sys;print(next(t['status'] for t in json.load(open('docs/backlog.json'))['tasks'] if t['id']=='$ID'))")
python3 tools/update_board.py --sync >/dev/null
STATUS=$(python3 -c "import json;print(next(t['status'] for t in json.load(open('docs/backlog.json'))['tasks'] if t['id']=='$ID'))")
if [ "$STATUS" != "TO DO" ]; then echo "$ID is $STATUS, not TO DO (dependencies not ready?)" >&2; exit 1; fi
git checkout -q -b "$BRANCH"
python3 tools/update_board.py --set "$ID" "IN PROGRESS" --branch "$BRANCH"
git add docs/
git commit -q -m "$ID: start task (board: IN PROGRESS)" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
git push -q -u origin "$BRANCH"
echo "$BRANCH"
