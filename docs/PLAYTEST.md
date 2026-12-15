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
