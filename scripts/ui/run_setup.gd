## New Run setup panel (§14.5): starter companion family and Challenge level, with the Trainer
## perks that will apply. Opens only when something is unlocked; the choice is remembered.
class_name RunSetup
extends RefCounted

## True when the player has a choice to make (a starter family or a Challenge level).
static func needed(cfg: GameConfig, profile: Dictionary) -> bool:
	var p := Meta.perks(cfg, Meta.level_for(cfg, int(profile.trainer_xp)))
	return int(profile.challenge_unlocked) > 0 or (int(p.starter_rank) > 0 and not Meta.starter_families(profile).is_empty())

## Opens the panel; Start calls game.confirm_new_run(seed, setup).
static func open(game: Node, seed_value: int) -> Control:
	var cfg: GameConfig = game.cfg
	var profile := Profile.load_profile()
	var level := Meta.level_for(cfg, int(profile.trainer_xp))
	var perks := Meta.perks(cfg, level)
	var choice := {"challenge": clampi(int(profile.last_setup.get("challenge", 0)), 0, int(profile.challenge_unlocked)),
		"starter": str(profile.last_setup.get("starter", ""))}
	if not Meta.starter_families(profile).has(choice.starter):
		choice.starter = ""
	var shade := ColorRect.new()
	shade.name = "RunSetup"
	shade.color = Color(0.05, 0.02, 0.02, 0.88)
	shade.size = Vector2(1280, 720)
	shade.z_index = 50
	game.add_child(shade)
	Modal.register(shade)
	var panel := PanelContainer.new()
	panel.position = Vector2(170, 40)
	panel.custom_minimum_size = Vector2(940, 0)
	shade.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	_label(v, "NEW RUN", 44, Color("ffd35a"))
	_label(v, "Trainer Lv %d  ·  %s" % [level, _perk_summary(perks)], 20, UITheme.TAN)
	var rebuild := func(): pass
	# Starter companion (§14.2)
	var starter_row := HBoxContainer.new()
	starter_row.add_theme_constant_override("separation", 8)
	# KAN-095: what the selected starter does (each button also explains itself on hover).
	var st_text := _label(null, "", 20, UITheme.CREAM)
	st_text.name = "StarterText"
	st_text.autowrap_mode = TextServer.AUTOWRAP_WORD
	st_text.custom_minimum_size = Vector2(900, 0)
	if int(perks.starter_rank) > 0:
		_label(v, "Starter companion", 26, UITheme.CREAM)
		v.add_child(starter_row)
		v.add_child(st_text)
	# Challenge (§14.4)
	var ch_box := VBoxContainer.new()
	ch_box.add_theme_constant_override("separation", 4)
	var ch_text := _label(null, "", 20, UITheme.CREAM)
	if int(profile.challenge_unlocked) > 0:
		_label(v, "Challenge", 26, UITheme.CREAM)
		v.add_child(ch_box)
		var row := HBoxContainer.new()
		row.name = "ChallengeRow"
		row.add_theme_constant_override("separation", 6)
		ch_box.add_child(row)
		ch_text.autowrap_mode = TextServer.AUTOWRAP_WORD
		ch_text.custom_minimum_size = Vector2(900, 0)
		ch_box.add_child(ch_text)
	var buttons := {}
	var refresh := func():
		for k in buttons:
			var b: Button = buttons[k]
			var on: bool = (k.begins_with("s:") and k.substr(2) == choice.starter) or (k.begins_with("c:") and int(k.substr(2)) == int(choice.challenge))
			b.add_theme_stylebox_override("normal", UITheme.box(Color("3d7a2a") if on else Color("3a2418"), UITheme.DARK, 3, 8))
		var lines := []
		for i in int(choice.challenge):
			var c: Dictionary = Meta.challenge_levels(cfg)[i]
			lines.append("%d %s: %s" % [i + 1, c.name, c.text])
		ch_text.text = "Normal rules." if lines.is_empty() else "\n".join(PackedStringArray(lines))
		st_text.text = starter_text(cfg, int(perks.starter_rank), str(choice.starter))
	if int(perks.starter_rank) > 0:
		for s in [""] + Meta.starter_families(profile):
			var label := "None"
			if s != "":
				var code := Card.new(int(perks.starter_rank), Card.SUIT_LETTERS.find(s)).code()
				label = Companions.title(Companions.get_def(cfg, code))
			var b := Button.new()
			b.text = label
			b.name = "Starter_" + (s if s != "" else "none")
			b.tooltip_text = starter_text(cfg, int(perks.starter_rank), s)
			b.custom_minimum_size = Vector2(150, 48)
			b.add_theme_font_size_override("font_size", 20)
			var pick: String = s
			b.pressed.connect(func():
				choice.starter = pick
				refresh.call())
			starter_row.add_child(b)
			buttons["s:" + s] = b
	if int(profile.challenge_unlocked) > 0:
		var row: HBoxContainer = ch_box.get_node("ChallengeRow")
		for n in range(0, int(profile.challenge_unlocked) + 1):
			var b := Button.new()
			b.text = "Normal" if n == 0 else "%d" % n
			b.name = "Challenge_%d" % n
			b.tooltip_text = "Normal rules" if n == 0 else str(Meta.challenge_levels(cfg)[n - 1].name)
			b.custom_minimum_size = Vector2(90 if n == 0 else 56, 44)
			var pick: int = n
			b.pressed.connect(func():
				choice.challenge = pick
				refresh.call())
			row.add_child(b)
			buttons["c:%d" % n] = b
		if int(profile.challenge_unlocked) >= 1:
			_label(ch_box, "Higher Challenge pays +%d%% Trainer XP per level." % roundi(float(cfg.get_value("meta.trainer.challenge_xp_bonus", 0)) * 100), 18, UITheme.TAN)
	refresh.call()
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 16)
	v.add_child(btns)
	var start := Button.new()
	start.name = "Start"
	start.text = "Start run"
	start.custom_minimum_size = Vector2(220, 56)
	start.add_theme_font_size_override("font_size", 30)
	start.add_theme_stylebox_override("normal", UITheme.box(Color("3d7a2a"), UITheme.DARK, 4, 8))
	start.pressed.connect(func():
		var setup := Meta.make_setup(cfg, Profile.load_profile(), int(choice.challenge), str(choice.starter))
		if game.autosave:
			Profile.remember_setup(setup)
		shade.queue_free()
		game.confirm_new_run(seed_value, setup))
	btns.add_child(start)
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.custom_minimum_size = Vector2(140, 56)
	cancel.pressed.connect(shade.queue_free)
	btns.add_child(cancel)
	return shade

static func _perk_summary(p: Dictionary) -> String:
	var parts := []
	if int(p.start_gold) > 0: parts.append("+%d gold" % int(p.start_gold))
	if int(p.max_health) > 0: parts.append("+%d max health" % int(p.max_health))
	if str(p.start_relic) != "": parts.append("a %s Relic" % str(p.start_relic))
	return "Perks: " + (", ".join(PackedStringArray(parts)) if not parts.is_empty() else "none yet")

## KAN-095: "Starts in your team. 9♠ Prowler: Nudge a rolled die ±1 for free, once per turn."
static func starter_text(cfg: GameConfig, rank: int, family: String) -> String:
	if family == "":
		return "No starter: begin the run with an empty team."
	var code := Card.new(rank, Card.SUIT_LETTERS.find(family)).code()
	return "Starts in your team. " + Companions.describe(cfg, code)

static func _label(parent: Control, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if parent:
		parent.add_child(l)
	return l
