## Button press squash (toggle "button_squash"; ref: dndg_01_blackjack_round f_04, the HIT button).
## On press a button squashes and springs back. Only its scale/pivot (drawing only; containers
## never read them) are animated, and both are restored exactly. Clicks work exactly as before.
extends Node

const TOGGLE := "button_squash"

func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)

func _on_node_added(n: Node) -> void:
	if n is BaseButton and not n.has_meta("vfx_squash"):
		n.set_meta("vfx_squash", true)
		n.button_down.connect(squash.bind(n))

func squash(b: BaseButton) -> void:
	if not VFXSettings.enabled(TOGGLE) or not is_instance_valid(b) or not b.is_inside_tree():
		return
	var old: Tween = b.get_meta("vfx_tween") if b.has_meta("vfx_tween") else null
	var pivot: Vector2 = b.get_meta("vfx_pivot", b.pivot_offset)
	if old and old.is_valid():
		old.kill()
	b.set_meta("vfx_pivot", pivot)
	b.pivot_offset = b.size / 2.0
	var tw := b.create_tween()
	b.set_meta("vfx_tween", tw)
	tw.tween_property(b, "scale", Vector2(1.07, 0.9), 0.05)
	tw.tween_property(b, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		b.pivot_offset = pivot
		b.remove_meta("vfx_pivot"))
