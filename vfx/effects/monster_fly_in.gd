## Monster fly-in (toggle "monster_fly_in"; ref: balatro_03_deal_score_flip f_01–f_02, cards dealt
## onto the table one after another, landing with a small overshoot). A Monster arriving on the
## board (the opening lineup, and each refill at the start of a turn) drops in from above, fading and
## growing in, and settles with a little bounce; several arrive one after another.
## The lineup is rebuilt on every refresh, so each Monster flies in only the first time its card
## appears on that combat screen. No rotation: CardView's own sway owns the art's rotation.
## Only the card art node's position.y / scale / modulate are animated, and all are restored.
extends Node

const TOGGLE := "monster_fly_in"
const STAGGER := 0.08
const TIME := 0.32
const DROP := -90.0

func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)

func _on_node_added(n: Node) -> void:
	if n is CardView and n.payload is Monster:
		if n.payload.is_boss and VFXSettings.enabled("boss_intro"):
			return  # the Boss gets its own, heavier entrance (KAN-124)
		_maybe_fly.call_deferred(n)

static func combat_screen_of(n: Node) -> Node:
	var p := n.get_parent()
	while p != null:
		var s: Script = p.get_script()
		if s != null and s.resource_path.ends_with("combat_screen.gd"):
			return p
		p = p.get_parent()
	return null

func _maybe_fly(cv) -> void:
	if not VFXSettings.enabled(TOGGLE) or not is_instance_valid(cv) or not cv.is_inside_tree():
		return
	var screen := combat_screen_of(cv)
	if screen == null:
		return
	# key: the Monster → [frame it arrived, its place in that arrival's order]
	var seen: Dictionary = screen.get_meta("vfx_seen_monsters") if screen.has_meta("vfx_seen_monsters") else {}
	var key: int = cv.payload.get_instance_id()
	var frame := Engine.get_process_frames()
	if seen.has(key) and int(seen[key][0]) != frame:
		return  # already on the board: a rebuild, not an arrival
	if not seen.has(key):
		# the screen may rebuild the lineup more than once in the frame a Monster arrives
		var i := 0
		if screen.has_meta("vfx_fly_frame") and int(screen.get_meta("vfx_fly_frame")) == frame:
			i = int(screen.get_meta("vfx_fly_count", 0))
		screen.set_meta("vfx_fly_frame", frame)
		screen.set_meta("vfx_fly_count", i + 1)
		seen[key] = [frame, i]
		screen.set_meta("vfx_seen_monsters", seen)
	var i: int = seen[key][1]
	fly(cv, i * STAGGER)

func fly(cv: CardView, delay := 0.0) -> Tween:
	var art := cv.content()
	var old = cv.get_meta("vfx_tween") if cv.has_meta("vfx_tween") else null
	if old is Tween and old.is_valid():
		old.kill()
	var pivot := art.pivot_offset
	art.pivot_offset = Vector2(art.size.x / 2.0, art.size.y)
	art.position.y = DROP
	art.scale = Vector2(0.8, 0.8)
	art.modulate.a = 0.0
	cv._popping = delay + TIME + 0.05  # CardView pauses its hover-scale easing while popping
	var tw := art.create_tween().set_parallel(true)
	cv.set_meta("vfx_tween", tw)
	tw.tween_property(art, "position:y", 0.0, TIME).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(art, "scale", Vector2.ONE, TIME).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(art, "modulate:a", 1.0, TIME * 0.5).set_delay(delay)
	tw.chain().tween_callback(func():
		art.pivot_offset = pivot
		art.scale = Vector2.ONE
		art.modulate.a = 1.0
		# the lift (hover / selected target) owns position.y; put it where CardView wants it
		art.position.y = -18.0 if cv.selected else 0.0)
	return tw
