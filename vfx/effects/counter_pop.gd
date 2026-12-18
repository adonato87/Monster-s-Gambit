## Counter pop (toggle "counter_pop"; ref: balatro_03_deal_score_flip f_03–f_04, numbers reacting).
## In combat the Health, Gold and Block numbers give the same quick pulse the Points counter already
## gives when a caught card lands on it (combat_screen._pulse). Points is left alone (no double pop).
## Only the label's scale/pivot are animated (drawing only), restored exactly; the text is the game's.
extends Node

const TOGGLE := "counter_pop"

func _ready() -> void:
	get_parent().combat_events.connect(_on_events)

## Which label a combat event changes.
static func label_for(e: Dictionary) -> String:
	match str(e.get("type", "")):
		"damage":
			return "lbl_hp" if int(e.get("taken", 0)) > 0 else ("lbl_block" if int(e.get("blocked", 0)) > 0 else "")
		"heal":
			return "lbl_hp" if int(e.get("amount", 0)) > 0 else ""
		"gold":
			return "lbl_gold"
		"block":
			return "lbl_block"
	return ""

func _on_events(screen: Control, events: Array) -> void:
	if not VFXSettings.enabled(TOGGLE):
		return
	for e: Dictionary in events:
		var key := label_for(e)
		var l = screen.get(key) if key != "" else null
		if l is Control:
			pop.call_deferred(l)  # after the screen has written the new number

func pop(target) -> void:  # untyped: a deferred pop may find the screen already freed
	if not is_instance_valid(target) or not target is Control or not target.is_inside_tree():
		return
	var l: Control = target
	var old: Tween = l.get_meta("vfx_tween") if l.has_meta("vfx_tween") else null
	var pivot: Vector2 = l.get_meta("vfx_pivot") if l.has_meta("vfx_pivot") else l.pivot_offset
	if old and old.is_valid():
		old.kill()
	l.set_meta("vfx_pivot", pivot)
	l.pivot_offset = Vector2(0, l.size.y / 2.0)  # grow from the left, where the text starts
	l.scale = Vector2(1.3, 1.3)
	var tw := l.create_tween()
	l.set_meta("vfx_tween", tw)
	# explicit start: the container re-sorts after the new text and resets scale to 1 before the
	# tween's first step would read it
	tw.tween_property(l, "scale", Vector2.ONE, 0.2).from(Vector2(1.3, 1.3)).set_trans(Tween.TRANS_BACK)
	tw.tween_callback(func():
		l.pivot_offset = pivot
		l.remove_meta("vfx_pivot"))
