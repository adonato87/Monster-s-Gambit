# Balance log

Measured with `./simulate.sh <runs> <simple|strong> [seed] [config.path=value ...]`. Targets come from GAME_DESIGN.md §12.5, which are "for tuning, not hard rules". Any `[T]` value can be overridden on the command line for a sweep, e.g.
`./simulate.sh 200 strong 1 balance.player.catch_attempts=2 balance.acts.0.normal_deck_size=7`.

## Current defaults (spec values), 300 runs, seed 1

| Metric | Simple bot | Strong bot | Target |
|---|---|---|---|
| Win rate | 13–16% ✅ | 77–82% ❌ | simple 10–20%, strong ~50% |
| Act 1 normal fight: damage / turns | 1.1 / 2.3 | 0.45 / 2.2 | ~5–8 / ~4–5 ❌ |
| Act 1 boss: damage | 3.3 | 4.1 | ~10–15 ❌ |
| Where losing runs end (Act 1 / 2 / 3) | 0 / 112 / 148 | 0 / 16 / 54 | – |

## Findings (KAN-023 sweeps, 150–300 runs per point)

1. **Catch attempts are the dominant lever, and a cliff.** With 3 per turn, Act 1 fights end in about 2.3 turns because two Monsters are caught each turn before they can hit. With 2 per turn everywhere, the simple bot collapses to about 1% and the strong bot to about 40%.
2. **Damage, max health and gold income scale both bots together.** At +1 damage for ranks 4, 5, 8 and 9 with max health 25, the strong bot drops to 53% but the simple bot drops to 5%. Gold income barely matters (strong 82% → 81% at half gold).
3. **No data-only setting meets the Act 1 targets while keeping the spec's escalating Act structure** (lineup 3/4/5, decks 5/6/7). The Act 1 rank pool (up to 4–10), deck size 5–7 and lineup 3–4 all leave Act 1 fights at 2.4–2.9 turns and under 2.3 damage.
4. **Act 1 is trivial and Act 2 is the wall**: nobody dies in Act 1, and most simple-bot losses happen in Act 2.
5. **The strong bot is stronger than "about 50%" assumes.** It searches all single and paired card plays, shops, and paths by health. §12.4 only defines the simple bot, so the strong-bot target is treated as a soft reference.

## Act 1 difficulty decision (KAN-033) – applied

KAN-023 adds an optional per-Act override, `acts[i].catch_attempts` (absent = `player.catch_attempts`). It was first left off because "3 catch attempts" is a documented core rule. **The owner approved the bold row (KAN-033)**, and it is now the default in `data/balance.json` (`acts[0]`: `catch_attempts` 2, `lineup_size` 4, `normal_deck_size` 7). The hand-made first fight keeps `lineupSize` 3 as a gentle intro.

| Config | Simple win | Strong win | Act 1 normal (simple): dmg / turns | Act 1 boss (simple / strong) | Simple losses in Act 1 / 2 / 3 |
|---|---|---|---|---|---|
| Spec defaults | 13–16% | 81% | 1.0 / 2.3 | 3.3 / 4.4 | 0 / 51 / 75 (of 150) |
| **Act 1: 2 attempts, deck 7, lineup 4** | 10.7% | 81.7% | **7.5 / 3.9** | 8.2 / 11.4 | 70 / 86 / 112 (of 300) |
| Act 1: 2 attempts only | 10.0% | 77% | 3.2 / 3.2 | 6.3 / 7.2 | 0 / 56 / 79 (of 150) |

**Recommendation:** use the bold row. It is the only configuration that meets the Act 1 targets (fights of about 4 turns with 5–8 damage, boss close to 10–15). It keeps the simple bot inside 10–20% and spreads deaths across all three Acts instead of concentrating them in Act 2. Act 1 would teach the core loop under more pressure, while Acts 2–3 keep the spec's 3 attempts.

### Defaults after KAN-033 (600 runs, seed 1)

| Bot | Win rate | Act 1 normal: dmg / turns | Act 1 boss dmg | Runs ending in Act 1 / 2 / 3 |
|---|---|---|---|---|
| Simple | 9.7% | 6.9 / 3.9 | 8.2 | 115 / 171 / 256 |
| Strong | 80.8% | 4.7 / 3.8 | 11.4 | 8 / 26 / 81 |

The simple bot sits right at the bottom of its 10–20% band, so later tuning has room to make the game slightly easier, not harder.

## Companions (KAN-059, §13)

Both bots now keep companions. The simple bot keeps the first one offered while a slot is free. The strong bot keeps the best by a rough score and releases its weakest for a clearly better one. Both use a free Prowler nudge when it alone turns a roll into a catch; the strong bot also pairs it with a card.

### One companion at a time (simple bot, 300 runs, the run starts with it, 1 slot)
For scale, relics measured the same way: Thick Shell 27.7%, Steady Hand 27.7%, Whetstone 12.0%, Lucky Coin 8.0%. No companion: **10.3%**.

| Companion | First draft (any-catch ♣, per-turn ♠/♥) 2–6 / 7–10 / J–A | Shipped 2–6 / 7–10 / J–A |
|---|---|---|
| ♠ Prowler | 17.3 / 25.3 / 38.0 | 17.3 / 25.0 / 35.3 |
| ♣ Shellback | 29.7 / 49.0 / 59.0 ❌ | 15.7 / 19.3 / 24.7 |
| ♥ Bloomslime | 19.0 / 21.7 / 22.3 | 17.0 / 19.0 / 21.7 |
| ♦ Gemling | 10.3 / 10.3 / 10.3 | 10.3 / 10.3 / 10.3 (the simple bot never shops) |

Every ability now gets stronger with rank. All but a J–A Prowler stay below a common relic. A J–A Prowler only comes from face cards and Aces (Act 2 onwards, or an Elite) and is the best companion in the game.

### Whole runs (400 runs, seed 1, 2 slots)

| Bot | Companions off (`companions.slots=0`) | First draft | Shipped | Target |
|---|---|---|---|---|
| Simple | 10.0% | 27.5% ❌ | **15.0%** ✅ | 10–20% |
| Strong | 85.5% | 96.8% | **95.5%** ❌ | ~50% |

The strong bot was already well above its ~50% target before companions (85.5%), so companions don't create that gap; they widen it. Bringing it down is a separate decision about the base game (see the KAN-023 findings above). The strong bot gains less than ~10 points from any one companion because it already wins most runs.

## Companion Bonds (KAN-063, §13.5)

The strong bot now trains a companion at a Rest when its health is above 70%, choosing the companion whose next rank adds the most value. The simple bot still always heals. Levels from XP happen for both bots.

### XP needed per level (simple bot, 400 runs)

| `xp_per_level` | Win rate (seed 1) | Ranks gained per run | Companions evolved (per 400 runs) |
|---|---|---|---|
| Bonds off | 15.0% (seed 2: 15.8%) | 0 | 0 |
| **3 (shipped)** | **19.2%** (seed 2: **17.2%**) | 6.6 | 618 |
| 4 | 18.0% | 4.6 | 520 |
| 5 | 15.5% | 3.5 | 424 |

**Choice: 3.** It stays inside the simple bot's 10–20% target on both seeds, and leveling happens often enough to feel like progression: each kept companion gains about 3 ranks per run, and about 1.5 companions evolve per run. At 5, leveling would barely show. The band numbers didn't need the cut P-02 allowed for.

**Strong bot:** 94.2% with Bonds off, 94.0% with them on. It's at its ceiling, so Bonds don't move it.

`simulate.gd` now also prints ranks gained and companions evolved per run. `companions.bonds.xp_per_level=999` turns leveling off for comparisons.

## Stage ladder (KAN-082, §5.4)

The owner wanted the run to start easy and climb in steps, with 7s (the easiest 2-dice catch) handed out early and getting rarer. The simulator now prints **damage / turns / 7s per deck for every map row** (rows 1–6, B = boss; row 7 is always a Rest).

**Before (400 runs, seed 1):** inside each Act, fights got *easier* row by row. The player grows stronger while decks stay the same. Act 1 row 2 was the hardest normal fight of the Act.

| Strong bot, dmg per fight | A1 r2 | A1 r3 | A1 r4 | A1 r5 | A1 r6 | A1 boss | Act 1 deaths (simple) | Win simple / strong |
|---|---|---|---|---|---|---|---|---|
| Before | 5.5 | 5.3 | 4.9 | 4.7 | 4.5 | 10.2 | 51 | 19.2% / 94.0% |
| Two 7s + a 6/8, rest of pool unchanged | 7.0 | 6.4 | 5.7 | 5.7 | 5.7 | 11.7 | 23 | 32.5% / 91.2% |
| Two 7s, rest 6/8 half/none | 5.8 | 5.5 | 5.9 | 5.5 | 5.8 | 11.5 | 25 | 30.2% / 93.0% |
| **Two 7s, rest 2–5 (shipped)** | **5.2** | **4.9** | **6.1** | **5.3** | **5.5** | **11.4** | **19** | **29.8% / 90.5%** |

- A 7 hits for 2 and a 2–5 for 1, so extra 7s alone made the warm-up *hurt more*. Pairing them with low ranks is what makes rows 1–3 the easy step.
- Act 1 deaths dropped from 51 to 19 (simple bot), so the player gets further before the wall.
- **Open:** the simple bot (29.8%) is now above its 10–20% band. Act 2 (strong bot ≈ 3.3–4.4 dmg per fight, 3 attempts) is still easier than late Act 1, and within Acts 2–3 fights still ease off row by row. Follow-up KAN-083 adds an in-Act climb for Acts 2–3 and retunes the totals.

## Run funnel (KAN-083)

The owner's target: about **10% of simulated runs reach the end**, most clear Act 1, and fewer get through each later Act. The simulator now prints a `funnel:` line (the share of runs that cleared each Act).

**Sweep (simple bot, 400 runs, seed 1, on top of the KAN-082 ladder):**

| Variant | Cleared Act 1 → Act 2 → win |
|---|---|
| Before | 95.2% → 84.2% → 29.8% |
| Act 2 later rows weighted to 9/10/J | 95.2% → 81.2% → 32.0% |
| Act 2 all rows weighted to 9/10/J | 95.2% → 80.0% → 29.2% |
| Act 2 lineup 5 | 95.2% → 49.5% → 20.5% |
| … + Act 3 rows weighted to J–A | 95.2% → 49.5% → 18.2% |
| … + Joker catch health 5 | 95.2% → 49.5% → 16.2% |
| King catch health 4 (Act 1) | 93.0% → 49.8% → 18.8% |
| **Act 2 lineup 5, Act 3 lineup 6 (shipped)** | **95.2% → 57.4% → 8.2%** |

Rank weights barely move the funnel. Lineup size (Monsters hitting you each turn) is the lever, as it was in KAN-023.

**Shipped defaults, 1000 runs × seeds 1–3:**

| Bot | Cleared Act 1 | Cleared Act 2 | Win |
|---|---|---|---|
| Simple | 95.0% | 56.0% | **9.3%** (8.2 / 9.8 / 10.0) |
| Strong | 98.9% | 92.5% | 74.8% |

Simple-bot damage per normal fight now steps up by Act: Act 1 ≈ 3–6.6, Act 2 ≈ 9–11, Act 3 ≈ 13–21. Act 2 is no longer gentler than Act 1.
- **Still open:** within Acts 2 and 3, fights still ease off a little by row (the player grows faster than the decks). The strong bot (~75%) is well above the "~50%" soft reference. Challenge levels (§14.4, KAN-073) are where strong players get their difficulty.

## Early fights for a 2-dice player (KAN-084)

**Owner playtest:** the 2–5 warm-up from KAN-082 was too hard. Low cards are a 33% catch with one die but only 17–28% with two, and the owner plays for 7s with two dice. The owner only got through the second fight. The early fights should be full of 7s and 6/8s.

6, 7 and 8 each hit for 2, so a deck of them alone made the warm-up *hurt more*. Sweep (simple bot, which always rolls two dice; 1000 runs; damage per fight in Act 1 rows 2–3):

| Warm-up (rows 1–3) | Row 2–3 dmg | Cleared Act 1 → Act 2 → win |
|---|---|---|
| Two 7s, rest 2–5 (KAN-082) | 5.6 / 5.7 | 96.2% → 57.4% → 8.2% |
| Two 7s + two 6/8, rest 6–8 | 8.2 / 7.7 | 91.7% → 50.3% → 7.5% |
| … + lineup 3 | 3.8 / 3.7 | 98.3% → 53.9% → 7.6% |
| **… + 3 catch attempts (shipped)** | **3.2 / 2.8** | **98.0% → 52.8% → 8.6%** |
| … + lineup 3 and 3 attempts | 0.9 / 0.8 | 99.0% → 53.4% → 8.6% (too easy) |

**Shipped (with the new first fight), 1000 runs × seeds 1–3:**

| Bot | Cleared Act 1 | Cleared Act 2 | Win |
|---|---|---|---|
| Simple | 98.3% | 59.6% | 12.1% |
| Strong | 99.3% | 91.9% | 74.5% |

Act 1 now climbs: about 0.5 damage in the first fight, 3.5 in rows 2–3, then about 7 from row 4. In 50 full playthroughs through the real screens, the simple bot cleared Act 1 in 48 runs, Act 2 in 32, and won 6 (12%), with no script errors and every save replaying exactly.

## Shift both ways + sure-catch glow (KAN-085)

**Owner request:** the game felt too hard. The owner's saved run (seed 658780) missed at least 8 sure catches that a Fix card in hand would have made; the bots never miss those. Two changes:
- **Shift:** a 2–6 card may also move a die up or down by its rank (the die stays 1–6). With one random 2–6 card in hand this lifts a catch from 60% → 77–80% (low targets, 1 die) and 78% → 87% (7, 2 dice).
- **Glow:** a card that makes a sure catch glows and offers a one-click "CATCH" option. A player who follows it now sees every sure catch the simple bot sees.

Shift alone pushed the simple bot to ~18% wins. To keep the early game easier (the owner's complaint) and the end rare, only Act 3 was made harder: **normal Act 3 fights have 8 Monsters (was 7)**. Joker catch health 5, or Act 3 weighted toward J–A, each gave ~14%; a 9-Monster deck gave ~9%.

**Shipped, 1000 runs × seeds 1–3:**

| Bot | Cleared Act 1 | Cleared Act 2 | Win |
|---|---|---|---|
| Simple | 99.5% (was 98.3%) | 68.0% (was 59.6%) | 12.3% (11.0 / 11.9 / 14.0) |
| Strong | 99.5% | 93.3% | 73.0% |

50 full playthroughs through the real screens (seeds 7000–7049): simple 49 / 33 / **12 won**, strong 50 / 46 / 37 won. No script errors; every save replays exactly. The 50-run sample sits above the 1000-run average (24% vs ~12%), which is within chance for that seed range.

## Solo bosses that strike back, fewer Act 2 tens, companion ratings (KAN-087)

**Owner requests:** bosses should hurt ("take 4 HP per miss or catch") and be a 1-on-1 fight (the owner beat a boss by ignoring its minions); Act 2 had too many 10s (10 and J are both 10: 1 in 4 Act 2 Monsters, a 22% catch with two dice); companion offers should say which are better.

**Boss strike, first version:** 4 damage on *every* attempt while the boss stood, minions included. The simple bot always aims at the boss and was fine, but the strong bot clears minions first (as people do) and fell to 23% clearing Act 1 (26 damage per Act 1 boss). Changed to "the boss strikes back when you try to catch it": only attempts at the boss cost 4, and the winning catch costs nothing.

**Sweep (simple / strong, 1000 / 200 runs, seed 1):**

| Variant | Simple: Act 1 → Act 2 → win | Strong win |
|---|---|---|
| Strike 4 with minions (all attempts) | 94.5% → 59.8% → 7.5% | 4% (Act 1 clear 23%) |
| Strike 4 at the boss only, with minions | 94.5% → 59.8% → 7.5% | 52% |
| Solo bosses, strike 4 | 98.8% → 64.2% → 12.2% | 71% |
| … + Act 2 10/J half weight, Act 3 deck 7 | 98.8% → 71.5% → 19.0% | 78.5% |
| … + Act 2 10/J half weight, Act 3 deck 8 | 98.8% → 71.5% → 10.5% | 72.5% |
| **… + Act 2 10/J quarter weight (owner: "make it 69")** | see below | |

**Shipped, 1000 runs × seeds 1–3:**

| Bot | Cleared Act 1 | Cleared Act 2 | Win |
|---|---|---|---|
| Simple | 98.7% | 76.7% | **11.0%** (10.3 / 10.9 / 11.9) |
| Strong | 99.9% | 96.2% | 72.1% |

Boss damage per fight (simple): Act 1 10.7, Act 2 9.2, Act 3 17.5. 50 full playthroughs through the real screens: simple 49 / 40 / 6 won, strong 50 / 49 / 36. No script errors; every save replays.

**Companion ratings.** One companion from the start (1 slot, simple bot, 2000 runs each) against no companion (1.4% wins):

| Family | 2–6 | 7–10 | J–A |
|---|---|---|---|
| ♠ Prowler | 5.7% Good Value | 6.8% Good Value | 9.2% **Rare** |
| ♣ Shellback | 2.9% Common | 4.5% Good Value | 7.7% **Rare** |
| ♥ Bloomslime | 2.2% Common | 2.9% Common | 3.1% Common |
| ♦ Gemling | 1.4% Common | 1.4% Common | 1.4% Common |

Under +2 points over no companion = Common, +2 to +6 = Good Value, over +6 = Rare. Gemling's gold only pays off in shops, which the simple bot never visits, so its Common rating may undersell it for a player who shops.

## Act 3 landing zone (KAN-091)

**Owner request:** about 20% wins first, then "let's go with A+B right now to make me finish runs. I like it at almost 35%".

Runs were dying in Act 3: 77% cleared Act 2, but only about 1 in 7 of those won. One change at a time (simple bot, 1000 runs × 2 seeds; today 10.6%):

| Change | Win |
|---|---|
| A: 4 catch attempts in Act 3 rows 1–4 | 21.5% |
| B: lineup 5 (not 6) in Act 3 rows 1–4 | 21.0% |
| Act 3 deck 7 + max health 33 | 20.3% |
| Act 3 deck 7 + rest heals 40% | 18.5% |
| 4 attempts in all of Act 3 / lineup 5 in all of Act 3 | 31% / 28% |
| Act 3 deck 7 / max health 35 | 16.4% / 15.4% |
| More 7s in Act 3, rests 40%, boss strike 3, Joker strike 3 | 11–12.5% |
| **A+B, rows 1–4 (shipped)** | **34.4%** |
| A+B rows 1–2 / row 1 only | 19.5% / 15.1% |

**Shipped (1000 runs × seeds 1–3):**

| Bot | Cleared Act 1 | Cleared Act 2 | Win |
|---|---|---|---|
| Simple | 98.7% | 76.7% | **34.4%** (34.1 / 34.2 / 35.0) |
| Strong | 99.9% | 96.2% | 89.8% |

Act 3 damage per fight (simple): landing rows 1–4 about 7, rows 5–7 about 16–18, Joker 18.6. 50 full playthroughs through the real screens: simple 49 / 40 / 18 won, strong 50 / 49 / 47. No script errors; every save replays. To get back to about 20%, shrink the landing zone to rows 1–2 (`acts[2].stages[0].rows`).


## Lucky Coin coin flip (KAN-102)

The old Lucky Coin made a one-die 5 a Critical: one die became as good as or better than two against every target, and Ace odds doubled. Measured with the relic given at the start (250 runs, seed 7):

| Strong bot | Win | Reached Act 3 | Coin Criticals per run |
|---|---|---|---|
| No relic | 89.6% | 95.6% | – |
| Old coin (5 = Critical) | 92.4% | 97.2% | ~59 |
| New coin (5 = coin flip, 50% heads) | 86.4% | 90.4% | ~0.9 |

The simple bot never triggered the old coin either, so its numbers say nothing about it. With the flip, one die on a 6+ target is 25% (was 33%; plain 17%), so the strong bot goes back to rolling two dice for most targets. The new coin sits within noise of no relic for that bot: it now helps mostly against Aces and face cards. To strengthen it, raise `catch.coin_flip_heads_chance`.

## Relic odds by Act (KAN-103)

Guidelines and the experiments behind them: `docs/RELIC_GUIDELINES.md`. Measured with `tools/relic_report.py` (200 ordinary runs, strong bot):

| | Win | Relics held entering Act 2 / Act 3 / final boss |
|---|---|---|
| Before (equal odds) | 89% | 1.5 / 4.6 / about 7 |
| KAN-103 (odds by Act) | 80% | 1.55 / 4.54 / 6.63 |

Rares now arrive later, but by the final boss a run still holds 6.6 of the 8 relics, so any given pair is held in 60–75% of runs. Fixing that needs a bigger pool (KAN-105) and fewer relics per run (KAN-106).

## Boss relic pick (KAN-104)
200 ordinary runs, strong bot: win 91.5% (80% before). Taking the best of 3 makes runs stronger. Relics held: 1.55 / 4.74 / 6.89 entering Act 2 / Act 3 / the final boss. KAN-106 rebalances.

## New relics (KAN-105)
18 relics, same-kind tags. The strong bot now values relics by their measured gain and skips weak trade-offs in shops (`Bots.RELIC_VALUE`, `RELIC_BUY_MIN`); buying everything dropped it to 52%.

Each relic alone from the start (100 runs, strong bot, baseline 52% with the old buy-everything bot): Steady Hand +38, Leech Fang +38, Iron Hide +32, Spiked Collar +30, Deep Pockets +28, Thick Shell +28, Bandage Roll +27, Hourglass +25, Loaded Die +20, Tortoise Charm +20, Copper Tooth +18, Glass Charm +17, Merchant's Token +17, Whetstone +14, Trophy Case +10, Lucky Coin +8, Heavy Satchel +5, Near Miss −7.

200 ordinary runs: win 73.5%; relics 1.54 / 4.66 / 7.04 entering Act 2 / Act 3 / the final boss. The most common pair at the final boss is held by 38.5% of runs (84% before). KAN-106 tunes the outliers.

## Relic balance pass (KAN-106)
Goal: no relic combination that nearly guarantees a win (95%+ when held from the start) should turn up in more than 20% of runs, with the strong bot at 75–85% wins.

Steps (strong bot, small cycles; tools: `tools/relic_sim.gd`, `tools/relic_report.py`):
1. All 146 legal pairs at 60 runs: 31 pairs at 95%+. Five relics were far over budget alone (Steady Hand +30, Deep Pockets +27, Thick Shell +25, Hourglass +23, Iron Hide / Leech Fang +22).
2. Cutting relic supply instead (Elite 50%, less treasure, 1 shop relic) still left 33% / 43% of runs holding a 95% pair entering Act 3 / at the final boss, and dropped wins to 55–64%. Rejected.
3. Weakened the outliers: Steady Hand from turn 2; Deep Pockets −10 max health; Thick Shell 1 Block (uncommon); Hourglass +1; Iron Hide +6; Leech Fang 1 per 2 catches; Spiked Collar 3 Block; Bandage Roll 2 (uncommon); Tortoise Charm +4; Glass Charm −12 max health; Near Miss −1 first-turn attempt (and no +1 damage); Heavy Satchel −12 max health instead of +1 damage (that version was a trap, −10).
4. Weaker relics dropped ordinary runs to 48%; max health 30 → 44 brought them back (78%).
5. At 44 health, 27 pairs read 95%+ at 60 runs; reruns to 200 confirmed only Steady Hand + Thick Shell and Steady Hand + Deep Pockets (97%), then Steady Hand + Heavy Satchel (95.5%). Steady Hand now also carries the hand and block tags, so it is never offered with those relics.

Result: highest confirmed pair 93.5%; **0% of runs can hold a 95%+ pair**. Ordinary runs 78.0% (600 runs), simple bot 25.5% (200). Every relic and pair: `docs/RELIC_COMBOS.md`.

## KAN-107: strong pairs rarer? (tried max health 36, kept 44)
Owner goal: a pair that nearly guarantees a clear should turn up in about 20% of runs. At 44 the strong bot wins 78% with no help, so most pairs reach 90%+ *for it* and 96% of runs hold one entering Act 3.

Tried max health 36 (about 15,800 runs: every pair at 60–100 runs, 600 ordinary runs, singles):
- Strong bot 52% wins, simple bot 11%. No pair reached 90% (highest 89%, Leech Fang + Hourglass).
- Pairs winning 85%+ were held by 12% of runs entering Act 3 (20% at the final boss); 80%+ by 18% (24%).

| Max health | Strong bot wins | Dies in Act 2 | Simple bot wins | Dies in Act 2 |
|---|---|---|---|---|
| 36 | 52% | 6% | 11% | 25% |
| 40 | 65–75% | 3% | 18.5% | 19% |
| 42 | 77.5% | 2% | 22% | 18% |
| 44 | 78% | 1% | 25.5% | 11.5% |

Playtest at 36: the owner lost three runs in a row in Act 2 (0 Elites beaten, 2–3 relics). The 50/50 target is for a person, and the strong bot plays the odds perfectly, so **max health stays 44**. The recap (`docs/RELIC_COMBOS.md`) is the 44 data. If the game should get harder later, tune it on playtests (people) and check pairs by their lift over the no-relic baseline, not the raw percentage.

Also in KAN-107 (playtest fixes): relic rarity colours, the reward screen's Continue button (card and companion in either order), and the Lucky Coin's FLIP COIN! button.

### KAN-107 playtest: Regenerate capped at 1 per turn
The owner kept losing health in an Act 2 Elite: three ♥ (regenerate) Monsters returned three catches every turn. Now at most `traits.regenerate_per_turn` (1) Monster returns per turn. `./simulate.sh 200 <bot> 1` (800 runs), per-fight-type table added to the simulator:

| | Strong bot, before → after | Simple bot, before → after |
|---|---|---|
| Run wins | 77.5% → 84.0% | 32.0% → 38.5% |
| Act 2 Elite: died in it | 1.1% → 0.5% | 7.5% → 3.3% |
| Act 2 Elite: damage / turns / regenerations | 7.6 / 3.7 / 1.0 → 7.7 / 3.6 / 0.8 | 13.6 / 4.4 / 2.1 → 12.5 / 4.3 / 1.7 |
| Act 3 Elite: died in it | 3.6% → 1.3% | 19.2% → 11.2% |

Bots catch fast, so they see about 1–2 regenerations per Elite. A person who takes 6+ turns with three ♥ standing saw up to 3 per turn; now at most 1.

### KAN-107 playtest: Bosses that are not pushovers (scenario H)
The owner beat the 3-catch Witch Queen in one turn and found the Joker easy. Target: about 30% of runs die at each of the Act 2 and Act 3 Bosses, and at most ~40% of runs win; Act 1 stays easy. The owner plays close to the strong bot, so it is the yardstick. Nine setups, `./simulate.sh 200 <bot> 21 <overrides>` (3,600 runs):

| Setup | Strong: dies to WQ | Strong: dies to Joker | Strong wins | Simple wins |
|---|---|---|---|---|
| WQ 5 catches, Joker 6 | 8.5% | 45% | 46.5% | 16% |
| A: WQ strike 5; Joker 6 catches, strike 6, hit 6 | 24% | 96% | 3% | 3% |
| B: Joker 5 catches, strike 6, hit 5 | 8.5% | 71% | 24.5% | 11% |
| C: WQ strike 5; Joker 4 catches, strike 7, hit 7 | 24% | 59% | 29% | 13% |
| D: Joker 5 catches, strike 4 +1 a turn | 8.5% | 35% | 55% | 20.5% |
| E: D + Joker seals best card + relic | 8.5% | 33% | 56.5% | 22% |
| F: E + WQ strike 5 | 24% | 31% | 48.5% | 19.5% |
| G: F with a 6-catch Joker | 24% | 63% | 26% | 10% |
| **H: F with the strike +2 a turn (chosen)** | **24%** | **41%** | **41%** | **16.5%** |

The card + relic seal on its own changes little (D vs E): the old single random seal sometimes took a whole suit or the best companion. Act 1 is unchanged (King: 0% deaths).

Relic-pair check on H (strong bot, every pair given at the start, 153 × 10 = 1,530 runs, `tools/relic_sim.gd`, which now records `died_in`): the Witch Queen kills 26.2% of the runs that reach her, the Joker 26.4%; 52.5% win (two relics from the start is stronger than finding them). Per relic, when held from the start: Steady Hand 85% wins, Hourglass 68%, Leech Fang 66%; Glass Charm 32%, Near Miss 39%. No pair makes the Joker harmless except Steady Hand pairs (rare; KAN-107 keeps strong pairs to ~20% of runs).

## KAN-130: Trophy row (§15)
Every non-boss catch fills a row of 3; a full row pays its best hand. Owner goal: something to go for that adds to winning without breaking it open; the hardest combos should add the most, the common ones barely move it. Strong bot, `./simulate.sh 200 strong {1,2} [overrides]`; `hands=0` makes the bot ignore the row. ~4,400 runs in total.

**First payouts** (Flush +5 Block, Straight Flush relic from the next fight), 1,200 runs:

| Setup | Wins |
|---|---|
| No row (`trophies.enabled=false`) | 40.0% |
| Row, bot ignores it (`hands=0`) | 45.3% |
| Row, bot plans its catch order | 49.3% |

Planning the order is worth about 4 points, so the row rewards reading the lineup. Each hand's payout removed in turn (2,000 runs): Flush added ~3.3 points, Three of a Kind ~2.8, Straight Flush ~0.8, Straight ~0.5, Pair ~0. Flush (1 row in 10) paid too much for how often it comes.

**Chosen payouts** (Flush **+3 Block**; the Straight Flush relic **works at once**), 2,000 runs:

| Setup | Wins | What the hand adds |
|---|---|---|
| All hands | **47.5%** | |
| Without Three of a Kind | 43.5% | ~+4 |
| Without Flush | 44.5% | ~+3 |
| Without Straight Flush | 48.8% | not measurable |
| Without Straight | 49.0% | not measurable |

400 runs per setup is about ±3 points, so this is a ranking, not exact values; Straight Flush comes once every ~3 runs, too rarely to show at this size. No hand comes near "nearly guarantees a win". The owner treats the ~40% figure from KAN-107 as a general guide and playtested the row before any further trim (kept as is).

How often each hand comes with a planning bot (7,671 rows): Straight Flush 1.9%, Three of a Kind 1.9%, Flush 10.0%, Straight 15.5%, Pair 27.9%, no hand 42.7%. The rules drawer shows these as "about 1 row in N".

## Card Vault prices (KAN-138)

Measured with `godot4 --headless --path . --script res://tools/vault_sim.gd -- careers=12 max_runs=110 bot=<simple|strong> challenge=<0|top> [buy=focus|cheapest] [vault.prices.ember={"number":160,"face":320} ...]`.
Each career plays runs one after another with a real profile: Trainer perks grow, Challenge unlocks, and leftover gold is banked through `Meta.record_run`. `challenge=top` always plays the highest unlocked level. `buy=focus` finishes one deck before starting the next.

**Leftover gold per run (median / p90 / max):** simple bot at Challenge 0: 697 / 887 / 1,167. Strong bot at Challenge 0: 598 / 843 / 1,052. Climbing Challenge: 369–476 / 658–744 / ~1,060.

| Prices (Frostbite / Ember / Spectral, number–face) | Player | Frostbite done by run | Ember done by | Spectral done by |
|---|---|---|---|---|
| 80–160 / 140–280 / 220–440 (KAN-132 start) | simple, Ch 0 | 9 | 20 | 39 |
| | strong, Ch 0 | 9 | 23 | 45 |
| | simple, climbing | 9 | 24 | 52 |
| | strong, climbing | 10 | 33 | 70 |
| **80–160 / 160–320 / 260–520 (chosen)** | simple, Ch 0 | 9 | 22 | 45 |
| | strong, Ch 0 | 9 | 25 | 51 |
| | simple, climbing | 9 | 27 | 60 |
| | strong, climbing | 10 | 38 | 79 |

- The starting prices made Ember (11–14 runs) and Spectral (19–22) too quick for Challenge-0 players. With the chosen prices they take 13–16 and 23–26 runs.
- No run bought more than 13 cards of 48 (that includes gold saved from earlier runs), so no deck can be finished in one run.
- With `buy=cheapest`, a player spreads purchases across decks. Frostbite then finishes later (run 15–23), but the whole collection takes about the same number of runs, because the total cost is what matters.
- **Challenge bank bonus (owner approved):** players who climb Challenge levels banked 30–45% less gold, because runs are harder and Price Hike raises shop prices. They now get +15% banked per Challenge level (`vault.challenge_bonus`). With it, climbing careers finish Frostbite / Ember / Spectral by run 9 / 22–24 / 46–49 (simple / strong bot), level with Challenge-0 players (45–51). The most cards after one run is now 15 of 48.
- Bots shop freely. A human who skips shops to bank more gold would finish sooner but lose more runs. The playtest (KAN-145) should check this.

## Achievement rarity (KAN-143)

Measured with `godot4 --headless --path . --script res://tools/achievement_sim.gd -- careers=12 max_runs=100 bot=<simple|strong> [challenge=top|0]`. It plays careers like `vault_sim.gd` and prints, for each achievement, how many careers unlocked it by run 10 / 40 / 100, the median run, and how often one run's own facts meet it. It also prints the per-run distribution of each fact, which is what the thresholds were set from.

Tiers are judged per player: **starter** = most simple-bot careers (new players) by run 10. **Middle** = most strong-bot careers (skilled players) by run 40, but not most simple-bot careers by run 10. **Prestige** = not most simple-bot careers by run 40, yet reached by the strong bot.

**What the first pass found (spec §17 starting values):**
- Too easy: 10 exact catches, a rank-7 companion and 5 criticals happen in nearly every run (per-run p50: 37 exact, 45–53 criticals, best companion rank 12–13).
- Trainer Level 10 and all 52 in the Bestiary come within about 5–9 runs, so they can't be prestige.
- Never reached: a boss fight with no damage (bosses always deal at least 8; p50 12), and a win with ≤15 damage (no win took under ~100).

**Changes:** exact catches 50, an Ace companion, 80 criticals, 15 Trophy hands, 9 Relics, 700 gold left in a win, ≤2 health in a win, 2 Straight Flushes in one run, ≤110 damage in a win, and ≤16 damage in the final boss fight (about the best 10% of winning finales). Trainer Level 10 moved to starter for gold. The Bestiary achievement now needs every Monster caught 3 times. Fortress became Thick Shell + Iron Hide, in prestige. The cosmetic rewards were moved so each deck's tier matches.

**Final result:** every achievement is in its tier with both bots, with three known exceptions that come from bot behaviour:
- **Dragon's Hoard and Window Shopper** look "too easy" for the simple bot, because it never shops. For a human, hoarding or skipping shops costs runs.
- **Four Families** is never reached by bots, which keep companions from only 2 families. A human can choose families on purpose. Playtest round 7 (KAN-145) should check it.
