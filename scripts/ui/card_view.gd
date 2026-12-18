## A card on screen: pixel texture at an integer scale, hover lift, selection and dim states.
class_name CardView
extends Control

signal clicked(view: CardView)

var texture: Texture2D
var scale_factor := 1.0
var selected := false:
	set(v):
		selected = v
		_update_lift()
var dimmed := false:
	set(v):
		dimmed = v
		modulate = Color(0.55, 0.5, 0.5) if v else Color.WHITE
## KAN-085: a pulsing gold frame, for a hand card that would make a sure catch.
var glow := false:
	set(v):
		glow = v
		queue_redraw()
var _glow_t := 0.0
## KAN-090: a solid gold outline that follows the card, for the targeted Monster.
var outline := false:
	set(v):
		outline = v
		queue_redraw()
var payload  # Card or Monster
var _lift := 0.0
var _hover := false
var _tex_rect: TextureRect
## Idle sway + hover tilt (KAN-031). Each card gets its own phase so a hand doesn't move in lockstep.
var _phase := randf() * TAU
var _t := 0.0
var _tilt := 0.0
var _popping := 0.0

func setup(tex: Texture2D, factor: float, data = null) -> CardView:
	texture = tex
	scale_factor = factor
	payload = data
	custom_minimum_size = Vector2(96, 144) * factor
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	_tex_rect = TextureRect.new()
	_tex_rect.texture = tex
	_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tex_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_tex_rect.size = custom_minimum_size
	_tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tex_rect.pivot_offset = custom_minimum_size / 2
	add_child(_tex_rect)
	mouse_entered.connect(func(): _hover = true; _update_lift())
	mouse_exited.connect(func(): _hover = false; _update_lift())
	return self

## KAN-109: a small word tag across the card (CURSED / SEALED), drawn over any red X. Tags stack
## upward from just below the middle. Ignores the mouse, so the card keeps its tooltip.
func add_tag(text: String, color: Color) -> PanelContainer:
	var n := get_children().filter(func(c): return c.name.begins_with("Tag")).size()
	var p := PanelContainer.new()
	p.name = "Tag%d" % n
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.z_index = 2
	p.add_theme_stylebox_override("panel", UITheme.box(Color(0.08, 0.04, 0.06, 0.92), color, 2, 6))
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", int(16 * scale_factor))
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	add_child(p)
	var sz := p.get_combined_minimum_size()
	p.size = sz
	p.position = Vector2((custom_minimum_size.x - sz.x) / 2.0, custom_minimum_size.y * 0.58 - n * (sz.y + 4.0))
	return p

func add_layer(tex: Texture2D) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.size = custom_minimum_size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tex_rect.add_child(r)
	return r

func _draw() -> void:
	if outline and _tex_rect:
		var r := Rect2(_tex_rect.position + Vector2(-4, -4), custom_minimum_size + Vector2(8, 8))
		draw_rect(r.grow(2), Color(0.12, 0.07, 0.02, 0.9), false, 3.0)  # dark rim so gold reads on light art
		draw_rect(r, Color(1.0, 0.84, 0.3), false, 4.0)
	if glow:
		var a := 0.55 + 0.35 * sin(_glow_t * 5.0)
		var top := _tex_rect.position.y if _tex_rect else 0.0
		draw_rect(Rect2(Vector2(-5, top - 5), custom_minimum_size + Vector2(10, 10)), Color(1.0, 0.84, 0.3, a), false, 5.0)

func _process(delta: float) -> void:
	if glow:
		_glow_t += delta
		queue_redraw()
	elif outline:
		queue_redraw()  # follows the lift and sway
	if not bool(Settings.get_value("card_motion")):
		_tex_rect.rotation = 0.0
		return
	_t += delta
	var target_tilt := 0.0
	if _hover and not dimmed:
		var local := get_local_mouse_position().x / maxf(size.x, 1.0) - 0.5
		target_tilt = clampf(local, -0.5, 0.5) * 0.12
	_tilt = lerpf(_tilt, target_tilt, minf(1.0, delta * 12.0))
	_tex_rect.rotation = sin(_t * 1.3 + _phase) * 0.012 + _tilt
	if _popping > 0.0:
		_popping -= delta
		return
	var s := 1.04 if (_hover and not dimmed) else 1.0
	_tex_rect.scale = _tex_rect.scale.lerp(Vector2(s, s), minf(1.0, delta * 14.0))

func content() -> Control:
	return _tex_rect

func _update_lift() -> void:
	var target := 0.0
	if selected:
		target = -18.0
	elif _hover and not dimmed:
		target = -8.0
	var tw := create_tween()
	tw.tween_property(_tex_rect, "position:y", target, 0.08)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit(self)
		accept_event()

## Little squash-and-pop, used when something happens to this card.
func pop(strength := 0.12) -> void:
	_popping = 0.2
	_tex_rect.pivot_offset = custom_minimum_size / 2
	var tw := create_tween()
	tw.tween_property(_tex_rect, "scale", Vector2.ONE * (1.0 + strength), 0.07)
	tw.tween_property(_tex_rect, "scale", Vector2.ONE, 0.12)

func shake() -> void:
	var tw := create_tween()
	for i in 4:
		tw.tween_property(_tex_rect, "position:x", 6.0 if i % 2 == 0 else -6.0, 0.04)
	tw.tween_property(_tex_rect, "position:x", 0.0, 0.04)
