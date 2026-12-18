## Boss intro (toggle "boss_intro"; ref: balatro_05_boss_blind f_01–f_03, the Boss Blind arriving
## with weight). When a Boss fight opens, the Boss card slams down onto the board: it falls from
## higher than a normal Monster, lands with a squash, the screen gives one short shake and a puff
## of dust kicks out from under the card.
## Adapted from the brief's "dim + zoom": the fight opens with the seal banner ("6♠ SEALED!",
## KAN-099), and a dim or a zoomed card would sit on top of it just when it needs reading. The slam
## covers nothing and is over in about half a second; input is never blocked.
## Animated: the Boss card art's position.y / scale / modulate (restored) and the combat screen's
## position (shake, restored exactly). Dust is drawn on the VFX overlay with the VFX layer's RNG.
extends Node

const TOGGLE := "boss_intro"
const FALL := 0.26
const DROP := -300.0
const SHAKE_PX := 7.0
const SHAKE_STEPS := 6
const DUST := [Color("b8a68a"), Color("d9c9a8"), Color("f0e2c4"), Color("9c8a70")]

func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)

func _on_node_added(n: Node) -> void:
	if n is CardView and n.payload is Monster and n.payload.is_boss:
		_maybe_slam.call_deferred(n)

## Only the Boss's first appearance on a combat screen slams (the lineup rebuilds on every refresh;
## it may rebuild more than once in the opening frame).
func _maybe_slam(cv) -> void:
	if not VFXSettings.enabled(TOGGLE) or not is_instance_valid(cv) or not cv.is_inside_tree():
		return
	var screen = get_parent().get_node("monster_fly_in").combat_screen_of(cv)
	if screen == null:
		return
	var key: int = cv.payload.get_instance_id()
	var frame := Engine.get_process_frames()
	if screen.has_meta("vfx_boss_slam"):
		var at: Array = screen.get_meta("vfx_boss_slam")
		if at[0] != key or at[1] != frame:
			return
	screen.set_meta("vfx_boss_slam", [key, frame])
	slam(cv, screen)

func slam(cv: CardView, screen: Control) -> Tween:
	var art := cv.content()
	var old = cv.get_meta("vfx_tween") if cv.has_meta("vfx_tween") else null
	if old is Tween and old.is_valid():
		old.kill()
	var pivot := art.pivot_offset
	art.pivot_offset = Vector2(art.size.x / 2.0, art.size.y)
	art.position.y = DROP
	art.scale = Vector2(1.12, 1.12)
	art.modulate.a = 0.0
	cv._popping = FALL + 0.3  # CardView pauses its hover-scale easing while popping
	var tw := art.create_tween()
	cv.set_meta("vfx_tween", tw)
	tw.set_parallel(true)
	tw.tween_property(art, "position:y", 0.0, FALL).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(art, "scale", Vector2.ONE, FALL).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(art, "modulate:a", 1.0, FALL * 0.4)
	tw.set_parallel(false)
	tw.tween_callback(func(): _land(cv, screen))
	tw.tween_property(art, "scale", Vector2(1.08, 0.9), 0.05)  # squash on impact
	tw.tween_property(art, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		art.pivot_offset = pivot
		art.scale = Vector2.ONE
		art.modulate.a = 1.0
		art.position.y = -18.0 if cv.selected else 0.0)
	return tw

func _land(cv: CardView, screen: Control) -> void:
	if is_instance_valid(screen):
		shake(screen)
	if is_instance_valid(cv) and cv.is_inside_tree():
		var r := cv.content().get_global_rect()
		dust(Vector2(r.get_center().x, r.end.y))

func shake(target: Control) -> Tween:
	var vfx := get_parent()
	var old = target.get_meta("vfx_shake") if target.has_meta("vfx_shake") else null
	var home: Vector2 = target.get_meta("vfx_home") if target.has_meta("vfx_home") else target.position
	if old is Tween and old.is_valid():
		old.kill()
	target.set_meta("vfx_home", home)
	var tw := target.create_tween()
	target.set_meta("vfx_shake", tw)
	for i in SHAKE_STEPS:
		var k := 1.0 - float(i) / SHAKE_STEPS
		var off := Vector2(vfx.rng.randf_range(-1.0, 1.0), vfx.rng.randf_range(-1.0, 1.0)) * SHAKE_PX * k
		tw.tween_property(target, "position", home + off.round(), 0.03)
	tw.tween_property(target, "position", home, 0.03)
	tw.tween_callback(func():
		target.position = home
		target.remove_meta("vfx_home"))
	return tw

func dust(at: Vector2) -> Array:
	var vfx := get_parent()
	var out := []
	for side in [PI, 0.0]:  # kicked out to the left and right along the ground
		var b := VFXBurst.spawn(vfx.layer, at + Vector2(0, -6), 20, DUST, vfx.rng, Vector2(220, 480),
			side - signf(cos(side)) * 0.3, 0.6, Vector2(5, 10), Vector2(0.45, 0.8), -90.0)
		b.drag = 2.2
		out.append(b)
	return out
