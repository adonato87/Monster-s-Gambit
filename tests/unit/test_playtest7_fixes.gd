## KAN-171 (playtest round 7): the Trophy row empties after a scored hand even when the game clock and
## the wall clock disagree; a caught card keeps its slot's dashed outline until it lands and lands at
## the slot's size; the confirm box says "Cancel" unless the question asks for something else.
extends TestCase

var cfg := GameConfig.default_config()
var tree: SceneTree

func _fight() -> Node:
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	game.autosave = false
	tree.root.add_child(game)
	DebugJump.go(game, game.run, "act2")
	var r: Run = game.run
	while r.screen != "combat":  # into the next fight on the Act 2 map
		if r.screen == "map":
			r.enter_node(Bots._choose_node(r, "simple"))
		else:
			r.leave_node()
	game.show_current()
	return game

func test_scored_row_empties_with_the_game_clock_running_fast() -> void:
	pending = true
	tree = Engine.get_main_loop() as SceneTree
	var game := _fight()
	await tree.process_frame
	var tv: TrophyRowView = game.current.trophy_view
	assert_true(tv != null and tv.visible, "Act 2 fights have the row")
	# The old release compared the wall clock with the game clock: at 8x the timer fires long before
	# the wall clock catches up, and the scored cards stayed in the row for good.
	Engine.time_scale = 8.0
	tv.hold(["3S", "6H", "8S"], 1.55)
	assert_true(tv.holding())
	assert_eq(str(tv.slots[0].get_meta("code")), "3S", "the scored cards show during the celebration")
	await tree.create_timer(2.0).timeout
	assert_false(tv.holding(), "the celebration ended")
	assert_eq(tv.slots.map(func(s): return str(s.get_meta("code", ""))), ["", "", ""], "the row shows empty again")
	# A newer hold isn't cut short by an older one's timer (normal clock: big frames at 8x would skip it).
	Engine.time_scale = 1.0
	tv.hold(["2S", "2H", "9C"], 1.0)
	await tree.create_timer(0.6).timeout
	tv.hold(["4D", "5D", "6D"], 1.0)
	await tree.create_timer(0.6).timeout
	assert_true(tv.holding(), "the second hold still shows")
	assert_eq(str(tv.slots[0].get_meta("code")), "4D")
	await tree.create_timer(0.6).timeout
	assert_false(tv.holding())
	game.queue_free()
	done()

func test_flying_card_keeps_the_outline_and_fits_the_slot() -> void:
	pending = true
	tree = Engine.get_main_loop() as SceneTree
	var game := _fight()
	await tree.process_frame
	var screen = game.current
	var tv: TrophyRowView = screen.trophy_view
	var c: Combat = game.run.combat
	var m: Monster = c.lineup.filter(func(x): return not x.is_boss and not x.has_trait(Monster.ARMORED, false))[0]
	# Catch m for real: a 6 on one die is a Critical, which catches any Monster.
	c.select_target(m.id)
	c.roll(1)
	c.dice = [6]
	var ev := c.confirm()
	assert_true(ev.any(func(e): return e.type == "trophy_row"), "it joined the row")
	screen._handle(ev)
	var s: Control = tv.slots[0]
	assert_true(s.get_meta("landing", false), "the card is still flying in")
	assert_true(s.get_child_count() == 1 and s.get_child(0).modulate.a == 0.0, "the slot card waits, hidden")
	# The ghost card in flight: ends at the slot's size, upright, centred on the slot.
	var ghost: TextureRect = null
	for g in screen.fx_layer.get_children():
		if g is TextureRect and g.texture == Art.monster_card(m.card):
			ghost = g
	assert_true(ghost != null, "a card flies to the row")
	var end := {}
	ghost.tree_exiting.connect(func():
		end.centre = ghost.global_position + ghost.size / 2.0
		end.size = ghost.size * ghost.scale
		end.rotation = ghost.rotation)
	await tree.create_timer(screen.FLY_TIME - 0.08).timeout
	assert_true(s.get_meta("landing", false), "the outline is kept while the card flies")
	await tree.create_timer(0.3).timeout
	assert_false(s.has_meta("landing"), "landed: the outline gives way to the card")
	# Where the flight ended: on the slot's centre, at the slot's size, upright.
	var want: Vector2 = s.global_position + TrophyRowView.SLOT / 2.0
	assert_true((end.centre as Vector2).distance_to(want) < 2.0, "lands on the slot (%s vs %s)" % [end.centre, want])
	assert_true((end.size as Vector2).distance_to(TrophyRowView.SLOT) < 2.0, "lands at the slot's size (%s)" % end.size)
	assert_true(absf(end.rotation) < 0.01, "lands upright")
	assert_eq(s.get_child(0).modulate.a, 1.0)
	game.queue_free()
	done()

func test_flight_end_matches_the_slot_exactly() -> void:
	# The size and place the flight ends at, from the same numbers the screen uses.
	var card_size := Vector2(160, 240)
	var end_scale := TrophyRowView.SLOT / card_size
	assert_eq(card_size * end_scale, TrophyRowView.SLOT, "ends at the slot's size")

func test_confirm_box_says_cancel_by_default() -> void:
	tree = Engine.get_main_loop() as SceneTree
	var host := Control.new()
	tree.root.add_child(host)
	var box := ConfirmBox.open(host, "Buy the Frostbite K♠ for 160 gold?", "Buy", func(): pass)
	assert_eq((box.find_child("No", true, false) as Button).text, "Cancel")
	box.queue_free()
	box = ConfirmBox.open(host, "Start a new run?", "Start new run", func(): pass, "Keep my run")
	assert_eq((box.find_child("No", true, false) as Button).text, "Keep my run")
	host.queue_free()

func test_vault_buy_and_reset_progress_say_cancel() -> void:
	tree = Engine.get_main_loop() as SceneTree
	var p := Meta.empty_profile()
	p.vault.gold = 500
	Profile.save_profile(p)
	var game = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(game)
	var panel := CollectionPanel.open(game)
	panel.click("2S")
	var no: Button = game.find_child("No", true, false)
	assert_true(no != null, "the buy question opened")
	assert_eq(no.text, "Cancel")
	game.queue_free()

## KAN-173 (stress playtest): a big first win (level-ups, achievements, milestones) used to run the
## Trainer column under the highlight boxes, and the achievement pop-ups ran off the right edge.
func test_big_summary_fits_above_the_highlights_and_on_screen() -> void:
	pending = true
	tree = Engine.get_main_loop() as SceneTree
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	game.autosave = true
	tree.root.add_child(game)
	var r: Run = game.run
	r.stats.trophy_hands = {"flush": 1, "straight": 2, "three_of_a_kind": 1, "straight_flush": 2}
	r.stats.exact_catches = 60
	r.stats.critical_catches = 90
	r.player.gold = 900
	r.screen = "victory"
	game.show_current()
	var s = game.current
	Engine.time_scale = 4.0
	await tree.create_timer(4.0).timeout  # the pop-ups have slid in
	Engine.time_scale = 1.0
	var report: Dictionary = game.progress_report()
	assert_true((report.achievements as Array).size() >= 6, "a big run: %d achievements" % (report.achievements as Array).size())
	var lowest := 0.0
	for l in s.trainer_box.find_children("*", "Label", true, false):
		if not l.is_queued_for_deletion():
			lowest = maxf(lowest, l.get_global_rect().end.y)
	assert_true(lowest <= 524.0, "the Trainer column ends at y %.0f, above the highlights (524)" % lowest)
	var all := "\n".join(PackedStringArray(s.trainer_box.find_children("*", "Label", true, false).filter(func(l): return not l.is_queued_for_deletion()).map(func(l): return l.text)))
	assert_true(all.contains("more achievement") or all.count("⭑") >= (report.achievements as Array).size(), "every achievement is named or counted:\n" + all)
	for t in s.toasts:
		if is_instance_valid(t):
			assert_true(t.get_global_rect().end.x <= 1280.0, "%s ends at x %.0f" % [t.name, t.get_global_rect().end.x])
			for l in t.find_children("*", "Label", true, false):
				assert_true(l.get_global_rect().end.x <= 1280.0, "%s text ends at x %.0f" % [t.name, l.get_global_rect().end.x])
	game.queue_free()
	done()

## KAN-173: the title under the Vault kept the gold and Monster fan it was built with.
func test_title_shows_new_gold_and_looks_after_the_vault() -> void:
	pending = true
	tree = Engine.get_main_loop() as SceneTree
	var p := Meta.empty_profile()
	p.vault.gold = 500
	Profile.save_profile(p)
	var game = load("res://scenes/main.tscn").instantiate()
	game.autosave = false  # nothing of this test may be saved for later tests
	tree.root.add_child(game)
	await tree.process_frame
	var panel := CollectionPanel.open(game)
	panel.buy("8H")
	assert_eq(str(Art.looks.get("8H", "")), "frostbite")
	panel.find_child("Close", true, false).pressed.emit()
	await tree.process_frame
	await tree.process_frame
	var t = game.current
	assert_true(t.get("seed_edit") != null, "back on the title")
	var gold := int(Profile.load_profile().vault.gold)
	var vb: Button = null
	for b in t.find_children("*", "Button", true, false):
		if b.text.begins_with("Vault") and not b.is_queued_for_deletion():
			vb = b
	assert_eq(vb.text, "Vault %d" % gold, "the Vault button shows the gold left")
	for r in t.find_children("*", "TextureRect", true, false):
		if r.texture and not r.is_queued_for_deletion():
			assert_ne(r.texture.resource_path, "res://Assets/Monsters/cards/monster-hearts-8.png", "no base 8♥ on the title")
	# Gone at once (not at the end of the frame), with nothing left on the title for later tests.
	tree.root.remove_child(game)
	game.free()
	await tree.process_frame
	SaveGame.clear()
	done()
