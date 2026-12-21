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
var record_label: Label  # lifetime record (KAN-036); null until a run has finished
var cards: Array[Control] = []
const LOGO_PX := 190
const LOGO_Y := -20.0  # the glow may run off the top edge; the letters start ~34 px down
var _t := 0.0

func setup(game_in: Node, _run = null) -> void:
	game = game_in

func _ready() -> void:
	# KAN-115: the CAVALDO wordmark, as large as fits above the tagline
	var logo := LogoView.make(LOGO_PX)
	logo.name = "Logo"
	logo.position = Vector2((1280 - logo.size.x) / 2.0, LOGO_Y)
	add_child(logo)
	var sub := Label.new()
	sub.text = "Roll the dice. Bend the odds. Catch the Monsters."
	sub.add_theme_font_size_override("font_size", 30)
	sub.add_theme_color_override("font_color", UITheme.TAN)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.size = Vector2(1280, 40)
	sub.position = Vector2(0, logo.position.y + logo.size.y)  # just under the letters and shadow, above the card fan
	add_child(sub)
	for i in FAN.size():
		var t := Art.tex(FAN[i])
		if FAN[i].contains("/cards/monster-"):  # §16.4: the fan shows the player's chosen looks
			var f: PackedStringArray = FAN[i].get_file().get_basename().split("-")
			t = Art.monster_card(Card.new(int(f[2]) if f[2] != "1" else Card.A, Art.SUIT_FILE.find(f[1])))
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
	var play := _button(top, "New Run", func(): game.choose_and_start(randi() % 1000000))
	play.add_theme_font_size_override("font_size", 32 if continue_button else 36)
	play.custom_minimum_size = Vector2(231 if continue_button else 300, 64)
	play.add_theme_stylebox_override("normal", UITheme.box(Color("3d7a2a"), UITheme.DARK, 4, 8))
	var h := HBoxContainer.new()
	col.add_child(h)
	seed_edit = LineEdit.new()
	seed_edit.placeholder_text = "seed"
	seed_edit.text_submitted.connect(func(_t): start_seeded())  # KAN-048: Enter starts the run
	seed_edit.custom_minimum_size = Vector2(150, 44)
	h.add_child(seed_edit)
	_button(h, "Seeded Run", start_seeded)
	var rules := _button(col, "How to Play", func(): game.open_rules())
	var quit := _button(col, "Quit", func(): game.quit_game())
	_build_record()
	_build_trainer()
	if continue_button:  # the column is wider: keep the other rows at their usual 300 px, centred
		for c: Control in [h, rules, quit]:
			c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			c.custom_minimum_size.x = 300

## Bottom-left: lifetime record and the Past runs button, once a run has finished.
func _build_record() -> void:
	var b := RunHistory.best()
	if int(b.runs) == 0:
		return
	var box := VBoxContainer.new()
	box.position = Vector2(24, 596)
	box.add_theme_constant_override("separation", 2)
	add_child(box)
	var head := _label_in(box, "RECORD", 22, Color("ffd35a"))
	head.name = "RecordHead"
	record_label = _label_in(box, "Runs %d · Wins %d\nBest %d pts · Act %d" % [b.runs, b.wins, b.best_points, b.best_act], 20, UITheme.TAN)
	var past := _button(box, "Past runs", func(): HistoryPanel.open(game))
	past.name = "PastRuns"
	past.add_theme_font_size_override("font_size", 18)
	past.custom_minimum_size = Vector2(140, 34)
	past.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

## Bottom-right: Trainer level and XP, and the Bestiary (§14).
var trainer_label: Label
func _build_trainer() -> void:
	var cfg: GameConfig = game.cfg
	var p := Profile.load_profile()
	var xp := int(p.trainer_xp)
	var lv := Meta.level_for(cfg, xp)
	var box := VBoxContainer.new()
	box.name = "Trainer"
	box.position = Vector2(1030, 560)
	box.custom_minimum_size = Vector2(226, 0)
	box.add_theme_constant_override("separation", 2)
	add_child(box)
	trainer_label = _label_in(box, "TRAINER Lv %d" % lv, 22, Color("ffd35a"))
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(220, 12)
	var lo := int(Meta.levels(cfg)[lv - 1].xp)
	var hi := Meta.next_level_xp(cfg, lv)
	bar.max_value = maxf(1.0, float(hi - lo)) if hi > 0 else 1.0
	bar.value = float(xp - lo) if hi > 0 else 1.0
	bar.tooltip_text = ("%d / %d Trainer XP" % [xp, hi]) if hi > 0 else "%d Trainer XP · %s" % [xp, Meta.perks(cfg, lv).title]
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	box.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	var best := _button(row, "Bestiary  %d/52" % Meta.caught_count(p), func(): BestiaryPanel.open(game))
	best.name = "BestiaryButton"
	best.add_theme_font_size_override("font_size", 18)
	best.custom_minimum_size = Vector2(130, 34)
	# §16: the Card Vault, with the banked gold
	var vault := _button(row, "Vault %d" % int(p.vault.gold), func(): CollectionPanel.open(game))
	vault.name = "VaultButton"
	vault.add_theme_font_size_override("font_size", 18)
	vault.custom_minimum_size = Vector2(90, 34)
	vault.tooltip_text = "Card Vault: buy new looks for your cards with banked gold"
	# §17: achievements page
	var ach := _button(box, "Achievements  %d/%d" % [(p.get("achievements", []) as Array).size(), Achievements.list(cfg).size()],
		func(): AchievementsPanel.open(game))
	ach.name = "AchievementsButton"
	ach.add_theme_font_size_override("font_size", 18)
	ach.custom_minimum_size = Vector2(226, 34)

func _label_in(parent: Control, text: String, font_px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_px)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

func _continue() -> void:
	if not game.continue_run():
		continue_button.text = "Save unusable"
		continue_button.disabled = true

func start_seeded() -> void:
	var s := seed_edit.text.strip_edges()
	if s == "":  # KAN-048: say why nothing happened
		seed_edit.placeholder_text = "type a seed first"
		seed_edit.grab_focus()
		return
	game.choose_and_start(Run.seed_from_text(s))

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
