#!/usr/bin/env python3
"""Relic balance cycles (KAN-103..106): run a small batch of tools/relic_sim.gd, then summarise.

  python3 tools/relic_report.py run OUT.jsonl --runs 100 --seed 1 [--relics a+b] [--procs 10]
      Appends one small batch (runs split over procs) to OUT.jsonl. Keep batches small (<= 500)
      so a cycle finishes in a minute or two and can be interrupted.
  python3 tools/relic_report.py natural OUT.jsonl [--breaking power.json]
      Ordinary runs: win rate, relics held per Act, how often each pair is held before the final boss.
  python3 tools/relic_report.py power OUT.jsonl [--json power.json]
      Power test (relics given at the start): win rate per given set.
"""
import argparse, collections, itertools, json, os, subprocess
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), ".."))


def run(a):
    procs = max(1, min(a.procs, a.runs))
    per = [a.runs // procs + (1 if i < a.runs % procs else 0) for i in range(procs)]

    def one(i):
        args = ["godot4", "--headless", "--path", ROOT, "--script", "res://tools/relic_sim.gd", "--",
                f"runs={per[i]}", f"seed={a.seed * 1000 + i}", f"bot={a.bot}"]
        if a.relics:
            args.append(f"relics={a.relics}")
        out = subprocess.run(args, capture_output=True, text=True).stdout
        return [l[5:] for l in out.splitlines() if l.startswith("JSON ")]

    with ThreadPoolExecutor(procs) as ex, open(a.out, "a") as f:
        n = 0
        for rows in ex.map(one, range(procs)):
            for r in rows:
                f.write(r + "\n")
                n += 1
    print(f"appended {n} runs to {a.out}")


def load(path):
    return [json.loads(l) for l in open(path) if l.strip()]


def pct(a, b):
    return 100.0 * a / b if b else 0.0


def natural(a):
    rs = load(a.out)
    n = len(rs)
    wins = sum(r["win"] for r in rs)
    print(f"runs {n}  win {pct(wins, n):.1f}%  reached Act 2 {pct(sum(r['act2'] is not None for r in rs), n):.1f}%  "
          f"Act 3 {pct(sum(r['act3'] is not None for r in rs), n):.1f}%  final boss {pct(sum(r['final'] is not None for r in rs), n):.1f}%")
    for k in ("act2", "act3", "final", "end"):
        held = [len(r[k]) for r in rs if r[k] is not None]
        if held:
            print(f"  relics held at {k:5}: mean {sum(held) / len(held):.2f}")
    fin = [r for r in rs if r["final"] is not None]
    pairs = collections.Counter()
    pair_wins = collections.Counter()
    for r in fin:
        for p in itertools.combinations(sorted(r["final"]), 2):
            pairs[p] += 1
            pair_wins[p] += r["win"]
    breaking = set()
    if a.breaking and os.path.exists(a.breaking):
        breaking = {tuple(sorted(k.split("+"))) for k, v in json.load(open(a.breaking)).items() if v.get("breaking")}
    if breaking:
        hit = sum(any(all(x in r["final"] for x in p) for p in breaking) for r in fin)
        print(f"  runs holding a game-breaking pair at the final boss: {pct(hit, n):.1f}% of all runs "
              f"({hit}/{n}; target <= 20%)")
    print("  most common pairs at the final boss (share of all runs, win rate when held):")
    for p, c in pairs.most_common(a.top):
        tag = "  BREAKING" if p in breaking else ""
        print(f"    {'+'.join(p):34} {pct(c, n):5.1f}%  win {pct(pair_wins[p], c):5.1f}%{tag}")


def power(a):
    rs = load(a.out)
    by = collections.defaultdict(list)
    for r in rs:
        by[r["given"] or "none"].append(r)
    base = by.get("none")
    base_win = pct(sum(r["win"] for r in base), len(base)) if base else None
    out = {}
    for k, v in sorted(by.items(), key=lambda kv: -sum(r["win"] for r in kv[1]) / len(kv[1])):
        w = pct(sum(r["win"] for r in v), len(v))
        out[k] = {"runs": len(v), "win": round(w, 1)}
        d = f"{w - base_win:+5.1f}" if base_win is not None else ""
        print(f"{k:40} runs {len(v):4}  win {w:5.1f}%  {d}")
    if a.json:
        json.dump(out, open(a.json, "w"), indent=1)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["run", "natural", "power"])
    ap.add_argument("out")
    ap.add_argument("--runs", type=int, default=100)
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--procs", type=int, default=10)
    ap.add_argument("--bot", default="strong")
    ap.add_argument("--relics", default="")
    ap.add_argument("--breaking", default="")
    ap.add_argument("--json", default="")
    ap.add_argument("--top", type=int, default=12)
    a = ap.parse_args()
    {"run": run, "natural": natural, "power": power}[a.cmd](a)


if __name__ == "__main__":
    main()
