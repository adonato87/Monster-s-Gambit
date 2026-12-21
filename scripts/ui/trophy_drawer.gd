## §15 Trophy hands chart (KAN-130): opened from the pinned HANDS note on the combat screen. A panel
## swings out from the right edge like a door (hinged on the screen edge) over a dimmed board; a
## click outside it, its Close button, the note again or Esc swings it shut. An overlay (Modal), so
## the combat shortcuts stand down while it is open. Display only.
class_name TrophyDrawer
extends Control

const SCREEN := Vector2(1280, 720)
const PANEL := Vector2(520, 600)
const OPEN_TIME := 0.32
const CLOSE_TIME := 0.2
## The hands, best first, with example cards (Monster cards) for the chart.
const EXAMPLES := {
	"straight_flush": ["5H", "6H", "7H"],
	"three_of_a_kind": ["9S", "9C", "9D"],
	"flush": ["2D", "8D", "KD"],
	"straight": ["4C", "5D", "6S"],
	"pair": ["7S", "7H", "2C"],
}
## How often a hand turns up when you plan your catches for it (strong bot, 7,671 rows, KAN-130).
const RARITY := {
	"straight_flush": "about 1 row in 50", "three_of_a_kind": "about 1 row in 50", "flush": "about 1 row in 10",
	"straight": "about 1 row in 6", "pair": "about 1 row in 4",
}

var cfg: GameConfig
var panel: PanelContainer
var backdrop: ColorRect
var _closing := false
## The hand the row is heading for (highlighted), or "".
var highlight := ""

static func open(parent: Control, cfg_in: GameConfig, highlight_hand := "") -> TrophyDrawer:
	var d := TrophyDrawer.new()
	d.cfg = cfg_in
	d.highlight = highlight_hand
	d.name = "TrophyDrawer"
	parent.add_child(d)
	return d

func _ready() -> void:
	size = SCREEN
	mouse_filter = Control.MOUSE_FILTER_STOP
	Modal.register(self, close)
	backdrop = ColorRect.new()
	backdrop.color = Color(0, 0, 0, 0.0)
	backdrop.size = SCREEN
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			close())
	add_child(backdrop)
	panel = PanelContainer.new()
	panel.name = "Chart"
	panel.add_theme_stylebox_override("panel", UITheme.box(Color("241812"), UITheme.OCHRE, 4, 14))
	panel.custom_minimum_size = PANEL
	panel.size = PANEL
	panel.position = Vector2(SCREEN.x - PANEL.x - 8, (SCREEN.y - PANEL.y) / 2.0 + 10)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)
	_build(panel)
	# the door swings open on its right-edge hinge
	panel.pivot_offset = Vector2(PANEL.x, PANEL.y / 2.0)
	panel.scale = Vector2(0.05, 1.0)
	panel.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(panel, "scale", Vector2.ONE, OPEN_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "modulate:a", 1.0, OPEN_TIME * 0.5)
	tw.tween_property(backdrop, "color:a", 0.45, OPEN_TIME)

func close() -> void:
	if _closing:
		return
	_closing = true
	remove_from_group(Modal.GROUP)  # closed at once for input; the swing is only a look
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween().set_parallel(true)
	tw.tween_property(panel, "scale", Vector2(0.05, 1.0), CLOSE_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(panel, "modulate:a", 0.0, CLOSE_TIME)
	tw.tween_property(backdrop, "color:a", 0.0, CLOSE_TIME)
	tw.chain().tween_callback(queue_free)

func is_closing() -> bool:
	return _closing

func _build(into: Control) -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	into.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := _label(head, "TROPHY HANDS", 30, Color("ffd35a"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var x := Button.new()
	x.name = "Close"
	x.text = "Close"
	x.add_theme_font_size_override("font_size", 18)
	x.pressed.connect(close)
	head.add_child(x)
	var intro := _label(col, "Every 3 Monsters you catch make a hand. Best first; only the best pays. Bosses don't count, and the row starts empty each fight.", 17, UITheme.TAN)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size = Vector2(PANEL.x - 28, 0)
	for h in Trophies.order(cfg):
		col.add_child(_hand_row(h))

func _hand_row(hand: String) -> Control:
	var d := Trophies.def(cfg, hand)
	var tier: Color = TrophyRowView.TIER_COLORS.get(hand, UITheme.CREAM)
	var box := PanelContainer.new()
	box.name = "Hand_" + hand
	var on := hand == highlight
	box.add_theme_stylebox_override("panel", UITheme.box(Color(tier.darkened(0.78), 0.95), tier if on else tier.darkened(0.45), 3 if on else 2, 6, false))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", -14)  # fanned, overlapping like a held hand
	cards.custom_minimum_size = Vector2(118, 0)
	row.add_child(cards)
	var ex: Array = EXAMPLES.get(hand, [])
	for i in ex.size():
		var tr := TextureRect.new()
		tr.texture = Art.monster_card(Card.from_code(ex[i]))
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.custom_minimum_size = Vector2(46, 69)
		tr.pivot_offset = Vector2(23, 69)
		tr.rotation_degrees = (i - 1) * 6.0
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# the pair example: the odd card out is dimmed so the pair stands out
		if hand == "pair" and i == 2:
			tr.modulate = Color(1, 1, 1, 0.45)
		cards.add_child(tr)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var name_row := HBoxContainer.new()
	text.add_child(name_row)
	var nm := _label(name_row, str(d.get("name", hand)), 22, tier)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(name_row, str(RARITY.get(hand, "")), 14, UITheme.UMBER)
	var needs := _label(text, str(d.get("needs", "")), 15, UITheme.TAN)
	needs.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	needs.custom_minimum_size = Vector2(330, 0)
	var pays := _label(text, str(d.get("text", "")), 17, UITheme.CREAM)
	pays.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pays.custom_minimum_size = Vector2(330, 0)
	return box

func _label(parent: Control, text: String, fs: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l
