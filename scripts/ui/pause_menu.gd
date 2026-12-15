## In-run menu (KAN-046): opened by Esc or the top-right Menu button while a run is on screen.
## The run autosaves after every action, so leaving to the title keeps it for Continue.
class_name PauseMenu
extends RefCounted

static func open(game: Node) -> Control:
	var shade := ColorRect.new()
	shade.name = "PauseMenu"
	shade.color = Color(0.05, 0.02, 0.02, 0.8)
	shade.size = Vector2(1280, 720)
	shade.z_index = 45
	game.add_child(shade)
	var panel := PanelContainer.new()
	panel.position = Vector2(490, 170)
	panel.custom_minimum_size = Vector2(300, 0)
	shade.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color("ffd35a"))
	v.add_child(title)
	var add := func(text: String, action: Callable) -> Button:
		var b := Button.new()
		b.name = text.replace(" ", "")
		b.text = text
		b.custom_minimum_size = Vector2(280, 48)
		b.pressed.connect(action)
		v.add_child(b)
		return b
	add.call("Resume", shade.queue_free)
	add.call("How to Play", func(): game.open_rules())
	add.call("Settings", func(): SettingsPanel.open(game))
	var menu: Button = add.call("Main Menu", func():
		shade.queue_free()
		game.show_title())
	menu.tooltip_text = "Your run is saved: Continue from the title screen" if game.autosave else "Debug run: not saved"
	add.call("Quit Game", func(): game.quit_game())
	var note := Label.new()
	note.text = "Your run is saved after every move." if game.autosave else "Debug start: this run is not saved."
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 18)
	note.add_theme_color_override("font_color", UITheme.TAN)
	v.add_child(note)
	Modal.register(shade)
	return shade
