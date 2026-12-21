## Trophy combo (toggle "trophy_combo"; KAN-130, ref: Balatro's hand-scoring moment). When a full
## Trophy row scores a hand, its three cards pop one after another, then the hand's name slams onto
## the board, tilted, with the payout under it. The rarer the hand, the bigger the moment:
##   Pair: the pops and a small name. Straight: + sparks. Flush: + confetti.
##   Three of a Kind: + a screen shake. Straight Flush: + a gold flash, a rainbow name and a long hold.
## Visual only: reacts to the "trophy_hand" event, animates drawing properties (scale, rotation,
## position, modulate) and restores them; everything it adds lives on the VFX overlay or fx layer
## and frees itself. With the toggle off, the combat screen shows the plain "PAIR! +2 gold" text.
class_name TrophyCombo
extends Node

const TOGGLE := "trophy_combo"
const TIER := {"pair": 0, "straight": 1, "flush": 2, "three_of_a_kind": 3, "straight_flush": 4}
## Sound per hand (combat screen plays it once the hand is read).
const SOUND := {"pair": "coin", "straight": "catch", "flush": "critical", "three_of_a_kind": "critical", "straight_flush": "victory"}
const POP := 0.13          # seconds between card pops
const LANDING := 0.5       # the third card's flight into the row (combat_screen._fly_to_score)
const NAME_SIZES := [40, 46, 52, 58, 66]
const HOLDS := [0.55, 0.7, 0.85, 1.05, 1.5]  # how long the name stays up after it lands

## The whole moment, pops to fade (the screen keeps the scored cards up this long).
static func duration(hand: String) -> float:
	var t: int = TIER.get(hand, 0)
	return LANDING + POP * 3 + 0.3 + HOLDS[t] + 0.3

func _ready() -> void:
	get_parent().combat_events.connect(_on_events)

func _on_events(screen: Control, events: Array) -> void:
	for e in events:
		if e.get("type", "") == "trophy_hand" and str(e.hand) != "" and VFXSettings.enabled(TOGGLE):
			celebrate(screen, str(e.hand), screen.payout_text(e.paid) if screen.has_method("payout_text") else "")

func celebrate(screen: Control, hand: String, pay_text: String) -> void:
	var tier: int = TIER.get(hand, 0)
	var color: Color = TrophyRowView.TIER_COLORS.get(hand, Color("f6dcaf"))
	var view: TrophyRowView = screen.get("trophy_view") if screen.get("trophy_view") is TrophyRowView else null
	# wait for the third card to land in its slot (the view shows the scored cards meanwhile)
	await get_tree().create_timer(LANDING).timeout
	if not is_instance_valid(screen) or not screen.is_inside_tree():
		return
	var cards: Array = view.filled_slots() if view else []
	for i in cards.size():
		_pop_card(cards[i], i * POP, color, tier, screen)
	await get_tree().create_timer(POP * cards.size() + 0.05).timeout
	if not is_instance_valid(screen) or not screen.is_inside_tree():
		return
	_slam_name(screen, hand, pay_text, tier, color)

## One card: a quick jump with a wobble and a spark, Balatro-style.
func _pop_card(c: Control, delay: float, color: Color, tier: int, screen: Control) -> void:
	var tw := c.create_tween()
	var rot := c.rotation
	var dir := -1.0 if get_parent().rng.randf() < 0.5 else 1.0
	tw.tween_interval(delay)
	tw.tween_callback(func():
		if is_instance_valid(screen) and screen.has_method("_sfx"):
			screen._sfx("card")
		if tier >= 1:
			_sparks(c.get_global_rect().get_center(), color, 10 + tier * 4))
	tw.tween_property(c, "scale", Vector2(1.38, 1.38), 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(c, "rotation", rot + dir * 0.16, 0.09)
	tw.tween_property(c, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(c, "rotation", rot, 0.22).set_trans(Tween.TRANS_BACK)

## The hand's name slams in over the middle of the board, tilted, with the payout under it.
func _slam_name(screen: Control, hand: String, pay_text: String, tier: int, color: Color) -> void:
	var vfx := get_parent()
	var box := VBoxContainer.new()
	box.name = "TrophyComboBanner"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", -4)
	var title := _label(Trophies.hand_name(GameConfig.default_config(), hand).to_upper() + "!", NAME_SIZES[tier], color, 10)
	box.add_child(title)
	if pay_text != "":
		box.add_child(_label(pay_text, 24, Color("f6dcaf"), 6))
	vfx.layer.add_child(box)
	# over the lineup, high enough that the tilted payout line clears the info panel below
	var centre := screen.get_global_transform_with_canvas() * Vector2(704, 245)
	var k := screen.get_global_transform_with_canvas().get_scale().x
	box.scale = Vector2(k, k)
	box.reset_size()
	await get_tree().process_frame  # labels size themselves
	if not is_instance_valid(box):
		return
	box.reset_size()
	box.pivot_offset = box.size / 2.0
	box.position = centre - box.size / 2.0
	box.rotation_degrees = -12.0
	box.scale = Vector2(0.25, 0.25) * k
	var tw := box.create_tween()
	tw.tween_property(box, "scale", Vector2(1.12, 1.12) * k, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(box, "rotation_degrees", -4.0, 0.16)
	tw.tween_property(box, "scale", Vector2.ONE * k, 0.12)
	# a lazy wobble while it hangs there
	tw.tween_property(box, "rotation_degrees", -2.0, HOLDS[tier] * 0.5).set_trans(Tween.TRANS_SINE)
	tw.tween_property(box, "rotation_degrees", -4.0, HOLDS[tier] * 0.5).set_trans(Tween.TRANS_SINE)
	tw.tween_property(box, "scale", Vector2(1.25, 1.25) * k, 0.25).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(box, "modulate:a", 0.0, 0.25)
	tw.tween_callback(box.queue_free)
	if tier >= 2:
		VFXBurst.spawn(vfx.layer, centre, 18 + tier * 10, [color, Color("ffd35a"), Color("f6dcaf"), Color.WHITE], vfx.rng,
			Vector2(260, 620) * k, -PI / 2.0, PI * 1.7, Vector2(4, 9) * k, Vector2(0.7, 1.2), 650.0 * k)
	if tier >= 3:
		_shake(screen, 4.0 + (tier - 3) * 4.0)
	if tier >= 4:
		_flash(vfx.layer, Color(1.0, 0.86, 0.35, 0.35))
		_rainbow(title, HOLDS[tier] + 0.3)

func _label(text: String, fs: int, color: Color, outline: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color("1a0f0a"))
	l.add_theme_constant_override("outline_size", outline)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("shadow_offset_x", 3)
	l.add_theme_constant_override("shadow_offset_y", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _sparks(at: Vector2, color: Color, n: int) -> void:
	var vfx := get_parent()
	VFXBurst.spawn(vfx.layer, at, n, [color, Color.WHITE, Color("ffd35a")], vfx.rng,
		Vector2(90, 260), -PI / 2.0, TAU, Vector2(2, 5), Vector2(0.3, 0.6), 400.0)

## Shakes the screen (drawing offset only) and puts it back exactly where it was.
func _shake(screen: Control, strength: float) -> void:
	var home := screen.position
	var tw := screen.create_tween()
	var rng: RandomNumberGenerator = get_parent().rng
	for i in 7:
		var f := strength * (1.0 - i / 7.0)
		tw.tween_property(screen, "position", home + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * f, 0.035)
	tw.tween_property(screen, "position", home, 0.04)

func _flash(parent: Node, color: Color) -> void:
	var r := ColorRect.new()
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size = get_viewport().get_visible_rect().size
	parent.add_child(r)
	var tw := r.create_tween()
	tw.tween_property(r, "color:a", 0.0, 0.45)
	tw.tween_callback(r.queue_free)

## The Straight Flush name cycles through the colours of the four suits and gold.
func _rainbow(l: Label, seconds: float) -> void:
	var cols := [Color("ffd35a"), Color("ff7b54"), Color("c77dff"), Color("5aa9ff"), Color("7ed957")]
	var tw := l.create_tween().set_loops(int(ceil(seconds / 0.5)))
	for c in cols:
		tw.tween_property(l, "theme_override_colors/font_color", c, 0.1)
