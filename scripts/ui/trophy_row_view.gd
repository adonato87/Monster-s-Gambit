## §15 Trophy row (KAN-130) on the combat screen: three card slots in the strip right of the lineup
## (x 1136–1272, under the ? / Menu buttons), a hint naming the catch that would finish a hand, and a
## pinned "HANDS" note that opens the hand chart (TrophyDrawer). Display only: reads Combat, never
## changes it.
class_name TrophyRowView
extends Control

const X := 1136
const Y := 54
const W := 136
const SLOT := Vector2(46, 69)  # a Monster card at 0.48 scale
const SLOT_TOP := 24
const FRAME_H := 242  # title + 3 slots of 69 with 2 px gaps + a 5 px margin
const HINT_Y := 245   # one line: "7♥ → Straight Flush"
## The note's place is fixed: it ends at y 352 on screen (54 + 266 + 32), clear of the dice tray and
## the Roll buttons (y 372). It never moves, whatever the hint says.
const NOTE_Y := 266
const NOTE_SIZE := Vector2(92, 32)
const TIER_COLORS := {
	"pair": Color("e4c19c"), "straight": Color("5aa9ff"), "flush": Color("7ed957"),
	"three_of_a_kind": Color("c77dff"), "straight_flush": Color("ffd35a"),
}

signal open_chart

var cfg: GameConfig
var combat: Combat
var slots: Array[Control] = []   # one Control per slot; holds a TextureRect when filled
var lbl_title: Label
var lbl_next: Label
var note: Button
## Cards just scored: shown for a moment (the hand's celebration) before the row empties.
var _held: Array = []
var _hold_id := 0

func setup(cfg_in: GameConfig, combat_in: Combat) -> TrophyRowView:
	cfg = cfg_in
	combat = combat_in
	name = "TrophyRow"
	position = Vector2(X, Y)
	size = Vector2(W, NOTE_Y + NOTE_SIZE.y + 4)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := Panel.new()
	frame.name = "Frame"
	frame.position = Vector2.ZERO
	frame.size = Vector2(W, FRAME_H)
	frame.add_theme_stylebox_override("panel", UITheme.box(Color(0.1, 0.06, 0.05, 0.6), Color("5a2314"), 3, 6, false))
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	frame.tooltip_text = "Trophy row: every 3 Monsters you catch make a poker hand.\nBosses don't count. Click the HANDS note for the chart."
	add_child(frame)
	lbl_title = _label("TROPHY ROW", 16, UITheme.TAN)
	lbl_title.position = Vector2(0, 4)
	lbl_title.size = Vector2(W, 20)
	lbl_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var dashes := Control.new()  # empty-slot outlines, drawn above the frame and under the cards
	dashes.name = "Dashes"
	dashes.size = size
	dashes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dashes.draw.connect(func(): _draw_dashes(dashes))
	add_child(dashes)
	for i in Trophies.row_size(cfg):
		var s := Control.new()
		s.name = "Slot%d" % i
		s.position = Vector2((W - SLOT.x) / 2.0, SLOT_TOP + i * (SLOT.y + 2))
		s.size = SLOT
		s.pivot_offset = SLOT / 2.0
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(s)
		slots.append(s)
	lbl_next = _label("", 13, Color("ffd35a"))
	lbl_next.position = Vector2(0, HINT_Y)
	lbl_next.size = Vector2(W, 18)
	lbl_next.clip_text = true
	lbl_next.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl_next.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_next.visible = false
	note = Button.new()
	note.name = "HandsNote"
	note.text = "HANDS"
	note.tooltip_text = "Show the Trophy hands and what they pay."
	note.add_theme_font_size_override("font_size", 18)
	note.add_theme_color_override("font_color", UITheme.INK)
	note.add_theme_color_override("font_hover_color", UITheme.INK)
	note.add_theme_color_override("font_pressed_color", UITheme.INK)
	var paper := UITheme.box(UITheme.CREAM, UITheme.OCHRE, 2, 4)
	note.add_theme_stylebox_override("normal", paper)
	note.add_theme_stylebox_override("hover", UITheme.box(Color("fff1d2"), UITheme.ORANGE, 2, 4))
	note.add_theme_stylebox_override("pressed", UITheme.box(UITheme.TAN, UITheme.ORANGE, 2, 4))
	note.add_theme_stylebox_override("focus", paper)
	note.size = NOTE_SIZE
	note.position = Vector2((W - NOTE_SIZE.x) / 2.0, NOTE_Y)
	note.pivot_offset = note.size / 2.0
	note.rotation_degrees = -4.0
	note.pressed.connect(func(): open_chart.emit())
	add_child(note)
	var pin := ColorRect.new()  # the pin holding the note up
	pin.color = UITheme.RED
	pin.size = Vector2(8, 8)
	pin.position = Vector2(42, -3)
	pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.add_child(pin)
	refresh()
	return self

func _label(text: String, fs: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l

## Keeps just-scored cards in the slots for `seconds` (the celebration), then the row shows empty.
## KAN-171: each hold is numbered and its own timer releases it, unless a newer hold replaced it. (It
## used to compare the wall clock with the game clock; when they drifted by over 10 ms the release
## was skipped and the scored cards stayed in the row while new catches filled the real one.)
func hold(codes: Array, seconds: float) -> void:
	_held = codes.duplicate()
	_hold_id += 1
	var id := _hold_id
	refresh()
	get_tree().create_timer(seconds).timeout.connect(func():
		if is_instance_valid(self) and id == _hold_id:
			_held = []
			refresh())

## The caught card flying to slot `i` lands after `delay`: the slot's card appears then, with a pop.
func arrive(i: int, delay: float) -> void:
	if i >= 0 and i < slots.size():
		slots[i].set_meta("arrive_delay", delay)

func holding() -> bool:
	return not _held.is_empty()

## The slot Controls that show a card right now (for effects).
func filled_slots() -> Array:
	return slots.filter(func(s): return s.get_child_count() > 0)

func refresh() -> void:
	if combat == null:
		return
	visible = combat.trophy_enabled
	var codes: Array = _held if holding() else combat.trophy_row.map(func(m): return m.card.code())
	for i in slots.size():
		var s := slots[i]
		var want := str(codes[i]) if i < codes.size() else ""
		if s.has_meta("code") and str(s.get_meta("code")) == want:
			continue
		for ch in s.get_children():
			ch.queue_free()
		s.remove_meta("landing")
		s.set_meta("code", want)
		s.queue_redraw()
		if want == "":
			continue
		var tr := TextureRect.new()
		tr.texture = Art.monster_card(Card.from_code(want))
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.size = SLOT
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.add_child(tr)
		var delay := float(s.get_meta("arrive_delay", 0.0))
		s.remove_meta("arrive_delay")
		if delay > 0.0:
			# Still flying in: hidden, and the slot keeps its dashed outline until the card lands.
			tr.modulate.a = 0.0
			s.set_meta("landing", true)
			var tw := tr.create_tween()
			tw.tween_interval(delay)
			tw.tween_property(tr, "modulate:a", 1.0, 0.01)
			tw.tween_callback(func(): if is_instance_valid(s): _land(s))
	_render_next(codes)
	if has_node("Dashes"):
		get_node("Dashes").queue_redraw()

func _land(s: Control) -> void:
	s.remove_meta("landing")
	if has_node("Dashes"):
		get_node("Dashes").queue_redraw()
	s.scale = Vector2(1.22, 1.22)
	s.create_tween().tween_property(s, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## With 2 cards in the row: the Monsters in the lineup that would finish a hand, best first.
func next_hint() -> String:
	if holding() or combat.trophy_row.size() != Trophies.row_size(cfg) - 1:
		return ""
	var row := combat.trophy_row.map(func(m): return m.card)
	var best := ""
	var best_rank := 99
	var who := []
	var order := Trophies.order(cfg)
	for m in combat.lineup:
		if m.is_boss or m.card == null:
			continue
		var h := Trophies.completes(cfg, row, m.card)
		if h == "":
			continue
		var r := order.find(h)
		if r < best_rank:
			best_rank = r
			best = h
			who = [m.card.label()]
		elif r == best_rank:
			who.append(m.card.label())
	if best == "":
		return ""
	return "%s → %s" % [" ".join(who.slice(0, 2)), Trophies.hand_name(cfg, best)]

func _render_next(_codes: Array) -> void:
	var t := next_hint()
	lbl_next.text = t
	lbl_next.visible = t != ""


## Empty slots: a dashed outline.
func _draw_dashes(on: Control) -> void:
	for s in slots:
		if s.get_child_count() > 0 and str(s.get_meta("code", "")) != "" and not s.get_meta("landing", false):
			continue
		var r := Rect2(s.position, SLOT)
		var c := Color(UITheme.TAN, 0.35)
		var dash := 6.0
		var x := r.position.x
		while x < r.end.x:
			on.draw_line(Vector2(x, r.position.y), Vector2(minf(x + dash, r.end.x), r.position.y), c, 2)
			on.draw_line(Vector2(x, r.end.y), Vector2(minf(x + dash, r.end.x), r.end.y), c, 2)
			x += dash * 2
		var y := r.position.y
		while y < r.end.y:
			on.draw_line(Vector2(r.position.x, y), Vector2(r.position.x, minf(y + dash, r.end.y)), c, 2)
			on.draw_line(Vector2(r.end.x, y), Vector2(r.end.x, minf(y + dash, r.end.y)), c, 2)
			y += dash * 2
