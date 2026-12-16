## Settings overlay: Master / Music / SFX volume and fullscreen. Saved on close.
class_name SettingsPanel
extends RefCounted

static func open(game: Node) -> Control:
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.02, 0.02, 0.8)
	shade.size = Vector2(1280, 720)
	shade.z_index = 50
	game.add_child(shade)
	# KAN-040: two columns (volumes | toggles) so the panel fits the 720 px screen with room to grow.
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.position = Vector2(290, 150)
	panel.custom_minimum_size = Vector2(700, 0)
	shade.add_child(panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 16)
	panel.add_child(outer)
	var title := Label.new()
	title.text = "SETTINGS"
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color("ffd35a"))
	outer.add_child(title)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 28)
	outer.add_child(cols)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	cols.add_child(v)
	var toggles := VBoxContainer.new()
	toggles.add_theme_constant_override("separation", 12)
	toggles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(toggles)
	for key in ["master", "music", "sfx"]:
		var l := Label.new()
		l.text = {"master": "Master volume", "music": "Music", "sfx": "Sound effects"}[key]
		v.add_child(l)
		var s := HSlider.new()
		s.name = key
		s.min_value = 0.0
		s.max_value = 1.0
		s.step = 0.05
		s.value = float(Settings.get_value(key))
		s.custom_minimum_size = Vector2(330, 24)
		s.value_changed.connect(func(val):
			Settings.set_value(key, val)
			game.audio.apply_settings()
			if key == "sfx":
				game.audio.play("click"))
		v.add_child(s)
	var fs := CheckBox.new()
	fs.text = "Fullscreen"
	fs.button_pressed = bool(Settings.get_value("fullscreen"))
	fs.toggled.connect(func(on):
		Settings.set_value("fullscreen", on)
		game.apply_window_mode())
	toggles.add_child(fs)
	for opt in [["crt", "CRT effect", func(): game.apply_post_fx()], ["card_motion", "Card sway", func(): pass],
			["hints", "Combat tips", func():
				Settings.set_value("hint_wins", 0)
				if game.current and game.current.has_method("_render_hint"):  # KAN-051: show / hide now
					game.current._render_hint()]]:
		var cb := CheckBox.new()
		cb.text = opt[1]
		cb.name = opt[0]
		cb.button_pressed = bool(Settings.get_value(opt[0]))
		var key: String = opt[0]
		var after: Callable = opt[2]
		cb.toggled.connect(func(on):
			Settings.set_value(key, on)
			after.call())
		toggles.add_child(cb)
	# §14.1: clears Trainer XP, the Bestiary and Challenge unlocks (not the run history).
	var reset := Button.new()
	reset.name = "ResetProgress"
	reset.text = "Reset progress"
	reset.tooltip_text = "Clear Trainer level, Bestiary and Challenge unlocks"
	reset.pressed.connect(func():
		ConfirmBox.open(game, "Reset all progress?\nTrainer level, Bestiary and Challenge\nunlocks will be lost.", "Reset",
			func(): Profile.reset()))
	toggles.add_child(reset)
	var close := Button.new()
	close.text = "Close"
	var do_close := func():
		Settings.save_settings()
		shade.queue_free()
	close.pressed.connect(do_close)
	Modal.register(shade, do_close)
	close.name = "Close"
	outer.add_child(close)
	return shade
