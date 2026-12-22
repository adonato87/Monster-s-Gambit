## A yes / no question above the current screen (KAN-045). Esc or "No" cancels.
class_name ConfirmBox
extends RefCounted

## `no_text` names the way out ("Cancel"; the new-run question says "Keep my run", KAN-171).
static func open(parent: Node, question: String, yes_text: String, on_yes: Callable, no_text := "Cancel") -> Control:
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.02, 0.02, 0.85)
	shade.size = Vector2(1280, 720)
	shade.z_index = 55
	parent.add_child(shade)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.custom_minimum_size = Vector2(560, 0)
	panel.position = Vector2(360, 250)
	shade.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	panel.add_child(v)
	var q := Label.new()
	q.text = question
	q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	q.custom_minimum_size = Vector2(520, 0)
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.add_theme_font_size_override("font_size", 28)
	v.add_child(q)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	v.add_child(row)
	var yes := Button.new()
	yes.name = "Yes"
	yes.text = yes_text
	yes.custom_minimum_size = Vector2(220, 48)
	yes.add_theme_stylebox_override("normal", UITheme.box(Color("7a2a1a"), UITheme.DARK, 3, 8))
	yes.pressed.connect(func():
		shade.queue_free()
		on_yes.call())
	row.add_child(yes)
	var no := Button.new()
	no.name = "No"
	no.text = no_text
	no.custom_minimum_size = Vector2(220, 48)
	no.pressed.connect(shade.queue_free)
	row.add_child(no)
	Modal.register(shade)
	return shade
