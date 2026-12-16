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
	again.pressed.connect(func(): game.new_run(randi() % 1000000))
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
