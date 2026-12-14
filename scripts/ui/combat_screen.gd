## First-playable combat screen (KAN-030): a chain of Act 1 fights using the real core rules.
## Presentation only – all rules live in scripts/core (Combat, CardPlay, ...). This script reads
## combat state, sends actions, and animates the returned events.
extends Control

const FAMILY := ["Prowler", "Shellback", "Bloomslime", "Gemling"]
const TRAIT_TEXT := {
	"fierce": "Fierce: +1 damage",
	"armored": "Armored: needs 2 catches",
	"regenerate": "Regenerate: returns your latest catch",
	"treasure": "Treasure: gold when caught",
}
const W := 1280
const H := 720
const PLAY_X := 280  # left edge of the play area (right of the stats panel)

var cfg: GameConfig
var rng: Rng
var run_seed: int
var player: PlayerState
var combat: Combat
var fight_no := 0
var current_act := 0
var current_def := {}
var total_points := 0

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
var lbl_relics: Label
var btn_relic: Button
var lbl_fight: Label
var lbl_target: Label
var lbl_preview: Label
var lbl_hint: Label
var lbl_rule: Label
var log_box: RichTextLabel
var btn_roll1: Button
var btn_roll2: Button
var btn_catch: Button
var btn_end: Button
var overlay: Control
var dice_views: Array[TextureRect] = []

func _ready() -> void:
	theme = UITheme.build()
	cfg = GameConfig.default_config()
	run_seed = _seed_from_args()
	_build_ui()
	_new_run()
	var shot := _arg("shot")
	if shot != "":
		_screenshot_mode(shot)

# ---- run / fight flow ------------------------------------------------------------------------------

func _new_run() -> void:
	rng = Rng.new(run_seed)
	player = PlayerState.new_run(cfg)
	# Debug/testing: --relics=loaded_die,lucky_coin grants relics at run start.
	for id in _arg("relics").split(",", false):
		Relics.acquire(cfg, player, id)
	fight_no = 0
	total_points = 0
	log_box.clear()
	_log("[color=#e4c19c]New run · seed %d[/color]" % run_seed)
	_next_fight()

func _next_fight() -> void:
	fight_no += 1
	var def := {}
	if fight_no == 1 and bool(cfg.get_value("encounters.use_first_fight", false)):
		def = Encounter.fixed(cfg, "first_fight")
	var boss_act := _arg("boss")
	if boss_act != "" and fight_no == 1:
		def = Bosses.encounter_def(cfg, rng, clampi(int(boss_act), 0, 2))
	elif def.is_empty() and fight_no % 4 == 0:
		def = Bosses.encounter_def(cfg, rng, 0)  # slice: every 4th fight is the Act 1 boss
	if def.is_empty():
		def = Encounter.generate(cfg, rng, 0, Encounter.NORMAL)
	current_act = int(def.act)
	current_def = def
	combat = Encounter.make_combat(cfg, rng, player, def)
	Relics.apply_to_combat(cfg, combat)
	selected_card_uid = -1
	pending_play = {}
	_close_overlay()
	_log("[color=#c08b4c]— Fight %d%s —[/color]" % [fight_no, " · BOSS" if def.get("boss", "") != "" else ""])
	_handle(combat.start())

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
	if rolling:
		return
	_clear_card_selection()
	_handle(combat.end_turn())

func _on_hand_card_clicked(view: CardView) -> void:
	if combat.is_over() or rolling:
		return
	var c: Card = view.payload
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

func _clear_card_selection() -> void:
	selected_card_uid = -1
	pending_play = {}

# ---- event handling ---------------------------------------------------------------------------------------

func _handle(events: Array) -> void:
	var roll_anim := false
	for e in events:
		match e.type:
			"error":
				_float_text(str(e.reason).capitalize(), Vector2(PLAY_X + 340, 430), UITheme.TAN)
			"turn_start":
				_log("Turn %d" % e.turn)
			"roll":
				roll_anim = true
				_log("Rolled %s" % _dice_str(e.dice))
			"card_played":
				_log("Played %s (%s)" % [_card_label(e.card), e.play.type])
			"dice":
				pass
			"block":
				_float_text("+%d Block" % e.amount, Vector2(140, 230), Color("9fb3c6"))
			"heal":
				if e.amount > 0:
					_float_text("+%d HP" % e.amount, Vector2(140, 190), UITheme.GOOD)
			"gold":
				_float_text("+%d Gold" % e.amount, Vector2(140, 270), Color("ffd35a"))
				_log("+%d gold (%s)" % [e.amount, e.source])
			"catch_attempt":
				var m := _monster_by_id(e.monster)
				var name := m.label() if m else "?"
				if e.success:
					var how := "CRITICAL!" if e.critical else "EXACT!"
					_float_text(how, Vector2(PLAY_X + 330, 400), Color("ffd35a"), 40)
					_log("[color=#7ed957]%s %s on %s[/color]" % [_dice_str(e.dice), how.to_lower(), name])
				else:
					_float_text("Miss", Vector2(PLAY_X + 330, 400), UITheme.TAN, 36)
					_log("%s missed %s" % [_dice_str(e.dice), name])
			"armor_broken":
				_float_text("Armor broken!", Vector2(PLAY_X + 330, 300), Color("9fb3c6"), 32)
				_log("Armor broken")
			"monster_hit":
				pass
			"caught":
				var cm := _monster_by_id(e.monster)
				total_points += int(e.points)
				_float_text("+%d pts" % e.points, Vector2(PLAY_X + 360, 250), Color("ffd35a"), 34)
				_log("[color=#ffd35a]Caught %s (+%d)[/color]" % [cm.label() if cm else "?", e.points])
			"damage":
				if e.taken > 0:
					_float_text("-%d HP" % e.taken, Vector2(140, 190), UITheme.RED, 40)
					_shake_screen(min(12.0, 3.0 + e.taken))
				_log("Monsters hit for %d (%d blocked)" % [e.amount, e.blocked])
			"cursed":
				_float_text("Cursed!", Vector2(PLAY_X + 120, 520), Color("c7a4ff"), 32)
				_log("[color=#c7a4ff]The Witch Queen curses %s[/color]" % _card_label(e.card))
			"rule_break":
				_float_text("RULE BREAK", Vector2(PLAY_X + 300, 330), Color("ffd35a"), 40)
				_log("[color=#ffd35a]Rule break: %s[/color]" % e.text)
			"confirm_roll":
				_log("Confirmation roll: %d %s" % [e.die, "(6!)" if e.die == 6 else "(not a 6)"])
			"monster_enters":
				if e.has("summoned_by"):
					_float_text("Summon!", Vector2(PLAY_X + 330, 120), UITheme.ORANGE, 32)
					_log("The King summons a minion")
			"regenerate":
				_float_text("Regenerate!", Vector2(PLAY_X + 330, 300), UITheme.ORANGE, 32)
				_log("A Monster regenerated and returned to the deck")
			"victory":
				_on_victory()
			"defeat":
				_on_defeat()
	if roll_anim:
		_animate_roll()
	_refresh()

func _on_victory() -> void:
	var was_boss := combat.caught.any(func(m): return m.is_boss)
	var pts := combat.points_earned()
	combat.finish()
	var type: String = current_def.get("type", Encounter.NORMAL)
	var r := Rewards.grant(cfg, rng, player, type, current_act, pts)
	if r.heal_next_act:
		player.heal(player.max_health)  # slice: no next Act yet, heal now
	_log("[color=#7ed957]Victory! +%d gold[/color]" % r.gold)
	var lines := ["Points: %d  →  +%d gold" % [pts, r.point_gold]]
	if r.bonus_gold > 0:
		lines.append("%s bonus: +%d gold" % [type.capitalize(), r.bonus_gold])
	if r.relic_gold > 0:
		lines.append("Trophy Case: +%d gold" % r.relic_gold)
	if r.relic != "":
		var rd := Relics.get_def(cfg, r.relic)
		lines.append("New relic: %s – %s" % [rd.name, rd.text])
		_log("[color=#c7a4ff]Relic: %s[/color]" % rd.name)
	lines.append("Choose a card to add to your deck:")
	_show_overlay("BOSS DEFEATED!" if was_boss else "ENCOUNTER WON", "\n".join(lines), "Skip card", _next_fight, r.card_choices)

func _take_reward(code: String) -> void:
	var c := Rewards.take_card(player, code)
	_log("Added %s to your deck" % c.label())
	_next_fight()

func _on_defeat() -> void:
	_log("[color=#bf1929]Defeated.[/color]")
	_show_overlay("DEFEATED", "Fights won: %d\nTotal points: %d\nSeed: %d" % [
		fight_no - 1, total_points, run_seed], "New Run", func():
			run_seed = randi() % 1000000
			_new_run())

# ---- rendering ---------------------------------------------------------------------------------------------

func _refresh() -> void:
	_render_stats()
	_render_lineup()
	_render_dice()
	_render_hand()
	_render_controls()

func _render_stats() -> void:
	lbl_fight.text = "Act %d · %s\nFight %d · Turn %d" % [current_act + 1, cfg.act(current_act).name, fight_no, combat.turn]
	lbl_hp.text = "Health  %d / %d" % [player.health, player.max_health]
	bar_hp.max_value = player.max_health
	bar_hp.value = player.health
	lbl_block.text = "Block   %d" % player.block
	lbl_gold.text = "Gold    %d" % player.gold
	lbl_points.text = "Points  %d" % total_points
	lbl_attempts.text = "Catches left  " + "●".repeat(combat.attempts_left) + "○".repeat(maxi(0, combat.attempts_per_turn() - combat.attempts_left))
	lbl_piles.text = "Deck %d · Discard %d\nMonsters left %d" % [combat.piles.draw_pile.size(), combat.piles.discard_pile.size(), combat.encounter_deck.size()]
	lbl_turn.text = "Incoming damage  %d" % combat.total_intent()
	var names := player.relics.map(func(id): return Relics.get_def(cfg, id).get("name", id))
	lbl_relics.text = "Relics: " + (", ".join(names) if not names.is_empty() else "none")
	lbl_relics.tooltip_text = "\n".join(player.relics.map(func(id): return "%s: %s" % [Relics.get_def(cfg, id).name, Relics.get_def(cfg, id).text]))

func _render_lineup() -> void:
	for c in lineup_box.get_children():
		c.queue_free()
	var factor := 2.0 if combat.lineup_size <= 3 else 1.5
	for m in combat.lineup:
		var slot := VBoxContainer.new()
		slot.alignment = BoxContainer.ALIGNMENT_CENTER
		slot.add_theme_constant_override("separation", 2)
		var intent := Label.new()
		intent.text = "⚔ %d" % int(combat.intents.get(m.id, combat.monster_damage(m)))
		intent.add_theme_font_size_override("font_size", 30)
		intent.add_theme_color_override("font_color", Color("ff7b54"))
		intent.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		intent.z_index = 2
		slot.add_child(intent)
		var v := CardView.new().setup(Art.monster(m), factor, m)
		if m.is_elite:
			v.add_layer(Art.overlay("elite"))
		if m.traits.has(Monster.ARMORED) and not m.armored_intact:
			v.add_layer(Art.overlay("armor-broken"))
		v.selected = m.id == combat.target_id
		v.tooltip_text = _monster_tooltip(m)
		v.clicked.connect(_on_monster_clicked)
		slot.add_child(v)
		var info := HBoxContainer.new()
		info.alignment = BoxContainer.ALIGNMENT_CENTER
		for t in m.traits:
			var icon := TextureRect.new()
			icon.texture = Art.trait_icon(t)
			icon.custom_minimum_size = Vector2(32, 32)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.tooltip_text = TRAIT_TEXT[t]
			info.add_child(icon)
		var need := Label.new()
		need.text = ("need 6 / doubles" if m.is_ace() else "need %d" % m.value(cfg))
		if m.catches_needed > 1:
			need.text += " ×%d" % m.catches_needed
		need.add_theme_font_size_override("font_size", 22)
		need.add_theme_color_override("font_color", UITheme.TAN)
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
		else:
			dv.visible = false
	lbl_rule.visible = not combat.active_rule.is_empty()
	if lbl_rule.visible:
		lbl_rule.text = "RULE BREAK: " + str(combat.active_rule.text)
	var m := combat.target()
	if m == null:
		lbl_target.text = "Pick a Monster to catch"
		lbl_preview.text = ""
	else:
		var o1 := roundi(combat.odds(m.id, 1) * 100)
		var o2 := roundi(combat.odds(m.id, 2) * 100)
		var fam: String = "" if m.is_boss else FAMILY[m.card.suit]
		lbl_target.text = "Target %s %s\n1 die %d%%  ·  2 dice %d%%" % [m.label(), fam, o1, o2]
		if combat.has_roll() and not rolling:
			var p := combat.preview()
			var total := CatchRules.total(combat.dice)
			if p.success:
				lbl_preview.text = "Total %d · %s" % [total, "CRITICAL!" if p.critical else "EXACT!"]
				lbl_preview.add_theme_color_override("font_color", UITheme.GOOD)
			else:
				lbl_preview.text = "Total %d · miss" % total
				lbl_preview.add_theme_color_override("font_color", Color("ff9a7a"))
		else:
			lbl_preview.text = ""
	if awaiting_die:
		lbl_hint.text = "Click a die" + (" for the Loaded Die" if pending_play.has("_relic") else "")
	elif pending_play.get("_await", "") == "face":
		lbl_hint.text = "Ace: choose a face"
	elif combat.has_roll():
		lbl_hint.text = "Play cards to bend the dice, then Catch!"
	elif combat.target() != null and combat.attempts_left > 0:
		lbl_hint.text = "Roll 1 or 2 dice"
	elif combat.attempts_left == 0:
		lbl_hint.text = "No catches left – End Turn"
	else:
		lbl_hint.text = ""

func _render_hand() -> void:
	for c in hand_box.get_children():
		c.queue_free()
	for c in combat.piles.hand:
		var v := CardView.new().setup(Art.card(c), 1.0, c)
		v.selected = c.uid == selected_card_uid
		v.dimmed = c.cursed
		if c.cursed:
			v.add_layer(Art.overlay("cursed"))
		v.tooltip_text = _card_tooltip(c)
		v.clicked.connect(_on_hand_card_clicked)
		hand_box.add_child(v)
	for c in options_box.get_children():
		c.queue_free()
	if selected_card_uid < 0:
		return
	var card := combat.piles.find_in_hand(selected_card_uid)
	if card == null:
		return
	if pending_play.get("_await", "") == "face":
		for f in range(1, 7):
			var b := _button(str(f), func(): _choose_face(f))
			options_box.add_child(b)
		return
	for opt in _card_options(card):
		var b := _button(opt.label, func(): _choose_option(opt))
		b.disabled = not opt.enabled
		b.tooltip_text = opt.get("why", "")
		options_box.add_child(b)

func _render_controls() -> void:
	var active := combat.phase == Combat.Phase.ACTION and not rolling
	btn_roll1.disabled = not (active and combat.target() != null and not combat.has_roll() and combat.attempts_left > 0)
	btn_roll2.disabled = btn_roll1.disabled
	btn_catch.disabled = not (active and combat.has_roll())
	btn_end.disabled = not active
	var uses := int(combat.relic_uses.get("loaded_die", 0))
	btn_relic.visible = player.has_relic("loaded_die")
	btn_relic.text = "Loaded Die → 6 (%d)" % uses
	btn_relic.disabled = not (active and combat.has_roll() and uses > 0)

# ---- card options -------------------------------------------------------------------------------------------

func _card_options(card: Card) -> Array:
	var opts := []
	var d := combat.dice
	var sample := 0 if d.size() > 0 else -1
	var nudge_amt := int(combat.mods.nudge_amount) if int(combat.mods.nudge_amount) > 0 else cfg.num("card_play.sharpen_nudge_amount")
	if CardPlay.can_fix(card, cfg):
		var lbl := "Fix (any face)" if card.is_ace() else "Fix → %d" % card.rank
		opts.append({"label": lbl, "play": {"type": "fix"}, "needs_die": true, "needs_face": card.is_ace(),
			"enabled": not d.is_empty(), "why": "Roll first"})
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
			opts.append({"label": "Mend +%d HP" % CardPlay.mend_amount(card, cfg), "play": {"type": "mend"}, "enabled": true})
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
	if m.is_ace():
		lines.append("Catch: Critical only (6 on one die, or doubles)")
	else:
		lines.append("Catch: total %d, or a Critical (6 on one die / doubles)" % m.value(cfg))
	lines.append("Damage: %d · Points: %d" % [combat.monster_damage(m), m.points(cfg)])
	for t in m.traits:
		lines.append(TRAIT_TEXT[t])
	lines.append("Odds now: 1 die %d%% · 2 dice %d%%" % [roundi(combat.odds(m.id, 1) * 100), roundi(combat.odds(m.id, 2) * 100)])
	return "\n".join(lines)

# ---- effects ---------------------------------------------------------------------------------------------------

func _animate_roll() -> void:
	rolling = true
	_render_controls()
	for step in 9:
		for i in combat.dice.size():
			dice_views[i].texture = Art.die(randi_range(1, 6))
			dice_views[i].rotation = randf_range(-0.25, 0.25)
			dice_views[i].visible = true
		await get_tree().create_timer(0.045 + step * 0.008).timeout
	for i in combat.dice.size():
		dice_views[i].rotation = 0.0
		var tw := create_tween()
		dice_views[i].scale = Vector2(1.15, 1.15)
		tw.tween_property(dice_views[i], "scale", Vector2.ONE, 0.12)
	rolling = false
	_refresh()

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

func _shake_screen(strength: float) -> void:
	var tw := create_tween()
	for i in 6:
		tw.tween_property(self, "position", Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength, 0.03)
	tw.tween_property(self, "position", Vector2.ZERO, 0.04)

func _log(text: String) -> void:
	log_box.append_text(text + "\n")

# ---- overlay -----------------------------------------------------------------------------------------------------

func _show_overlay(title: String, body: String, button: String, action: Callable, card_choices: Array = []) -> void:
	_close_overlay()
	overlay = ColorRect.new()
	overlay.color = Color(0.05, 0.02, 0.02, 0.7)
	overlay.size = Vector2(W, H)
	add_child(overlay)
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(440, 0)
	overlay.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 56)
	t.add_theme_color_override("font_color", Color("ffd35a"))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var b := Label.new()
	b.text = body
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(b)
	if not card_choices.is_empty():
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 18)
		for code in card_choices:
			var card := Card.from_code(code)
			var cv := CardView.new().setup(Art.card(card), 1.5, card)
			cv.tooltip_text = _card_tooltip(card)
			cv.clicked.connect(func(_v): _take_reward(code))
			row.add_child(cv)
		v.add_child(row)
	v.add_child(_button(button, action))
	await get_tree().process_frame
	p.position = (Vector2(W, H) - p.size) / 2
	p.pivot_offset = p.size / 2
	p.scale = Vector2(0.7, 0.7)
	create_tween().tween_property(p, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _close_overlay() -> void:
	if overlay:
		overlay.queue_free()
		overlay = null

# ---- construction ------------------------------------------------------------------------------------------------

func _build_ui() -> void:
	size = Vector2(W, H)
	var bg := ColorRect.new()
	bg.size = Vector2(W, H)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/table_background.gdshader")
	bg.material = mat
	add_child(bg)

	# Left stats panel
	var panel := PanelContainer.new()
	panel.position = Vector2(12, 12)
	panel.custom_minimum_size = Vector2(254, H - 24)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)
	var title := Label.new()
	title.text = "MONSTER'S\nGAMBIT"
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color("ffd35a"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
	lbl_relics = _label(col, 20, Color("c7a4ff"))
	lbl_relics.autowrap_mode = TextServer.AUTOWRAP_WORD
	lbl_relics.custom_minimum_size = Vector2(230, 0)
	lbl_relics.mouse_filter = Control.MOUSE_FILTER_STOP
	log_box = RichTextLabel.new()
	log_box.bbcode_enabled = true
	log_box.scroll_following = true
	log_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(log_box)

	# Monster lineup
	lineup_box = HBoxContainer.new()
	lineup_box.position = Vector2(PLAY_X, 8)
	lineup_box.custom_minimum_size = Vector2(W - PLAY_X - 12, 350)
	lineup_box.alignment = BoxContainer.ALIGNMENT_CENTER
	lineup_box.add_theme_constant_override("separation", 28)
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

	# Hand + card options
	hand_box = HBoxContainer.new()
	hand_box.position = Vector2(PLAY_X + 10, 556)
	hand_box.custom_minimum_size = Vector2(560, 150)
	hand_box.add_theme_constant_override("separation", 14)
	add_child(hand_box)
	options_box = GridContainer.new()
	options_box.columns = 2
	options_box.position = Vector2(PLAY_X + 560, 566)
	options_box.add_theme_constant_override("h_separation", 8)
	options_box.add_theme_constant_override("v_separation", 8)
	add_child(options_box)

	lbl_rule = Label.new()
	lbl_rule.position = Vector2(PLAY_X + 10, 340)
	lbl_rule.custom_minimum_size = Vector2(700, 0)
	lbl_rule.add_theme_font_size_override("font_size", 24)
	lbl_rule.add_theme_color_override("font_color", Color("ffd35a"))
	lbl_rule.visible = false
	add_child(lbl_rule)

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

func _arg(name: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.split("=", true, 1)[1]
		if a == "--" + name:
			return "1"
	return ""

func _seed_from_args() -> int:
	var s := _arg("seed")
	if s != "":
		return int(s) if s.is_valid_int() else Rng.hash_string(s)
	randomize()
	return randi() % 1000000

## `--shot=path [--demo]`: optionally plays a few actions, saves a screenshot, and quits.
func _screenshot_mode(path: String) -> void:
	await get_tree().create_timer(0.4).timeout
	if _arg("win") != "":  # screenshot helper: catch everything to reach the reward screen
		combat.encounter_deck.clear()
		for m in combat.lineup.duplicate():
			combat.attempts_left = 3
			combat.select_target(m.id)
			combat.roll(1)
			combat.dice = [6]
			_handle(combat.confirm())
		await get_tree().create_timer(0.6).timeout
	if _arg("demo") != "":
		_handle(combat.select_target(combat.lineup[1].id))
		_roll(2)
		await get_tree().create_timer(0.8).timeout
		selected_card_uid = combat.piles.hand[0].uid
		_refresh()
		await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()
