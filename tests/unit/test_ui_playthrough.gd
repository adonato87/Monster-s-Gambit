## KAN-037: a bot plays whole runs through the real screens – title, map, combat (target, roll, card
## plays, catch, end turn), reward, shop, rest, treasure, summary – pressing the same buttons and card
## views a player would, with animations and timers running. Any script error fails the suite.
extends TestCase

const MAX_FRAMES := 40000

var tree: SceneTree
var game
var _tried := {}         # (turn, attempts_left, dice) keys where a card play was already tried
var _shop_heal_tried := false
var _rewards_taken := 0
var counts := {}

func test_full_runs_through_the_screens() -> void:
	pending = true
	tree = Engine.get_main_loop() as SceneTree
	Engine.time_scale = 25.0  # timers and tweens run 25x faster; the flow is the same
	SaveGame.clear()
	await _play(11, false)
	await _play(2024, true)  # tough: high health so the bot sees all three Acts, bosses and the victory
	Engine.time_scale = 1.0
	for k in ["map", "combat", "reward", "card_play", "catch", "end_turn", "shop", "rest", "treasure", "boss", "victory"]:
		assert_true(int(counts.get(k, 0)) > 0, "the playthrough exercised %s" % k)
	done()

func _play(seed: int, tough: bool) -> void:
	game = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(game)
	await tree.process_frame
	assert_true(game.current.get("seed_edit") != null, "starts on the title")
	game.current.seed_edit.text = str(seed)
	_press(_find_button(game.current, "Seeded Run"))
	if tough:
		game.run.player.max_health = 2000
		game.run.player.health = 2000
	var frames := 0
	while frames < MAX_FRAMES:
		await tree.process_frame
		frames += 1
		if game.run.is_over() and game.current.get_script().resource_path.ends_with("summary_screen.gd"):
			break
		_step()
	assert_true(frames < MAX_FRAMES, "seed %d reached the end of the run" % seed)
	await tree.process_frame  # the game's autosave/history step runs in its own _process
	print("  playthrough seed %d: %s in Act %d after %d frames" % [seed, game.run.screen, game.run.act_index + 1, frames])
	var r: Run = game.run
	assert_true(r.is_over(), "seed %d finished" % seed)
	assert_eq(r.summary().seed, seed)
	if tough:
		assert_eq(r.screen, "victory", "the tough run wins")
		_bump("victory" if r.screen == "victory" else "defeat")
	assert_true(RunHistory.runs().any(func(e): return int(e.seed) == seed), "recorded in history")
	assert_false(SaveGame.exists(), "no save left after the run")
	_press(_find_button(game.current, "Main Menu"))
	await tree.process_frame
	assert_true(game.current.get("seed_edit") != null, "back on the title")
	game.queue_free()
	await tree.process_frame

func _bump(k: String) -> void:
	counts[k] = int(counts.get(k, 0)) + 1

func _step() -> void:
	var r: Run = game.run
	var s = game.current
	var path: String = s.get_script().resource_path
	# The run moves on as soon as a fight is decided, but the fight stays on screen for its VICTORY /
	# DEFEATED moment (KAN-050): like a player, only act on the screen that is actually shown.
	if r.screen in ["reward", "shop", "rest", "treasure"] and not path.ends_with("node_screen.gd"):
		return
	match r.screen:
		"map":
			if not path.ends_with("map_screen.gd") or r.available_nodes().is_empty():
				return
			_bump("map")
			_press(s.buttons[r.available_nodes()[0]])
		"combat":
			if path.ends_with("combat_screen.gd") and s.combat == r.combat:
				if r.encounter_def.get("type", "") == Encounter.BOSS and r.combat.turn == 1 and r.combat.attempts_left == r.combat.attempts_per_turn():
					_bump("boss")
				_combat_step(s)
		"reward":
			_bump("reward")
			if r.relic_pick_pending():  # KAN-104: press a Boss relic's Take button first
				_press(_find_button(s, "Take"))
				return
			_rewards_taken += 1
			var offers := _card_views(s)
			if _rewards_taken % 2 == 1 and not offers.is_empty():
				offers[0].clicked.emit(offers[0])  # KAN-107: selects; Continue takes it
				s = game.current
			_press(_find_button(s, "Continue"))
		"shop":
			_bump("shop")
			var heal := _find_button(s, "Heal")
			if not _shop_heal_tried and heal and not heal.disabled:
				_shop_heal_tried = true
				_press(heal)
			else:
				_press(_find_button(s, "Leave shop"))
		"rest":
			_bump("rest")
			var b := _find_button(s, "HEAL")
			_press(b if b and not b.disabled else _find_button(s, "Leave"))
		"treasure":
			_bump("treasure")
			_press(_find_button(s, "Continue"))

func _combat_step(s) -> void:
	var c: Combat = s.combat
	if s.rolling or c.is_over() or c.phase != Combat.Phase.ACTION:
		return
	var awaiting: String = s.pending_play.get("_await", "")
	if awaiting == "die":
		s._on_die_clicked(0)
		return
	if s.selected_card_uid >= 0:
		var opt := _first_enabled(s.options_box)
		if opt:
			_bump("card_play")
			_press(opt)
		else:
			s._clear_card_selection()
			s._refresh()
		return
	if c.has_roll():
		var key := "%d/%d/%s" % [c.turn, c.attempts_left, str(c.dice)]
		var hand := _card_views(s.hand_box)
		if not c.preview().success and not _tried.has(key) and not hand.is_empty():
			_tried[key] = true
			hand[0].clicked.emit(hand[0])
			return
		_bump("catch")
		_press(s.btn_catch)
	elif c.attempts_left <= 0:
		_bump("end_turn")
		_press(s.btn_end)
	elif c.target() == null:
		var lineup := _card_views(s.lineup_box)
		if not lineup.is_empty():
			lineup[0].clicked.emit(lineup[0])
	else:
		var m := c.target()
		_press(s.btn_roll1 if c.odds(m.id, 1) > c.odds(m.id, 2) else s.btn_roll2)
		_bump("combat")

func _press(b: Button) -> void:
	assert_true(b != null, "button exists")
	if b == null:
		return
	assert_false(b.disabled, "'%s' is enabled when the bot presses it" % b.text)
	b.pressed.emit()

func _find_button(root: Node, prefix: String) -> Button:
	for n in root.find_children("*", "Button", true, false):
		if not n.is_queued_for_deletion() and n.is_visible_in_tree() and (n as Button).text.begins_with(prefix):
			return n
	return null

func _first_enabled(root: Node) -> Button:
	for n in root.get_children():
		if n is Button and not n.is_queued_for_deletion() and not n.disabled:
			return n
	return null

func _card_views(root: Node) -> Array:
	return root.find_children("*", "CardView", true, false).filter(
		func(v): return not v.is_queued_for_deletion() and not v.get_parent().is_queued_for_deletion())
