# Balance log

Measured with `./simulate.sh <runs> <simple|strong> [seed]` (KAN-017). Targets from GAME_DESIGN.md §12.5.

## Baseline – 2026-12-14 (KAN-017, untuned `data/balance.json`)

| Metric | Simple bot (300 runs) | Strong bot (300 runs) | Target |
|---|---|---|---|
| Win rate | 13.3% | 76.7% | simple 10–20%, strong ~50% |
| Act 1 normal fight – damage taken | 1.06 | 0.45 | ~5–8 |
| Act 1 normal fight – turns | 2.35 | 2.19 | ~4–5 |
| Act 1 boss – damage taken | 3.28 | 4.12 | ~10–15 |
| Runs ending in Act 1 / 2 / 3 | 0 / 112 / 148 | 0 / 16 / 54 | – |

**Reading:** Act 1 is far too easy (nobody dies there; fights end in ~2 turns with ~1 damage), while
Acts 2–3 do the killing. Simple-bot win rate is in range only because Act 3 is hard. The strong bot is
well above the 50% target. Tuning is KAN-023 (candidates: Act 1 deck sizes and lineup, monster damage,
boss catch health, catch attempts per turn, Act 1 first-fight difficulty).
