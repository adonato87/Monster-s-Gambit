extends TestCase
## Drives the real UI (Game root + screens) headless through a run: map → combat → reward → map.

func test_game_flow() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var game = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(game)
	assert_true(game.run != null, "run created")
	assert_eq(game.run.screen, "map")
	game.run.enter_node(game.run.available_nodes()[0])
	game.show_current()
	var screen = game.current
	assert_true(screen.combat != null, "combat screen shown")
	var c: Combat = screen.combat
	for turn in 30:
		if c.is_over():
			break
		while c.attempts_left > 0 and not c.is_over() and not c.lineup.is_empty():
			screen._handle(c.select_target(c.lineup[0].id))
			screen._handle(c.roll(1))
			screen.rolling = false
			screen.selected_card_uid = c.piles.hand[0].uid if not c.piles.hand.is_empty() else -1
			screen._refresh()
			c.dice = [6]
			screen._handle(c.confirm())
		if not c.is_over():
			screen._handle(c.end_turn())
	assert_true(c.is_over())
	game.run.finish_combat()
	game.show_current()
	assert_eq(game.run.screen, "reward")
	game.run.take_reward("")
	game.show_current()
	assert_eq(game.run.screen, "map")
	game.queue_free()

func test_every_placeholder_screen_builds() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for where in ["shop", "rest", "treasure", "reward", "boss"]:
		var game = load("res://scenes/main.tscn").instantiate()
		tree.root.add_child(game)
		DebugJump.go(game, game.run, where)
		game.show_current()
		assert_true(game.current != null, where)
		game.queue_free()

func test_map_screen_buttons_match_reachability() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var game = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(game)
	var screen = game.current
	assert_eq(screen.buttons.size(), game.run.map.nodes.size(), "a button per node")
	var avail: Array = game.run.available_nodes()
	for id in screen.buttons:
		assert_eq(screen.buttons[id].disabled, not avail.has(id), "node %d" % id)
	screen._enter(avail[0])
	assert_eq(game.run.screen, "combat")
	game.queue_free()
