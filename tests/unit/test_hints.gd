## KAN-035: first-run combat tips follow the turn step by step.
extends TestCase

var cfg := GameConfig.default_config()

func _combat() -> Combat:
	var r := Run.start(cfg, 5)
	r.enter_node(r.available_nodes()[0])
	r.start_combat()
	return r.combat

func test_tips_walk_through_a_turn() -> void:
	var c := _combat()
	assert_eq(Hints.pick(c).id, "target")
	assert_eq(Hints.pick(c).focus, "lineup")
	c.select_target(c.lineup[0].id)
	assert_eq(Hints.pick(c).id, "roll")
	c.roll(2)
	var id: String = Hints.pick(c).id
	if c.preview().success:
		assert_eq(id, "catch")
	else:
		assert_eq(id, "bend")
		assert_eq(Hints.pick(c).focus, "hand")
	assert_eq(Hints.pick(c, true).id, "options", "a selected card asks how to play it")
	while c.attempts_left > 0 and not c.is_over():
		if not c.has_roll():
			if c.target() == null:
				c.select_target(c.lineup[0].id)
			c.roll(2)
		c.confirm()
	if not c.is_over():
		assert_eq(Hints.pick(c).id, "end")
		assert_eq(Hints.pick(c).focus, "end")

func test_no_tip_outside_the_action_step() -> void:
	var r := Run.start(cfg, 5)
	r.enter_node(r.available_nodes()[0])
	assert_eq(Hints.pick(r.combat), {}, "not started")
	assert_eq(Hints.pick(null), {})

func test_tips_switch_off_after_wins_and_can_be_hidden() -> void:
	Settings.load_settings()
	Settings.set_value("hints", true)
	Settings.set_value("hint_wins", 0)
	assert_true(Hints.enabled())
	for i in Settings.HINT_WINS - 1:
		Hints.record_win()
	assert_true(Hints.enabled(), "still on before the last win")
	Hints.record_win()
	assert_false(Hints.enabled(), "off after %d wins" % Settings.HINT_WINS)
	Settings.load_settings()
	assert_false(Hints.enabled(), "remembered")
	Settings.set_value("hints", true)
	Hints.hide_for_good()
	Settings.load_settings()
	assert_false(Hints.enabled())
	Settings.set_value("hints", true)
	Settings.set_value("hint_wins", 0)
	Settings.save_settings()

func test_combat_screen_shows_and_points_tips() -> void:
	Settings.set_value("hints", true)
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	game.run.enter_node(game.run.available_nodes()[0])
	game.show_current()
	var s = game.current
	assert_true(s.hint_panel.visible, "tip shown in the first fight")
	assert_eq(s.hint.id, "target")
	assert_true(s.hint_focus() == s.lineup_box)
	s.selected_card_uid = game.run.combat.piles.hand[0].uid
	s._refresh()
	assert_false(s.hint_panel.visible, "card options open where the tip sits: frame only")
	assert_true(s.hint_frame.visible and s.hint_focus() == s.options_box)
	s.selected_card_uid = -1
	s._refresh()
	s.lbl_tip.get_parent().get_parent().find_child("HideTips", true, false).emit_signal("pressed")
	assert_false(s.hint_panel.visible, "Hide tips hides it")
	assert_false(Hints.enabled())
	s._refresh()
	assert_false(s.hint_panel.visible, "and it stays hidden")
	Settings.set_value("hints", true)
	s._refresh()
	assert_true(s.hint_panel.visible)
	game.queue_free()
