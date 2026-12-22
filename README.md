# Cavaldo

*Formerly Monster's Gambit.* Saves from the old name are copied over automatically the first time Cavaldo starts.

A single-player roguelike deck-builder built in Godot 4: roll dice, bend them with playing cards, and catch Monsters across three Acts.

- Rules: [`GAME_DESIGN.md`](GAME_DESIGN.md)
- Roadmap: [`docs/DEVELOPMENT_ROADMAP.md`](docs/DEVELOPMENT_ROADMAP.md) · Board: [`docs/KANBAN.md`](docs/KANBAN.md) · Status: [`docs/PROGRESS.md`](docs/PROGRESS.md)

## Running
- `./play.sh` opens the title screen; `./play.sh 1234` jumps straight into a run with seed 1234. A run is three Acts: map, fights, rewards, shops, rests, treasure and bosses.
- Runs save automatically after every action (`user://run_save.json`); **Continue** on the title screen picks up exactly where you left off, even mid-roll. `./play.sh continue` resumes straight away. For playtesting, `./play.sh act2` (or `act3`, optionally followed by a seed) starts a fresh, unsaved run at that Act. To try each Trophy hand, see [Trophy hand test fights](#trophy-hand-test-fights). During a run, **Esc** (or the top-right **Menu** button) pauses: Resume, How to Play, Settings, Main Menu (the run stays saved) or Quit. A save is the seed plus the action log, replayed through the deterministic core.
- Finished runs are kept in `user://history.json`: the title screen shows your record (runs, wins, best points, furthest Act) and **Past runs** lists recent results with a button to play any run's seed again.
- `./simulate.sh [runs] [simple|strong]` runs headless bot runs and prints balance stats (see `docs/BALANCE.md`).
- Open the folder in Godot 4.8+ and press Play.
- Tests: `./run_tests.sh` (needs `godot4` on PATH, or set `GODOT=/path/to/godot`). Besides the rule tests, `test_ui_playthrough` has a bot play whole runs by pressing the real buttons and cards on every screen (title → map → fights → rewards/shops/rests/treasure → bosses → summary). Tests use their own save, settings and history files.

Font: Jersey 10 (SIL OFL, see `Assets/fonts/Jersey10-OFL.txt`).

## Trophy hand test fights

Each command opens an unsaved Act 2 fight with two of the hand's cards already in the **Trophy row** (top right) and the third in the lineup. Catch that card and the hand scores. You get 10 catch attempts a turn, and your saved run is not touched.

| Command | In the row | Catch | Result |
|---|---|---|---|
| `./play.sh combo straight_flush` (or `sf`) | 6♥ 7♥ | 8♥ | Straight Flush: random relic, heal to full, +1 catch attempt, +3 Block |
| `./play.sh combo three` | 7♠ 7♥ | 7♦ | Three of a Kind: +3 max Health, heal 3 |
| `./play.sh combo flush` | 4♦ 8♦ | Q♦ | Flush: +3 Block |
| `./play.sh combo straight` | 6♣ 7♦ | 8♠ | Straight: +1 catch attempt this turn |
| `./play.sh combo pair` | 7♠ 7♥ | 9♣ | Pair: +2 gold |
| `./play.sh combo none` | 4♣ 8♦ | Q♠ | a full row with no hand: pays nothing |

- Add `auto` (e.g. `./play.sh combo flush auto`) and the game catches the third card for you.
- `./play.sh combo all` plays every hand in turn, one fight each, and prints a PASS/FAIL line per hand in the terminal, ending with `COMBO TEST: 6/6 passed`.

## How to play

In the game, press **?** (top right) or **How to Play** on the title screen for the illustrated rule cards. Your first fights also show **tips** that walk through a turn and highlight the control to use next; they switch off after two won fights (Settings → Combat tips brings them back).

![Combat tips](docs/images/combat_tips.png)

1. Click a Monster to target it. Its card shows the number you need; hover for odds and traits.
2. Roll 1 or 2 dice. A total equal to the Monster's number catches it; so does a **Critical**
   (a 6 on one die, or doubles). Aces can only be caught with a Critical.
3. Click hand cards to bend the roll: **Fix** a die to the card's rank (2–6, Aces any face), or use the
   suit power: ♠ reroll/nudge, ♣ Block, ♥ heal, ♦ gold. Each card is used once.
4. **CATCH!** resolves the roll. You get 3 catches per turn (2 in Act 1); then **End Turn** and every Monster still in
   the lineup hits you for its ⚔ number (Block absorbs first).
5. Clear the lineup and the encounter deck to win the fight. Health carries over between fights.

![Title](docs/images/title_screen.png)
![Continue](docs/images/title_continue.png)
![Past runs](docs/images/past_runs.png)
![Combat](docs/images/first_playable.png)

## Card Vault and achievements

- **Card Vault:** gold you haven't spent when a run ends, won or lost, goes into the Vault, with +15% per Challenge level. On the title screen, **Vault** opens the Collection screen. There you buy new looks for your cards from three decks:
  - **Frostbite**
  - **Ember** (opens at 12 Frostbite cards)
  - **Spectral** (opens at 12 Ember cards)
- **Choosing looks:** click a card to buy it or switch it on and off, or use **Use whole deck**. Looks never change the rules.
- **Achievements:** the title screen's **Achievements** page lists all 26 with their conditions. They give the Aces and card backs, which can't be bought, plus Vault gold. New ones pop up on the run summary.
- **Balance tools:** `tools/vault_sim.gd` (prices) and `tools/achievement_sim.gd` (rarity). See `docs/BALANCE.md`.
- **Trophy row playtest:** `tools/trophy_playtest.gd` plays full runs through the real combat screen and checks the row after every action. It screenshots every catch and moves each failing run, with a re-run command, to `qa_out/trophy_playtest/bugs/`. Usage is in the file's header.
- **Stress playtest:** `tools/stress_playtest.gd` plays loops of 3 runs per window on a growing profile, through the real screens. It checks Vault purchases and looks, achievements and their rewards, the Trophy row, and layout (text off screen, out of its panel, or overlapping) on every screen. Bugs go to `qa_out/stress/w<k>/bugs/` and layout issues to `issues/`. It also saves and continues (on the map, mid-fight, and on reward/shop/rest screens) and checks the run is unchanged, opens View Deck, Settings and the rules mid-run, and takes shop and rest choices. Pass `until=HH:MM` to stop at a set time.
- **Trailer capture:** `tools/trailer_capture.gd` records tagged 1080p60 gameplay clips from seeded runs (Trophy hands, criticals, bosses, seals, shop, rest…) for the trailers in `docs/TRAILER.md`; `tools/audio/generate_music.py --trailer` renders their music.
- **Monkey playtest:** `tools/monkey_playtest.gd` clicks random buttons, cards and spots and presses random keys at 3× speed, never Quit, Reset or Fullscreen. It prints each action as an `M` line, so a crash or script error shows what came just before it.

## Building

`./export.sh` exports every preset in `export_presets.cfg` whose Godot export templates are installed. Output goes to `build/`, which is gitignored.

| Preset | Output | Template needed |
|---|---|---|
| Windows Desktop | `build/windows/Cavaldo.exe` (single file, data embedded) | `windows_release_x86_64.exe` |
| Linux | `build/linux/Cavaldo.x86_64` | `linux_release.x86_64` |
| Web | `build/web/index.html` (no-threads build, works on any static host) | `web_nothreads_release.zip` |
| macOS | `build/macos/Cavaldo.zip` (universal Intel + Apple Silicon `.app`, ad-hoc signed) | `macos.zip` |

Install templates from the Godot editor (**Editor → Manage Export Templates**), or unpack the official `.tpz` into `~/.local/share/godot/export_templates/<version>.stable/`. `./export.sh windows` builds a single target.

**macOS notes:** the app is ad-hoc signed, not notarized (that needs an Apple Developer account), so macOS will refuse to open it on the first try. Unzip it, then either right-click `Cavaldo.app` → **Open** → **Open**, or run `xattr -dr com.apple.quarantine "Cavaldo.app"`. The template alone can be pulled out of the official `.tpz` without downloading the whole 1.3 GB package (any zip reader with HTTP range support).

All presets exclude `build/` and `reference screenshots/` (reference material, including third-party music, must never ship).
