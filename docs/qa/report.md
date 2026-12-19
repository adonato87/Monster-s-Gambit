# Visual QA pass: report

Date: 2026-12-18. Build: `main` at 3f3a6ce (after KAN-124). Harness: `qa/` (this branch).

## What ran

| | |
|---|---|
| Runs | **1,000** seeded runs (seeds 1–1000), plus a 50-run pilot at 1280x720 |
| Steps | 253,577 captured states; **180,391 unique** after dedupe (layout signature + perceptual hash) |
| Resolutions | 1280x720 (167 runs), 1920x1080 (167), 2560x1440 (167), 1366x768 (167), 1280x800 16:10 (166), 2560x1080 ultrawide (166) |
| VFX toggles | all on (336), all off (334), random subset per run (330) |
| Run modes | random legal input (409); random input with the strong bot finishing fights (294); started at a debug jump such as Act 2/3, Boss, shop, victory or defeat, then random input (193); extreme values (104: 9,999 gold, 999 HP, 99,999 points, every relic, 45-card deck) |
| Reach | 349 runs ended in Act 1, 555 reached Act 2, 96 reached Act 3; 238 reached the end-of-run summary (victory or defeat) |

How it works:
- Each run plays with real mouse and keyboard events on visible, enabled controls, chosen by a `RandomNumberGenerator` seeded from the run seed. Gameplay randomness stays in the run's own `Rng`.
- After each input the harness waits for every tween, dice roll and particle burst to finish (at most 4.5 s), then waits for the frame to be drawn before capturing.
- Every state goes through the layout checks: text clipped, text spilling out of its box, offscreen, text over text, a box drawn over text, 1–3 px misalignment, zero-size or invisible clickables, and buttons hidden under something that lets the click through.

To reproduce any state: `godot4 --path . --resolution WxH --fixed-fps 60 -- --qa --qa-seeds=SEED --qa-steps=STEP+1 --qa-vfx=on|off|mixed --qa-keep=all`.

### Screens covered
- **Screens:** title, map, combat (normal, Elite, Boss), reward (normal, Elite, Boss, Boss relic pick), shop, rest, treasure, end-of-run summary (victory and defeat).
- **Overlays:**
  - how to play (rules book), settings, pause menu, deck view, bestiary
  - the companion and card dialogs: upgrade, remove, train, keep or release a companion
  - the reset-progress confirmation
  - tooltips on every screen

## Bugs found

| ID | Problem | Where | Hits (runs) | Status |
|---|---|---|---|---|
| QA-001 | "Not Enough Gold" (and other node-screen messages) drawn under the **?** / **Menu** buttons | shop, rest, treasure, reward; `node_screen.gd` `msg` | 1,808 (225) | **Fixed: [PR #140](https://github.com/adonato87/Monster-s-Gambit/pull/140)** |
| QA-002 | Team note "+2 XP LEVEL UP → 10♦ (evolves next level!)" runs off the right edge, widening the Boss relic row too | reward; `node_screen.gd` `_team_growth` | 438 (26) | **Fixed: [PR #141](https://github.com/adonato87/Monster-s-Gambit/pull/141)** |
| QA-003 | Very crowded rewards are taller than the screen: draft cards and the last companion offer cut off at the bottom | reward | 4 (2) in runs; reproduced up to 44 px with a probe | **Needs your decision** (below) |
| QA-004 | Rules book side preview of "Companions": the text runs past its box into the card's bottom ornament | how-to-play overlay, every screen | 591 (~220) | **Needs your decision** (below) |

Both fixes were verified:
- the repro seed re-run at all 6 resolutions
- every triggering seed re-run at its logged resolution and VFX mode, with 0 hits
- 100 seeded runs on `main` vs the fix branch, with gameplay identical step by step in 100/100 runs and identical end states
- no new layout findings
- the test suite (400 passed)

Details and before/after images are in each PR.

## Needs your decision

### QA-003: crowded reward screens run off the bottom

![Boss reward after the relic pick](QA-003/boss-after-relic-pick-full.png)

![Elite reward, 1366x768, seed 688 step 221](QA-003/elite-full.png)

The reward screen stacks everything in one column:
- the title
- the gold lines (up to 5: points, loot, bonus, relic gold, relic heal)
- the relic, or after a Boss the "heal to full" line
- the card draft beside the companion offer

When every optional block is present at once, the stack is taller than 720:

| Case | Bottom edge | Over by |
|---|---|---|
| Elite + full team + 5 gold/heal lines + 3 companions | y=724 | 4 px |
| Boss after the relic pick, same extras | y=762 | 42 px |
| The same Boss case without a full team | y=747 | 27 px |

The QA runs hit only the Elite case (seed 688 at 1366x768, seed 145). The Boss case needs relics that add gold and heal lines, so the random runs never reached it; it was found with a probe (`Run.finish_combat` with those relics, at 1280x720).

Spacing alone can't recover 42 px without visibly crowding every reward. All of the options change the look or the art size, so I didn't make the call:
1. **Smaller draft cards when the reward is crowded**: the 1.6x cards are the tallest block.
2. **Gold lines in two columns**, or one summary line ("+42 gold, +3 health"). This changes the text layout.
3. **Make the reward body scroll** when it's taller than the screen.
4. **Move the companion offer up** beside the gold lines, where there's empty space. This restructures the screen.

### QA-004: rules book preview card text overflows

![Rules book, right-hand preview card](QA-004/before-full.png)
![Close-up](QA-004/before-closeup.png)

The side cards are the same page drawn at 1.5x instead of the centre's scale. The text's line spacing is `int(-0.6 * k)`, which at k=1.5 truncates -0.9 to 0, so the preview's lines sit further apart than the centre page's. The "Companions" page is 246 px tall in a 235 px box, and its last line ("…each a small boost.") runs into the card's bottom ornament. Only this page is long enough to show it. The centre page is fine.

- **Smallest fix:** `roundi(-0.6 * k)` instead of `int(...)` in `rules_book.gd` `_card()`. The preview then uses -1, matching the centre page's proportions. That's a line-spacing value, which isn't on the allowed list (fonts, sizes, spacing), so I'm asking first.
- **Alternatives:** clip the preview's text box (cuts the last line off), or leave it. It's a dimmed, tilted preview whose text is too small to read.

## Checked and not bugs

- **Title card fan, 1 px apart (666 hits):** the five cards on the title are fanned in an arc on purpose.
- **Map nodes 1–3 px off a column (pilot, ~5,800 hits):** the act map is an organic graph with deliberate offsets. The check skips the map from the full pass on.
- **"LEVEL UP!" panel over the reward (pilot):** a celebration popup that holds for 2.6 s and fades. The pilot caught it mid-fade; the harness now waits for it.
- **Extreme values:** 104 runs with 9,999 gold, 999 HP, 99,999 points, every relic and a 45-card deck produced no findings, and the screenshots look right. The relic list wraps in the side panel, the deck view scrolls, and the numbers fit.
- **Visual review of unflagged states:** contact sheets of random unique states for every screen and overlay, across resolutions, showed nothing else wrong.

## Coverage gaps

- **Run setup panel** (challenge and starter choice): never shown. QA runs start from a blank profile and the panel only appears once something is unlocked.
- **Past runs (history) panel**, **"Start a new run?" confirmation**, and **Continue / Seeded Run / New Run** from the title or summary: excluded on purpose, because they start runs with a seed the harness doesn't control.
- **Fullscreen toggle and Quit:** excluded, since they would change the capture window or end the process.
- **Volume sliders, the seed text box, and keyboard shortcuts other than Esc:** not exercised.
- **Dialogue and card packs:** the game has neither. Treasure and the reward/Boss relic picks are the equivalents, and both were covered.
- **Rare combinations:** the random runs only rarely produce the most crowded screens (QA-003 shows this). Those need targeted probes like the one used here.

## Harness notes

- **Disk:** screenshots are pruned per run. A run keeps only images that show a finding, plus 5 unflagged unique states per screen per process for review. The full pass kept 17,489 images (5.3 GB, git-ignored in `qa_out/`).
- **Dedupe:** near-identical images are merged, so a state that differs only by a small piece of text can be dropped. Use `--qa-keep=all` for evidence runs.
- **Crashes:** 5 of 293 verification processes aborted at start-up when parallel `xvfb-run -a` instances collided; re-running them was clean. No script errors in 1,000 runs.
- **Determinism:** a run replayed alone matches the full pass step by step from "run start". The title screen before it could differ when an earlier run in the same process left state behind; that's fixed (`game.run = null` and overlays closed between runs).
