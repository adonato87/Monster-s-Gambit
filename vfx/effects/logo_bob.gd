## Logo bob (toggle "logo_bob"; ref: balatro_01_title_sway f_01–f_03, title letters swaying and
## bobbing, each with its own phase). On the title screen only, each letter of the CAVALDO logo
## bobs and rocks gently. The side-panel logos stay still so nothing moves while you play.
## The logo's own glyph layers are hidden and per-letter copies (same LogoView look, same size and
## spacing) are drawn in their place, inside the logo node; its rect and position are unchanged.
## The copies are drawn layer by layer like the logo itself (every glow, then every shadow, then
## every body, then every light top), so one letter's outline never cuts into its neighbour.
extends Node

const TOGGLE := "logo_bob"
const SPEED := 2.1      # bob speed (rad/s)
const ROCK := 0.035     # max tilt (rad)

var letters := []  # [[LogoView per layer], index]
var _t := 0.0

func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)

static func is_title_logo(n: Node) -> bool:
	if not n is LogoView or n.get_parent() == null:
		return false
	var s: Script = n.get_parent().get_script()
	return s != null and s.resource_path.ends_with("title_screen.gd")

func _on_node_added(n: Node) -> void:
	if is_title_logo(n):
		attach.call_deferred(n)

func attach(target) -> Control:
	if not VFXSettings.enabled(TOGGLE) or not is_instance_valid(target) or target.has_node("VFXLetters"):
		return null
	var logo: LogoView = target
	for c in logo.get_children():
		(c as CanvasItem).visible = false
	var box := Control.new()
	box.name = "VFXLetters"
	box.size = logo.size
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.add_child(box)
	letters = letters.filter(func(l): return is_instance_valid(l[0][0]))
	var probe := LogoView.make(logo.font_px, "C")
	var layers := probe.get_child_count()  # glow, shadow, body, top
	probe.free()
	var per_letter := []
	for i in logo.text.length():
		per_letter.append([])
	for k in layers:
		var layer := Control.new()
		layer.name = "Layer%d" % k
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(layer)
		for i in logo.text.length():
			var lv := LogoView.make(logo.font_px, logo.text[i])
			lv.position = Vector2(LogoView.text_width(logo.font_px, logo.text.substr(0, i)), 0)
			lv.pivot_offset = lv.size / 2.0
			for j in lv.get_child_count():
				(lv.get_child(j) as CanvasItem).visible = j == k
			layer.add_child(lv)
			per_letter[i].append(lv)
	for i in logo.text.length():
		letters.append([per_letter[i], i])
	return box

func _process(delta: float) -> void:
	if letters.is_empty():
		return
	_t += delta
	var alive := false
	for l in letters:
		if not is_instance_valid(l[0][0]):
			continue
		alive = true
		var i: int = l[1]
		var amp: float = l[0][0].font_px * 0.022
		var dy := roundf(sin(_t * SPEED + i * 0.75) * amp)
		var rot := sin(_t * SPEED * 0.8 + i * 0.9 + 1.3) * ROCK
		for lv: Control in l[0]:
			lv.position.y = dy
			lv.rotation = rot
	if not alive:
		letters.clear()
