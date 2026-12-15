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

## KAN-055: a successful roll on an Armored Monster or a boss only lands a hit, so the tip says so.
func _one(code: String) -> Combat:
	var c := Combat.new(cfg, Rng.new(1), PlayerState.new_run(cfg), [Monster.from_code(code, cfg)] as Array[Monster], 3)
	c.start()
	c.select_target(c.lineup[0].id)
	c.roll(2)
	return c

func test_catch_tip_on_armor_and_bosses() -> void:
	var c := _one("5C")
	c.dice = [2, 3]
	assert_eq(Hints.pick(c).id, "catch")
	assert_true(Hints.pick(c).text.contains("breaks its armor"), "Armored: the hit breaks the armor")
	c.confirm()
	c.select_target(c.lineup[0].id)
	c.roll(2)
	c.dice = [2, 3]
	assert_true(Hints.pick(c).text.contains("catches it"), "armor gone: this one catches it")
	var b := _one("5S")
	b.lineup[0].catches_needed = 3  # boss-style catch health
	b.dice = [2, 3]
	assert_true(Hints.pick(b).text.contains("2 more after this"), Hints.pick(b).text)

func test_bend_tip_only_when_a_card_can_change_the_dice() -> void:
	var c := _one("9S")
	c.dice = [1, 2]
	var hand := c.piles.hand
	hand.clear()
	hand.append(Card.from_code("8C"))  # Guard only: can't touch the dice
	hand.append(Card.from_code("9H"))  # Mend only
	assert_false(Hints.can_bend(c))
	assert_eq(Hints.pick(c).id, "miss")
	var fixer := Card.from_code("4D")
	hand.append(fixer)
	assert_eq(Hints.pick(c).id, "bend", "a 4 can Fix a die")
	fixer.cursed = true
	assert_eq(Hints.pick(c).id, "miss", "a cursed card can't help")
	hand.append(Card.from_code("8S"))
	assert_eq(Hints.pick(c).id, "bend", "a spade can reroll or nudge")

## KAN-060 (§13): a ready Prowler nudge is suggested, first when it alone catches.
func test_prowler_tip() -> void:
	var p := PlayerState.new_run(cfg)
	p.companions.append("9S")
	var ms: Array[Monster] = [Monster.from_code("5S", cfg), Monster.from_code("2S", cfg)]
	var c := Combat.new(cfg, Rng.new(1), p, ms, 3)
	Companions.apply_to_combat(cfg, c)
	c.start()
	c.piles.discard_hand()
	c.select_target(c.lineup[0].id)
	c.dice = [4]
	assert_eq(Hints.pick(c).id, "companion")
	assert_eq(Hints.pick(c).focus, "companion")
	c.dice = [1]
	assert_eq(Hints.pick(c).id, "bend", "a nudge can still change the dice")
	assert_eq(Hints.pick(c).focus, "companion")
	c.companion_uses[0] = 0
	assert_eq(Hints.pick(c).id, "miss")
