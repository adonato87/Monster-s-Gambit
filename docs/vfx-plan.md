# VFX plan – visual "juice" (KAN-116 … KAN-124)

Goal: make Cavaldo *feel* better without changing what it is. Every effect is drawn on top of the
existing game, has its own toggle, and changes no rules, state, saves, timing that matters,
randomness, art, colours, fonts, layout or sounds. With every toggle off the game is exactly as before.

References: frames from two genre games' Steam clips, kept **local only** in
`reference screenshots/vfx-refs/` (git-ignored, `.gdignore`). They are studied for motion only, never
loaded or copied. Folder names below refer to that set.

## Architecture
- `res://vfx/vfx.gd` – the `VFX` autoload. It owns a private `RandomNumberGenerator` (the global
  `randf()/randi()` stream is never called; a test greps `vfx/` for it), an overlay `CanvasLayer`
  (layer 50, under the CRT pass) and one child node per effect (`vfx/effects/*.gd`).
- `res://vfx/vfx_settings.gd` – toggles, saved to `user://vfx.cfg`, all default **on**. Tests flip
  them in code without saving.
- Hooks: effects connect to existing signals (`SceneTree.node_added`, `BaseButton.button_down`, …).
  Where no signal exists, one-line emits are added to existing code; each PR lists them.
- Only drawing-only properties are animated (a card's inner art node, `scale`/`pivot_offset`,
  `modulate`, shader parameters, overlay nodes), and they are always restored exactly.
- No `await` in game code; tweens are bound to the node they animate; one-shot nodes free themselves.
- Clips for PRs: `tools/vfx_gif.sh <scenario> <name>` records the real game at a fixed 30 fps
  (`tools/vfx_capture.gd`, scratch save paths) into `docs/media/<name>.gif`.

## Effects (in order of risk, one PR each)
| # | Toggle | Moment in Cavaldo | Reference | Hook | Risk |
|---|---|---|---|---|---|
| KAN-116 | `button_squash` | Pressing any button | dndg_01 f_04 (HIT) | `node_added` → `button_down` | Low |
| KAN-117 | `counter_pop` | Health / Gold / Points numbers change | balatro_03 f_03–f_04 | combat events; side panel | Low |
| KAN-118 | `damage_splatter` | Player takes damage (on top of the existing flash/shake) | dndg_01 f_01–f_04 | combat `damage` event | Low |
| KAN-119 | `boss_shimmer` | Boss cards (combat, title fan, map) | balatro_02 f_01–f_02 | Boss `CardView`s | Low |
| KAN-120 | `logo_bob` | Title logo letters bob with per-letter phase | balatro_01 f_01–f_03 | title screen shown | Low |
| KAN-121 | `treasure_burst` | Treasure opened: shake, confetti burst | balatro_04 f_01–f_04 | treasure screen shown | Med |
| KAN-122 | `reward_flip` | Reward / treasure cards flip in (scale-X) | balatro_03 f_00 | reward screen shown | Med |
| KAN-123 | `monster_fly_in` | Monsters entering the board fly in with overshoot | balatro_03 f_01–f_02, dndg_01 f_08–f_10 | combat `monster_enters` | Med |
| KAN-124 | `boss_intro` | Boss fight starts: table dims, the Boss card zooms in | dndg_01 f_06, f_11 | combat screen shown (boss) | Med |

## Skipped (kept out on purpose: nothing should take away from the experience)
- **Typewriter text** (dndg_02 f_01): the hint line changes on every click in combat; typing it out
  would slow down reading what matters.
- **Dim + zoom on every catch** (dndg_01 f_06): catches happen many times a fight; it would drag. Kept
  only for the once-per-Act Boss intro.
- **Score pop / floating numbers, stamps** (balatro_03 f_03–f_04, dndg_01 f_05): Cavaldo already floats
  "+N pts", "+Gold", "-HP", "Miss", "Armor broken!", "BOARD CLEARED!", "RULE BREAK".
- **Idle sway, hover lift + tilt, deal-in with overshoot**: already in the game (`CardView`, KAN-031/
  `card_motion` setting).
- **Tooltip pop-in**: Godot draws tooltips itself; a pop-in would mean a custom tooltip on every
  control (changing existing code) for little gain.
- **Hover glow on buttons**: buttons already change colour on hover; another glow is noise.
- **Chips sliding** (dndg_01 f_07): no wager in Cavaldo.
- **Glitch/static card** (dndg_01 f_05): no matching moment.
- **Score "on fire" flame** (not in the clips): Cavaldo has no target score.
- **Page flip** (dndg_03): the Rules book and Bestiary are for reading; an animated flip slows that.
