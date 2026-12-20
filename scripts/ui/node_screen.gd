## Reward / Shop / Rest / Treasure screens (KAN-021). One script, one layout per run.screen.
extends Control

const SUITS := ["Spades", "Clubs", "Hearts", "Diamonds"]
const POWER_TEXT := {
	"Spades": "Fix or Shift (2-6) / Reroll / Sharpen (7+)",
	"Clubs": "Guard: block damage",
	"Hearts": "Mend: heal",
	"Diamonds": "Loot: gain gold",
}
const AREA_X := 290.0
## Width of a companion row: fits beside the 3-card draft on the reward screen (§13).
const COMPANION_W := 390.0

var game: Node
var run: Run
var body: VBoxContainer
## The level-up banner while it shows (KAN-064), for tests.
var level_banner: Control
var msg: Label
## The run.screen this layout was built for. An action that ends the node (a Rest upgrade) moves the
## run on, and the refresh then hands over to the right screen instead of an empty one (KAN-065).
var shown_screen := ""

func setup(game_in: Node, run_in: Run) -> void:
	game = game_in
	run = run_in

func _ready() -> void:
	_build()
	if run.screen == "reward" and not run.reward.get("companion_levels", []).is_empty():
		_level_banner(run.reward.companion_levels)

func _build() -> void:
	shown_screen = run.screen
	for tw in growth_tweens:  # KAN-107: a rebuild mid-animation (choosing a card) shows the end state
		tw.kill()
	growth_tweens.clear()
	Companions.sync_bonds(run.player)
	for ch in get_children():
		if ch != level_banner:  # the level-up banner outlives a refresh, e.g. keeping a companion (KAN-066)
			ch.queue_free()
	SidePanel.build(game, run, self)
	body = VBoxContainer.new()
	body.position = Vector2(AREA_X, 20)
	body.custom_minimum_size = Vector2(970, 680)
	body.add_theme_constant_override("separation", 14)
	add_child(body)
	match run.screen:
		"reward": _reward()
		"shop": _shop()
		"rest": _rest()
		"treasure": _treasure()
	# KAN-088: beside the title, not under the body: a full shop pushed it off the bottom of the screen.
	msg = _label(self, "", 24, UITheme.ORANGE)
	msg.position = Vector2(AREA_X + 420, 34)
	msg.size = Vector2(1128 - (AREA_X + 420), 36)  # ends left of the global ? / Menu buttons (start at 1144)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	msg.clip_text = true
	if level_banner != null and is_instance_valid(level_banner):
		move_child(level_banner, -1)

func _refresh() -> void:
	if run.screen != shown_screen:
		game.show_current()
		return
	_build()

func _say(err: String) -> void:
	if err != "":
		msg.text = err.capitalize()

# ---- reward -----------------------------------------------------------------------------------------

var picked_card := ""  # KAN-107: the drafted card chosen but not yet taken

func _reward() -> void:
	var r: Dictionary = run.reward
	var boss: bool = run.encounter_def.get("type", "") == Encounter.BOSS
	_title("BOSS DEFEATED!" if boss else ("ELITE DEFEATED!" if run.encounter_def.get("type", "") == Encounter.ELITE else "ENCOUNTER WON"))
	var lines := ["Points  %d  →  +%d gold" % [run.combat.points_earned(), r.point_gold]]
	if run.combat.gold_gained > 0:
		lines.append("Looted during the fight  +%d gold" % run.combat.gold_gained)
	if r.bonus_gold > 0:
		lines.append("Bonus  +%d gold" % r.bonus_gold)
	if r.relic_gold > 0:
		lines.append("Relics  +%d gold" % r.relic_gold)
	if int(r.get("relic_heal", 0)) > 0:
		lines.append("Relics  +%d health" % int(r.relic_heal))
	# §13.8: the gold lines with the team's XP fill beside them.
	var top := _row(body, 30)
	# More than 3 lines go in two columns, so a crowded Elite/Boss reward still fits the screen.
	var gold := _row(top, 24)
	gold.custom_minimum_size = Vector2(500, 0)
	gold.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var half := lines.size() if lines.size() <= 3 else ceili(lines.size() / 2.0)
	_label(gold, "\n".join(lines.slice(0, half)), 28, Color("ffd35a"))
	if half < lines.size():
		var more := _label(gold, "\n".join(lines.slice(half)), 28, Color("ffd35a"))
		more.size_flags_vertical = Control.SIZE_SHRINK_BEGIN  # rows line up with the first column
	_team_growth(top, r.get("companion_growth", []))
	if r.relic != "":
		_relic_panel(body, r.relic, "New Relic!")
	elif not r.get("relic_choices", []).is_empty():
		# KAN-104: the Boss's treasure, pick one.
		_label(body, "Boss treasure: choose one relic", 26, Color("c7a4ff"))
		var rrow := _row(body, 16)
		for id in r.relic_choices:
			var p := _relic_panel(rrow, id, "", 300)
			p.name = "RelicChoice_" + id
			_button(p.get_child(0), "Take", func(): _ok(run.pick_relic(id)), 120)
		_label(body, "The card pick comes next.", 20, UITheme.TAN)
		return  # one step at a time: the draft would push the buttons off the screen
	if boss and r.get("heal_next_act", false):
		_label(body, "You will heal to full as you travel to the next Act.", 22, UITheme.GOOD)
	# Card draft on the left, the §13 companion keep offer on the right.
	var split := _row(body, 36)
	var left := VBoxContainer.new()
	# 36: room for the chosen card's 18 px lift and gold outline below the Continue button.
	left.add_theme_constant_override("separation", 36)
	split.add_child(left)
	# KAN-107: clicking a card only selects it (click again to clear), so the card and the
	# companion can be chosen in either order; Continue takes the selected card (or none).
	# Continue sits beside the heading, not under the cards: a Boss reward (relic, heal line,
	# draft) would push it off the bottom of the screen.
	var head := _row(left, 24)
	var hl := _label(head, "Choose a card to add:" if picked_card == "" else "Card chosen:", 26)
	hl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var cont := _button(head, "Continue", func(): _ok(run.take_reward(picked_card)), 200)
	cont.tooltip_text = "Add the chosen card and move on." if picked_card != "" else "Move on without a card."
	var row := _row(left, 40)
	for code in r.card_choices:
		var cv := _card_offer(row, Card.from_code(code), "", func():
			picked_card = "" if picked_card == code else code
			_build())
		cv.selected = code == picked_card  # lifted, with a gold outline
		cv.outline = code == picked_card
		cv.tooltip_text += "\n" + ("Click again to un-choose." if code == picked_card else "Click to choose, then Continue.")
	_companion_offer(split, r)

# ---- companions (§13) -------------------------------------------------------------------------------

func _companion_offer(parent: Control, r: Dictionary) -> void:
	var offer: Array = r.get("companion_choices", [])
	if offer.is_empty():
		return
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	parent.add_child(col)
	var kept := str(r.get("companion_kept", ""))
	if kept != "":
		_label(col, "Joined your team!", 26, UITheme.GOOD)
		_companion_row(col, kept, "", Callable())
		return
	var full := run.player.companions.size() >= Companions.slots(run.cfg)
	_label(col, "Keep one as a companion?", 26)
	if full:
		_label(col, "Your team is full: one will leave.", 18, UITheme.TAN)
	for code in offer:
		_companion_row(col, code, "Keep", func(): _keep(code))

func _companion_title(code: String, stars := 0) -> String:
	return Companions.title(Companions.get_def(run.cfg, code, stars))

## §13.8: each companion's XP filling up after the win, one pip at a time. Plays once per reward;
## a refresh (keeping a companion) shows the end state.
var growth_played := false
var growth_tweens: Array[Tween] = []  # stopped on a rebuild, which frees the labels they fill
var growth_rows: Array = []

func _team_growth(parent: Control, growth: Array) -> void:
	growth_rows.clear()
	if growth.is_empty() and team_swap.is_empty():
		return
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL  # the room right of the gold lines, no wider
	parent.add_child(col)
	_label(col, "Your team", 20, UITheme.TAN)
	var delay := 0.3
	for g in growth:
		var steps := Companions.growth_steps(run.cfg, g)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		# KAN-096: hover a team member for its ability and Bonds progress (as in the side panel).
		row.name = "Team_%d" % int(g.slot)
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.tooltip_text = Companions.tooltip(run.cfg, run.player, int(g.slot))
		col.add_child(row)
		var art := TextureRect.new()
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.custom_minimum_size = Vector2(32, 44)
		row.add_child(art)
		var name_l := _label(row, "", 20, Color("8fd18f"))
		var pips_l := _label(row, "", 20, Color("ffd35a"))
		var note := _label(row, "", 18, UITheme.CREAM)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # a long LEVEL UP note wraps instead of running off screen
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		growth_rows.append({"name": name_l, "pips": pips_l, "note": note, "art": art})
		var show := func(st: Dictionary, text: String) -> void:
			if not is_instance_valid(name_l):
				return
			art.texture = Art.monster_card(Card.from_code(st.code))
			name_l.text = _companion_title(st.code)  # the pips show the stars
			pips_l.text = Companions.pips(run.cfg, st.code, st.xp, st.stars)
			note.text = text
		var gain := int(g.gain)
		var final_note := ("+%d XP" % gain) if gain > 0 else "Fully mastered"
		var last: Dictionary = steps.back()
		var events := steps.filter(func(x): return x.event != "")
		if not events.is_empty():
			final_note += "  " + _growth_note(events.back())
		if growth_played:
			show.call(last, final_note)
			continue
		show.call(steps[0], "")
		var tw := create_tween()
		growth_tweens.append(tw)
		tw.tween_interval(delay)
		for k in range(1, steps.size()):
			var st: Dictionary = steps[k]
			var txt := "+%d XP" % k
			if st.event != "":
				txt += "  " + _growth_note(st)
			tw.tween_callback(func():
				show.call(st, txt)
				game.audio.play("coin" if st.event == "" else "catch"))
			tw.tween_interval(0.35)
		tw.tween_callback(func(): show.call(last, final_note))
		delay += 0.2
	growth_played = true
	_team_swap_rows(col)

## KAN-112 (playtest): keeping a companion now shows in "Your team". The row of the one that left
## slides out to the right and fades while the new one grows in where it was (or at the end of a
## team that had room). Plays once; later rebuilds show the new team as it is.
var team_swap := {}  # {slot, from ("" when the team had room), to, played}

func _team_swap_rows(col: VBoxContainer) -> void:
	if team_swap.is_empty():
		return
	var slot := int(team_swap.slot)
	var rows := col.get_children().filter(func(ch): return ch.name.begins_with("Team_"))
	var row: HBoxContainer
	if slot < rows.size():
		row = rows[slot]
		for ch in row.get_children():
			row.remove_child(ch)
			ch.queue_free()
	else:
		row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.name = "Team_%d" % slot
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		col.add_child(row)
	row.tooltip_text = Companions.tooltip(run.cfg, run.player, slot)
	var art := TextureRect.new()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2(32, 44)
	art.texture = Art.monster_card(Card.from_code(run.player.companions[slot]))
	row.add_child(art)
	_label(row, _companion_title(run.player.companions[slot]), 20, Color("8fd18f"))
	_label(row, Companions.xp_pips(run.cfg, run.player, slot), 20, Color("ffd35a"))
	_label(row, "Joined!", 18, UITheme.GOOD)
	if bool(team_swap.played):
		return
	team_swap.played = true
	row.modulate.a = 0.0
	row.pivot_offset = Vector2(0, 22)
	row.scale = Vector2(0.6, 0.6)
	var from := str(team_swap.from)
	var tw := create_tween()
	growth_tweens.append(tw)
	if from != "":
		# The one leaving: a copy laid over the row's place, sliding off to the right.
		var ghost := HBoxContainer.new()
		ghost.name = "LeavingGhost"
		ghost.add_theme_constant_override("separation", 10)
		ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ghost.z_index = 3
		add_child(ghost)
		var gart := TextureRect.new()
		gart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		gart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		gart.custom_minimum_size = Vector2(32, 44)
		gart.texture = Art.monster_card(Card.from_code(from))
		ghost.add_child(gart)
		_label(ghost, _companion_title(from), 20, Color("8fd18f"))
		_label(ghost, "left the team", 18, UITheme.TAN)
		# Placed once the column has sorted (the row has its real position then).
		tw.tween_callback(func():
			if is_instance_valid(ghost) and is_instance_valid(row):
				ghost.global_position = row.global_position)
		tw.tween_interval(0.25)
		tw.tween_property(ghost, "position:x", 140.0, 0.45).as_relative().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(ghost, "modulate:a", 0.0, 0.45)
		tw.tween_callback(func():
			if is_instance_valid(ghost):
				ghost.queue_free())
	else:
		tw.tween_interval(0.15)
	tw.tween_property(row, "modulate:a", 1.0, 0.3)
	tw.parallel().tween_property(row, "scale", Vector2(1.08, 1.08), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(row, "scale", Vector2.ONE, 0.12)
	tw.tween_callback(func(): game.audio.play("coin"))

func _growth_note(st: Dictionary) -> String:
	match st.event:
		"evolve": return "EVOLVED into %s!" % Companions.get_def(run.cfg, st.code).name
		"level":
			# KAN-098: say how far the next evolution (the next ability boost) is.
			var evo := Companions.next_evolution(run.cfg, st.code)
			var tail := ""
			if not evo.is_empty():
				tail = "  (evolves next level!)" if int(evo.levels) == 1 else "  (%d more to evolve)" % int(evo.levels)
			return "LEVEL UP → %s%s" % [Card.from_code(st.code).label(), tail]
		"star": return "MASTERY ⭑%d!" % int(st.stars)
	return ""

## One companion: Monster art, name, ability and an optional button.
func _companion_row(parent: Control, code: String, button: String, action: Callable, stars := 0) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.box(Color("1d3320"), Color("8fd18f"), 2, 8))
	p.custom_minimum_size = Vector2(COMPANION_W, 0)
	parent.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	var art := TextureRect.new()
	art.texture = Art.monster_card(Card.from_code(code))
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2(44, 62)
	h.add_child(art)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	v.add_child(head)
	_label(head, _companion_title(code, stars), 20, Color("8fd18f"))
	# KAN-087: how good this companion is, measured by the simulator (companions.json "rating").
	var rating := _companion_rating(code)
	if not rating.is_empty():
		var tag := _label(head, rating.label, 16, Color(rating.color))
		tag.tooltip_text = rating.text
		tag.mouse_filter = Control.MOUSE_FILTER_STOP
	var t := _label(v, Companions.get_def(run.cfg, code, stars).text, 16)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD
	t.custom_minimum_size = Vector2(COMPANION_W - 160, 0)
	if button != "":
		var b := _button(h, button, action, 84)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p

## KAN-087: {label, color, text} for a companion's family and rank band, or {} if not rated.
func _companion_rating(code: String) -> Dictionary:
	var card := Card.from_code(code)
	var tier := str(run.cfg.get_value("companions.suits.%s.rating.%s" % [Card.SUIT_LETTERS[card.suit], Companions.band(run.cfg, card.rank)], ""))
	var d = run.cfg.get_value("companions.ratings." + tier, null)
	return d if tier != "" and d is Dictionary else {}

func _keep(code: String) -> void:
	if run.player.companions.size() < Companions.slots(run.cfg):
		var slot := run.player.companions.size()
		var err := run.keep_companion(code)
		if err == "":
			team_swap = {"slot": slot, "from": "", "to": code, "played": false}
		_act_keep(err)
		return
	# Full team: choose who leaves.
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.02, 0.02, 0.85)
	shade.size = Vector2(1280, 720)
	add_child(shade)
	Modal.register(shade)
	var v := VBoxContainer.new()
	v.position = Vector2(390, 140)
	v.add_theme_constant_override("separation", 12)
	shade.add_child(v)
	_label(v, "Keep %s?" % _companion_title(code), 36, Color("ffd35a"))
	_label(v, "Your team is full. Who leaves to make room?", 24)
	for i in run.player.companions.size():
		var slot := i
		_companion_row(v, run.player.companions[i], "Release", func():
			shade.queue_free()
			var leaving: String = run.player.companions[slot]
			var err := run.keep_companion(code, slot)
			if err == "":
				team_swap = {"slot": slot, "from": leaving, "to": code, "played": false}
			_act_keep(err), run.player.companion_stars[i])
	_button(v, "Cancel", shade.queue_free, 0)

## §13.5: a banner for this fight's level-ups that fades out by itself and never blocks clicks.
func _level_banner(levels: Array) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.box(Color("1d3320"), Color("ffd35a"), 4, 12))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.position = Vector2(AREA_X + 250, 250)
	p.custom_minimum_size = Vector2(470, 0)
	add_child(p)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	var evolved := levels.any(func(e): return e.evolved)
	var mastery := levels.all(func(e): return e.has("star"))
	var head := _label(v, "EVOLVED!" if evolved else ("MASTERY!" if mastery else "LEVEL UP!"), 44, Color("ffd35a"))
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for e in levels:
		var d := Companions.get_def(run.cfg, e.to)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		v.add_child(h)
		var art := TextureRect.new()
		art.texture = Art.monster_card(Card.from_code(e.to))
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.custom_minimum_size = Vector2(52, 72)
		h.add_child(art)
		var col := VBoxContainer.new()
		h.add_child(col)
		var from_d := Companions.get_def(run.cfg, e.from)
		var line := "%s %s  →  %s %s%s" % [from_d.label, from_d.name, d.label, d.name, "  (evolved!)" if e.evolved else ""]
		if e.has("star"):
			d = Companions.get_def(run.cfg, e.to, int(e.star))
			line = "%s  →  %s" % [Companions.title(Companions.get_def(run.cfg, e.to, int(e.star) - 1)), Companions.title(d)]
		_label(col, line, 24, Color("8fd18f"))
		var t := _label(col, d.text, 18)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD
		t.custom_minimum_size = Vector2(360, 0)
	for l in p.find_children("*", "Label", true, false):
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.audio.play("critical" if evolved else "coin")
	var tw := create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)
	level_banner = p

func _act_keep(err: String) -> void:
	game.audio.play("catch" if err == "" else "miss")
	_refresh()
	_say(err)

# ---- shop -------------------------------------------------------------------------------------------

func _shop() -> void:
	_title("SHOP")
	_label(body, "Cards", 24, UITheme.TAN)
	var row := _row(body, 30)
	for i in run.shop.cards.size():
		var it: Dictionary = run.shop.cards[i]
		var cv := _card_offer(row, Card.from_code(it.code), "SOLD" if it.sold else "%d gold" % it.price,
			func(): _act(run.shop_buy("card", i)))
		cv.dimmed = it.sold or run.player.gold < int(it.price)
	var rrow := _row(body, 16)
	for i in run.shop.relics.size():
		var it: Dictionary = run.shop.relics[i]
		var p := _relic_panel(rrow, it.id, "SOLD" if it.sold else "%d gold" % it.price)
		var b := _button(p.get_child(0), "Buy", func(): _act(run.shop_buy("relic", i)), 120)
		b.disabled = it.sold or run.player.gold < int(it.price)
	var srow := _row(body, 12)
	var cfg := run.cfg
	var heal := _button(srow, "Heal %d  ·  %d gold" % [cfg.num("shop.heal_amount"), cfg.num("shop.heal_price")],
		func(): _act(run.shop_buy("heal", 0)), 0)
	heal.disabled = run.player.health >= run.player.max_health or run.player.gold < cfg.num("shop.heal_price")
	var rem_price := Services.remove_price(cfg, run.player)
	var rem := _button(srow, "Remove a card  ·  %d gold" % rem_price, func():
		DeckView.open(self, run, "Remove which card?", func(c): _act(run.shop_buy("remove", c.uid))), 0)
	rem.disabled = run.player.gold < rem_price or run.player.deck.size() <= 1
	var up_price := cfg.num("shop.upgrade_price")
	var up := _button(srow, "Upgrade a card  ·  %d gold" % up_price, func():
		_pick_upgrade(func(c, mode, suit): return run.shop_buy("upgrade", c.uid, mode, suit)), 0)
	up.disabled = run.player.gold < up_price
	_button(body, "Leave shop", func(): _ok(run.leave_node()), 260)

# ---- rest -------------------------------------------------------------------------------------------

func _rest() -> void:
	_title("REST")
	_label(body, "Choose one:", 26)
	var row := _row(body, 18)
	var amount := Services.rest_heal_amount(run.cfg, run.player)
	var h := _big_choice(row, "HEAL", "Restore %d health\n(%d → %d)" % [amount, run.player.health, mini(run.player.max_health, run.player.health + amount)], UITheme.GOOD.darkened(0.5),
		func(): _ok(run.rest("heal")))
	h.disabled = run.player.health >= run.player.max_health
	_big_choice(row, "UPGRADE", "+1 rank, or change suit,\non one card", UITheme.INDIGO,
		func(): _pick_upgrade(func(c, mode, suit): return run.rest("upgrade", c.uid, mode, suit)))
	if not run.player.companions.is_empty():  # §13.5
		var t := _big_choice(row, "TRAIN", "+1 rank for\na companion", Color("1d3320"), _pick_train)
		var any := range(run.player.companions.size()).any(func(i): return Companions.can_grow(run.cfg, run.player, i))
		t.disabled = not any
		t.tooltip_text = "Every companion is fully mastered" if t.disabled else "An Ace gains a Mastery star instead (§13.7)"
	if run.player.health >= run.player.max_health:
		_button(body, "Leave (already at full health)", func(): _ok(run.rest("heal")), 380)

## §13.5: choose which companion trains (+1 rank).
func _pick_train() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.02, 0.02, 0.85)
	shade.size = Vector2(1280, 720)
	add_child(shade)
	Modal.register(shade)
	var v := VBoxContainer.new()
	v.position = Vector2(390, 160)
	v.add_theme_constant_override("separation", 12)
	shade.add_child(v)
	_label(v, "Train which companion?", 36, Color("ffd35a"))
	for i in run.player.companions.size():
		var slot := i
		var code: String = run.player.companions[i]
		var stars: int = run.player.companion_stars[i]
		var label := "Max"
		if Companions.can_rank_up(code):
			var next := Card.from_code(code)
			next.rank_up()
			label = "→ " + next.label()
		elif Companions.can_grow(run.cfg, run.player, i):
			label = "→ ⭑%d" % (stars + 1)
		var row := _companion_row(v, code, label, func():
			shade.queue_free()
			_ok(run.rest("train", slot)), stars)
		if label == "Max":
			for b in row.find_children("*", "Button", true, false):
				b.disabled = true
		# KAN-100: what this training changes (evolution, Ace / Mastery star, or the road there).
		var preview := Companions.train_preview(run.cfg, run.player, slot)
		if preview != "":
			var col: VBoxContainer = row.find_children("*", "VBoxContainer", true, false)[0]
			var pl := _label(col, preview, 16, Color("ffd35a"))
			pl.name = "TrainPreview_%d" % slot
			pl.autowrap_mode = TextServer.AUTOWRAP_WORD
			pl.custom_minimum_size = Vector2(COMPANION_W - 160, 0)
	_button(v, "Cancel", shade.queue_free, 0)

# ---- treasure ---------------------------------------------------------------------------------------

func _treasure() -> void:
	_title("TREASURE")
	var t: Dictionary = run.treasure
	# KAN-100: the find sits in the middle of the play area, centred, not under the title at the left.
	var center := CenterContainer.new()
	center.name = "TreasureCenter"
	center.position = Vector2(AREA_X, 0)
	center.size = Vector2(1280 - AREA_X, 720)
	add_child(center)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(v)
	match t.get("kind", ""):
		"relic":
			var p := _relic_panel(v, t.relic, "You found a Relic!")
			p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			for l in p.find_children("*", "Label", true, false):
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		"gold":
			_label(v, "You found %d gold!" % t.gold, 40, Color("ffd35a")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		"rare_card":
			_label(v, "You found a rare card!", 32, Color("ffd35a")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var row := _row(v, 0)
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			_card_offer(row, Card.from_code(t.card), "added to your deck", Callable())
	var cont := _button(v, "Continue", func(): _ok(run.leave_node()), 260)
	cont.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

# ---- upgrade flow -----------------------------------------------------------------------------------

## Pick a card, then +1 rank or a new suit. `apply(card, mode, suit) -> err`.
func _pick_upgrade(apply: Callable) -> void:
	DeckView.open(self, run, "Upgrade which card?", func(c: Card): _upgrade_choice(c, apply))

func _upgrade_choice(c: Card, apply: Callable) -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.02, 0.02, 0.85)
	shade.size = Vector2(1280, 720)
	add_child(shade)
	Modal.register(shade)
	var v := VBoxContainer.new()
	v.position = Vector2(400, 120)
	v.custom_minimum_size = Vector2(480, 0)
	v.add_theme_constant_override("separation", 12)
	shade.add_child(v)
	_label(v, "Upgrade " + c.label(), 36, Color("ffd35a"))
	var cv := CardView.new().setup(Art.card(c), 1.4, c)
	v.add_child(cv)
	var go := func(mode: String, suit: int):
		shade.queue_free()
		_act(apply.call(c, mode, suit))
	if c.can_rank_up():
		var nc := Card.new(c.rank + 1, c.suit)
		_button(v, "+1 rank  →  " + nc.label(), func(): go.call("rank", -1), 0)
	for s in 4:
		if s != c.suit:
			_button(v, "Change suit  →  %s  (%s)" % [SUITS[s], POWER_TEXT[SUITS[s]]], func(): go.call("suit", s), 0)
	_button(v, "Cancel", shade.queue_free, 0)

# ---- helpers ----------------------------------------------------------------------------------------

func _act(err: String) -> void:
	game.audio.play("coin" if err == "" else "miss")
	_refresh()
	_say(err)

func _ok(err: String) -> void:
	if err == "":
		game.audio.play("click")
		game.show_current()
	else:
		_say(err)

func _title(text: String) -> void:
	_label(body, text, 52, Color("ffd35a"))

func _label(parent: Control, text: String, size := 26, color := UITheme.CREAM) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

func _row(parent: Control, sep: int) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	parent.add_child(h)
	return h

func _button(parent: Control, text: String, action: Callable, width := 200) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 44)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _card_offer(parent: Control, c: Card, caption: String, action: Callable) -> CardView:
	var v := VBoxContainer.new()
	parent.add_child(v)
	var cv := CardView.new().setup(Art.card(c), 1.6, c)
	cv.tooltip_text = "%s\n%s" % [c.label(), POWER_TEXT[SUITS[c.suit]]]
	if action.is_valid():
		cv.clicked.connect(func(_v): action.call())
	v.add_child(cv)
	if caption != "":
		var l := _label(v, caption, 24, Color("ffd35a"))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return cv

func _relic_panel(parent: Control, id: String, caption: String, width := 440) -> PanelContainer:
	var d := Relics.get_def(run.cfg, id)
	var rarity := str(d.get("rarity", ""))
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.box(UITheme.rarity_bg(rarity), UITheme.rarity_color(rarity), 3, 10))
	p.custom_minimum_size = Vector2(width, 0)
	parent.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	_label(v, "%s  ·  %s" % [d.get("name", id), rarity.capitalize()], 28, UITheme.rarity_color(rarity))
	var t := _label(v, str(d.get("text", "")), 22)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD
	t.custom_minimum_size = Vector2(width - 30, 0)
	if caption != "":
		_label(v, caption, 22, Color("ffd35a"))
	return p

func _big_choice(parent: Control, title: String, text: String, color: Color, action: Callable) -> Button:
	var b := Button.new()
	b.text = "%s\n\n%s" % [title, text]
	b.custom_minimum_size = Vector2(300, 220)
	b.add_theme_font_size_override("font_size", 28)
	b.add_theme_stylebox_override("normal", UITheme.box(color, UITheme.DARK, 4, 12))
	b.add_theme_stylebox_override("hover", UITheme.box(color.lightened(0.2), UITheme.CREAM, 4, 12))
	b.pressed.connect(action)
	parent.add_child(b)
	return b
