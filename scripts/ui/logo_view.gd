## The CAVALDO wordmark (KAN-115): two-tone gold letters with an ink outline, a drop shadow and a
## soft purple glow. One look everywhere: title screen, side panels, combat panel.
class_name LogoView
extends Control

const TEXT := "CAVALDO"
const TOP := Color("ffe680")      # upper half of each letter
const BOTTOM := Color("e0a020")   # lower half
const INK := Color("12061e")      # outline and drop shadow
const GLOW := Color(0.75, 0.5, 1.0, 0.3)  # purple halo
const CAP := 0.54  # Jersey 10 capitals are 54 % of the font size tall (measured), centred in the label

var font_px := 64
var text := TEXT

## A logo at font size `px`; its size is the ink box including glow and shadow.
static func make(px: int, word := TEXT) -> LogoView:
	var l := LogoView.new()
	l.font_px = px
	l.text = word
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l._build()
	return l

## The biggest logo (up to `max_px`) whose letters fit in `width` pixels.
static func fit(width: float, max_px: int) -> LogoView:
	var px := max_px
	while px > 12 and text_width(px) + _pad(px) * 2.0 > width:
		px -= 2
	return make(px)

static func text_width(px: int, word := TEXT) -> float:
	return UITheme.font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x

static func _pad(px: int) -> float:
	return ceilf(px / 6.0)  # room for the glow / outline around the letters

func _build() -> void:
	var pad := _pad(font_px)
	var h := ceilf(font_px * CAP) + pad * 2.0
	custom_minimum_size = Vector2(text_width(font_px, text) + pad * 2.0, h)
	size = custom_minimum_size
	var shadow := Vector2(font_px / 16.0, font_px / 16.0).round()
	add_child(_glyphs(GLOW, maxi(2, font_px / 4), GLOW, Vector2.ZERO))       # halo
	add_child(_glyphs(INK, maxi(2, font_px / 9), INK, shadow))              # drop shadow
	add_child(_glyphs(BOTTOM, maxi(2, font_px / 9), INK, Vector2.ZERO))     # outlined body
	var clip := Control.new()  # the upper half in the lighter gold
	clip.name = "TopHalf"
	clip.clip_contents = true
	clip.size = Vector2(size.x, size.y * 0.5)
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(clip)
	clip.add_child(_glyphs(TOP, 0, INK, Vector2.ZERO))

func _glyphs(col: Color, outline: int, ocol: Color, off: Vector2) -> Label:
	var l := Label.new()
	l.text = text
	l.size = size
	l.position = off
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", UITheme.font)
	l.add_theme_font_size_override("font_size", font_px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", outline)
	l.add_theme_color_override("font_outline_color", ocol)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	return l
