## Settings overlay: Master / Music / SFX volume and fullscreen. Saved on close.
class_name SettingsPanel
extends RefCounted

static func open(game: Node) -> Control:
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.02, 0.02, 0.8)
	shade.size = Vector2(1280, 720)
	shade.z_index = 50
	game.add_child(shade)
	var panel := PanelContainer.new()
	panel.position = Vector2(440, 170)
	panel.custom_minimum_size = Vector2(400, 0)
	shade.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	var title := Label.new()
	title.text = "SETTINGS"
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color("ffd35a"))
	v.add_child(title)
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
		s.custom_minimum_size = Vector2(360, 24)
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
	v.add_child(fs)
	for opt in [["crt", "CRT effect", func(): game.apply_post_fx()], ["card_motion", "Card sway", func(): pass],
			["hints", "Combat tips", func(): Settings.set_value("hint_wins", 0)]]:
		var cb := CheckBox.new()
		cb.text = opt[1]
		cb.name = opt[0]
		cb.button_pressed = bool(Settings.get_value(opt[0]))
		var key: String = opt[0]
		var after: Callable = opt[2]
		cb.toggled.connect(func(on):
			Settings.set_value(key, on)
			after.call())
		v.add_child(cb)
	var close := Button.new()
	close.text = "Close"
	var do_close := func():
		Settings.save_settings()
		shade.queue_free()
	close.pressed.connect(do_close)
	Modal.register(shade, do_close)
	v.add_child(close)
	return shade
