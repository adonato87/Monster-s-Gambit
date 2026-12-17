## KAN-099: a big red X laid over something the boss sealed (a relic button, a card, a companion).
## Ignores the mouse, so the control under it still shows its tooltip.
class_name RedX
extends Control

const COLOR := Color("e0203a")

## Covers `target` with a red X that follows its size.
static func cover(target: Control) -> RedX:
	var x := RedX.new()
	x.name = "RedX"
	x.mouse_filter = Control.MOUSE_FILTER_IGNORE
	x.set_anchors_preset(Control.PRESET_FULL_RECT)
	target.add_child(x)
	return x

func _ready() -> void:
	resized.connect(queue_redraw)

func _draw() -> void:
	var pad := minf(size.x, size.y) * 0.12
	var a := Vector2(pad, pad)
	var b := size - Vector2(pad, pad)
	var w := clampf(minf(size.x, size.y) * 0.12, 4.0, 12.0)
	for pair in [[a, b], [Vector2(b.x, a.y), Vector2(a.x, b.y)]]:
		draw_line(pair[0], pair[1], Color(0, 0, 0, 0.7), w + 4.0)
	for pair in [[a, b], [Vector2(b.x, a.y), Vector2(a.x, b.y)]]:
		draw_line(pair[0], pair[1], COLOR, w)
