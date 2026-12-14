#!/usr/bin/env python3
"""Regenerate docs/KANBAN.md and the task table in docs/PROGRESS.md from docs/backlog.json.

docs/backlog.json is the single source of task status, so the three docs never drift apart.
Usage:
  python3 tools/update_board.py                                  # regenerate only
  python3 tools/update_board.py --set KAN-005 "PR OPEN" --pr URL  # change a task, then regenerate
  python3 tools/update_board.py --sync                            # mark merged PRs COMPLETE (needs gh / GH=ghx)
  python3 tools/update_board.py --add KAN-027 "Title" --deps KAN-005 --spec "§3.2"

Every run also re-derives BACKLOG vs TO DO: a not-started task is TO DO once each dependency is
COMPLETE or PR OPEN (its code exists on a branch the next task can build on), otherwise BACKLOG.
"""
import argparse, json, os, pathlib, re, subprocess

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


def sync_merged(tasks):
    """Mark PR OPEN tasks COMPLETE when their recorded PR has been merged on GitHub."""
    gh = os.environ.get("GH", "gh")
    out = subprocess.run([gh, "api", "repos/{owner}/{repo}/pulls?state=closed&per_page=100",
                          "-q", '.[] | select(.merged_at != null) | .head.ref + " " + .html_url'],
                         capture_output=True, text=True, cwd=ROOT, check=True).stdout
    # A branch can have several merged PRs (e.g. one opened from a start-task commit), so keep every URL.
    urls = {line.split(" ", 1)[1] for line in out.splitlines() if " " in line}
    for t in tasks:
        # Only the task's own recorded PR counts. A merge of the branch at another time (e.g. a PR
        # opened from the "start task" commit) must not mark unfinished work COMPLETE.
        if t["status"] == "PR OPEN" and t.get("pr") in urls:
            t["status"] = "COMPLETE"
            print(f"{t['id']} -> COMPLETE ({t['pr']})")


def promote(tasks):
    status = {t["id"]: t["status"] for t in tasks}
    for t in tasks:
        if t["status"] in ("BACKLOG", "TO DO"):
            ready = all(status.get(d) in ("COMPLETE", "PR OPEN") for d in t["depends_on"])
            t["status"] = "TO DO" if ready else "BACKLOG"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--set", nargs=2, metavar=("ID", "STATUS"))
    ap.add_argument("--pr", default=None)
    ap.add_argument("--branch", default=None)
    ap.add_argument("--blocker", default=None)
    ap.add_argument("--sync", action="store_true")
    ap.add_argument("--add", nargs=2, metavar=("ID", "TITLE"))
    ap.add_argument("--deps", default="")
    ap.add_argument("--spec", default="-")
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
    if args.add:
        tid, title = args.add
        assert all(t["id"] != tid for t in tasks), f"{tid} already exists"
        tasks.append({"id": tid, "title": title, "depends_on": [d for d in args.deps.split(",") if d],
                      "spec": args.spec, "status": "BACKLOG", "branch": "", "pr": "", "blocker": args.blocker or ""})
    if args.sync:
        sync_merged(tasks)
    promote(tasks)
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
