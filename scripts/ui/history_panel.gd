## Past runs overlay (KAN-036): recent results, and a button to replay any run's seed.
class_name HistoryPanel
extends RefCounted

static func open(game: Node) -> Control:
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.02, 0.02, 0.85)
	shade.size = Vector2(1280, 720)
	shade.z_index = 50
	game.add_child(shade)
	var panel := PanelContainer.new()
	panel.position = Vector2(220, 70)
	panel.custom_minimum_size = Vector2(840, 0)
	shade.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var title := Label.new()
	title.text = "PAST RUNS"
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color("ffd35a"))
	v.add_child(title)
	var b := RunHistory.best()
	var totals := Label.new()
	totals.text = "Runs %d  ·  Wins %d  ·  Best %d pts  ·  Furthest Act %d" % [b.runs, b.wins, b.best_points, b.best_act]
	totals.add_theme_color_override("font_color", UITheme.TAN)
	v.add_child(totals)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(800, 420)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.name = "Rows"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 6)
	scroll.add_child(rows)
	for e in RunHistory.runs():
		var row := HBoxContainer.new()
		rows.add_child(row)
		var l := Label.new()
		l.text = RunHistory.describe(e)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.add_theme_color_override("font_color", UITheme.GOOD if e.get("result") == "victory" else UITheme.CREAM)
		row.add_child(l)
		var run_seed := int(e.get("seed", 0))
		var play := Button.new()
		play.text = "Play seed %d" % run_seed
		play.tooltip_text = "Start a new run with the same seed (same maps and draws if you play the same way)"
		play.add_theme_font_size_override("font_size", 18)
		play.custom_minimum_size = Vector2(170, 0)
		# §14.5: the same setup it was played with, limited to what is unlocked now.
		var was: Dictionary = e.get("setup", {}) if e.get("setup") is Dictionary else {}
		play.pressed.connect(func(): game.confirm_new_run(run_seed,
			Meta.make_setup(game.cfg, Profile.load_profile(), int(was.get("challenge", 0)), str(was.get("starter", "")))
			if game.autosave else {}))  # "Keep my run" returns here
		row.add_child(play)
	if rows.get_child_count() == 0:
		var none := Label.new()
		none.text = "No finished runs yet."
		rows.add_child(none)
	var close := Button.new()
	close.text = "Close"
	close.pressed.connect(shade.queue_free)
	Modal.register(shade)
	v.add_child(close)
	return shade
