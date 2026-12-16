# Playtest – 2026-12-14 (Phase 6 bug bash)

An owner-requested playtest of the whole game after Phase 5 was merged.
Every bug found is a task on the board (KAN-038 – KAN-048), and each is fixed in its own PR.

## How it was played

1. **Visual sweep.** A throwaway probe drove the real game into about 40 states and took a windowed screenshot of each:
   - the title, Settings and the rules book;
   - all three Act maps;
   - normal, elite and boss fights in every Act, several turns in;
   - a fight with all eight relics, and the deck view;
   - shop, rest, treasure (gold, relic and rare card), the reward screens and the upgrade dialog;
   - victory and defeat with a 30-card deck;
   - 16:10 and ultrawide windows.
2. **Input playtest.** Real key events (`push_input`) were sent in fights:
   - Space, Enter, E and the arrow keys after clicking buttons;
   - the same keys with the Settings panel or the rules book open.
3. **Card-play flows,** driven through the combat screen's own handlers:
   - an Ace's Fix (any face), then picking the die;
   - Sharpen nudges, then Esc to cancel;
   - the Loaded Die on 2 dice;
   - cursed cards.
4. **Chaos run.** 250 seeded runs of random legal play: random targets, dice, card plays and relic use, plus random shop, rest and reward choices. Invariants were checked after every action:
   - health never above max, gold never negative;
   - the hand never over its size, the lineup never over its size;
   - no cards lost or duplicated;
   - the damage dealt equals the intents shown, and Block is applied correctly;
   - every catch result matches the preview;
   - cursed cards can't be played, and `legal_plays` only offers legal plays;
   - map shape (§8), shop prices and relic duplicates, reward counts, the boss rare pool, the heal to full after a boss, and the treasure gold range.

   **No core rule violations were found.** Every bug below is in the UI, input handling or presentation.
5. **Rules text review.** The rule cards were rendered as plain text and checked against `GAME_DESIGN.md`.

## Bugs found

| ID | Severity | Bug | How to reproduce | Evidence |
|---|---|---|---|---|
| KAN-038 | High | Clicked buttons keep keyboard focus. Space or Enter presses the last-clicked button instead of CATCH!, so the player can **end their turn by accident**. Clicking **?** and then pressing Space reopens the rules, and ←/→ move focus instead of turning rule pages. | Click End Turn. Next turn, press 2 to roll, then Space: the turn ends and the attempt is lost. | Probe: turn 1→2, attempts unchanged. |
| KAN-039 | High | Keyboard shortcuts reach the fight behind open overlays: E ends the turn, and 1/2/Space roll and catch, while Settings or the rules book is open. Settings, Deck and Past runs can't be closed with Esc. | Open Settings mid-fight and press E. | Probe: turn 1→2 behind Settings, 2→3 behind the rules book. |
| KAN-040 | High | The Settings panel is taller than the screen (since the Combat tips row was added). Only about 14 px of Close are visible, so the panel is hard to close and settings are only saved on Close. | Open Settings. | `images/playtest/settings_close_offscreen.png` |
| KAN-041 | Medium | Joker rule break "One-die Criticals need a 6 rolled twice": with a 6 on one die, the preview says **CRITICAL!**, the tip says "That roll catches it!", and the odds show 17%. A confirmation 6 is still needed, so the real chance is about 3%. This breaks §3's requirement that the preview shows whether a catch will succeed. | Joker fight with that rule active; target the Joker and roll one die. | Probe: `odds = 0.167`, preview `success: true`. |
| KAN-042 | Medium | The combat tip box covers the top of the **Loaded Die** button. | Own the Loaded Die with tips on. | `images/playtest/tip_covers_loaded_die.png` |
| KAN-043 | Medium | With a 5-Monster lineup (Act 3), the rightmost Monster's ⚔ damage sits under the **?** / **Settings** buttons. | Any Act 3 fight. | `images/playtest/lineup5_under_buttons.png` |
| KAN-044 | Medium | A window or monitor that isn't 16:9 (16:10, ultrawide, or a resized window) shows bare grey bars where the background should be. | `--resolution 1600x720`, or fullscreen on a 16:10 display. | `images/playtest/grey_bars_wide.png` |
| KAN-045 | Medium | **New Run** (or **Play seed** in Past runs) silently replaces the saved run; one misclick loses it. | Have a saved run and press New Run. | Code review of the title screen and history panel. |
| KAN-046 | Medium | There's no in-run menu. The only way back to the title, or to quit, is closing the window; Esc does nothing on the map, shop, rest or reward screens. | Start a run and try to get back to the title. | Play-through. |
| KAN-047 | Low | After a lethal hit the HUD shows negative health (e.g. "-4 / 30") until the defeat screen. | Take more damage than your remaining health. | `images/playtest/negative_health.png` |
| KAN-048 | Low | Small text and UX issues: (1) the rule card says "2 dice for 6-8", but 2 dice are better for every target from 6 up, including J/Q/K; (2) the same place is called **LOOT** on the map and **TREASURE** on its screen, and "Loot" is also the ♦ card power; (3) pressing Enter in the seed field does nothing, and an empty seed gives no feedback; (4) Mend shows "+N HP" at full health and wastes the card without warning. | Read the rules; open a treasure; type a seed and press Enter; select a ♥ card at full health. | Rules text dump, screenshots. |

## Checked and fine

- Map shape for 750 Acts: 7 rows of 2–4 nodes, 1–2 edges each, no orphans, row 1 Normal, the pre-boss row Rest, no Act 1 Elites, at least one Rest and one Shop per Act.
- Intents always match the damage dealt, including King summons and Joker "+1 damage" and "traits swapped".
- Witch Queen curses are cleared after each fight. Cursed cards show disabled options.
- The Ace and Sharpen-nudge flows and Esc cancel work. The Loaded Die works on 2 dice. Relic tooltips work. The combat log scrolls.
- Boss rewards (rare pool, relic, heal to full), elite relics, shop prices and no relic duplicates, treasure ranges, and the summaries (§11.2 / §11.3).
- The Ace upgrade offers only suit changes. Removal can't empty the deck.

---

# Round 2 – 2026-12-14 (Phase 7)

After Phase 6 merged, the owner said "keep going". With the board empty, a second pass looked at what round 1 couldn't cover.

## How it was played

1. **Pause menu and confirm dialog,** with real key events and button presses:
   - Esc to pause in a fight, then Esc again to cancel a selected card before it pauses;
   - pause → How to Play → Esc, and pause → Settings;
   - Menu with the deck view open;
   - Main Menu → Continue.
2. **Save/continue at every screen.** On real seeded runs, the probe went to the map, a fight, reward, shop and rest, then did pause → Main Menu → Continue and compared `Run.fingerprint()`.
3. **Timing windows.** The end of a fight waits 1.1 s before the next screen. The probe paused, went to the title or quit during that wait, and ended the turn during enemy-turn animations.
4. **Overlays at scale.** Past runs was checked with 30 entries (the maximum). The title record box was checked too.
5. **Balance.** `./simulate.sh 300 simple|strong`.

## Bugs found

| ID | Severity | Bug | How to reproduce | Evidence |
|---|---|---|---|---|
| KAN-049 | Medium | Double-clicking **End Turn**, or pressing E twice quickly, ends two turns: the Monsters attack twice and a whole turn of catches is lost. | The next turn starts instantly and End Turn is enabled again at once. Double-click it. | code: `combat_screen._end_turn` has no lockout |
| KAN-050 | Medium | A fight that ends while an overlay is open switches screens **under** it. The pause menu then sits over the defeat screen, saying the run is saved, and Resume leaves you on DEFEATED. Leaving to the title during the 1.1 s wait also left a decided fight in the save, which is only finished on Continue. If you start a New Run instead, that lost run never reaches Past runs. | End the turn with 1 health and press Esc at once. | `images/playtest/pause_over_defeat.png` |
| KAN-051 | Low | Turning **Combat tips** off (or on) in Settings mid-fight changes nothing until your next action. | In a fight with a tip showing: Menu → Settings → untick Combat tips → Close. The tip is still there. | `images/playtest/tips_off_still_shown.png` |
| KAN-052 | Low | Polish and hygiene, four items. | See each item. | – |

KAN-052 covers:
- **Keep my run closes Past runs.** In Past runs → Play seed → "Keep my run", the panel has already closed.
- **Signal error.** A second `Game` instance (only in tests) logs "node_added already connected".
- **Stray file.** A tracked `placeholder_screen.gd.uid` has no script.
- **Dead code.** `combat_screen._show_overlay` is never called.

## Checked and fine

- Continue resumes the same run (same fingerprint) from the map, a fight, reward, shop and rest.
- Leaving to the title during the victory wait is safe: the closed screen's timer never fires, and Continue finishes the fight to the reward screen.
- Esc order is right:
  - in a fight, the first Esc cancels a selected card and the second pauses;
  - Esc closes the pause menu before a deck view under it;
  - the rules book opened from the pause menu closes alone.
- Pausing during enemy-turn animations and going to the title raises no errors.
- Past runs with 30 entries scrolls inside its panel, with Close always visible.
- Balance is unchanged: simple bot 10.3% (target 10–20%), strong bot 85% (the soft reference noted in `BALANCE.md`).

---

# Round 3 – 2026-12-15 (Phase 8)

After KAN-053 merged and the board was empty again, the owner asked for another playtest, with a board task and a PR for every bug.

## How it was played

1. **Chaos + save replay.** 120 seeded runs (≈45 000 actions) were driven through `Run.apply`:
   - the mix was random legal moves, illegal moves (bad indices, rolling twice, unknown relics) and steps by the simple and strong bots;
   - half the runs had 500 health so they reached Acts 2–3, the bosses and the victory (40 victories).

   At random moments the run was saved, sent through JSON and loaded as a **shadow run**. After every later action the two runs were compared: fingerprint, RNG state, lineup, encounter deck, hand, draw and discard piles, dice, intents, mods, the Joker rule, relic uses, and the reward, shop and treasure stock. The round 1 invariants were checked as well.
2. **UI monkey.** About 32 000 real mouse clicks (`push_input`) on random visible controls, plus random keys (1, 2, Space, E, Esc, arrows, Enter, Tab), on the real game at 1280×720. Save, history and settings files went to a scratch folder. It watched for script errors, broken invariants and screens where nothing could move on.
3. **Edge-state visual sweep** (windowed screenshots):
   - a boss reward with all eight relics and four gold lines;
   - a 4-card hand with all relics;
   - a shop at 99 999 gold and 5 health, and a shop at 0 gold with every relic owned;
   - a 45-card deck view;
   - an Ace at the upgrade dialog;
   - a rest at full health;
   - an Act 3 elite fight with five Monsters;
   - 2 000 health, 123 456 gold and a victory summary with large numbers.
4. **Seed entry.** Negative seeds, `0`, and 17- and 20-digit seeds went through New Run → save → Continue and through Past runs.
5. **Code read** of the tip logic (`Hints`) and the Monster tooltip, compared with the core's catch context.

## Bugs found

| ID | Severity | Bug | How to reproduce | Evidence |
|---|---|---|---|---|
| KAN-054 | Medium | A seed above 2^53 (17+ digits) doesn't survive the JSON save. **Continue silently resumes a different run**: another map and another hand, while the save check still passes. Past runs → Play seed starts the wrong seed. A 20-digit seed also logs an engine error ("Cannot represent … as a 64-bit signed integer"). | Seeded Run `12345678901234567` → enter a fight → Main Menu → Continue: different hand and map. | Probe: hand `2S 4C 3H` vs `4C 6S 5D` after Continue, map differs; seed 12345678901234567 → 12345678901234568. |
| KAN-055 | Low | The combat tip says **"That roll catches it!"** when the hit only breaks an Armored Monster's armor or takes one of a boss's catches. With only cursed cards in hand, or no card that can change the dice, it still says "Click a card in your hand to bend the dice". | Target an Armored ♣ Monster, roll its number. | Probe: `Hints.pick` on a 5♣ with armor intact. Fixed: `images/playtest/tip_armor_fixed.png` |
| KAN-056 | Low | The Monster tooltip always says "Critical (6 on one die / doubles)". It ignores Lucky Coin (a 5 also counts), the Joker's "no doubles", "double six" and "Gift ±1" rule breaks. The "need" text under the same card is right, so the two contradict each other. | Own Lucky Coin and hover any Monster; or hover a Monster under the Joker's no-doubles rule. | Code read: `combat_screen._monster_tooltip` builds fixed text; the probe showed the context faces `[6, 5]` and doubles off. `images/playtest/tooltip_lucky_coin_before.png` → `tooltip_lucky_coin_fixed.png` |

## Checked and fine

- **Save/replay is exact.** No mismatch in any compared field across ≈45 000 actions, including illegal actions, bosses, the King's summons, Witch Queen curses, Joker rule breaks and Act changes. No core invariant broke.
- **UI monkey:** no script errors, no stuck screens, and no state reached behind an overlay.
- **Edge layouts:** all of them render without overlap or clipping. With every relic owned, the shop drops its relic row and boss rewards skip the relic.
- **Curses after a defeat** stay on the deck object (`finish()` only runs on a win). Nothing reads them after the run ends; summary cards don't draw the curse overlay. So this is not a player-facing bug.

# Round 4 – 2026-12-15 (Companions + Bonds)

Focus: the companion team (§13) and Companion Bonds (§13.5): keep, release, train, XP, rank-ups, evolutions and Prowler nudges, through the core and the real UI.

## How it was played

1. **Chaos/replay probe with companion actions.** 780 runs and about 290 000 actions, across four configurations: default; `xp_per_level=1` (constant level-ups, many Aces); 3 slots with `rest_train_ranks=3`; and a smaller counted pass. Random actions included **keep with every slot index** (−1 to the team size, plus junk codes), **train with every slot index**, and **Prowler nudges with every slot, die and delta** (including 0, ±2 and out-of-range values). A JSON save/load shadow run was compared after every action, now including the companions, XP, origins and per-fight companion uses. Bonds invariants:
   - the team never exceeds its slots;
   - the XP and origin arrays match the team;
   - a companion's suit never changes and it never drops below the rank it was caught at;
   - XP stays within `[0, xp_per_level)` and an Ace has 0;
   - only `finish_combat`, `keep` and `rest` change the team or its XP;
   - a newly kept companion starts at 0 XP with its own code as its origin;
   - training raises exactly one companion by exactly `rest_train_ranks` and keeps its XP;
   - every `companion_levels` entry matches the team.
   
   Totals: 2 700 keeps, 560 trains, 4 900 level-ups, 1 100 evolutions, 380 companions reaching Ace, 1 600 companion uses.
2. **Companion-biased UI monkey.** About 77 000 real clicks over ten runs at 1280×720, preferring Keep, Release, TRAIN and Prowler ±1, with high health so runs reached Act 2. Menus and settings were left out.
3. **Edge-state visual sweep** (windowed screenshots):
   - two 10-rank companions with long names in the side panel and the combat team line;
   - two Prowlers with a pending nudge;
   - the full-team release dialog;
   - Keep pressed while the EVOLVED! banner shows;
   - a victory summary with two evolved companions and all relics;
   - the train picker with one Ace.
4. **Progression measurement** (`probe_feel`, 300 runs per bot): how often a reward screen has a "growth moment" (keep, level-up, evolution, relic).

## Bugs found

| ID | Severity | Bug | How to reproduce | Evidence |
|---|---|---|---|---|
| KAN-065 | High | **Rest → UPGRADE leaves an empty screen.** The upgrade applies and the Rest ends (`run.screen` = map), but the node screen only rebuilt itself, so it was blank with no way on except Menu → Main Menu → Continue. Present since KAN-021. | Rest → UPGRADE → pick a card → "+1 rank". | Monkey: "no run action for 400 steps on map / node_screen". `images/playtest/rest_upgrade_blank_before.png` |
| KAN-066 | Medium | **Keeping a companion wipes the LEVEL UP!/EVOLVED! banner** straight away (the refresh freed every child). Players who click Keep quickly never see their companion grow. | Win a fight that levels a companion, then click Keep within 3 s. | `images/playtest/banner_after_keep_before.png` → `banner_after_keep_fixed.png` |

## Checked and fine

- **Save/replay stays exact** with companions: no mismatch in any compared field, and no Bonds invariant broke in any configuration. (The 3-slot/`train_ranks=3` run flags "train not +1" only because the probe expects +1.)
- **Illegal companion actions** (bad slots, unoffered codes, a second keep, a nudge before rolling, a delta of 0 or ±2, a die at 1 or 6) are all refused without changing state, and they replay identically.
- **UI monkey:** no script errors and no stuck screens once KAN-065 was fixed. The UPGRADE path was clicked 9 times afterwards without a hang.
- **Layouts:** long team lines wrap inside the side panel. The two-Prowler pending nudge shows "Click a die for the Prowler". The release dialog, the train picker (Ace shows a disabled "Max") and the summary's Team column all fit.
- **Progression:** a growth moment happens at least every other fight (the median longest dry spell is 1 reward). The first level-up comes at fight 4. The simple bot evolves 1.6 companions per run; the strong bot only 0.55, because it keeps J–A Monsters that are already top tier and they cap at Ace by Act 2. That's a design observation, not a bug.
