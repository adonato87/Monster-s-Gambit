#!/usr/bin/env python3
"""Visual QA: merge one pass's per-process logs (qa/qa.gd) into findings.json and print a summary.

    python3 qa/summarize.py qa_out/pilot
"""
import collections
import glob
import json
import os
import re
import sys


def rows(folder, name):
    out = []
    for p in sorted(glob.glob(os.path.join(folder, f"{name}_*.jsonl"))):
        with open(p) as f:
            for line in f:
                line = line.strip()
                if line:
                    out.append(json.loads(line))
    return out


def base(screen):
    return screen.split("+")[0]


def main(folder):
    runs = rows(folder, "runs")
    steps = rows(folder, "steps")
    finds = rows(folder, "findings")
    starts = [r for r in runs if r["event"] == "start"]
    ends = [r for r in runs if r["event"] == "end"]

    # unique findings: same screen, check, node and other node
    uniq = {}
    for f in finds:
        key = (base(f["screen"]), f["check"], f["path"], f.get("other", ""))
        if key not in uniq:
            uniq[key] = dict(f, occurrences=0, seeds=set(), resolutions=set())
        u = uniq[key]
        u["occurrences"] += 1
        u["seeds"].add(f["seed"])
        u["resolutions"].add(f["res"])
    merged = []
    for u in uniq.values():
        u = dict(u, seeds=sorted(u["seeds"]), resolutions=sorted(u["resolutions"]))
        merged.append(u)
    merged.sort(key=lambda u: (-u["occurrences"], u["check"], u["path"]))
    with open(os.path.join(folder, "findings.json"), "w") as f:
        json.dump({"unique": merged, "all": finds}, f, indent=1)

    states = collections.Counter(s["screen"] for s in steps if s["file"] and not s["dup_of"])
    screens = collections.Counter(s["screen"] for s in steps)
    errors = collections.Counter()
    for p in glob.glob(os.path.join(os.path.dirname(folder.rstrip("/")), os.path.basename(folder.rstrip("/")) + "_*.log")):
        with open(p, errors="replace") as f:
            for line in f:
                if "SCRIPT ERROR" in line or line.startswith("ERROR"):
                    errors[re.sub(r"\d+", "N", line.strip())[:140]] += 1

    print(f"runs: {len(starts)} started, {len(ends)} finished")
    print("  modes:", dict(collections.Counter(r["mode"].split(":")[0] for r in starts)))
    print("  ended by:", dict(collections.Counter(r["why"] for r in ends)))
    print("  furthest act:", dict(collections.Counter(max([s["act"] for s in steps if s["seed"] == r["seed"]] or [-1]) + 1 for r in ends)))
    print(f"steps: {len(steps)}   unique states kept: {sum(states.values())}")
    print("\nscreens (steps seen / unique states):")
    for sc, n in sorted(screens.items(), key=lambda x: (base(x[0]), x[0])):
        print(f"  {sc:42s} {n:6d} {states.get(sc, 0):5d}")
    print("\nfindings by check (occurrences / unique):")
    occ = collections.Counter(f["check"] for f in finds)
    un = collections.Counter(u["check"] for u in merged)
    for c in sorted(occ, key=lambda c: -occ[c]):
        print(f"  {c:24s} {occ[c]:6d} {un[c]:5d}")
    print("\nharness errors in logs:")
    for e, n in errors.most_common(15):
        print(f"  {n:5d}  {e}")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "qa_out/pilot")
