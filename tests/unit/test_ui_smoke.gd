extends TestCase
## Instantiates the playable combat screen headless and drives a few turns through the UI layer.

func test_combat_screen_plays() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var screen = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(screen)
	assert_true(screen.combat != null, "combat created")
	assert_eq(screen.combat.lineup.size(), 3)
	for turn in 8:
		if screen.combat.is_over():
			break
		var m: Monster = screen.combat.lineup[0]
		screen._handle(screen.combat.select_target(m.id))
		screen._handle(screen.combat.roll(1))
		screen.rolling = false
		var card: Card = screen.combat.piles.hand[0]
		screen.selected_card_uid = card.uid
		screen._refresh()
		assert_true(screen.options_box.get_child_count() > 0, "card options shown")
		screen._handle(screen.combat.confirm())
		if not screen.combat.is_over():
			screen._handle(screen.combat.end_turn())
	assert_true(screen.combat.turn >= 1)
	screen.queue_free()
