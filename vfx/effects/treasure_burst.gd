## Treasure burst (toggle "treasure_burst"; ref: balatro_04_pack_burst f_02–f_04, the pack bursting
## into confetti as the cards land). When the treasure screen opens, the find (gold, relic or rare
## card) springs in from small with a little overshoot while gold and cream confetti bursts out
## behind it. No wind-up shake (it would only delay what you found); Continue is not animated.
## Only drawing properties of the find are animated (scale/pivot, restored); confetti is on the
## VFX overlay layer.
extends Node

const TOGGLE := "treasure_burst"
const COLORS := [Color("ffd35a"), Color("f6dcaf"), Color("e08a1e"), Color("ffffff"), Color("fff07a")]

func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)

func _on_node_added(n: Node) -> void:
	if n.name == "TreasureCenter" and n is CenterContainer:
		celebrate(n)

## The things that were found: everything in the treasure column except the Continue button.
static func finds(center: Node) -> Array:
	var out := []
	if center.get_child_count() == 0:
		return out
	for c in center.get_child(0).get_children():
		if c is Control and not (c is Button):
			out.append(c)
	return out

func celebrate(center: Control) -> void:
	if not VFXSettings.enabled(TOGGLE):
		return
	# The column is built and laid out over the next frame or two; keep it transparent meanwhile so
	# the find doesn't flash at full size before it springs in. Always restored below.
	var alpha := center.modulate.a
	center.modulate.a = 0.0
	var last := Rect2()
	for i in 6:
		await get_tree().process_frame
		if not is_instance_valid(center) or not center.is_inside_tree():
			return
		var items_now := finds(center)
		var r: Rect2 = items_now[0].get_global_rect() if not items_now.is_empty() else Rect2()
		if r.size.y > 0 and r == last:
			break  # layout has settled
		last = r
	center.modulate.a = alpha
	if center.is_queued_for_deletion() or center.get_parent() == null:
		return  # the screen is going away (e.g. Continue pressed straight away)
	var items := finds(center)
	if items.is_empty():
		return
	var area := Rect2()
	for i in items.size():
		var c: Control = items[i]
		area = c.get_global_rect() if i == 0 else area.merge(c.get_global_rect())
		spring(c, i * 0.06)
	burst(area.get_center(), center)

func spring(c: Control, delay := 0.0) -> void:
	var pivot := c.pivot_offset
	c.pivot_offset = c.size / 2.0
	c.scale = Vector2(0.55, 0.55)
	var tw := c.create_tween()
	c.set_meta("vfx_tween", tw)
	# explicit start value: containers may re-sort and reset scale before the first step
	tw.tween_property(c, "scale", Vector2.ONE, 0.34).from(Vector2(0.55, 0.55)).set_delay(delay) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): c.pivot_offset = pivot)

## Confetti bursting out from *behind* the find (drawn in the screen just under the treasure column),
## so it never covers what you found. Without a column (tests) it goes on the VFX overlay.
func burst(at: Vector2, behind: Control = null) -> Array:
	var vfx := get_parent()
	var parent: Node = vfx.layer
	var origin := at
	if behind != null and is_instance_valid(behind) and behind.is_inside_tree() and behind.get_parent() is CanvasItem:
		parent = behind.get_parent()
		origin = (parent as CanvasItem).get_global_transform().affine_inverse() * at
	var a := VFXBurst.spawn(parent, origin, 34, COLORS, vfx.rng, Vector2(360, 720), -PI / 2.0, PI * 1.6,
		Vector2(4, 9), Vector2(0.8, 1.3), 700.0)
	var b := VFXBurst.spawn(parent, origin, 14, COLORS, vfx.rng, Vector2(240, 420), -PI / 2.0, TAU,
		Vector2(3, 5), Vector2(1.0, 1.6), 140.0)  # slower sparkles that drift
	a.drag = 0.8
	b.drag = 1.6
	for x in [a, b]:
		x.z_index = 0
		if parent != vfx.layer:
			parent.move_child(x, behind.get_index())  # just under the column: behind the find
	return [a, b]
