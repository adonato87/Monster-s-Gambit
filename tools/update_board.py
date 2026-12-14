#!/usr/bin/env python3
"""Regenerate docs/KANBAN.md and the task table in docs/PROGRESS.md from docs/backlog.json.

docs/backlog.json is the single source of task status, so the three docs never drift apart.
Usage:
  python3 tools/update_board.py                                  # regenerate only
  python3 tools/update_board.py --set KAN-005 "PR OPEN" --pr URL  # change a task, then regenerate
"""
import argparse, json, pathlib, re

ROOT = pathlib.Path(__file__).resolve().parent.parent
DOCS = ROOT / "docs"
COLUMNS = ["BACKLOG", "TO DO", "IN PROGRESS", "TESTING", "PR OPEN", "COMPLETE"]


def card(t):
    lines = [f"**{t['id']} – {t['title']}**  ", f"Status: {t['status']} · Spec: {t['spec']}  "]
    if t["depends_on"]:
        lines.append(f"Depends on: {', '.join(t['depends_on'])}  ")
    if t.get("pr"):
        lines.append(f"PR: {t['pr']}  ")
    if t.get("blocker"):
        lines.append(f"⚠ Blocker: {t['blocker']}  ")
    return "\n".join(lines)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--set", nargs=2, metavar=("ID", "STATUS"))
    ap.add_argument("--pr", default=None)
    ap.add_argument("--branch", default=None)
    ap.add_argument("--blocker", default=None)
    args = ap.parse_args()
    path = DOCS / "backlog.json"
    data = json.loads(path.read_text(encoding="utf-8"))
    tasks = data["tasks"]
    if args.set:
        tid, status = args.set
        assert status in data["statuses"], f"unknown status {status}"
        t = next(t for t in tasks if t["id"] == tid)
        t["status"] = status
        for key in ("pr", "branch", "blocker"):
            if getattr(args, key) is not None:
                t[key] = getattr(args, key)
        path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    out = ["# Kanban board", "", "> Generated from `docs/backlog.json` by `tools/update_board.py`. Do not edit by hand.", ""]
    blocked = [t for t in tasks if t["status"] == "BLOCKED"]
    for col in COLUMNS:
        col_tasks = [t for t in tasks if t["status"] == col]
        out += [f"## {col} ({len(col_tasks)})", ""]
        out += [card(t) + "\n" for t in col_tasks] or ["_empty_", ""]
    out += [f"## BLOCKED ({len(blocked)})", ""]
    out += [card(t) + "\n" for t in blocked] or ["_none_", ""]
    (DOCS / "KANBAN.md").write_text("\n".join(out).rstrip() + "\n", encoding="utf-8")

    rows = ["| ID | Task | Status | Depends on | PR |", "|---|---|---|---|---|"]
    for t in tasks:
        rows.append(f"| {t['id']} | {t['title']} | {t['status']} | {', '.join(t['depends_on']) or '–'} | {t.get('pr') or '–'} |")
    table = "\n".join(rows)
    prog = DOCS / "PROGRESS.md"
    text = prog.read_text(encoding="utf-8")
    text = re.sub(r"<!-- TASKS:BEGIN -->.*<!-- TASKS:END -->",
                  "<!-- TASKS:BEGIN -->\n" + table + "\n<!-- TASKS:END -->", text, flags=re.S)
    open_prs = [f"- {t['id']} – {t['title']}: {t['pr']} (branch `{t['branch']}`)" for t in tasks if t["status"] == "PR OPEN"]
    text = re.sub(r"<!-- PRS:BEGIN -->.*<!-- PRS:END -->",
                  "<!-- PRS:BEGIN -->\n" + ("\n".join(open_prs) or "_none_") + "\n<!-- PRS:END -->", text, flags=re.S)
    prog.write_text(text, encoding="utf-8")


if __name__ == "__main__":
    main()
