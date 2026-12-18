## Reward flip (toggle "reward_flip"; ref: balatro_03_deal_score_flip f_00, a card edge-on mid-flip,
## and f_01–f_02, cards arriving one after another). When the reward screen first shows its card
## draft, each card starts face-down (the game's own card back, Art.card_back) and flips face-up,
## one after another. Only the first reveal flips: the screen rebuilds on every click (choosing a
## card), and those rebuilds don't flip again.
## Only the card's art node is animated (scale.x, restored to 1), using CardView's own "popping"
## pause so its hover easing doesn't fight the flip; the back is a temporary overlay.
extends Node

const TOGGLE := "reward_flip"
const STAGGER := 0.09
const DOWN := 0.09   # face-down half: squash to edge-on
const UP := 0.16     # face-up half: open with a little overshoot

func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)

func _on_node_added(n: Node) -> void:
	if n is CardView and n.payload is Card:
		_maybe_flip.call_deferred(n)

static func reward_screen_of(n: Node) -> Node:
	var p := n.get_parent()
	while p != null:
		var s: Script = p.get_script()
		if s != null and s.resource_path.ends_with("node_screen.gd"):
			return p if p.get("run") != null and p.run.screen == "reward" else null
		p = p.get_parent()
	return null

func _maybe_flip(target) -> void:
	if not VFXSettings.enabled(TOGGLE) or not is_instance_valid(target) or not target.is_inside_tree():
		return
	var screen := reward_screen_of(target)
	if screen == null:
		return
	# The first build's cards all arrive in one frame; a rebuild after a click comes later.
	var frame := Engine.get_process_frames()
	if screen.has_meta("vfx_flip_frame") and int(screen.get_meta("vfx_flip_frame")) != frame:
		return
	screen.set_meta("vfx_flip_frame", frame)
	var i: int = screen.get_meta("vfx_flip_count", 0)
	screen.set_meta("vfx_flip_count", i + 1)
	flip(target, i * STAGGER)

func flip(cv: CardView, delay := 0.0) -> Tween:
	var art := cv.content()
	var back := TextureRect.new()
	back.name = "VFXBack"
	back.texture = Art.card_back()
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode = TextureRect.STRETCH_SCALE
	back.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.size = art.size
	art.add_child(back)
	cv._popping = delay + DOWN + UP + 0.05  # CardView pauses its hover-scale easing while popping
	art.scale = Vector2.ONE
	var tw := art.create_tween()
	cv.set_meta("vfx_tween", tw)
	tw.tween_interval(delay)
	tw.tween_property(art, "scale:x", 0.0, DOWN).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(back.queue_free)
	tw.tween_property(art, "scale:x", 1.0, UP).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_callback(func(): art.scale = Vector2.ONE)
	return tw
