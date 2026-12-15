# Development roadmap

Dependency-aware plan. Task IDs are shared with `docs/KANBAN.md`, `docs/PROGRESS.md` and `docs/backlog.json`.
Spec references (`§`) point to `GAME_DESIGN.md`.

## Architecture
- **Engine:** Godot 4.8, GDScript, GL Compatibility renderer, 1280×720 pixel-art (nearest filtering).
- **`scripts/core/`** – pure rules. Only `RefCounted`/`Object` + built-in types; never `Node`, scenes, or UI.
  Deterministic: `(state, action) → state + events`, all randomness from one seeded `Rng` (§12.1, §12.2).
- **`data/`** – every tunable `[T]` number as JSON (§12.3).
- **`scripts/ui/`, `scenes/`** – presentation only; read state, send actions.
- **`tests/`** – dependency-free headless runner (`./run_tests.sh`).
- **`tools/`** – headless simulator & bots (§12.4).

## Phases & tasks

### Phase 0 – Foundation
| ID | Task | Depends on | Spec |
|---|---|---|---|
| KAN-001 | Project structure, docs, Kanban, headless test runner | – | §12 |
| KAN-002 | Seeded RNG | KAN-001 | §12.2 |
| KAN-003 | Config loader + `data/balance.json` | KAN-001 | §12.3 |

### Phase 1 – Core rules
| ID | Task | Depends on | Spec |
|---|---|---|---|
| KAN-004 | Card model & value tables | KAN-003 | §2.1, §2.2 |
| KAN-005 | Dice & catch resolution + odds enumeration tests | KAN-004 | §3.1, §3.2 |
| KAN-006 | Player deck piles (draw / discard / reshuffle) | KAN-002, KAN-004 | §3 step 2, §2.4 |
| KAN-007 | Card play: Fix & suit powers | KAN-005, KAN-006 | §2.3 |
| KAN-008 | Monster model, traits & intents | KAN-004 | §4 |
| KAN-009 | Combat state machine | KAN-007, KAN-008 | §3, §7 |
| KAN-010 | Encounter generation (normal / elite) | KAN-008, KAN-002 | §5.1, §5.3 |

### Phase 1b – First playable (owner request, 2026-12-14)
| ID | Task | Depends on | Spec |
|---|---|---|---|
| KAN-030 | Playable Act 1 combat screen using real rules and generated art | KAN-009, KAN-010 | §3 |

Built before Phase 2 so the core loop can be play-tested early; KAN-018/019 later grow it into the full UI.

### Phase 2 – Run structure
| ID | Task | Depends on | Spec |
|---|---|---|---|
| KAN-011 | Relic system & 8 relics | KAN-009 | §10 |
| KAN-012 | Bosses (King of Beasts, Witch Queen, Joker) | KAN-009, KAN-010 | §9 |
| KAN-013 | Rewards & card draft | KAN-009 | §5.2, §6.1, §6.2 |
| KAN-014 | Map generation | KAN-002, KAN-003 | §8 |
| KAN-015 | Shop, Rest, Treasure nodes & card upgrades | KAN-011, KAN-013 | §6.3–§6.6 |
| KAN-016 | Run lifecycle, act progression, summaries | KAN-012, KAN-014, KAN-015 | §11 |
| KAN-017 | Headless simulator + simple & strong bots | KAN-016 | §12.4, §12.5 |

### Phase 3 – Playable game
| ID | Task | Depends on | Spec |
|---|---|---|---|
| KAN-018 | UI foundation: theme, font, asset registry, scene flow | KAN-016 | §12.1 |
| KAN-019 | Combat screen | KAN-018 | §3 |
| KAN-020 | Map screen | KAN-018 | §8 |
| KAN-021 | Reward / Shop / Rest / Treasure screens | KAN-018 | §5.2, §6 |
| KAN-022 | Title, victory & defeat screens | KAN-018 | §11 |

### Phase 4 – Polish & balance
| ID | Task | Depends on | Spec |
|---|---|---|---|
| KAN-023 | Balance tuning against §12.5 targets | KAN-017 | §12.5 |
| KAN-024 | Juice: dice roll animation, feedback, tooltips | KAN-019 | – |
| KAN-025 | Audio hooks & settings | KAN-018 | – |
| KAN-026 | Export presets (Windows / Linux / Web) | KAN-022 | – |
| KAN-031 | Animated shader background + game-feel polish | KAN-030, KAN-024 | – |

**KAN-031 direction (owner request):** the owner's reference screenshots (`reference screenshots/`,
local only) set the *feel*: a slowly swirling, animated painted background behind the table, cards that
tilt and wobble, lift on hover and pop when scored, punchy number pops, subtle screen shake and a
CRT/pixel post-process. Built as our own shaders in the game's palette (shifting per Act: Wilderness
greens, Cursed Forest purples, Monster Realm reds), not a copy of another game's assets or layout.

### Phase 5 – Quality of life (after all spec work merged, 2026-12-14)
No rule changes; these make the finished game nicer to come back to.

| ID | Task | Depends on | Spec |
|---|---|---|---|
| KAN-034 | Save & continue a run: the Run records its actions, and a save is seed + action log, replayed on load | – | §11, §12.2 |
| KAN-035 | First-run hints in combat (dismissable, remembered in settings) | KAN-034 | – |
| KAN-036 | Run history & best results on the title screen | KAN-035 | §11.2, §11.3 |
| KAN-037 | UI-driven full-run playthrough test (bot clicks the real screens) | KAN-036 | §12.4 |

### Phase 6 – Playtest bug bash (owner request, 2026-12-14)
Found in a full playtest; method, repro steps and evidence are in `docs/PLAYTEST.md`. No rule changes.

| ID | Severity | Bug |
|---|---|---|
| KAN-038 | High | Clicked buttons keep keyboard focus – Space ends the turn instead of catching |
| KAN-039 | High | Shortcuts act on the fight behind open overlays; overlays ignore Esc |
| KAN-040 | High | Settings panel Close button pushed off-screen |
| KAN-041 | Medium | Joker "two 6s" rule – preview, odds and tip overstate the catch |
| KAN-042 | Medium | Combat tip box covers the Loaded Die button |
| KAN-043 | Medium | 5-Monster lineup sits under the ? / Settings buttons |
| KAN-044 | Medium | Non-16:9 windows and fullscreen show grey bars |
| KAN-045 | Medium | New Run / Play seed silently overwrite a saved run |
| KAN-046 | Medium | No in-run menu to return to the title |
| KAN-047 | Low | Health shows negative after a lethal hit |
| KAN-048 | Low | Text & small UX fixes |

### Phase 7 – Playtest round 2 (owner request "keep going", 2026-12-14)
A second pass after Phase 6 merged, aimed at what round 1 couldn't cover: the new pause menu and confirm dialog, save/continue at every screen, timing windows around the end of a fight, and balance. Details are in `docs/PLAYTEST.md` (Round 2). No rule changes.

| ID | Severity | Bug |
|---|---|---|
| KAN-049 | Medium | Double-clicking End Turn (or E twice) ends two turns |
| KAN-050 | Medium | A fight that ends behind the pause menu switches screens under it |
| KAN-051 | Low | Combat tips setting has no effect mid-fight until the next action |
| KAN-052 | Low | Small polish & hygiene |

## Branch / PR strategy
Each task gets `feature/KAN-xxx-slug`, branched from the previous task's branch while earlier PRs are
still open, and **every PR targets `main`**. Until earlier PRs merge, a PR's diff also shows their
commits; merge PRs in task order and the diff shrinks to just that task.
