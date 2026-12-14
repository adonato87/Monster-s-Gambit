#!/usr/bin/env bash
# Open a PR for the current task branch, record it in docs/backlog.json, regenerate the board,
# then commit and push the doc update.
# Usage: tools/open_pr.sh KAN-xxx <base-branch> "<title>" <body-file>
# Needs `gh` (or set GH=ghx for a wrapper that supplies credentials).
set -euo pipefail
cd "$(dirname "$0")/.."
ID="$1"; BASE="$2"; TITLE="$3"; BODY="$4"
GH="${GH:-gh}"
BRANCH="$(git rev-parse --abbrev-ref HEAD)"
git push -q -u origin "$BRANCH"
URL="$($GH pr list --head "$BRANCH" --json url -q '.[0].url' || true)"
if [ -z "$URL" ]; then
  URL="$($GH pr create --base "$BASE" --head "$BRANCH" --title "$TITLE" --body-file "$BODY")"
fi
python3 tools/update_board.py --sync || true
python3 tools/update_board.py --set "$ID" "PR OPEN" --pr "$URL" --branch "$BRANCH"
git add docs/
git commit -q -m "$ID: record PR in progress docs" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
git push -q
echo "$URL"
