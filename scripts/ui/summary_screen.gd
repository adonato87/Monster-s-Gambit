## Victory / defeat summary (KAN-022, §11.2 / §11.3).
extends Control

const LABELS := {
	"total_points": "Total points",
	"monsters_caught": "Monsters caught",
	"encounters_completed": "Encounters completed",
	"total_gold_earned": "Gold earned",
	"cards_acquired": "Cards acquired",
	"relics_collected": "Relics collected",
	"bosses_defeated": "Bosses defeated",
	"highest_act": "Highest Act reached",
	"seed": "Seed",
}
const ORDER := ["total_points", "monsters_caught", "encounters_completed", "bosses_defeated", "highest_act",
	"total_gold_earned", "cards_acquired", "relics_collected", "seed"]

var game: Node
var run: Run

func setup(game_in: Node, run_in: Run) -> void:
	game = game_in
	run = run_in

func _ready() -> void:
	var won := run.screen == "victory"
	var title := Label.new()
	title.text = "VICTORY!" if won else "DEFEATED"
	title.add_theme_font_size_override("font_size", 110)
	title.add_theme_color_override("font_color", Color("ffd35a") if won else UITheme.RED)
	title.add_theme_color_override("font_shadow_color", UITheme.INK)
	title.add_theme_constant_override("shadow_offset_x", 6)
	title.add_theme_constant_override("shadow_offset_y", 6)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size = Vector2(1280, 130)
	title.position = Vector2(0, 20)
	add_child(title)
	var sub := Label.new()
	sub.text = "The Joker has been caught. The deck is yours." if won else \
		"Fallen in Act %d · %s" % [run.act_index + 1, run.cfg.act(run.act_index).name]
	sub.add_theme_font_size_override("font_size", 30)
	sub.add_theme_color_override("font_color", UITheme.TAN)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.size = Vector2(1280, 40)
	sub.position = Vector2(0, 146)
	add_child(sub)
	var panel := PanelContainer.new()
	panel.position = Vector2(390, 200)
	panel.custom_minimum_size = Vector2(500, 0)
	add_child(panel)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	panel.add_child(grid)
	var s := run.summary()
	for k in ORDER:
		if s.has(k) and not (k == "bosses_defeated" and not won):  # §11.3 lists no bosses on a defeat
			_cell(grid, LABELS[k], UITheme.TAN)
			_cell(grid, str(s[k]), Color("ffd35a") if k == "total_points" else UITheme.CREAM)
	_team()
	_trainer()
	_highlights()
	_next_steps(won)
	var btns := HBoxContainer.new()
	btns.name = "Buttons"
	btns.add_theme_constant_override("separation", 20)
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.position = Vector2(0, 656)
	btns.size = Vector2(1280, 48)
	add_child(btns)
	var deck := Button.new()
	deck.text = "View Deck"
	deck.custom_minimum_size = Vector2(160, 48)
	deck.pressed.connect(func(): DeckView.open(self, run, "Your Deck"))
	btns.add_child(deck)
	var again := Button.new()
	again.text = "New Run"
	again.custom_minimum_size = Vector2(160, 48)
	again.pressed.connect(func(): game.choose_and_start(randi() % 1000000))
	btns.add_child(again)
	var menu := Button.new()
	menu.text = "Main Menu"
	menu.custom_minimum_size = Vector2(160, 48)
	menu.pressed.connect(func(): game.show_title())
	btns.add_child(menu)

## KAN-101: the run's highlights (most used relic, favourite card, …) as a strip of tiles.
func _highlights() -> void:
	var items := run.highlights()
	var row := HBoxContainer.new()
	row.name = "Highlights"
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.position = Vector2(0, 524)
	row.size = Vector2(1280, 80)
	add_child(row)
	for h in items:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UITheme.box(Color("2a1810"), Color("8a6a3a"), 2, 6))
		p.custom_minimum_size = Vector2(172, 76)
		row.add_child(p)
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		p.add_child(v)
		for part in [[h.label, 15, UITheme.TAN], [h.value, 19, Color("ffd35a")]]:
			var l := Label.new()
			l.text = str(part[0])
			l.add_theme_font_size_override("font_size", part[1])
			l.add_theme_color_override("font_color", part[2])
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.autowrap_mode = TextServer.AUTOWRAP_WORD
			l.custom_minimum_size = Vector2(160, 0)
			v.add_child(l)

## KAN-101: what to go for next: the next Challenge level (this game's New Game Plus), or the
## Bestiary once every Challenge is beaten. On a defeat, what carries over.
func _next_steps(won: bool) -> void:
	var l := Label.new()
	l.name = "NextSteps"
	l.text = next_text(won)
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", Color("8fd18f"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(0, 616)
	l.size = Vector2(1280, 30)
	add_child(l)

func next_text(won: bool) -> String:
	if not won:
		return "Trainer XP and your Bestiary carry over. Try again: every run makes you stronger."
	var played := int(run.setup.get("challenge", 0))
	if played >= Meta.max_challenge(run.cfg):
		return "You beat the hardest Challenge! Next: fill the Bestiary, or raise every family to an Ace."
	# §14.4: a win always unlocks the next Challenge level.
	var ch: Dictionary = Meta.challenge_levels(run.cfg)[played]
	return "NEXT: Challenge %d unlocked · %s: %s Pick it on New Run." % [played + 1, ch.name, ch.text]

func _cell(parent: Control, text: String, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)

## §14: what the run did for the profile, left of the stats: the Trainer XP bar filling, the XP
## breakdown, level-ups with their perk, milestones, Bestiary news and a Challenge unlock.
var trainer_box: VBoxContainer
var xp_bar: ProgressBar

func _trainer() -> void:
	var rep: Dictionary = game.progress_report() if game and game.has_method("progress_report") else {}
	if rep.is_empty():
		return
	var cfg := game.cfg as GameConfig
	trainer_box = VBoxContainer.new()
	trainer_box.position = Vector2(24, 200)
	trainer_box.custom_minimum_size = Vector2(340, 0)
	trainer_box.add_theme_constant_override("separation", 4)
	add_child(trainer_box)
	var lv_before := int(rep.level_before)
	var lv_after := int(rep.level_after)
	var head := _small(trainer_box, "TRAINER  Lv %d" % lv_before, 30, UITheme.TAN)
	xp_bar = ProgressBar.new()
	xp_bar.custom_minimum_size = Vector2(330, 22)
	xp_bar.show_percentage = false
	trainer_box.add_child(xp_bar)
	var xp_text := _small(trainer_box, "", 20, Color("ffd35a"))
	var gained := int(rep.xp_after) - int(rep.xp_before)
	var parts: Array = rep.run_xp.parts.map(func(p): return "%s +%d" % [p[0], int(p[1])])
	var why := _small(trainer_box, ("+%d Trainer XP" % gained) + ((": " + ", ".join(PackedStringArray(parts))) if not parts.is_empty() else ""), 18, UITheme.CREAM)
	why.autowrap_mode = TextServer.AUTOWRAP_WORD
	var achs: Array = rep.get("achievements", [])  # §17: new achievements and their rewards
	if not achs.is_empty():
		_achievement_toasts(achs)
	# KAN-173: the column must end above the highlight boxes. A big run (level-up, milestones,
	# achievements) tries smaller text, then shorter lists ("…and N more"), until it fits.
	_fit_trainer(cfg, rep, lv_before, lv_after, why)
	# The bar fills from the old total to the new one, wrapping at each level.
	var show := func(xp: int) -> void:
		var lv := Meta.level_for(cfg, xp)
		var lo := int(Meta.levels(cfg)[lv - 1].xp)
		var hi := Meta.next_level_xp(cfg, lv)
		head.text = "TRAINER  Lv %d" % lv
		xp_bar.max_value = maxf(1.0, float(hi - lo)) if hi > 0 else 1.0
		xp_bar.value = float(xp - lo) if hi > 0 else 1.0
		xp_text.text = ("%d / %d XP" % [xp, hi]) if hi > 0 else "%d XP · %s" % [xp, Meta.perks(cfg, lv).title]
	show.call(int(rep.xp_before))
	var tw := create_tween()
	tw.tween_interval(0.4)
	tw.tween_method(func(x: float): show.call(int(x)), float(rep.xp_before), float(rep.xp_after), clampf(gained / 40.0, 0.4, 2.0))

const TRAINER_BOTTOM := 516
const TRAINER_FITS := [[18, 2, 3], [16, 2, 3], [14, 2, 3], [14, 1, 2], [14, 1, 1], [14, 0, 1], [14, 0, 0]]
var _trainer_lines_shown: Array[Label] = []

## Lays the lines out at each size in TRAINER_FITS until the column, as actually laid out, ends above
## the highlight boxes. (Wrapped text only knows its height once the container has placed it.)
func _fit_trainer(cfg: GameConfig, rep: Dictionary, lv_before: int, lv_after: int, why: Label) -> void:
	for fit in TRAINER_FITS:
		for l in _trainer_lines_shown:
			trainer_box.remove_child(l)
			l.queue_free()
		_trainer_lines_shown.clear()
		why.add_theme_font_size_override("font_size", fit[0])
		for l in _trainer_lines(cfg, rep, lv_before, lv_after, fit[1], fit[2]):
			var lab := _small(trainer_box, l[0], fit[0], l[1])
			lab.autowrap_mode = TextServer.AUTOWRAP_WORD
			_trainer_lines_shown.append(lab)
		if not is_inside_tree():
			return
		await get_tree().process_frame
		if not is_instance_valid(trainer_box):
			return
		var lowest := 0.0
		for l in trainer_box.get_children():
			if l is Control and not l.is_queued_for_deletion():
				lowest = maxf(lowest, (l as Control).get_global_rect().end.y)
		if lowest <= TRAINER_BOTTOM:
			return

## The Trainer column's lines ([text, color]) with at most max_ms milestones and max_ach achievements
## spelled out; the rest are counted.
func _trainer_lines(cfg: GameConfig, rep: Dictionary, lv_before: int, lv_after: int, max_ms: int, max_ach: int) -> Array:
	var lines := []
	# Kept short so a big first win still fits above the deck: one level-up shows its perk in full,
	# several show their perk names.
	if lv_after - lv_before == 1:
		lines.append(["LEVEL UP! Lv %d: %s" % [lv_after, rep.new_perks[0]], Color("ffd35a")])
	elif lv_after > lv_before:
		var names := range(lv_before, lv_after).map(func(i): return str(Meta.levels(cfg)[i].get("name", "Lv %d" % (i + 1))))
		lines.append(["LEVEL UP! Lv %d → %d. New: %s" % [lv_before, lv_after, ", ".join(PackedStringArray(names))], Color("ffd35a")])
	var ms: Array = rep.milestones
	for i in mini(ms.size(), max_ms):
		lines.append(["⭑ %s  +%d" % [ms[i].text, int(ms[i].xp)], Color("8fd18f")])
	if ms.size() > max_ms:
		lines.append(["⭑ %s%d more milestones" % ["…and " if max_ms > 0 else "", ms.size() - max_ms], Color("8fd18f")])
	if not rep.new_caught.is_empty():
		lines.append(["Bestiary: %d new (%d/52)" % [rep.new_caught.size(), _caught_total(rep)], UITheme.CREAM])
	if rep.has("banked"):  # §16.1
		lines.append([("Vault: +%d gold banked (%d)" % [int(rep.banked), int(rep.vault_gold)]) if game.autosave
			else "Vault: test run, nothing banked", Color("ffd35a")])
	var achs: Array = rep.get("achievements", [])
	for i in mini(achs.size(), max_ach):
		lines.append(["⭑ %s: %s" % [achs[i].name, Achievements.reward_text(achs[i].reward)], Color("ffd35a")])
	if achs.size() > max_ach:
		lines.append(["⭑ %s%d more achievement%s" % ["…and " if max_ach > 0 else "", achs.size() - max_ach, "" if achs.size() - max_ach == 1 else "s"], Color("ffd35a")])
	if int(rep.challenge_unlocked) > 0:
		var ch: Dictionary = Meta.challenge_levels(cfg)[int(rep.challenge_unlocked) - 1]
		lines.append(["Challenge %d unlocked: %s" % [int(rep.challenge_unlocked), ch.name], UITheme.RED])
	return lines

## §17: a pop-up per new achievement, top right, sliding in one after another and fading out.
var toasts: Array[Control] = []
func _achievement_toasts(achs: Array) -> void:
	for i in mini(achs.size(), 4):
		var a: Dictionary = achs[i]
		var box := PanelContainer.new()
		box.name = "Toast_" + str(a.id)
		box.add_theme_stylebox_override("panel", UITheme.box(Color("3a2a10"), Color("ffd35a"), 3, 8))
		box.position = Vector2(1280, 215 + i * 82)
		box.custom_minimum_size = Vector2(370, 72)
		box.z_index = 40
		add_child(box)
		toasts.append(box)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		box.add_child(row)
		var pic := TextureRect.new()
		pic.texture = AchievementsPanel.preview(a.reward)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(40, 60)
		row.add_child(pic)
		var t := VBoxContainer.new()
		t.add_theme_constant_override("separation", 0)
		row.add_child(t)
		# KAN-173: sized by their own text (not the Trainer column's 340 px lines), so the pop-up
		# ends inside the screen.
		_small(t, "ACHIEVEMENT: " + str(a.name), 20, Color("ffd35a")).custom_minimum_size = Vector2.ZERO
		_small(t, "Reward: " + Achievements.reward_text(a.reward) + ("" if game.autosave else " (test run)"), 16, UITheme.CREAM).custom_minimum_size = Vector2.ZERO
		var w := maxf(box.get_combined_minimum_size().x, 370.0)
		var tw := create_tween()
		tw.tween_interval(0.6 + i * 0.5)
		tw.tween_property(box, "position:x", 1280 - w - 12.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(4.0)
		tw.tween_property(box, "modulate:a", 0.0, 0.6)

func _caught_total(rep: Dictionary) -> int:
	var p: Dictionary = Profile.load_profile() if game.autosave else {}
	return int(p.bestiary.caught.size()) if not p.is_empty() else rep.new_caught.size()

func _small(parent: Control, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.custom_minimum_size = Vector2(340, 0)
	parent.add_child(l)
	return l

## §13.4: the companions at the end of the run, right of the stats.
func _team() -> void:
	var codes: Array = run.summary().get("companions", [])
	if codes.is_empty():
		return
	var v := VBoxContainer.new()
	v.position = Vector2(930, 200)
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	_cell(v, "Team", UITheme.TAN)
	var was: Array = run.summary().get("companions_caught_as", [])
	var stars: Array = run.summary().get("companions_stars", [])
	for i in codes.size():
		var code: String = codes[i]
		var d := Companions.get_def(run.cfg, code, int(stars[i]) if i < stars.size() else 0)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.tooltip_text = d.text
		v.add_child(h)
		var art := TextureRect.new()
		art.texture = Art.monster_card(Card.from_code(code))
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.custom_minimum_size = Vector2(60, 84)
		h.add_child(art)
		var l := Label.new()
		l.text = "%s\n%s" % [d.label, d.name] + ("\n" + "⭑".repeat(d.stars) if int(d.stars) > 0 else "")
		if i < was.size() and was[i] != code:
			l.text += "\ncaught as %s" % Card.from_code(was[i]).label()
		l.add_theme_font_size_override("font_size", 24)
		l.add_theme_color_override("font_color", Color("8fd18f"))
		h.add_child(l)
