## Bestiary page (§14.3): every Monster card caught across runs (silhouettes for the rest), each
## family's best companion, bosses beaten, and the milestones. Two tabs so it fits 1280×720.
class_name BestiaryPanel
extends RefCounted

const CARD := Vector2(62, 87)

static func open(game: Node) -> Control:
	var cfg: GameConfig = game.cfg
	var profile := Profile.load_profile()
	var b: Dictionary = profile.bestiary
	var shade := ColorRect.new()
	shade.name = "Bestiary"
	shade.color = Color(0.05, 0.02, 0.02, 0.9)
	shade.size = Vector2(1280, 720)
	shade.z_index = 50
	game.add_child(shade)
	Modal.register(shade)
	var panel := PanelContainer.new()
	panel.position = Vector2(40, 24)
	panel.custom_minimum_size = Vector2(1200, 0)
	shade.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 24)
	v.add_child(head)
	_label(head, "BESTIARY", 44, Color("ffd35a"))
	var level := Meta.level_for(cfg, int(profile.trainer_xp))
	var info := _label(head, "%d / 52 caught  ·  %d / %d milestones  ·  Trainer Lv %d" % [Meta.caught_count(profile),
		profile.milestones.size(), cfg.get_value("meta.bestiary.milestones", []).size(), level] +
		(" · %s" % Meta.perks(cfg, level).title if level >= Meta.levels(cfg).size() else ""), 22, UITheme.TAN)
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	v.add_child(tabs)
	var monsters := VBoxContainer.new()
	monsters.name = "Monsters"
	monsters.add_theme_constant_override("separation", 6)
	v.add_child(monsters)
	var miles := VBoxContainer.new()
	miles.name = "Milestones"
	miles.visible = false
	miles.add_theme_constant_override("separation", 6)
	v.add_child(miles)
	for t in [["Monsters", monsters], ["Milestones", miles]]:
		var tb := Button.new()
		tb.text = t[0]
		tb.name = "Tab" + t[0]
		tb.custom_minimum_size = Vector2(160, 40)
		var page: Control = t[1]
		tb.pressed.connect(func():
			monsters.visible = page == monsters
			miles.visible = page == miles)
		tabs.add_child(tb)
	# Monsters: one row per suit, best companion on the left.
	for si in 4:
		var s: String = Card.SUIT_LETTERS[si]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		monsters.add_child(row)
		var best: Dictionary = b.best.get(s, {"rank": 0, "stars": 0})
		var fam := str(Companions.get_def(cfg, "2" + s).family)
		var who := "%s %s" % [Card.SUIT_SYMBOLS[si], fam]
		var best_text := "best: —"
		if int(best.rank) >= 2:
			best_text = "best: " + Companions.title(Companions.get_def(cfg, Card.new(int(best.rank), si).code(), int(best.stars)))
		var side := _label(row, "%s\n%s" % [who, best_text], 18, Color("8fd18f"))
		side.custom_minimum_size = Vector2(180, 0)
		side.autowrap_mode = TextServer.AUTOWRAP_WORD
		for r in range(2, 15):
			var c := Card.new(r, si)
			var n := int(b.caught.get(c.code(), 0))
			var cell := VBoxContainer.new()
			cell.add_theme_constant_override("separation", 0)
			row.add_child(cell)
			var art := TextureRect.new()
			art.name = "Card_" + c.code()
			art.texture = Art.monster_card(c)
			art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			art.custom_minimum_size = CARD
			art.mouse_filter = Control.MOUSE_FILTER_STOP
			if n > 0:
				art.tooltip_text = "%s %s · caught %d×" % [c.label(), Companions.get_def(cfg, c.code()).name, n] + \
					(" · kept %d×" % int(b.kept.get(c.code(), 0)) if int(b.kept.get(c.code(), 0)) > 0 else "")
			else:
				art.modulate = Color(0.08, 0.06, 0.06, 0.9)  # silhouette
				art.tooltip_text = "%s: not caught yet" % c.label()
			cell.add_child(art)
			var cnt := _label(cell, ("×%d" % n) if n > 0 else "", 14, UITheme.TAN)
			cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bosses := []
	for a in cfg.act_count():
		var d := Bosses.get_def(cfg, Bosses.for_act(cfg, a))
		var beaten := int(b.bosses.get(str(a), 0))
		bosses.append("%s %s" % [d.name, ("✓ ×%d" % beaten) if beaten > 0 else "—"])
	_label(monsters, "Bosses:  " + "   ·   ".join(PackedStringArray(bosses)), 20, UITheme.CREAM)
	# Milestones: two columns.
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 30)
	miles.add_child(cols)
	var left := VBoxContainer.new()
	var right := VBoxContainer.new()
	for c in [left, right]:
		c.custom_minimum_size = Vector2(560, 0)
		c.add_theme_constant_override("separation", 6)
		cols.add_child(c)
	var ms: Array = cfg.get_value("meta.bestiary.milestones", [])
	for i in ms.size():
		var m: Dictionary = ms[i]
		var done: bool = profile.milestones.has(str(m.id))
		var l := _label(left if i < (ms.size() + 1) / 2 else right, "%s %s  (+%d XP)" % ["⭑" if done else "⭒", m.text, int(m.xp)], 20,
			Color("8fd18f") if done else UITheme.TAN)
		l.name = "Milestone_" + str(m.id)
	var close := Button.new()
	close.text = "Close"
	close.custom_minimum_size = Vector2(140, 44)
	close.pressed.connect(shade.queue_free)
	v.add_child(close)
	return shade

static func _label(parent: Control, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l
