## Overlay listing every card in the player's deck. Optional `on_pick` makes cards selectable
## (used by shop removal / upgrades).
class_name DeckView
extends RefCounted

static func open(parent: Control, run: Run, title := "Your Deck", on_pick: Callable = Callable(), filter: Callable = Callable()) -> Control:
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.02, 0.02, 0.8)
	shade.size = Vector2(1280, 720)
	parent.add_child(shade)
	var panel := PanelContainer.new()
	panel.position = Vector2(140, 50)
	panel.custom_minimum_size = Vector2(1000, 620)
	shade.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 40)
	t.add_theme_color_override("font_color", Color("ffd35a"))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(980, 480)
	v.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	scroll.add_child(grid)
	var cards := run.player.deck.duplicate()
	cards.sort_custom(func(a, b): return a.rank < b.rank if a.rank != b.rank else a.suit < b.suit)
	for c in cards:
		var cv := CardView.new().setup(Art.card(c), 1.0, c)
		cv.tooltip_text = c.label() + (" (upgraded)" if c.upgraded else "")
		if on_pick.is_valid():
			var ok: bool = not filter.is_valid() or filter.call(c)
			cv.dimmed = not ok
			if ok:
				cv.clicked.connect(func(_v): shade.queue_free(); on_pick.call(c))
		grid.add_child(cv)
	var close := Button.new()
	close.text = "Close"
	close.pressed.connect(shade.queue_free)
	Modal.register(shade)
	v.add_child(close)
	return shade
