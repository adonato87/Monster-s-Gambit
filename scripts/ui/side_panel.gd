## Shared left-hand run panel for non-combat screens: title, act, health, gold, deck, relics, team.
class_name SidePanel
extends RefCounted

static func build(game: Node, run: Run, parent: Control) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.position = Vector2(12, 12)
	panel.custom_minimum_size = Vector2(254, 696)
	parent.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	var p := run.player
	var logo := LogoView.fit(230, 84)  # KAN-115
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(logo)
	_l(col, "Act %d · %s" % [run.act_index + 1, run.cfg.act(run.act_index).name], 22, UITheme.TAN)
	_l(col, "Health  %d / %d" % [p.health, p.max_health], 26)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 18)
	bar.show_percentage = false
	bar.max_value = p.max_health
	bar.value = p.health
	col.add_child(bar)
	_l(col, "Gold    %d" % p.gold, 26, Color("ffd35a"))
	_l(col, "Points  %d" % int(run.stats.points), 26)
	_l(col, "Deck    %d cards" % p.deck.size(), 26)
	# KAN-107: each relic name in its rarity colour (as in combat).
	var names := p.relics.map(func(id):
		var d := Relics.get_def(run.cfg, id)
		return "[color=#%s]%s[/color]" % [UITheme.rarity_color(d.get("rarity", "")).to_html(false), str(d.get("name", id))])
	var rl := RichTextLabel.new()
	rl.bbcode_enabled = true
	rl.fit_content = true
	rl.scroll_active = false
	rl.add_theme_font_size_override("normal_font_size", 20)
	rl.text = "Relics: " + (", ".join(names) if not names.is_empty() else "none")
	col.add_child(rl)
	rl.custom_minimum_size = Vector2(230, 0)
	rl.mouse_filter = Control.MOUSE_FILTER_STOP
	rl.tooltip_text = "\n".join(p.relics.map(func(id): return "%s: %s" % [Relics.get_def(run.cfg, id).name, Relics.get_def(run.cfg, id).text]))
	if not p.companions.is_empty():  # §13
		var parts := []
		var tips := []
		for i in p.companions.size():
			var d := Companions.slot_def(run.cfg, p, i)
			parts.append("%s %s %s" % [d.label, d.name, Companions.xp_pips(run.cfg, p, i)])
			tips.append(Companions.tooltip(run.cfg, p, i))
		var tl := _l(col, "Team: " + ", ".join(parts), 20, Color("8fd18f"))
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD
		tl.custom_minimum_size = Vector2(230, 0)
		tl.mouse_filter = Control.MOUSE_FILTER_STOP
		tl.tooltip_text = "\n\n".join(tips)
	var b := Button.new()
	b.text = "View Deck"
	b.pressed.connect(func(): DeckView.open(parent, run))
	col.add_child(b)
	return panel

static func _l(parent: Control, text: String, size: int, color := UITheme.CREAM, center := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l
