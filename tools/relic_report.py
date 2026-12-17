#!/usr/bin/env python3
"""Relic balance cycles (KAN-103..106): run a small batch of tools/relic_sim.gd, then summarise.

  python3 tools/relic_report.py run OUT.jsonl --runs 100 --seed 1 [--relics a+b] [--procs 10]
      Appends one small batch (runs split over procs) to OUT.jsonl. Keep batches small (<= 500)
      so a cycle finishes in a minute or two and can be interrupted.
  python3 tools/relic_report.py natural OUT.jsonl [--breaking power.json]
      Ordinary runs: win rate, relics held per Act, how often each pair is held before the final boss.
  python3 tools/relic_report.py power OUT.jsonl [--json power.json]
      Power test (relics given at the start): win rate per given set.
  python3 tools/relic_report.py recap NATURAL.jsonl --pairs pairs.json --singles singles.json --md OUT.md
      Markdown recap: every relic and every pair (win rate when held from the start) with how often
      ordinary runs hold it entering Act 3 and at the final boss.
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
        args += [f"cfg.{kv}" for kv in a.set]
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
        breaking = {tuple(sorted(k.split("+"))) for k, v in json.load(open(a.breaking)).items()
                    if "+" in k and v["win"] >= a.breaking_min}
    if breaking:
        hit = sum(any(all(x in r["final"] for x in p) for p in breaking) for r in fin)
        for k in ("act3", "final"):
            rk = [r for r in rs if r[k] is not None]
            hit = sum(any(all(x in r[k] for x in p) for p in breaking) for r in rk)
            print(f"  runs holding a game-breaking pair (win >= {a.breaking_min:g}% when held) entering {k}: "
                  f"{pct(hit, n):.1f}% of all runs ({hit}/{n}; target <= 20%)")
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


def recap(a):
    rel = json.load(open(os.path.join(ROOT, "data", "relics.json")))["list"]
    name = {r["id"]: r["name"] for r in rel}
    rarity = {r["id"]: r["rarity"] for r in rel}
    pairs = json.load(open(a.pairs))
    singles = json.load(open(a.singles))
    nat = load(a.out)
    n = len(nat)
    base = singles["none"]["win"]

    def held(ids, key):
        return pct(sum(1 for r in nat if r[key] is not None and all(x in r[key] for x in ids)), n)

    wins = pct(sum(r["win"] for r in nat), n)
    top = max((v["win"] for k, v in pairs.items() if "+" in k), default=0)
    L = []
    L.append(f"# Relic combinations: success rates ({a.label})\n")
    L.append("Strong bot. \"Win\" = share of runs won when the relic(s) are held **from the start of the run** "
             "(the worst case: in real runs they arrive later). \"Held\" = share of ordinary runs (relics found "
             f"during play, {n} runs) that hold the relic or pair entering Act 3 and when the final boss fight starts.\n")
    L.append(f"- Ordinary runs: **{wins:.1f}% wins**. Each table below has its own no-relic baseline on its own seeds; "
             "compare within a table.")
    if a.simple:
        sn = load(a.simple)
        L.append(f"- Simple bot (a new player): {pct(sum(r['win'] for r in sn), len(sn)):.1f}% wins ({len(sn)} runs).")
    L.append(f"- Highest pair: **{top:.1f}%** when held from the start.")
    L.append("- Noise: run counts are in brackets; 60 runs is about ±6 points, 100 runs ±5, 200 runs ±3.")
    if a.note:
        L.append("\n" + open(a.note).read().strip() + "\n")
    L.append("- Pairs that share a kind tag are never offered together, so they are not listed (see the end).\n")
    L.append("## Single relics\n")
    L.append("| Relic | Rarity | Win | vs no relic | Held entering Act 3 | Held at final boss |")
    L.append("|---|---|---|---|---|---|")
    for k, v in sorted(singles.items(), key=lambda kv: -kv[1]["win"]):
        if k == "none":
            continue
        L.append(f"| {name.get(k, k)} | {rarity.get(k, '')} | {v['win']:.0f}% ({v['runs']}) | {v['win'] - base:+.0f} | "
                 f"{held([k], 'act3'):.0f}% | {held([k], 'final'):.0f}% |")
    pbase = pairs.get("none", {"win": base})["win"]
    L.append("\n## Every pair\n")
    L.append(f"No relic on the same seeds as this table: {pbase:.1f}% ({pairs.get('none', {}).get('runs', '?')} runs).\n")
    rows = sorted(((v["win"], k, v["runs"]) for k, v in pairs.items() if "+" in k), reverse=True)

    def holders(ids, key):
        return [r for r in nat if r[key] is not None and all(x in r[key] for x in ids)]

    L.append("How often runs find a strong pair by luck (any pair at or above the line, held from the start):\n")
    L.append("| Pair wins at least | Pairs | Runs holding one entering Act 3 | …at the final boss |")
    L.append("|---|---|---|---|")
    for t in (90, 85, 80, 75, 70):
        strong = [k.split("+") for w, k, _ in rows if w >= t]
        a3 = sum(1 for r in nat if r["act3"] is not None and any(all(x in r["act3"] for x in ids) for ids in strong))
        fb = sum(1 for r in nat if r["final"] is not None and any(all(x in r["final"] for x in ids) for ids in strong))
        L.append(f"| {t}% | {len(strong)} | {pct(a3, n):.1f}% | {pct(fb, n):.1f}% |")
    L.append("\n\"Won when found\" = win rate of the ordinary runs that found the pair before Act 3 "
             "(shown when at least 15 runs did; it is lower than \"win\" because the pair arrives mid-run).\n")
    L.append("| # | Pair | Win if held from start (runs) | vs no relic | Found by Act 3 | Found by final boss | Won when found |")
    L.append("|---|---|---|---|---|---|---|")
    for i, (w, k, runs) in enumerate(rows, 1):
        ids = k.split("+")
        h = holders(ids, "act3")
        won = f"{pct(sum(r['win'] for r in h), len(h)):.0f}% ({len(h)})" if len(h) >= 15 else "–"
        L.append(f"| {i} | {' + '.join(name.get(x, x) for x in ids)} | {w:.1f}% ({runs}) | {w - pbase:+.1f} | "
                 f"{held(ids, 'act3'):.1f}% | {held(ids, 'final'):.1f}% | {won} |")
    tags = {r["id"]: set(([r["tag"]] if r.get("tag") else []) + r.get("tags", [])) for r in rel}
    never = [p for p in itertools.combinations([r["id"] for r in rel], 2) if tags[p[0]] & tags[p[1]]]
    L.append("\n## Never together (same kind)\n")
    L.append(", ".join(f"{name[p[0]]} + {name[p[1]]}" for p in never) + ".")
    open(a.md, "w").write("\n".join(L) + "\n")
    print("wrote", a.md, len(rows), "pairs")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["run", "natural", "power", "recap"])
    ap.add_argument("out")
    ap.add_argument("--runs", type=int, default=100)
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--procs", type=int, default=10)
    ap.add_argument("--bot", default="strong")
    ap.add_argument("--relics", default="")
    ap.add_argument("--breaking", default="")
    ap.add_argument("--json", default="")
    ap.add_argument("--breaking-min", type=float, default=95.0)
    ap.add_argument("--set", action="append", default=[], help="path=json config override, e.g. balance.shop.relics_shown=1")
    ap.add_argument("--top", type=int, default=12)
    ap.add_argument("--pairs", default="")
    ap.add_argument("--singles", default="")
    ap.add_argument("--md", default="")
    ap.add_argument("--label", default="KAN-107")
    ap.add_argument("--note", default="", help="markdown file inserted under the header")
    ap.add_argument("--simple", default="", help="simple-bot natural runs for the header")
    a = ap.parse_args()
    {"run": run, "natural": natural, "power": power, "recap": recap}[a.cmd](a)


if __name__ == "__main__":
    main()
