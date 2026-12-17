## Builds the game's pixel UI theme in code (Jersey 10 font, flat chunky panels in the card palette).
class_name UITheme
extends RefCounted

const CREAM := Color("f6dcaf")
const TAN := Color("e4c19c")
const OCHRE := Color("c08b4c")
const UMBER := Color("95714b")
const BROWN := Color("724930")
const DARK := Color("5a2314")
const INDIGO := Color("3f3b93")
const NAVY := Color("190657")
const RED := Color("bf1929")
const ORANGE := Color("e43b00")
const INK := Color("1a0f0a")
const GOOD := Color("7ed957")

## Relic rarity colours (owner request, KAN-107): common green, uncommon blue, rare purple.
const RARITY := {"common": Color("7ed957"), "uncommon": Color("5aa9ff"), "rare": Color("c77dff")}
const RARITY_BG := {"common": Color("15301c"), "uncommon": Color("14254a"), "rare": Color("2a1840")}

static func rarity_color(rarity) -> Color:
	return RARITY.get(str(rarity), CREAM)

static func rarity_bg(rarity) -> Color:
	return RARITY_BG.get(str(rarity), Color("2a1840"))

static var font: Font = load("res://Assets/fonts/Jersey10-Regular.ttf")

static func box(bg: Color, border: Color, width := 3, pad := 8, shadow := true) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_content_margin_all(pad)
	s.anti_aliasing = false
	if shadow:
		s.shadow_color = Color(0, 0, 0, 0.45)
		s.shadow_size = 0
		s.shadow_offset = Vector2(4, 4)
	return s

static func build() -> Theme:
	var t := Theme.new()
	t.default_font = font
	t.default_font_size = 26
	t.set_color("font_color", "Label", CREAM)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.6))
	t.set_constant("shadow_offset_x", "Label", 2)
	t.set_constant("shadow_offset_y", "Label", 2)
	t.set_stylebox("panel", "PanelContainer", box(Color("2b1a12"), OCHRE))
	t.set_stylebox("panel", "Panel", box(Color("2b1a12"), OCHRE))
	t.set_stylebox("normal", "Button", box(BROWN, DARK, 3, 10))
	t.set_stylebox("hover", "Button", box(OCHRE, DARK, 3, 10))
	t.set_stylebox("pressed", "Button", box(DARK, INK, 3, 10, false))
	t.set_stylebox("disabled", "Button", box(Color("3a2a22"), Color("2a1c16"), 3, 10, false))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", CREAM)
	t.set_color("font_hover_color", "Button", INK)
	t.set_color("font_pressed_color", "Button", CREAM)
	t.set_color("font_disabled_color", "Button", Color("6b5546"))
	t.set_font_size("font_size", "Button", 26)
	t.set_stylebox("background", "ProgressBar", box(Color("1a0f0a"), DARK, 2, 0, false))
	var fill := box(RED, RED, 0, 0, false)
	t.set_stylebox("fill", "ProgressBar", fill)
	t.set_color("default_color", "RichTextLabel", TAN)
	t.set_font("normal_font", "RichTextLabel", font)
	t.set_font_size("normal_font_size", "RichTextLabel", 20)
	t.set_stylebox("panel", "TooltipPanel", box(Color("2b1a12"), OCHRE, 2, 8, false))
	t.set_color("font_color", "TooltipLabel", CREAM)
	t.set_font("font", "TooltipLabel", font)
	t.set_font_size("font_size", "TooltipLabel", 22)
	return t
