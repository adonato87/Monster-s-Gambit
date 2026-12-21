## Achievements page (§17.1, KAN-144): every achievement with its condition and reward. Unlocked
## ones are bright with a ⭑; locked ones are dimmed but still show the condition, so players know
## what to aim for. Cosmetic rewards show a small preview of the card they give.
class_name AchievementsPanel
extends ColorRect

const PREVIEW := Vector2(28, 42)

var game: Node

static func open(game_in: Node) -> AchievementsPanel:
	var p := AchievementsPanel.new()
	p.game = game_in
	p.name = "Achievements"
	game_in.add_child(p)
	Modal.register(p)
	return p

func _ready() -> void:
	var cfg: GameConfig = game.cfg
	var profile := Profile.load_profile()
	var done: Array = profile.get("achievements", [])
	var all := Achievements.list(cfg)
	color = Color(0.05, 0.02, 0.02, 0.92)
	size = Vector2(1280, 720)
	z_index = 50
	var panel := PanelContainer.new()
	panel.position = Vector2(24, 12)
	panel.custom_minimum_size = Vector2(1232, 0)
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	panel.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 24)
	v.add_child(head)
	_label(head, "ACHIEVEMENTS", 30, Color("ffd35a"))
	var count := _label(head, "%d / %d" % [done.size(), all.size()], 24, UITheme.TAN)
	count.name = "Count"
	count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	v.add_child(cols)
	var left := VBoxContainer.new()
	var right := VBoxContainer.new()
	for c in [left, right]:
		c.custom_minimum_size = Vector2(600, 0)
		c.add_theme_constant_override("separation", 2)
		cols.add_child(c)
	for i in all.size():
		_row(left if i < (all.size() + 1) / 2 else right, all[i], done.has(str(all[i].id)))
	var close := Button.new()
	close.name = "Close"
	close.text = "Close"
	close.custom_minimum_size = Vector2(140, 34)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(queue_free)
	v.add_child(close)

func _row(parent: Control, a: Dictionary, unlocked: bool) -> void:
	var row := HBoxContainer.new()
	row.name = "Ach_" + str(a.id)
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var pic := TextureRect.new()
	pic.name = "Preview"
	pic.custom_minimum_size = PREVIEW
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture = preview(a.reward)
	if not unlocked:
		pic.modulate = Color(0.4, 0.4, 0.45, 0.9)
	row.add_child(pic)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 0)
	row.add_child(text)
	var title := _label(text, "%s %s  ·  %s" % ["⭑" if unlocked else "⭒", a.name, Achievements.reward_text(a.reward)], 17,
		Color("8fd18f") if unlocked else UITheme.CREAM)
	title.name = "Title"
	var cond := _label(text, "%s  (%s)" % [a.text, a.tier], 14, UITheme.TAN if unlocked else Color(0.7, 0.62, 0.5))
	cond.name = "Condition"

## The card a cosmetic reward gives (its Monster card, or the deck's back); a coin for gold.
static func preview(reward: Dictionary) -> Texture2D:
	if reward.has("gold"):
		return Art.coin("heads")
	if str(reward.item) == Vault.BACK:
		return Art.vault_back(str(reward.deck))
	return Art.vault_card(str(reward.deck), Card.from_code(str(reward.item)), true)

func _label(parent: Control, text: String, font_px: int, c: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_constant_override("line_spacing", -4)
	l.add_theme_font_size_override("font_size", font_px)
	l.add_theme_color_override("font_color", c)
	parent.add_child(l)
	return l
