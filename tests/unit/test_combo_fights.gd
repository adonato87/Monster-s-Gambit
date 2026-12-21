## KAN-131: every Trophy combo test fight (`./play.sh combo <hand>`) starts with two cards in the row,
## and catching the third scores exactly that hand.
extends TestCase

var cfg := GameConfig.default_config()

func test_each_combo_fight_scores_its_hand() -> void:
	for hand in DebugJump.COMBOS:
		var r := Run.start(cfg, 1)
		DebugJump.combo_fight(r, hand)
		r.start_combat()
		assert_eq(r.combat.trophy_row.size(), 2, "%s: two cards wait in the row" % hand)
		assert_eq(r.combat.attempts_left, 10, "%s: 10 attempts" % hand)
		var ev := DebugJump.combo_catch(r, DebugJump.COMBOS[hand][2])
		var scored := ev.filter(func(e): return e.type == "trophy_hand")
		assert_eq(scored.size(), 1, "%s: the row fills" % hand)
		if scored.size() == 1:
			assert_eq(str(scored[0].hand), "" if hand == "none" else hand, "%s scores its hand" % hand)
		assert_eq(r.combat.trophy_row.size(), 0, "%s: the row empties" % hand)

func test_combo_names() -> void:
	assert_eq(DebugJump.combo_hand("sf"), "straight_flush")
	assert_eq(DebugJump.combo_hand("three"), "three_of_a_kind")
	assert_eq(DebugJump.combo_hand("Flush"), "flush")
	assert_eq(DebugJump.combo_hand("royal"), "")
