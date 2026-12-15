## Title screen (KAN-022): logo, a fan of monster cards, New Run / seeded run / Quit.
extends Control

const FAN := [
	"res://Assets/Monsters/cards/monster-spades-5.png",
	"res://Assets/Monsters/bosses/boss-king-of-beasts.png",
	"res://Assets/Monsters/bosses/boss-joker.png",
	"res://Assets/Monsters/bosses/boss-witch-queen.png",
	"res://Assets/Monsters/cards/monster-hearts-8.png",
]

var game: Node
var seed_edit: LineEdit
var continue_button: Button
var cards: Array[Control] = []
var _t := 0.0

func setup(game_in: Node, _run = null) -> void:
	game = game_in

func _ready() -> void:
	var logo := Label.new()
	logo.text = "MONSTER'S GAMBIT"
	logo.add_theme_font_size_override("font_size", 104)
	logo.add_theme_color_override("font_color", Color("ffd35a"))
	logo.add_theme_color_override("font_shadow_color", UITheme.DARK)
	logo.add_theme_constant_override("shadow_offset_x", 6)
	logo.add_theme_constant_override("shadow_offset_y", 6)
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.size = Vector2(1280, 120)
	logo.position = Vector2(0, 26)
	add_child(logo)
	var sub := Label.new()
	sub.text = "Roll the dice. Bend the odds. Catch the Monsters."
	sub.add_theme_font_size_override("font_size", 30)
	sub.add_theme_color_override("font_color", UITheme.TAN)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.size = Vector2(1280, 40)
	sub.position = Vector2(0, 138)
	add_child(sub)
	for i in FAN.size():
		var t := Art.tex(FAN[i])
		if t == null:
			continue
		var cv := CardView.new().setup(t, 1.7, null)
		var off := float(i) - (FAN.size() - 1) / 2.0
		cv.position = Vector2(640 - 60 + off * 150, 196 + absf(off) * 18)
		cv.rotation = deg_to_rad(off * 7.0)
		add_child(cv)
		cards.append(cv)
	var col := VBoxContainer.new()
	col.position = Vector2(490, 482)
	col.custom_minimum_size = Vector2(300, 0)
	col.add_theme_constant_override("separation", 7)
	add_child(col)
	var top: Control = col
	if SaveGame.exists():  # Continue sits beside New Run so the menu keeps its height (KAN-034)
		top = HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		top.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(top)
		col.position.x -= 85
		col.custom_minimum_size.x = 470
		continue_button = _button(top, "Continue", _continue)
		continue_button.add_theme_font_size_override("font_size", 32)
		continue_button.custom_minimum_size = Vector2(231, 64)
		continue_button.add_theme_stylebox_override("normal", UITheme.box(Color("2a5a7a"), UITheme.DARK, 4, 8))
	var play := _button(top, "New Run", func(): game.new_run(randi() % 1000000))
	play.add_theme_font_size_override("font_size", 32 if continue_button else 36)
	play.custom_minimum_size = Vector2(231 if continue_button else 300, 64)
	play.add_theme_stylebox_override("normal", UITheme.box(Color("3d7a2a"), UITheme.DARK, 4, 8))
	var h := HBoxContainer.new()
	col.add_child(h)
	seed_edit = LineEdit.new()
	seed_edit.placeholder_text = "seed"
	seed_edit.custom_minimum_size = Vector2(150, 44)
	h.add_child(seed_edit)
	_button(h, "Seeded Run", start_seeded)
	var rules := _button(col, "How to Play", func(): game.open_rules())
	var quit := _button(col, "Quit", func(): game.quit_game())
	if continue_button:  # the column is wider: keep the other rows at their usual 300 px, centred
		for c: Control in [h, rules, quit]:
			c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			c.custom_minimum_size.x = 300

func _continue() -> void:
	if not game.continue_run():
		continue_button.text = "Save unusable"
		continue_button.disabled = true

func start_seeded() -> void:
	var s := seed_edit.text.strip_edges()
	if s == "":
		return
	game.new_run(int(s) if s.is_valid_int() else Rng.hash_string(s))

func _process(delta: float) -> void:
	_t += delta
	for i in cards.size():
		cards[i].position.y += sin(_t * 1.6 + i) * 0.12

func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(140, 44)
	b.pressed.connect(action)
	parent.add_child(b)
	return b
