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
	var deck := HBoxContainer.new()
	deck.position = Vector2(80, 520)
	deck.add_theme_constant_override("separation", -40)
	add_child(deck)
	var cards := run.player.deck.duplicate()
	cards.sort_custom(func(a, b): return a.rank < b.rank)
	for c in cards.slice(0, 22):
		deck.add_child(CardView.new().setup(Art.card(c), 0.9, c))
	var btns := HBoxContainer.new()
	btns.position = Vector2(470, 650)
	btns.add_theme_constant_override("separation", 20)
	add_child(btns)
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

func _cell(parent: Control, text: String, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 30)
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
	var lines := []  # [text, color]
	# Kept short so a big first win still fits above the deck: one level-up shows its perk in full,
	# several show their perk names.
	if lv_after - lv_before == 1:
		lines.append(["LEVEL UP! Lv %d: %s" % [lv_after, rep.new_perks[0]], Color("ffd35a")])
	elif lv_after > lv_before:
		var names := range(lv_before, lv_after).map(func(i): return str(Meta.levels(cfg)[i].get("name", "Lv %d" % (i + 1))))
		lines.append(["LEVEL UP! Lv %d → %d. New: %s" % [lv_before, lv_after, ", ".join(PackedStringArray(names))], Color("ffd35a")])
	var ms: Array = rep.milestones
	for i in mini(ms.size(), 2):
		lines.append(["⭑ %s  +%d" % [ms[i].text, int(ms[i].xp)], Color("8fd18f")])
	if ms.size() > 2:
		lines.append(["⭑ …and %d more milestones" % (ms.size() - 2), Color("8fd18f")])
	if not rep.new_caught.is_empty():
		lines.append(["Bestiary: %d new (%d/52)" % [rep.new_caught.size(), _caught_total(rep)], UITheme.CREAM])
	if int(rep.challenge_unlocked) > 0:
		var ch: Dictionary = Meta.challenge_levels(cfg)[int(rep.challenge_unlocked) - 1]
		lines.append(["Challenge %d unlocked: %s" % [int(rep.challenge_unlocked), ch.name], UITheme.RED])
	for l in lines:
		var lab := _small(trainer_box, l[0], 18, l[1])
		lab.autowrap_mode = TextServer.AUTOWRAP_WORD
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
