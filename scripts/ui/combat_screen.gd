## First-playable combat screen (KAN-030): a chain of Act 1 fights using the real core rules.
## Presentation only – all rules live in scripts/core (Combat, CardPlay, ...). This script reads
## combat state, sends actions, and animates the returned events.
extends Control

const FAMILY := ["Prowler", "Shellback", "Bloomslime", "Gemling"]
const TRAIT_TEXT := {
	"fierce": "Fierce: +1 damage",
	"armored": "Armored: needs 2 catches",
	"regenerate": "Regenerate: returns your latest catch (one per turn in all)",
	"treasure": "Treasure: gold when caught",
}
const W := 1280
const H := 720
const PLAY_X := 280  # left edge of the play area (right of the stats panel)
const CURSE_COLOR := Color("c7a4ff")  # KAN-109: the curse purple, as the "Cursed!" float text
const OPTIONS_TOP := 548  # KAN-111: card options stay below the dice tray (372 + 168) and End Turn
const BOSS_CAPTION_W := 210.0  # KAN-114: fits between the rule box (ends PLAY_X + 260) and the seal panel (PLAY_X + 530)
const RULE_W := 250  # KAN-107: rule-break box width (as wide as the seal panel)
const LINEUP_RIGHT := 1128  # right edge of the lineup: the global ? / Settings buttons start at 1144

## Set by Game before the node enters the tree.
var game: Node
var run: Run
var cfg: GameConfig
var player: PlayerState
var combat: Combat

# UI state
var selected_card_uid := -1
var pending_play := {}  # play waiting for a die / face choice
var rolling := false

# nodes
var lineup_box: HBoxContainer
var hand_box: HBoxContainer
var dice_box: HBoxContainer
var options_box: GridContainer
var fx_layer: Control
var lbl_hp: Label
var bar_hp: ProgressBar
var lbl_block: Label
var lbl_gold: Label
var lbl_points: Label
var lbl_turn: Label
var lbl_attempts: Label
var lbl_piles: Label
var lbl_relics: RichTextLabel
var btn_relic: Button
## §13 companions: team line in the stats panel and the Prowler's free nudge buttons.
var lbl_team: Label
var nudge_box: HBoxContainer
var btn_nudge_down: Button
var btn_nudge_up: Button
var lbl_fight: Label
var lbl_target: Label
var lbl_preview: Label
var lbl_hint: Label
var lbl_rule: Label
var rule_panel: PanelContainer  # KAN-107: the Joker's rule break, left of the boss card
var log_box: RichTextLabel
var btn_roll1: Button
var btn_roll2: Button
var btn_catch: Button
var btn_end: Button
## First-run tips (KAN-035): a tip box in the free bottom-right corner and a pulsing frame around the
## control it talks about.
var hint_panel: PanelContainer
var lbl_tip: Label
var hint_frame: Panel
var hint := {}
var _hint_t := 0.0
var dice_views: Array[TextureRect] = []
## §15 Trophy row (KAN-130): the three slots right of the lineup, and the hand chart it opens.
var trophy_view: TrophyRowView
var trophy_drawer: TrophyDrawer
## Monster id → the row slot its caught card flies to (from this batch's trophy_row events).
var _row_slot_for := {}
## Until when the screen waits before leaving, so a winning catch's hand is seen (UI timing only).
var _trophy_busy_until := 0.0
## KAN-049: End Turn stands down briefly after use, so a double-click (or E pressed twice) can't
## end the next turn too. The Monsters' attack plays out in that time.
const END_TURN_LOCK := 0.5
var end_turn_locked := false
var _seen_hand := {}       # card uids already shown in hand (new ones get a deal-in animation)
var _dealt_this_frame := 0

func setup(game_in: Node, run_in: Run) -> void:
	game = game_in
	run = run_in
	cfg = run.cfg
	player = run.player
	combat = run.combat

func _ready() -> void:
	_build_ui()
	var node_type: String = run.map.node(run.current_node).type if run.current_node >= 0 else "fight"
	_log("[color=#c08b4c]— %s · Act %d —[/color]" % [node_type.capitalize(), run.act_index + 1])
	_build_seal()
	if combat.phase == Combat.Phase.NOT_STARTED:
		_announce_seal()
		_handle(run.start_combat())
	else:  # continued from a save (KAN-034)
		_log("[color=#c08b4c]Continued[/color]")
		_refresh()
		if combat.is_over():
			_finish_later()

## What it takes to catch `m` under the current rules (boss overrides, Joker rule breaks, relics).
func need_text(m: Monster) -> String:
	var ctx := combat.catch_context(m)
	var crit := []
	if not ctx.one_die_critical_faces.is_empty():
		crit.append("/".join(ctx.one_die_critical_faces.map(func(f): return str(f))))
	if ctx.doubles_critical:
		crit.append("doubles")
	if not ctx.coin_flip_faces.is_empty():
		crit.append(_coin_faces_text(ctx) + " + heads")  # KAN-102: Lucky Coin
	if ctx.critical_only:
		return "Critical: " + " or ".join(crit)
	var t := "need %d" % ctx.target_value
	if ctx.exact_tolerance > 0:
		t += "±%d" % ctx.exact_tolerance
	return t

## The tooltip's catch rule, from the same catch context as the rules (KAN-056): Lucky Coin's extra
## faces, the Joker's no-doubles / double-six / Gift rule breaks and boss overrides all show.
func catch_rule_text(m: Monster) -> String:
	var ctx := combat.catch_context(m)
	var crit := []
	if not ctx.one_die_critical_faces.is_empty():
		var faces: Array = ctx.one_die_critical_faces.duplicate()
		faces.sort()
		crit.append(" or ".join(faces.map(func(f): return str(f))) + " on one die" +
			(" (then a second 6)" if bool(combat.mods.one_die_crit_needs_confirm) else ""))
	if ctx.doubles_critical:
		crit.append("doubles")
	if not ctx.coin_flip_faces.is_empty():
		crit.append("%s on one die + Lucky Coin heads" % _coin_faces_text(ctx))  # KAN-102
	var crit_text := " / ".join(crit) if not crit.is_empty() else "none"
	if ctx.critical_only:
		return "Catch: Critical only (%s)" % crit_text
	var total := "total %d" % ctx.target_value
	if ctx.exact_tolerance > 0:
		total = "total %d to %d" % [ctx.target_value - ctx.exact_tolerance, ctx.target_value + ctx.exact_tolerance]
	return "Catch: %s, or a Critical (%s)" % [total, crit_text]

## KAN-102: the Lucky Coin faces, e.g. "5".
static func _coin_faces_text(ctx: CatchRules.CatchContext) -> String:
	var faces: Array = ctx.coin_flip_faces.duplicate()
	faces.sort()
	return " or ".join(faces.map(func(f): return str(f)))

## KAN-084: which rolls catch `m` with n dice, e.g. "Catches on: a 3, or a 6 (Critical)".
func _how_to_catch(m: Monster, n: int) -> String:
	var ctx := combat.catch_context(m)
	var ways := []
	if not ctx.critical_only:
		var lo := ctx.target_value - ctx.exact_tolerance
		var hi := ctx.target_value + ctx.exact_tolerance
		if n == 1 and hi >= 1 and lo <= 6:
			ways.append("a %d" % clampi(ctx.target_value, 1, 6) if lo == hi else "%d to %d" % [maxi(lo, 1), mini(hi, 6)])
		elif n == 2 and hi >= 2 and lo <= 12:
			ways.append("a total of %d" % ctx.target_value if lo == hi else "a total of %d to %d" % [lo, hi])
	if n == 1 and not ctx.one_die_critical_faces.is_empty():
		var faces: Array = ctx.one_die_critical_faces.duplicate()
		faces.sort()
		ways.append("a %s (Critical)" % " or ".join(faces.map(func(f): return str(f))))
	if n == 1 and not ctx.coin_flip_faces.is_empty():
		ways.append("a %s if the Lucky Coin lands heads" % _coin_faces_text(ctx))  # KAN-102
	if n == 2 and ctx.doubles_critical:
		ways.append("doubles (Critical)")
	return "Catches on: " + (", or ".join(ways) if not ways.is_empty() else "nothing without cards")

# ---- keyboard ------------------------------------------------------------------------------------------
## 1 / 2 roll, Space or Enter catch, E end turn, Tab cycles targets, Q W E R… play hand cards
## (A-S-D-F pick option), Esc cancels a selection.

func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo) or combat.is_over():
		return
	if Modal.any_open(get_tree()):
		return  # an overlay is open: leave the key to it (Esc closes it, see game.gd)
	var handled := true
	match event.keycode:
		KEY_1: _roll(1)
		KEY_2: _roll(2)
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER: _confirm()
		KEY_E: _end_turn()
		KEY_TAB: _cycle_target()
		KEY_ESCAPE:
			if selected_card_uid < 0 and pending_play.is_empty():
				return  # nothing to cancel: let Esc open the pause menu (KAN-046)
			_clear_card_selection()
			_refresh()
		_:
			handled = false
	if handled:
		get_viewport().set_input_as_handled()

func _cycle_target() -> void:
	if combat.lineup.is_empty():
		return
	var ids := combat.lineup.map(func(m): return m.id)
	var i := ids.find(combat.target_id)
	_handle(combat.select_target(ids[(i + 1) % ids.size()]))

# ---- actions -----------------------------------------------------------------------------------------

func _on_monster_clicked(view: CardView) -> void:
	if combat.is_over() or rolling:
		return
	var m: Monster = view.payload
	if combat.has_roll():
		_float_text("Finish this roll first", view.global_position + Vector2(20, 40), UITheme.TAN)
		return
	_handle(combat.select_target(m.id))

func _roll(n: int) -> void:
	if rolling:
		return
	_clear_card_selection()
	_handle(combat.roll(n))

func _confirm() -> void:
	if rolling:
		return
	_clear_card_selection()
	_handle(combat.confirm())

func _end_turn() -> void:
	if rolling or end_turn_locked:
		return
	_clear_card_selection()
	end_turn_locked = true
	get_tree().create_timer(END_TURN_LOCK).timeout.connect(_unlock_end_turn)
	_handle(combat.end_turn())

func _unlock_end_turn() -> void:
	end_turn_locked = false
	_render_controls()

func _on_hand_card_clicked(view: CardView) -> void:
	if combat.is_over() or rolling:
		return
	var c: Card = view.payload
	if combat.card_sealed(c):  # KAN-099
		_float_text("SEALED", view.global_position + Vector2(10, -10), RedX.COLOR, 28)
		return
	selected_card_uid = -1 if selected_card_uid == c.uid else c.uid
	pending_play = {}
	_refresh()

func _choose_option(opt: Dictionary) -> void:
	var play: Dictionary = opt.play.duplicate()
	if opt.get("needs_face", false):
		pending_play = play
		pending_play["_await"] = "face"
		_refresh()
		return
	if opt.get("needs_die", false):
		if play.type == "reroll":  # KAN-081: no die click, the best die is picked and spins
			play["die"] = combat.best_reroll_die()
			_play(play)
			return
		if combat.dice.size() == 1:
			play["die"] = 0
		else:
			pending_play = play
			pending_play["_await"] = "die"
			_refresh()
			return
	_play(play)

func _choose_face(face: int) -> void:
	var play := pending_play.duplicate()
	play.erase("_await")
	play["face"] = face
	if combat.dice.size() == 1:
		play["die"] = 0
		_play(play)
	else:
		play["_await"] = "die"
		pending_play = play
		_refresh()

func _on_die_clicked(index: int) -> void:
	if pending_play.get("_await", "") != "die":
		return
	if pending_play.has("_relic"):
		var rid: String = pending_play._relic
		pending_play = {}
		_handle(combat.use_relic(rid, index))
		return
	if pending_play.has("_companion"):
		var slot := int(pending_play._companion)
		var delta := int(pending_play.delta)
		pending_play = {}
		_handle(combat.use_companion(slot, index, delta))
		return
	var play := pending_play.duplicate()
	play.erase("_await")
	play["die"] = index
	_play(play)

func _play(play: Dictionary) -> void:
	var uid := selected_card_uid
	selected_card_uid = -1
	pending_play = {}
	_handle(combat.play_card(uid, play))

func _use_relic(id: String) -> void:
	if rolling or not combat.has_roll():
		return
	selected_card_uid = -1
	if combat.dice.size() == 1:
		_handle(combat.use_relic(id, 0))
	else:
		pending_play = {"_relic": id, "_await": "die"}
		_refresh()

## §13 Prowler: a free ±1 nudge. With two dice, the next die click picks which one.
## KAN-097: a pulsing gold ring on a button (the glowing-card look); off removes it.
func _set_glow(b: Button, on: bool) -> void:
	var ring: Panel = b.get_node_or_null("Glow")
	if not on:
		if ring:
			ring.queue_free()
			b.remove_child(ring)
		return
	if ring:
		return
	ring = Panel.new()
	ring.name = "Glow"
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = Color(1.0, 0.84, 0.3)
	sb.set_border_width_all(5)
	sb.set_corner_radius_all(10)
	sb.set_expand_margin_all(5)
	ring.add_theme_stylebox_override("panel", sb)
	ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.add_child(ring)
	var tw := ring.create_tween().set_loops()
	tw.tween_property(ring, "modulate:a", 0.35, 0.6)
	tw.tween_property(ring, "modulate:a", 1.0, 0.6)

## True when moving die i by the pending companion nudge makes the roll a catch.
func _nudge_catches_die(i: int) -> bool:
	var t := combat.target()
	if t == null:
		return false
	var nd: Array = combat.dice.duplicate()
	nd[i] = clampi(int(nd[i]) + int(pending_play.delta), 1, 6)  # the buttons nudge by exactly ±1
	return nd[i] != combat.dice[i] and CatchRules.evaluate(nd, combat.catch_context(t)).success

func _use_companion_nudge(delta: int) -> void:
	if rolling or not combat.has_roll():
		return
	var slot := Companions.ready_nudge_slot(combat)
	if slot < 0:
		return
	selected_card_uid = -1
	if combat.dice.size() == 1:
		pending_play = {}
		_handle(combat.use_companion(slot, 0, delta))
	else:
		pending_play = {"_companion": slot, "delta": delta, "_await": "die"}
		_refresh()

func _clear_card_selection() -> void:
	selected_card_uid = -1
	pending_play = {}

# ---- event handling ---------------------------------------------------------------------------------------

func _handle(events: Array) -> void:
	# KAN-102: a Lucky Coin flip plays out first; the catch result waits until the coin lands.
	var ci := events.find_custom(func(e): return e.type == "coin_flip")
	if ci >= 0:
		if ci > 0:
			_handle(events.slice(0, ci))
		_flip_coin_then(events[ci], events.slice(ci + 1))
		return
	var roll_anim := false
	var spin_dice: Array = []  # KAN-081: dice a reroll card changed; they spin on their own
	_row_slot_for.clear()
	for e in events:
		if e.type == "trophy_row" and not e.get("removed", false):
			_row_slot_for[int(e.monster)] = (e.row as Array).size() - 1
	for e in events:
		VFX.combat_events.emit(self, [e])  # KAN-117: visual effects only (vfx/), never game state
		match e.type:
			"error":
				_float_text(str(e.reason).capitalize(), Vector2(PLAY_X + 340, 430), UITheme.TAN)
			"turn_start":
				_log("Turn %d" % e.turn)
			"roll":
				roll_anim = true
				_sfx("roll")
				_log("Rolled %s" % _dice_str(e.dice))
			"card_played":
				_sfx("card")
				if e.play.type == "reroll":
					spin_dice = [int(e.play.get("die", 0))]
					_sfx("roll")
				_log("Played %s (%s)" % [_card_label(e.card), e.play.type])
			"dice":
				pass
			"block":
				_sfx("block")
				_float_text("+%d Block" % e.amount, Vector2(140, 230), Color("9fb3c6"))
				if e.get("source") == "companion":
					_log("%s: +%d Block" % [_companion_name(e.slot), e.amount])
			"heal":
				if e.amount > 0:
					_sfx("heal")
					_float_text("+%d HP" % e.amount, Vector2(140, 190), UITheme.GOOD)
					if e.get("source") == "companion":
						_log("%s: +%d HP" % [_companion_name(e.slot), e.amount])
			"companion_used":
				_sfx("card")
				_log("%s nudged a die" % _companion_name(e.slot))
			"gold":
				_sfx("coin")
				_float_text("+%d Gold" % e.amount, Vector2(140, 270), Color("ffd35a"))
				_log("+%d gold (%s)" % [e.amount, _companion_name(e.slot) if e.source == "companion" else e.source])
			"catch_attempt":
				var m := _monster_by_id(e.monster)
				var name := m.label() if m else "?"
				var coin_sfx_done := _coin_landed
				_coin_landed = false  # the coin already played its pass / fail sound
				if e.success:
					var how := "CRITICAL!" if e.critical else "EXACT!"
					if not coin_sfx_done:
						_sfx("critical" if e.critical else "catch")
					_float_text(how, Vector2(PLAY_X + 330, 400), Color("ffd35a"), 40)
					_log("[color=#7ed957]%s %s on %s[/color]" % [_dice_str(e.dice), how.to_lower(), name])
				else:
					_float_text("Miss", Vector2(PLAY_X + 330, 400), UITheme.TAN, 36)
					if not coin_sfx_done:
						_sfx("curse")
					_log("%s missed %s" % [_dice_str(e.dice), name])
			"armor_broken":
				_float_text("Armor broken!", Vector2(PLAY_X + 330, 300), Color("9fb3c6"), 32)
				_log("Armor broken")
			"monster_hit":
				pass
			"caught":
				_fly_to_score(e.monster)
				var cm := _monster_by_id(e.monster)
				_float_text("+%d pts" % e.points, Vector2(PLAY_X + 360, 250), Color("ffd35a"), 34)
				_log("[color=#ffd35a]Caught %s (+%d)[/color]" % [cm.label() if cm else "?", e.points])
				if board_waiting() > 0:  # KAN-113: the board is empty but the fight goes on
					_float_text("BOARD CLEARED!", Vector2(PLAY_X + 250, 140), UITheme.GOOD, 44)
					_log("[color=#8fd18f]Board cleared! %s next turn.[/color]" % waiting_text())
			"damage":
				if e.taken > 0:
					_sfx("hit")
					_float_text("-%d HP" % e.taken, Vector2(140, 190), UITheme.RED, 40)
					_shake_screen(min(12.0, 3.0 + e.taken))
					_flash(Color(0.75, 0.05, 0.1, 0.35))
				if e.get("source") == "boss_strike":
					_log("[color=#ff7b54]The boss strikes back for %d (%d blocked)[/color]" % [e.amount, e.blocked])
				else:
					_log("Monsters hit for %d (%d blocked)" % [e.amount, e.blocked])
			"cursed":
				_sfx("curse")
				_float_text("Cursed!", Vector2(PLAY_X + 120, 520), Color("c7a4ff"), 32)
				_log("[color=#c7a4ff]The Witch Queen curses %s[/color]" % _card_label(e.card))
			"rule_break":
				_float_text("RULE BREAK", Vector2(PLAY_X + 20, 30), Color("ffd35a"), 40)
				_log("[color=#ffd35a]Rule break: %s[/color]" % e.text)
			"coin_flip":
				pass  # handled above (_flip_coin_then)
			"confirm_roll":
				_log("Confirmation roll: %d %s" % [e.die, "(6!)" if e.die == 6 else "(not a 6)"])
			"monster_enters":
				if e.has("summoned_by"):
					_float_text("Summon!", Vector2(PLAY_X + 330, 120), UITheme.ORANGE, 32)
					_log("The King summons a minion")
			"regenerate":
				_float_text("Regenerate!", Vector2(PLAY_X + 330, 300), UITheme.ORANGE, 32)
				_log("A Monster regenerated and returned to the deck")
			"trophy_row":
				if e.get("removed", false):
					_log("It left the Trophy row too")
			"trophy_hand":
				_on_trophy_hand(e)
			"victory":
				_sfx("victory")
				_on_victory()
			"defeat":
				_sfx("defeat")
				_on_defeat()
	if roll_anim:
		_animate_roll()
	elif not spin_dice.is_empty():
		_animate_roll(spin_dice)
	_refresh()

func _on_victory() -> void:
	Hints.record_win()
	_log("[color=#7ed957]Victory![/color]")
	_float_text("VICTORY!", Vector2(PLAY_X + 300, 200), Color("ffd35a"), 64)
	_finish_later()

func _on_defeat() -> void:
	_log("[color=#bf1929]Defeated.[/color]")
	_float_text("DEFEATED", Vector2(PLAY_X + 300, 200), UITheme.RED, 64)
	_finish_later()

## KAN-050: the result goes into the run (and so the save and Past runs) the moment the fight is
## decided; only the screen change waits, for the VICTORY / DEFEATED moment and then for any open
## overlay (pause menu, Settings, rules) to close, so the next screen never appears under one.
func _finish_later() -> void:
	if run.screen == "combat":
		run.finish_combat()
		game._update_settings_button()  # a lost run is over: Menu → Settings
	await get_tree().create_timer(1.1).timeout
	while Time.get_ticks_msec() / 1000.0 < _trophy_busy_until:  # §15: let the winning hand show
		await get_tree().process_frame
	while Modal.any_open(get_tree()):
		await get_tree().process_frame
	game.show_current()

# ---- rendering ---------------------------------------------------------------------------------------------

func _refresh() -> void:
	if trophy_view:
		trophy_view.refresh()
	_render_stats()
	_render_lineup()
	_render_dice()
	_render_hand()
	_render_controls()
	_render_hint()

func _render_hint() -> void:
	hint = Hints.pick(combat, selected_card_uid >= 0) if Hints.enabled() and not rolling else {}
	# The card-play buttons open where the tip box sits, so that step only gets the frame.
	hint_panel.visible = not hint.is_empty() and hint.focus != "options"
	hint_frame.visible = not hint.is_empty()
	if hint_frame.visible:
		lbl_tip.text = hint.text
		_place_hint_frame()

## The control a tip points at ("lineup", "roll", "hand", "options", "catch", "end").
func hint_focus() -> Control:
	match hint.get("focus", ""):
		"lineup": return lineup_box
		"roll": return btn_roll1.get_parent()
		"hand": return hand_box
		"options": return options_box
		"companion": return nudge_box
		"catch": return btn_catch
		"end": return btn_end
	return null

func _place_hint_frame() -> void:
	var f := hint_focus()
	if f == null or not hint_frame.visible:
		return
	var r := f.get_global_rect().grow(6)
	hint_frame.position = r.position - get_global_rect().position
	hint_frame.size = r.size

func _process(delta: float) -> void:
	if hint_frame and hint_frame.visible:  # containers lay out late: follow the target, and pulse
		_hint_t += delta
		_place_hint_frame()
		hint_frame.modulate.a = 0.55 + 0.45 * sin(_hint_t * 5.0)

func _render_stats() -> void:
	var floor_no: int = run.map.node(run.current_node).row + 1 if run.current_node >= 0 else 1
	lbl_fight.text = "Act %d · %s\nFloor %d/8 · Turn %d" % [run.act_index + 1, cfg.act(run.act_index).name, floor_no, combat.turn]
	lbl_hp.text = "Health  %d / %d" % [player.health, player.max_health]
	bar_hp.max_value = player.max_health
	bar_hp.value = player.health
	lbl_block.text = "Block   %d" % player.block
	lbl_gold.text = "Gold    %d" % player.gold
	lbl_points.text = "Points  %d" % (int(run.stats.points) + combat.points_earned())
	lbl_attempts.text = "Catches left  " + "●".repeat(combat.attempts_left) + "○".repeat(maxi(0, combat.attempts_per_turn() - combat.attempts_left))
	lbl_piles.text = "Deck %d · Discard %d\nMonsters left %d" % [combat.piles.draw_pile.size(), combat.piles.discard_pile.size(), combat.encounter_deck.size()]
	# KAN-088: once the fight is over nothing is incoming (a boss strike can end it mid-turn).
	lbl_turn.text = "" if combat.is_over() else "Incoming damage  %d" % combat.total_intent()
	var names := player.relics.map(func(id):
		var d := Relics.get_def(cfg, id)
		return "[color=#%s]%s[/color]" % [UITheme.rarity_color(d.get("rarity", "")).to_html(false), str(d.get("name", id))] + (" (SEALED)" if combat.relic_sealed(id) else ""))
	lbl_relics.text = "Relics: " + (", ".join(names) if not names.is_empty() else "none")
	lbl_relics.tooltip_text = "\n".join(player.relics.map(func(id): return "%s: %s" % [Relics.get_def(cfg, id).name, Relics.get_def(cfg, id).text]))
	_render_team()

## §13: "Team: 9♠ Prowler (2 left), 4♦ Gemling"; the tooltip has each ability.
func _render_team() -> void:
	var parts := []
	var tips := []
	for i in player.companions.size():
		var d := Companions.slot_def(cfg, player, i)
		var left := ""
		if d.uses > 0 and i < combat.companion_uses.size():
			left = " (%d left)" % int(combat.companion_uses[i])
		if combat.companion_sealed(i):
			left = " (SEALED)"
		parts.append("%s %s%s %s" % [d.label, d.name, left, Companions.xp_pips(cfg, player, i)])
		tips.append(Companions.tooltip(cfg, player, i))
	lbl_team.visible = not parts.is_empty()
	lbl_team.text = "Team: " + ", ".join(parts)
	lbl_team.tooltip_text = "\n\n".join(tips)

## KAN-099: the boss's seal, right of the boss: what it took, crossed out with a red X.
## KAN-107: one column per seal (the Joker seals a card and a relic, or two cards).
func _build_seal() -> void:
	if combat.seals.is_empty():
		return
	var two := combat.seals.size() > 1
	var col_w := 116.0 if two else 240.0
	var p := PanelContainer.new()
	p.name = "SealPanel"
	p.add_theme_stylebox_override("panel", UITheme.box(Color(0.12, 0.03, 0.04, 0.92), RedX.COLOR, 3, 8))
	p.position = Vector2(PLAY_X + 530, 70)
	p.custom_minimum_size = Vector2(250, 0)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(p)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var head := _label(v, 20, RedX.COLOR)
	head.text = "%s SEALED:" % _boss_name().to_upper()
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	v.add_child(row)
	var tips := []
	for seal in combat.seals:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 4)
		col.custom_minimum_size = Vector2(col_w, 0)
		row.add_child(col)
		var icon := _seal_icon(seal)
		icon.custom_minimum_size = Vector2(80, 104) if two else Vector2(92, 120)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(icon)
		RedX.cover(icon)
		var what := _label(col, 18 if two else 22, UITheme.CREAM)
		what.text = str(seal.label)
		what.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		what.custom_minimum_size = Vector2(col_w, 0)
		var why := _label(col, 14 if two else 16, UITheme.TAN)
		why.text = seal_text(seal)
		why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		why.autowrap_mode = TextServer.AUTOWRAP_WORD
		why.custom_minimum_size = Vector2(col_w, 0)
		tips.append("%s: %s" % [seal.label, seal_text(seal)])
	p.tooltip_text = "Every boss seals your best things for its fight: a relic, a companion, a suit or a card.\n" + "\n".join(tips)

## What a seal means for this fight, in a sentence.
func seal_text(seal: Dictionary = {}) -> String:
	if seal.is_empty():
		seal = combat.seal
	match str(seal.get("kind", "")):
		"relic": return "This relic does nothing this fight."
		"companion": return "This companion sits the fight out."
		"suit": return "Cards of this suit can't be played this fight."
		"card": return "This card is left out of the fight."
	return ""

func _seal_icon(seal: Dictionary) -> Control:
	var id = seal.id
	match str(seal.kind):
		"companion":
			var t := TextureRect.new()
			t.texture = Art.monster_card(Card.from_code(player.companions[int(id)]))
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			return t
		"card", "suit":
			var c: Card = Card.new(Card.A, int(id)) if seal.kind == "suit" else null  # a suit shows its Ace
			for d in player.deck:
				if seal.kind == "card" and d.uid == int(id):
					c = d
			if c != null:
				var t := TextureRect.new()
				t.texture = Art.card(c)
				t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				return t
	# A relic or a suit: its name or symbol, big, on a tile.
	var tile := PanelContainer.new()
	var rarity = Relics.get_def(cfg, str(id)).get("rarity", "") if seal.kind == "relic" else ""
	tile.add_theme_stylebox_override("panel", UITheme.box(UITheme.rarity_bg(rarity) if seal.kind == "relic" else Color("f3e2c0"), UITheme.rarity_color(rarity) if seal.kind == "relic" else UITheme.TAN, 2, 8))
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	if seal.kind == "suit":
		l.text = Card.SUIT_SYMBOLS[int(id)]
		l.add_theme_font_size_override("font_size", 64)
		l.add_theme_color_override("font_color", Color("bf1929") if int(id) >= 2 else Color("1d2a6b"))
	else:
		l.text = str(seal.label)
		l.add_theme_font_size_override("font_size", 20)
		l.add_theme_color_override("font_color", UITheme.rarity_color(rarity))
	tile.add_child(l)
	return tile

func _boss_name() -> String:
	return str(Bosses.get_def(cfg, str(run.encounter_def.get("boss", ""))).get("name", "The boss"))

## KAN-099: at the start of the fight, the boss takes its seal with a red banner.
func _announce_seal() -> void:
	if combat.seals.is_empty():
		return
	for seal in combat.seals:
		_log("[color=#e0203a]%s seals your %s! %s[/color]" % [_boss_name(), seal.label, seal_text(seal)])
	var names := " + ".join(combat.seals.map(func(x): return str(x.label).to_upper()))
	_float_text("%s SEALED!" % names, Vector2(PLAY_X + 140, 300), RedX.COLOR, 44)
	_sfx("curse")

func _companion_name(slot) -> String:
	var i := int(slot)
	if i < 0 or i >= player.companions.size():
		return "Companion"
	return Companions.slot_def(cfg, player, i).name

## KAN-113 (playtest): Monsters still waiting in the encounter deck while the board is empty (they
## come in when the turn ends, §4 step 5), or 0. The fight is not won until they are caught too.
func board_waiting() -> int:
	if combat.is_over() or not combat.lineup.is_empty():
		return 0
	return combat.encounter_deck.size()

func waiting_text() -> String:
	var n := board_waiting()
	return "%d more Monster%s arrive%s" % [n, "" if n == 1 else "s", "s" if n == 1 else ""]

func _render_lineup() -> void:
	for c in lineup_box.get_children():
		c.queue_free()
	if board_waiting() > 0:  # KAN-113: say why the board is empty and what to do
		var note := Label.new()
		note.name = "WaitingNote"
		note.text = "Board cleared!\n%s next turn.\nEnd Turn to bring them in." % waiting_text()
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		note.add_theme_font_size_override("font_size", 32)
		note.add_theme_color_override("font_color", UITheme.GOOD)
		lineup_box.add_child(note)
		return
	var n := maxi(combat.lineup_size, combat.lineup.size())
	var factor := 2.0 if n <= 3 else 1.5
	# KAN-083: 6+ Monsters (Act 3, Crowded Wilds) shrink the cards and gaps to stay left of the ? / Settings buttons.
	var sep := 22 if n <= 5 else 12
	lineup_box.add_theme_constant_override("separation", sep)
	factor = minf(factor, (LINEUP_RIGHT - PLAY_X - (n - 1) * sep) / (n * 96.0))
	for m in combat.lineup:
		var slot := VBoxContainer.new()
		slot.alignment = BoxContainer.ALIGNMENT_CENTER
		slot.add_theme_constant_override("separation", 2)
		var intent := Label.new()
		var dmg := int(combat.intents.get(m.id, combat.monster_damage(m)))
		intent.text = "⚔ %d" % dmg
		# KAN-107: playtest – the number read as health. It is the Monster's hit, not its health.
		intent.tooltip_text = "Hits you for %d at the end of your turn.\nCatch it (one success) to stop the hit." % dmg
		intent.mouse_filter = Control.MOUSE_FILTER_STOP
		intent.add_theme_font_size_override("font_size", 30)
		intent.add_theme_color_override("font_color", Color("ff7b54"))
		intent.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		intent.z_index = 2
		slot.add_child(intent)
		var v := CardView.new().setup(Art.monster(m), factor, m)
		v.size_flags_horizontal = Control.SIZE_SHRINK_CENTER  # KAN-114: a wider caption must not stretch the card
		if m.is_elite:
			v.add_layer(Art.overlay("elite"))
		if m.traits.has(Monster.ARMORED) and not m.armored_intact:
			v.add_layer(Art.overlay("armor-broken"))
		v.selected = m.id == combat.target_id
		v.outline = v.selected  # KAN-090: a gold frame marks the target, not just the lift
		v.tooltip_text = _monster_tooltip(m)
		v.clicked.connect(_on_monster_clicked)
		slot.add_child(v)
		# The slot is as wide as its card; the "need" text wraps under it instead of widening the row.
		var card_w: float = v.custom_minimum_size.x
		slot.custom_minimum_size.x = card_w
		var info := HBoxContainer.new()
		info.alignment = BoxContainer.ALIGNMENT_CENTER
		info.add_theme_constant_override("separation", 2)
		for t in m.traits:
			var icon := TextureRect.new()
			icon.texture = Art.trait_icon(t)
			icon.custom_minimum_size = Vector2(32, 32)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.tooltip_text = TRAIT_TEXT[t]
			info.add_child(icon)
		var need := Label.new()
		need.text = need_text(m)
		if m.catches_needed > 1:
			need.text += " ×%d" % m.catches_needed
		if m.is_boss and Bosses.strike(cfg, m.boss_id) > 0:  # KAN-087: after "×N", which belongs to the need
			need.text += "\n⚔ %d per try" % Bosses.strike(cfg, m.boss_id, maxi(1, combat.turn))
			var growth := int(Bosses.get_def(cfg, m.boss_id).get("strike_growth", 0))
			if growth > 0:  # KAN-107: escalating strike
				need.text += " (+%d a turn)" % growth
		need.add_theme_font_size_override("font_size", 22)
		need.add_theme_color_override("font_color", UITheme.TAN)
		var room := maxf(56.0, card_w - 34.0 * m.traits.size())
		# KAN-114 (playtest): a boss alone has the space between the rule-break box and the seal panel;
		# the Joker's caption ("Critical: 6 or doubles or 5 + heads ×5", "⚔ 4 per try (+2 a turn)")
		# wrapped to five lines under its card width and ran into the dice tray.
		if m.is_boss and combat.lineup.size() == 1:
			room = maxf(room, BOSS_CAPTION_W - 34.0 * m.traits.size())
		var font := need.get_theme_font("font")
		if font and font.get_string_size(need.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x > room:
			need.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # too long: wrap under the card
			need.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			need.custom_minimum_size.x = room
		info.add_child(need)
		slot.add_child(info)
		lineup_box.add_child(slot)

func _render_dice() -> void:
	var awaiting_die: bool = pending_play.get("_await", "") == "die"
	for i in dice_views.size():
		var dv := dice_views[i]
		if i < combat.dice.size():
			dv.visible = true
			if not rolling:
				var prev := combat.preview()
				var color := Art.DICE_COLOR
				if prev.get("success", false):
					color = Art.DICE_CRIT_COLOR
				dv.texture = Art.die(combat.dice[i], color)
			dv.modulate = Color(1.3, 1.3, 0.8) if awaiting_die else Color.WHITE
			if awaiting_die and pending_play.has("_companion") and _nudge_catches_die(i):
				dv.modulate = Color(1.7, 1.45, 0.5)  # KAN-097: this die is the one the nudge catches with
		else:
			dv.visible = false
	rule_panel.visible = not combat.active_rule.is_empty()
	if rule_panel.visible:
		lbl_rule.text = "RULE BREAK:\n" + str(combat.active_rule.text)
		rule_panel.reset_size()  # a shorter rule than the last one: shrink the box
	var m := combat.target()
	if m == null:
		lbl_target.text = "Board cleared!" if board_waiting() > 0 else "Pick a Monster to catch"
		lbl_preview.text = ""
	else:
		var o1 := roundi(combat.odds(m.id, 1) * 100)
		var o2 := roundi(combat.odds(m.id, 2) * 100)
		var fam: String = "" if m.is_boss else FAMILY[m.card.suit]
		# KAN-084: say which roll is better (low Monsters favour 1 die, 7s favour 2 dice).
		var best1 := " (best)" if o1 > o2 else ""
		var best2 := " (best)" if o2 > o1 else ""
		lbl_target.text = "Target %s %s\n1 die %d%%%s  ·  2 dice %d%%%s" % [m.label(), fam, o1, best1, o2, best2]
		if combat.has_roll() and not rolling:
			var p := combat.preview()
			var total := CatchRules.total(combat.dice)
			if p.get("needs_confirm", false) and not p.success:
				lbl_preview.text = "Total %d · CRITICAL? needs a second 6 (%d%%)" % [total, roundi(float(p.chance) * 100)]
				lbl_preview.add_theme_color_override("font_color", Color("ffd35a"))
			elif p.get("needs_coin", false):
				lbl_preview.text = "Total %d · COIN FLIP (%d%%)" % [total, roundi(float(p.chance) * 100)]  # KAN-102
				lbl_preview.add_theme_color_override("font_color", Color("ffd35a"))
			elif p.success:
				lbl_preview.text = "Total %d · %s" % [total, "CRITICAL!" if p.critical else "EXACT!"]
				lbl_preview.add_theme_color_override("font_color", UITheme.GOOD)
			elif not combat.catching_plays().is_empty():
				lbl_preview.text = "Total %d · miss" % total  # short: a long line pushes the dice (KAN-085)
				lbl_preview.add_theme_color_override("font_color", Color("ffd35a"))
			else:
				lbl_preview.text = "Total %d · miss" % total
				lbl_preview.add_theme_color_override("font_color", Color("ff9a7a"))
		else:
			lbl_preview.text = ""
	if combat.is_over():
		lbl_hint.text = ""  # KAN-088: no "Roll 1 or 2 dice" after the fight has ended
	elif board_waiting() > 0:
		lbl_hint.text = "%s next turn – End Turn  [E]" % waiting_text()
	elif awaiting_die:
		lbl_hint.text = "Click a die" + (" for the Loaded Die" if pending_play.has("_relic") else (" for the " + _companion_name(pending_play._companion) if pending_play.has("_companion") else ""))
	elif pending_play.get("_await", "") == "face":
		lbl_hint.text = "Ace: choose a face"
	elif combat.has_roll() and not rolling and combat.phase == Combat.Phase.ACTION and not Companions.catching_nudge(combat, combat.target()).is_empty():
		var nudge := Companions.catching_nudge(combat, combat.target())
		lbl_hint.text = "%s %s1 makes it a CATCH, for free!" % [_companion_name(int(nudge.slot)), "+" if int(nudge.delta) > 0 else "−"]
	elif combat.has_roll() and not rolling and combat.phase == Combat.Phase.ACTION and player.has_relic("loaded_die") and combat.catching_relic_die("loaded_die") >= 0:
		lbl_hint.text = "The Loaded Die makes it a CATCH!"
	elif combat.has_roll() and not rolling and not combat.catching_plays().is_empty():
		lbl_hint.text = "A glowing card makes it a CATCH!"
	elif combat.has_roll():
		lbl_hint.text = "Play cards to bend the dice, then Catch!  [Space]"
	elif combat.target() != null and combat.attempts_left > 0:
		lbl_hint.text = "Roll 1 or 2 dice   [1] [2]  ·  Tab: next target"
	elif combat.attempts_left == 0:
		lbl_hint.text = "No catches left – End Turn  [E]"
	else:
		lbl_hint.text = ""

func _render_hand() -> void:
	_dealt_this_frame = 0
	for c in hand_box.get_children():
		c.queue_free()
	var catching := _catching_by_card()
	for c in combat.piles.hand:
		var v := CardView.new().setup(Art.card(c), 1.0, c)
		v.selected = c.uid == selected_card_uid
		v.glow = catching.has(c.uid) and not rolling
		v.dimmed = c.cursed or combat.card_sealed(c)
		if c.cursed:
			v.add_layer(Art.overlay("cursed"))
		v.tooltip_text = _card_tooltip(c)
		if combat.card_sealed(c):  # KAN-099
			v.glow = false
			RedX.cover(v)
			v.add_tag("SEALED", RedX.COLOR)  # KAN-109
			v.tooltip_text = "SEALED by %s: %s can't be played this fight.\n\n%s" % [_boss_name(), Card.SUIT_SYMBOLS[c.suit] + " cards", v.tooltip_text]
		if c.cursed:  # KAN-109: the skull overlay alone did not say what it meant
			v.add_tag("CURSED", CURSE_COLOR)
			v.tooltip_text = "CURSED by %s: can't be played this fight (it is back to normal next fight).\n\n%s" % [_boss_name(), v.tooltip_text]
		v.clicked.connect(_on_hand_card_clicked)
		hand_box.add_child(v)
		if not _seen_hand.has(c.uid):
			_seen_hand[c.uid] = true
			_deal_in(v, _dealt_this_frame)
			_dealt_this_frame += 1
	for c in options_box.get_children():
		options_box.remove_child(c)  # out now, so _fit_options measures only the new buttons
		c.queue_free()
	options_box.reset_size()  # KAN-107: an emptied box kept its old size over the nudge buttons
	if selected_card_uid < 0:
		return
	var card := combat.piles.find_in_hand(selected_card_uid)
	if card == null:
		return
	if pending_play.get("_await", "") == "face":
		for f in range(1, 7):
			var b := _button(str(f), func(): _choose_face(f))
			b.custom_minimum_size = Vector2(64, 36)
			options_box.add_child(b)
		_fit_options()
		return
	var opts := _card_options(card)
	for opt in opts:
		var b := _button(opt.label, func(): _choose_option(opt))
		b.disabled = not opt.enabled
		b.tooltip_text = opt.get("why", "")
		options_box.add_child(b)
	_fit_options()

## Keeps the card options inside the screen: they grow upward from the bottom edge and shift left
## if they get wide (KAN-088; Shift and CATCH plays made the list long enough to run off the bottom).
## KAN-111 (playtest): an A♠ with Whetstone offers up to 11 plays; in 2 columns they grew up over End
## Turn and the dice. The options now always fit the strip right of the hand and below the dice tray
## (options_area()): the first layout that fits wins – fewest columns, then the largest font.
const OPTION_STYLES := [[0, 44], [18, 40], [16, 36], [14, 32]]  # [font size (0 = theme), height]

func _fit_options() -> void:
	var area := options_area()
	var n := options_box.get_child_count()
	for style in OPTION_STYLES:
		for cols in range(1, 5):
			if _try_option_layout(style, cols, n, area):
				return
	_try_option_layout(OPTION_STYLES[OPTION_STYLES.size() - 1], 4, n, area)  # never expected (tested)
	options_box.position = area.position

## Lays the options out with `style` in `cols` columns, bottom-aligned at the area's left edge.
## True if that fits inside `area`.
func _try_option_layout(style: Array, cols: int, n: int, area: Rect2) -> bool:
	if cols > 1 and n <= cols - 1:
		return false  # more columns than buttons
	options_box.columns = cols
	options_box.add_theme_constant_override("v_separation", 6)
	options_box.add_theme_constant_override("h_separation", 6)
	for b in options_box.get_children():
		if int(style[0]) > 0:
			b.add_theme_font_size_override("font_size", int(style[0]))
		else:
			b.remove_theme_font_size_override("font_size")
		b.custom_minimum_size = Vector2(0, int(style[1]))
	options_box.reset_size()
	var sz := options_box.get_combined_minimum_size()
	options_box.size = sz
	options_box.position = Vector2(area.position.x, area.end.y - sz.y)
	return sz.x <= area.size.x and sz.y <= area.size.y

## Where card options may go: right of the hand cards, below the dice tray and the End Turn column,
## inside the screen. The companion nudge and Loaded Die buttons there hide while options show.
func options_area() -> Rect2:
	var right := hand_box.position.x
	var shown := hand_box.get_children().filter(func(v): return not v.is_queued_for_deletion())
	for v in shown:
		right += v.custom_minimum_size.x
	right += maxf(0, shown.size() - 1) * hand_box.get_theme_constant("separation")
	var top := OPTIONS_TOP
	return Rect2(right + 12, top, W - 6 - (right + 12), H - 6 - top)

func _render_controls() -> void:
	var active := combat.phase == Combat.Phase.ACTION and not rolling
	btn_roll1.disabled = not (active and combat.target() != null and not combat.has_roll() and combat.attempts_left > 0)
	btn_roll2.disabled = btn_roll1.disabled
	var t := combat.target()
	if t != null:
		btn_roll1.tooltip_text = "Roll 1 die at %s: %d%% to catch without cards\n%s" % [t.label(), roundi(combat.odds(t.id, 1) * 100), _how_to_catch(t, 1)]
		btn_roll2.tooltip_text = "Roll 2 dice at %s: %d%% to catch without cards\n%s" % [t.label(), roundi(combat.odds(t.id, 2) * 100), _how_to_catch(t, 2)]
	btn_catch.disabled = not (active and combat.has_roll())
	# KAN-107: on a Lucky Coin roll the catch button says what it does – it flips the coin.
	var coin := t != null and combat.has_roll() and bool(combat.preview().get("needs_coin", false))
	btn_catch.text = "FLIP COIN!" if coin else "CATCH!"
	btn_catch.tooltip_text = "Flip the Lucky Coin: heads is a Critical (a catch), tails a miss." if coin else ""
	btn_catch.add_theme_stylebox_override("normal", UITheme.box(Color("8a6a12") if coin else Color("3d6b2a"), UITheme.DARK, 3, 10))
	btn_catch.add_theme_stylebox_override("hover", UITheme.box(Color("ffd35a") if coin else UITheme.GOOD, UITheme.DARK, 3, 10))
	btn_end.disabled = not active or end_turn_locked
	_set_glow(btn_end, active and board_waiting() > 0)  # KAN-113: the only thing left to do this turn
	var uses := int(combat.relic_uses.get("loaded_die", 0))
	btn_relic.visible = player.has_relic("loaded_die")
	btn_relic.text = "Loaded Die → 6 (%d)" % uses
	btn_relic.disabled = not (active and combat.has_roll() and uses > 0)
	# KAN-107: like a glowing card, the Loaded Die glows gold when setting a die to 6 makes it a catch.
	_set_glow(btn_relic, active and player.has_relic("loaded_die") and combat.catching_relic_die("loaded_die") >= 0)
	if combat.relic_sealed("loaded_die"):  # KAN-099
		btn_relic.text = "Loaded Die: SEALED"
		btn_relic.tooltip_text = "Sealed by the boss: no Loaded Die this fight."
		if btn_relic.get_node_or_null("RedX") == null:
			RedX.cover(btn_relic)
	var has_prowler := player.companions.any(func(code): return Companions.get_def(cfg, code).effect == Companions.NUDGE)
	nudge_box.visible = has_prowler
	if has_prowler:
		var left := Companions.nudges_left(combat)
		var slot := Companions.ready_nudge_slot(combat)
		var ready := active and combat.has_roll() and slot >= 0
		# §13.6: the button carries the form name of the companion that will nudge.
		var who: String = _companion_name(slot) if slot >= 0 else str(Companions.get_def(cfg, "2S").family)
		# KAN-097: like a glowing card, the button whose free nudge turns this roll into a catch glows gold.
		var catching := Companions.catching_nudge(combat, combat.target()) if ready else {}
		for pair in [[btn_nudge_down, -1], [btn_nudge_up, 1]]:
			var b: Button = pair[0]
			var delta: int = pair[1]
			_set_glow(b, not catching.is_empty() and int(signf(catching.delta)) == delta)
			b.text = "%s %s1" % [who, "−" if delta < 0 else "+"]
			b.disabled = not (ready and combat.dice.any(func(v): return clampi(int(v) + delta, 1, 6) != int(v)))
			b.tooltip_text = "Free nudge: move a die %s1. %d left this fight." % ["−" if delta < 0 else "+", left]
			# KAN-099: the boss sealed the only nudging companion.
			var sealed_nudger: bool = combat.companion_sealed(int(combat.seal.get("id", -1))) and \
				Companions.slot_def(cfg, player, int(combat.seal.id)).effect == Companions.NUDGE and left == 0
			if sealed_nudger:
				b.text = "%s SEALED" % _companion_name(combat.seal.id)
				b.tooltip_text = "Sealed by the boss: this companion sits the fight out."
				if b.get_node_or_null("RedX") == null:
					RedX.cover(b)
	# KAN-092: open card options sit over the companion nudge / Loaded Die buttons; hide those while
	# they would be covered (they come back when the card is played or deselected).
	if options_box.get_child_count() > 0:
		var opts := Rect2(options_box.position, options_box.get_combined_minimum_size())
		for ctl in [nudge_box, btn_relic]:
			if ctl.visible and opts.intersects(Rect2(ctl.position, ctl.get_combined_minimum_size().max(ctl.size))):
				ctl.visible = false

# ---- card options -------------------------------------------------------------------------------------------

## KAN-085: hand cards that turn the current roll into a sure catch: uid → [plays].
func _catching_by_card() -> Dictionary:
	var out := {}
	if rolling or combat.phase != Combat.Phase.ACTION:
		return out
	for cp in combat.catching_plays():
		if not out.has(cp.card):
			out[cp.card] = []
		out[cp.card].append(cp.play)
	return out

## Short text for a dice play, e.g. "Fix 4", "+4", "−2"; with two dice, says which die ("on the 1").
func _dice_play_text(card: Card, play: Dictionary) -> String:
	var what := ""
	match play.type:
		"fix":
			what = "Fix %d" % (int(play.face) if card.is_ace() else card.rank)
		"shift", "nudge":
			what = ("+%d" if int(play.delta) > 0 else "−%d") % absi(int(play.delta))
	if combat.dice.size() > 1:
		what += " on the %d" % int(combat.dice[int(play.die)])
	return what

func _card_options(card: Card) -> Array:
	var opts := []
	var d := combat.dice
	# KAN-085: plays that make a sure catch come first and need no die click.
	for play in _catching_by_card().get(card.uid, []):
		opts.append({"label": "CATCH: " + _dice_play_text(card, play), "play": play, "enabled": true, "catch": true})
	var sample := 0 if d.size() > 0 else -1
	var nudge_amt := int(combat.mods.nudge_amount) if int(combat.mods.nudge_amount) > 0 else cfg.num("card_play.sharpen_nudge_amount")
	if CardPlay.can_fix(card, cfg):
		var lbl := "Fix (any face)" if card.is_ace() else "Fix → %d" % card.rank
		opts.append({"label": lbl, "play": {"type": "fix"}, "needs_die": true, "needs_face": card.is_ace(),
			"enabled": not d.is_empty(), "why": "Roll first"})
	if CardPlay.can_shift(card, cfg):
		for delta in [card.rank, -card.rank]:
			var ok := false
			for i in d.size():
				if CardPlay.validate(card, {"type": "shift", "die": i, "delta": delta}, d, cfg) == "":
					ok = true
			opts.append({"label": ("Shift +%d" if delta > 0 else "Shift −%d") % absi(delta), "play": {"type": "shift", "delta": delta},
				"needs_die": true, "enabled": ok, "why": "Roll first" if d.is_empty() else "The die must stay 1-6"})
	if card.suit == Card.Suit.SPADES:
		opts.append({"label": "Sharpen: reroll", "play": {"type": "reroll"}, "needs_die": true, "enabled": not d.is_empty(), "why": "Roll first"})
		if CardPlay.can_nudge(card, cfg):
			for delta in [-nudge_amt, nudge_amt]:
				var ok := false
				for i in d.size():
					if CardPlay.validate(card, {"type": "nudge", "die": i, "delta": delta}, d, cfg, nudge_amt) == "":
						ok = true
				opts.append({"label": "Nudge %+d" % delta, "play": {"type": "nudge", "delta": delta}, "needs_die": true, "enabled": ok, "why": "Roll first"})
	match card.suit:
		Card.Suit.CLUBS:
			opts.append({"label": "Guard +%d Block" % CardPlay.guard_amount(card, cfg), "play": {"type": "guard"}, "enabled": true})
		Card.Suit.HEARTS:
			var full := player.health >= player.max_health  # KAN-048: playable, but say it heals nothing
			opts.append({"label": "Mend +%d HP" % CardPlay.mend_amount(card, cfg) + (" (full health)" if full else ""),
				"play": {"type": "mend"}, "enabled": true, "why": "You are at full health: this heals nothing" if full else ""})
		Card.Suit.DIAMONDS:
			opts.append({"label": "Loot +%d Gold" % CardPlay.loot_amount(card, cfg), "play": {"type": "loot"}, "enabled": true})
	if card.cursed:
		for o in opts:
			o.enabled = false
			o.why = "Cursed"
	return opts

func _card_tooltip(c: Card) -> String:
	var lines := [c.label()]
	if CardPlay.can_fix(c, cfg):
		lines.append("Fix: set a die to " + ("any face" if c.is_ace() else str(c.rank)))
	if CardPlay.can_shift(c, cfg):
		lines.append("Shift: move a die up or down by %d (it stays 1-6)" % c.rank)
	match c.suit:
		Card.Suit.SPADES:
			lines.append("Sharpen: reroll a die" + (", or nudge ±1" if CardPlay.can_nudge(c, cfg) else ""))
		Card.Suit.CLUBS:
			lines.append("Guard: +%d Block" % CardPlay.guard_amount(c, cfg))
		Card.Suit.HEARTS:
			lines.append("Mend: +%d HP" % CardPlay.mend_amount(c, cfg))
		Card.Suit.DIAMONDS:
			lines.append("Loot: +%d Gold" % CardPlay.loot_amount(c, cfg))
	lines.append("Each card is played once per turn.")
	return "\n".join(lines)

func _monster_tooltip(m: Monster) -> String:
	var lines := ["%s %s" % [m.label(), FAMILY[m.card.suit]]]
	if m.is_boss:
		var bd := Bosses.get_def(cfg, m.boss_id)
		lines = ["%s  (BOSS)" % m.label(), str(bd.get("text", "")), "Catches left: %d" % m.catches_needed]
	lines.append(catch_rule_text(m))
	lines.append("Damage: %d · Points: %d" % [combat.monster_damage(m), m.points(cfg)])
	for t in m.traits:
		lines.append(TRAIT_TEXT[t])
	lines.append("Odds now: 1 die %d%% · 2 dice %d%%" % [roundi(combat.odds(m.id, 1) * 100), roundi(combat.odds(m.id, 2) * 100)])
	return "\n".join(lines)

# ---- effects ---------------------------------------------------------------------------------------------------

## Spins the dice in `only` (all dice when empty), then shows their real faces.
## The spin faces use the UI's own randi, never the run's Rng (§12.2).
func _animate_roll(only: Array = []) -> void:
	var which: Array = only if not only.is_empty() else range(combat.dice.size())
	rolling = true
	_render_controls()
	_render_hint()
	for step in 9:
		for i in which:
			dice_views[i].texture = Art.die(randi_range(1, 6))
			dice_views[i].rotation = randf_range(-0.25, 0.25)
			dice_views[i].visible = true
		await get_tree().create_timer(0.045 + step * 0.008).timeout
	for i in which:
		dice_views[i].rotation = 0.0
		var tw := create_tween()
		dice_views[i].scale = Vector2(1.15, 1.15)
		tw.tween_property(dice_views[i], "scale", Vector2.ONE, 0.12)
	rolling = false
	_refresh()

## KAN-102: Lucky Coin. The coin is flicked up off the die, spins through the air (coin_flip.wav,
## COIN_AIR seconds of whoosh), lands on its result with a pass or fail sound, then the rest of the
## catch (`rest`) plays. Input waits (`rolling`) while it is in the air.
const COIN_AIR := 0.95
const COIN_HOLD := 0.45
const COIN_SIZE := 80.0
var _coin_landed := false

func _flip_coin_then(e: Dictionary, rest: Array) -> void:
	var heads := bool(e.heads)
	rolling = true
	_render_controls()
	_log("Lucky Coin flip on a %d: %s" % [int(e.die), "[color=#ffd35a]heads, Critical![/color]" if heads else "tails"])
	var coin := TextureRect.new()
	coin.name = "LuckyCoin"
	coin.texture = Art.coin("heads")
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	coin.size = Vector2(COIN_SIZE, COIN_SIZE)
	coin.pivot_offset = coin.size / 2
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var die := dice_views[0]
	var start := die.global_position + die.size / 2 - coin.size / 2 if die.is_inside_tree() else Vector2(PLAY_X + 330, 420)
	fx_layer.add_child(coin)
	coin.global_position = start
	_sfx("coin_flip")
	# Half-turns: an even count lands heads up, an odd count tails up.
	var turns := 12 if heads else 11
	var tw := create_tween().set_parallel(true)
	tw.tween_method(func(a: float): _coin_face(coin, a), 0.0, PI * turns, COIN_AIR)
	tw.tween_property(coin, "global_position:y", start.y - 230.0, COIN_AIR * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(coin, "global_position:y", start.y - 40.0, COIN_AIR * 0.5).set_delay(COIN_AIR * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	if not is_inside_tree():
		return
	_coin_face(coin, PI * turns)
	_sfx("coin_heads" if heads else "coin_tails")
	_pulse(coin)
	_float_text("HEADS!" if heads else "TAILS", coin.position + Vector2(-10, -60), Color("ffd35a") if heads else UITheme.TAN, 36)
	await get_tree().create_timer(COIN_HOLD).timeout
	if not is_inside_tree():
		return
	var fade := create_tween()
	fade.tween_property(coin, "modulate:a", 0.0, 0.3)
	fade.tween_callback(coin.queue_free)
	rolling = false
	_coin_landed = true
	_handle(rest)

## Shows the coin turned `angle` radians about its horizontal axis: squashed, edge-on near the turn.
func _coin_face(coin: TextureRect, angle: float) -> void:
	var c := cos(angle)
	if absf(c) < 0.25:
		coin.texture = Art.coin("edge")  # already a thin bar: no squash
		coin.scale.y = 1.0
	else:
		coin.texture = Art.coin("heads" if c > 0 else "tails")
		coin.scale.y = absf(c)

func _float_text(text: String, pos: Vector2, color: Color, size := 30) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", UITheme.INK)
	l.add_theme_constant_override("outline_size", 6)
	l.position = pos
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_layer.add_child(l)
	l.pivot_offset = Vector2(40, 20)
	l.scale = Vector2(0.6, 0.6)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(l, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", pos.y - 50, 0.9)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.5)
	tw.chain().tween_callback(l.queue_free)

## §15: a full Trophy row scored. The hand's name and payout always show as text; with the
## trophy_combo effect on (vfx/effects/trophy_combo.gd) the effect celebrates it instead.
func _on_trophy_hand(e: Dictionary) -> void:
	var hand := str(e.hand)
	var hold := 1.0
	if hand == "":
		_log("Trophy row: %s – no hand" % _codes_label(e.cards))
		_float_text("No hand", Vector2(TrophyRowView.X - 20, 330), UITheme.UMBER, 22)
	else:
		hold = TrophyCombo.duration(hand)
		var nm := Trophies.hand_name(cfg, hand)
		var pay := payout_text(e.paid)
		_log("[color=#ffd35a]%s! %s[/color] (%s)" % [nm, pay, _codes_label(e.cards)])
		if not VFXSettings.enabled(TrophyCombo.TOGGLE):
			_float_text("%s!  %s" % [nm.to_upper(), pay], Vector2(PLAY_X + 220, 330), TrophyRowView.TIER_COLORS.get(hand, UITheme.CREAM), 34)
		_sfx(TrophyCombo.SOUND.get(hand, "coin"))
	trophy_view.hold(e.cards, hold + 0.55)
	_trophy_busy_until = Time.get_ticks_msec() / 1000.0 + hold + 0.55

## What a scored hand paid, in words ("+1 catch attempt, +4 Block").
func payout_text(paid: Dictionary) -> String:
	var parts := []
	if int(paid.get("attempts", 0)) > 0:
		parts.append("+%d catch attempt" % int(paid.attempts))
	if int(paid.get("block", 0)) > 0:
		parts.append("+%d Block" % int(paid.block))
	if int(paid.get("max_health", 0)) > 0:
		parts.append("+%d max Health" % int(paid.max_health))
	if int(paid.get("heal", 0)) > 0:
		parts.append("+%d HP" % int(paid.heal))
	if int(paid.get("gold", 0)) > 0:
		parts.append("+%d gold" % int(paid.gold))
	if str(paid.get("relic", "")) != "":
		parts.append("relic: %s" % str(Relics.get_def(cfg, paid.relic).get("name", paid.relic)))
	return ", ".join(parts)

func _codes_label(codes: Array) -> String:
	return " ".join(codes.map(func(c): return Card.from_code(c).label()))

## The HANDS note: swings the chart open, or shut if it is open.
func _toggle_trophy_chart() -> void:
	if is_instance_valid(trophy_drawer) and not trophy_drawer.is_closing():
		trophy_drawer.close()
		return
	trophy_drawer = TrophyDrawer.open(self, cfg, _heading_for())

## The best hand a catch from the lineup could finish now (highlighted in the chart), or "".
func _heading_for() -> String:
	var row := combat.trophy_row.map(func(m): return m.card)
	var order := Trophies.order(cfg)
	var best := ""
	for m in combat.lineup:
		if m.is_boss:
			continue
		var h := Trophies.completes(cfg, row, m.card)
		if h != "" and (best == "" or order.find(h) < order.find(best)):
			best = h
	return best

## A copy of the caught Monster's card arcs to the Points counter and shrinks away.
## A caught card's flight to the Trophy row (or the points), in seconds.
const FLY_TIME := 0.55

func _fly_to_score(monster_id: int) -> void:
	for slot in lineup_box.get_children():
		for v in slot.get_children():
			if v is CardView and v.payload is Monster and v.payload.id == monster_id:
				var ghost := TextureRect.new()
				ghost.texture = v.texture
				ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				ghost.size = v.size
				ghost.global_position = v.global_position
				ghost.pivot_offset = v.size / 2
				ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
				fx_layer.add_child(ghost)
				var dest := lbl_points.global_position + Vector2(60, -40)
				var end_scale := Vector2(0.15, 0.15)
				var end_rot := -0.6
				# §15: a Monster that joins the Trophy row flies to its slot instead, shrinking to exactly
				# the slot's size and straightening, so it lands inside the dashed outline (KAN-171).
				# The outline stays until it lands; then the slot's own card takes its place.
				if _row_slot_for.has(monster_id) and trophy_view and trophy_view.visible:
					var si: int = mini(int(_row_slot_for[monster_id]), trophy_view.slots.size() - 1)
					var slot_ctl: Control = trophy_view.slots[si]
					end_scale = TrophyRowView.SLOT / v.size
					# The ghost scales about its centre, so its centre must end on the slot's centre.
					dest = slot_ctl.global_position + TrophyRowView.SLOT / 2.0 - v.size / 2.0
					end_rot = 0.0
					trophy_view.arrive(si, FLY_TIME)
				var tw := create_tween().set_parallel(true)
				tw.tween_property(ghost, "global_position", dest, FLY_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tw.tween_property(ghost, "scale", end_scale, FLY_TIME).set_ease(Tween.EASE_IN)
				tw.tween_property(ghost, "rotation", end_rot, FLY_TIME)
				tw.chain().tween_callback(ghost.queue_free)
				tw.chain().tween_callback(func(): _pulse(lbl_points))
				return

func _sfx(name: String) -> void:
	if game and game.get("audio"):
		game.audio.play(name)

func _pulse(c: Control) -> void:
	c.pivot_offset = c.size / 2
	c.scale = Vector2(1.3, 1.3)
	create_tween().tween_property(c, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK)

func _flash(color: Color) -> void:
	var r := ColorRect.new()
	r.color = color
	r.size = Vector2(W, H)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_layer.add_child(r)
	var tw := create_tween()
	tw.tween_property(r, "modulate:a", 0.0, 0.35)
	tw.tween_callback(r.queue_free)

## Slides a new hand card up from below with a short stagger.
func _deal_in(v: Control, index: int) -> void:
	var c: Control = v.content()
	if c == null:
		return
	c.modulate.a = 0.0
	c.position.y += 80
	var tw := create_tween().set_parallel(true)
	tw.tween_property(c, "position:y", c.position.y - 80, 0.22).set_delay(index * 0.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate:a", 1.0, 0.15).set_delay(index * 0.07)

func _shake_screen(strength: float) -> void:
	var tw := create_tween()
	for i in 6:
		tw.tween_property(self, "position", Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength, 0.03)
	tw.tween_property(self, "position", Vector2.ZERO, 0.04)

func _log(text: String) -> void:
	log_box.append_text(text + "\n")

# ---- overlay -----------------------------------------------------------------------------------------------------

# ---- construction ------------------------------------------------------------------------------------------------

func _build_ui() -> void:
	size = Vector2(W, H)

	# Left stats panel
	var panel := PanelContainer.new()
	panel.position = Vector2(12, 12)
	panel.custom_minimum_size = Vector2(254, H - 24)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)
	var title := LogoView.fit(230, 84)  # KAN-115
	title.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(title)
	lbl_fight = _label(col, 22, UITheme.TAN)
	lbl_hp = _label(col, 26)
	bar_hp = ProgressBar.new()
	bar_hp.custom_minimum_size = Vector2(0, 18)
	bar_hp.show_percentage = false
	col.add_child(bar_hp)
	lbl_block = _label(col, 26, Color("9fb3c6"))
	lbl_gold = _label(col, 26, Color("ffd35a"))
	lbl_points = _label(col, 26)
	lbl_attempts = _label(col, 24)
	lbl_turn = _label(col, 24, Color("ff7b54"))
	lbl_piles = _label(col, 20, UITheme.TAN)
	lbl_relics = RichTextLabel.new()  # KAN-107: each relic name in its rarity colour
	lbl_relics.bbcode_enabled = true
	lbl_relics.fit_content = true
	lbl_relics.scroll_active = false
	lbl_relics.add_theme_font_size_override("normal_font_size", 20)
	lbl_relics.add_theme_color_override("default_color", UITheme.TAN)
	col.add_child(lbl_relics)
	lbl_relics.custom_minimum_size = Vector2(230, 0)
	lbl_relics.mouse_filter = Control.MOUSE_FILTER_STOP
	lbl_team = _label(col, 20, Color("8fd18f"))
	lbl_team.autowrap_mode = TextServer.AUTOWRAP_WORD
	lbl_team.custom_minimum_size = Vector2(230, 0)
	lbl_team.mouse_filter = Control.MOUSE_FILTER_STOP
	lbl_team.visible = false
	log_box = RichTextLabel.new()
	log_box.bbcode_enabled = true
	log_box.scroll_following = true
	log_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(log_box)

	# Monster lineup
	lineup_box = HBoxContainer.new()
	lineup_box.position = Vector2(PLAY_X, 8)
	# KAN-043: ends left of the global ? / Settings buttons (top right) so a 5-Monster lineup's
	# intents are never under them.
	lineup_box.custom_minimum_size = Vector2(LINEUP_RIGHT - PLAY_X, 350)
	lineup_box.alignment = BoxContainer.ALIGNMENT_CENTER
	lineup_box.add_theme_constant_override("separation", 22)
	add_child(lineup_box)

	# Dice tray
	var tray := PanelContainer.new()
	tray.position = Vector2(PLAY_X + 10, 372)
	tray.custom_minimum_size = Vector2(700, 168)
	tray.add_theme_stylebox_override("panel", UITheme.box(Color(0.1, 0.06, 0.05, 0.55), Color("5a2314"), 3, 10, false))
	add_child(tray)
	var tray_row := HBoxContainer.new()
	tray_row.add_theme_constant_override("separation", 18)
	tray.add_child(tray_row)
	var info_col := VBoxContainer.new()
	info_col.custom_minimum_size = Vector2(380, 0)
	tray_row.add_child(info_col)
	lbl_target = _label(info_col, 26)
	lbl_preview = _label(info_col, 34)
	lbl_hint = _label(info_col, 22, UITheme.TAN)
	# KAN-085: tray text never widens the column (that pushed the dice under the buttons).
	for l in [lbl_target, lbl_preview, lbl_hint]:
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	dice_box = HBoxContainer.new()
	dice_box.add_theme_constant_override("separation", 12)
	tray_row.add_child(dice_box)
	for i in 2:
		var dv := TextureRect.new()
		dv.custom_minimum_size = Vector2(128, 128)
		dv.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		dv.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		dv.pivot_offset = Vector2(64, 64)
		dv.mouse_filter = Control.MOUSE_FILTER_STOP
		dv.visible = false
		var idx := i
		dv.gui_input.connect(func(ev):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				_on_die_clicked(idx))
		dice_box.add_child(dv)
		dice_views.append(dv)

	# Buttons
	var btns := VBoxContainer.new()
	btns.position = Vector2(PLAY_X + 730, 372)
	btns.custom_minimum_size = Vector2(250, 168)
	btns.add_theme_constant_override("separation", 6)
	add_child(btns)
	var roll_row := HBoxContainer.new()
	roll_row.add_theme_constant_override("separation", 6)
	btns.add_child(roll_row)
	btn_roll1 = _button("Roll 1 die", func(): _roll(1))
	btn_roll2 = _button("Roll 2 dice", func(): _roll(2))
	btn_roll1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_roll2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roll_row.add_child(btn_roll1)
	roll_row.add_child(btn_roll2)
	btn_catch = _button("CATCH!", _confirm)
	btn_catch.add_theme_font_size_override("font_size", 34)
	btn_catch.add_theme_stylebox_override("normal", UITheme.box(Color("3d6b2a"), UITheme.DARK, 3, 10))
	btn_catch.add_theme_stylebox_override("hover", UITheme.box(UITheme.GOOD, UITheme.DARK, 3, 10))
	btns.add_child(btn_catch)
	btn_end = _button("End Turn", _end_turn)
	btn_end.add_theme_stylebox_override("normal", UITheme.box(Color("7a2a1a"), UITheme.DARK, 3, 10))
	btn_end.add_theme_stylebox_override("hover", UITheme.box(UITheme.ORANGE, UITheme.DARK, 3, 10))
	btns.add_child(btn_end)
	btn_relic = _button("Loaded Die", func(): _use_relic("loaded_die"))
	btn_relic.position = Vector2(PLAY_X + 730, 664)
	btn_relic.visible = false
	add_child(btn_relic)
	nudge_box = HBoxContainer.new()
	nudge_box.position = Vector2(PLAY_X + 730, 612)
	nudge_box.add_theme_constant_override("separation", 6)
	nudge_box.visible = false
	add_child(nudge_box)
	btn_nudge_down = _button("Prowler −1", func(): _use_companion_nudge(-1))
	btn_nudge_up = _button("Prowler +1", func(): _use_companion_nudge(1))
	for b in [btn_nudge_down, btn_nudge_up]:
		b.custom_minimum_size = Vector2(122, 44)
		b.add_theme_font_size_override("font_size", 18)
		b.clip_text = true
		nudge_box.add_child(b)

	# Hand + card options
	hand_box = HBoxContainer.new()
	hand_box.position = Vector2(PLAY_X + 10, 556)
	hand_box.custom_minimum_size = Vector2(560, 150)
	hand_box.add_theme_constant_override("separation", 14)
	add_child(hand_box)
	options_box = GridContainer.new()
	options_box.columns = 2
	# KAN-107 (playtest): the box itself never takes the mouse – only its buttons do. As a "pass"
	# container it swallowed clicks on the companion nudge buttons under it after it closed.
	options_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	options_box.position = Vector2(PLAY_X + 560, 566)
	options_box.add_theme_constant_override("h_separation", 8)
	options_box.add_theme_constant_override("v_separation", 8)
	add_child(options_box)

	# KAN-107 (playtest): the rule break sat at y 340, under the lineup, where a long boss caption
	# (Critical: 6 or doubles or 5 + heads ×N, ⚔ per try) ran into it. It now mirrors the seal panel:
	# a wrapped box left of the boss card (the Joker fights alone, so that side is always free).
	rule_panel = PanelContainer.new()
	rule_panel.position = Vector2(PLAY_X + 10, 70)
	rule_panel.custom_minimum_size = Vector2(RULE_W, 0)
	rule_panel.add_theme_stylebox_override("panel", UITheme.box(Color(0.14, 0.1, 0.02, 0.92), Color("ffd35a"), 3, 8))
	rule_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule_panel.visible = false
	add_child(rule_panel)
	lbl_rule = Label.new()
	lbl_rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_rule.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_rule.custom_minimum_size = Vector2(RULE_W - 24, 0)
	lbl_rule.add_theme_font_size_override("font_size", 22)
	lbl_rule.add_theme_color_override("font_color", Color("ffd35a"))
	rule_panel.add_child(lbl_rule)

	# §15 Trophy row: the strip right of the lineup, under the ? / Menu buttons (x 1136–1272, y 54–360).
	trophy_view = TrophyRowView.new().setup(cfg, combat)
	trophy_view.open_chart.connect(_toggle_trophy_chart)
	add_child(trophy_view)

	hint_frame = Panel.new()
	var fs := StyleBoxFlat.new()
	fs.draw_center = false
	fs.border_color = Color("ffd35a")
	fs.set_border_width_all(4)
	fs.set_corner_radius_all(10)
	hint_frame.add_theme_stylebox_override("panel", fs)
	hint_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_frame.visible = false
	add_child(hint_frame)
	hint_panel = PanelContainer.new()
	# KAN-042: between the hand (at most 4 cards) and the right column, so it never covers the
	# Loaded Die button (bottom right). Card options open here too, but the box hides while they show.
	hint_panel.position = Vector2(PLAY_X + 455, 556)
	hint_panel.custom_minimum_size = Vector2(250, 0)
	hint_panel.add_theme_stylebox_override("panel", UITheme.box(Color("2b2140"), Color("ffd35a"), 3, 10))
	hint_panel.visible = false
	add_child(hint_panel)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 0)
	hint_panel.add_child(hv)
	var head := HBoxContainer.new()
	hv.add_child(head)
	var tip_title := _label(head, 18, Color("ffd35a"))
	tip_title.text = "TIP"
	tip_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hide := Button.new()
	hide.text = "Hide tips"
	hide.name = "HideTips"
	hide.flat = true
	hide.add_theme_font_size_override("font_size", 16)
	hide.pressed.connect(func():
		Hints.hide_for_good()
		_render_hint())
	head.add_child(hide)
	lbl_tip = _label(hv, 19)
	lbl_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_tip.custom_minimum_size = Vector2(234, 0)

	fx_layer = Control.new()
	fx_layer.size = Vector2(W, H)
	fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fx_layer)

func _label(parent: Control, font_size := 26, color := UITheme.CREAM) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	return b

# ---- helpers ----------------------------------------------------------------------------------------------------

func _monster_by_id(id: int) -> Monster:
	var m := combat.find_monster(id)
	if m:
		return m
	for c in combat.caught:
		if c.id == id:
			return c
	return null

func _card_label(uid: int) -> String:
	for c in player.deck:
		if c.uid == uid:
			return c.label()
	return "?"

static func _dice_str(d: Array) -> String:
	return "[" + ", ".join(d.map(func(x): return str(x))) + "]"

## Screenshot helper used by Game's --demo: target a Monster, roll 2 dice, select a card.
func demo() -> void:
	_handle(combat.select_target(combat.lineup[mini(1, combat.lineup.size() - 1)].id))
	_roll(2)
	await get_tree().create_timer(0.8).timeout
	selected_card_uid = combat.piles.hand[0].uid
	_refresh()
