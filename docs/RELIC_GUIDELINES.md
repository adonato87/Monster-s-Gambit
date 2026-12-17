# Relic balance guidelines (2026-12-17)

Written from the relic experiments (local branch `experiment/relic-limits`, not merged), then put into the game by KAN-103 to KAN-106.
All numbers: strong bot, ordinary runs (relics found during play), 500 runs per variant, seeds 31–35.
Tools: `tools/relic_sim.gd` and `tools/relic_report.py` (small cycles).

## The problem
- 8 relics in the pool, about 7 found per run. By the end a run owns almost everything, so a "combo" is a certainty, not luck.
- Drops ignore rarity (rarity only sets the shop price), so rares turn up as often as commons.
- Result today: 61% of runs hold a top pair (Deep Pockets + Steady Hand, Iron Hide + Steady Hand or Deep Pockets + Thick Shell) **before Act 3**, and 81% hold a rare.

## What was tried
| Variant | Win | Top pair by Act 3 | Rare by Act 3 | Win with / without a rare by Act 3 | Verdict |
|---|---|---|---|---|---|
| Current | 89% | 61% | 81% | 96 / 82 | combos almost certain |
| 1 relic slot | 35% | 0% | 74% | 35 / 43 | far too hard, nothing to collect |
| 2 relic slots | 67% | 48% | 77% | 74 / 61 | harder and combos still common |
| Odds 6:3:1, Elite relic 50%, less Treasure | 68% | 17% | 28% | 89 / 70 | right idea, too hard |
| Odds 4:2:1 | 83% | 36% | 49% | 98 / 79 | too mild |
| Odds 6:3:1 | 82% | 26% | 40% | 97 / 80 | good |
| Odds 6:3:1, Elite 75%, Treasure 20 | 72% | 21% | 33% | 91 / 72 | a bit hard |
| **By Act: Act 1 commons only, Act 2 6:3:1, Act 3 3:3:2** | **80%** | **24%** | **34%** | **97 / 82** | **recommended** |
| Same + Thick Shell made uncommon | 73% | 23% | 40% | 93 / 77 | costs difficulty, no gain |
| Same + Elite 75%, Treasure 20 | 59% | 15% | 31% | 88 / 64 | too hard |

Recommended change: **rarity decides how often a relic drops, and rare relics unlock in Act 2.** Combos by Act 3 fall from 61% to 24%. Overall difficulty only moves from 89% to 80%. A lucky rare still matters (+15 points), and the run has a shape: commons in Act 1, the big finds later.

The flat 6:3:1 odds are statistically just as good, but they give no "rares come later" feeling.

## Guidelines
1. **Set targets and keep to them** (strong bot, ordinary runs):
   - win 75–85% (simple bot 20–35%)
   - top-pair odds by Act 3 at most 25%
   - a lucky rare by Act 3 worth +10 to +20 points of win rate, not more
   - about 1–2 relics by Act 2, 3–5 by Act 3
2. **Rarity means drop rate, not just price.** Every relic source (Elite, Boss, Treasure, Shop) draws with the rarity odds.
3. **Gate power by Act.** Act 1 gives commons, Act 2 opens uncommons and rares, and Act 3 is the richest. Progression comes from when you can find things, not only from how many you have.
4. **Grow the pool before adding drops.** With 8 relics and about 7 found, every run ends the same. Aim for a pool of at least 2–3× the relics found per run (16–24 relics), so each run sees a different subset. Add side-grades and trade-offs (for example "+1 catch attempt, −1 hand size") rather than more pure upgrades.
5. **Give every relic a power budget.** Test each new relic alone from the start of a run (300 runs, strong bot). The baseline is about 80%; a common should add up to about +8, an uncommon up to about +12, a rare up to about +18. Today's eight relics all land at +12 to +18. With 100 runs they can't be told apart (±4–8), which is why 300 runs are needed.
6. **Watch stacking on the same resource.** The top pairs all stack catch attempts, hand size or survivability. Either give such relics diminishing returns, or don't offer a second one of the same kind while one is held.
7. **Turn luck into choices at the big moments.** Let Boss rewards be "pick 1 of 3 relics". Players feel in control while still depending on the draw.
8. **Don't use slot limits to fix frequency.** One or two slots make the game much harder and still don't stop the best pair. Fix the drop odds instead.
9. **Testing budget.** Ask one question per batch, state the total runs before starting, and keep it to 500 runs per variant and 3,000 per batch. Retest the whole table after any relic or odds change.

## Suggested next steps (board tasks if approved)
1. Rarity-weighted relic odds by Act, config values in `data/balance.json` (recommended values above).
2. Boss reward: pick 1 of 3 relics.
3. Design 8–12 new relics (mostly common side-grades), each checked against its power budget.
4. Retest everything after 1–3.

Status: 1 = KAN-103, 2 = KAN-104, 3 = KAN-105, 4 = KAN-106. All done (2026-12-17).

## Where it ended (KAN-106)
- Strong bot 78% wins on ordinary runs (simple bot 25.5%); max health 44.
- No pair of relics wins 95%+ even when held from the start (highest 93.5%); single relics add at most about +9.
- The game-breaking pairs found on the way all ran through Steady Hand; it now never comes with hand or block relics.
- Lesson for new relics: with the strong bot near 80%, "95% when held" is only +15, so budgets are tight. Test every new relic alone (100 runs) and in pairs with the top relics (200 runs) before shipping, and record it in `docs/RELIC_COMBOS.md` (`python3 tools/relic_report.py recap ...`).
