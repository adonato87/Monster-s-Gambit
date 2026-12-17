extends TestCase

var cfg := GameConfig.default_config()

func _monsters(codes: Array, traits: Array = Monster.ALL_TRAITS) -> Array[Monster]:
	var out: Array[Monster] = []
	for c in codes:
		out.append(Monster.from_code(c, cfg, traits))
	return out

func _combat(codes: Array, lineup := 3, seed := 1, deck_codes: Array = []) -> Combat:
	var p := PlayerState.new_run(cfg)
	if not deck_codes.is_empty():
		p.deck.clear()
		for c in deck_codes:
			p.deck.append(Card.from_code(c))
	var c := Combat.new(cfg, Rng.new(seed), p, _monsters(codes), lineup)
	c.start()
	return c

func _types(ev: Array) -> Array:
	return ev.map(func(e): return e.type)

## Select, roll, force dice, confirm.
func _attempt(c: Combat, m: Monster, forced: Array) -> Array:
	c.select_target(m.id)
	c.roll(forced.size())
	c.dice = forced.duplicate()
	return c.confirm()

func test_start_fills_lineup_and_draws() -> void:
	var c := _combat(["2S", "3D", "4S", "5D", "7S"])
	assert_eq(c.lineup.size(), 3)
	assert_eq(c.encounter_deck.size(), 2)
	assert_eq(c.piles.hand.size(), 3)
	assert_eq(c.attempts_left, 3)
	assert_eq(c.turn, 1)
	assert_eq(c.phase, Combat.Phase.ACTION)

func test_intents_match_table() -> void:
	var c := _combat(["2S", "3D", "7D"])
	assert_eq(c.intents[c.lineup[0].id], 2, "2♠ fierce")
	assert_eq(c.intents[c.lineup[1].id], 1)
	assert_eq(c.intents[c.lineup[2].id], 2)
	assert_eq(c.total_intent(), 5)

func test_exact_catch() -> void:
	var c := _combat(["2S", "3D", "7D", "8D"])
	var m := c.lineup[2]
	var ev := _attempt(c, m, [3, 4])
	assert_true(_types(ev).has("caught"))
	assert_eq(c.lineup.size(), 2, "not refilled until cleanup")
	assert_eq(c.caught, [m])
	assert_eq(c.attempts_left, 2)
	assert_eq(c.player.gold, 7, "treasure gold")

func test_failed_catch_uses_attempt() -> void:
	var c := _combat(["2S", "3D", "7D"])
	var ev := _attempt(c, c.lineup[2], [1, 2])
	assert_false(ev[0].success)
	assert_eq(c.lineup.size(), 3)
	assert_eq(c.attempts_left, 2)

func test_errors() -> void:
	var c := _combat(["2S", "3D", "7D"])
	assert_eq(c.roll(1)[0].type, "error", "needs target")
	c.select_target(c.lineup[0].id)
	assert_eq(c.roll(3)[0].type, "error")
	assert_eq(c.confirm()[0].type, "error", "roll first")
	c.roll(1)
	assert_eq(c.roll(1)[0].type, "error", "already rolled")
	assert_eq(c.select_target(c.lineup[1].id)[0].type, "error", "can't switch after rolling")
	c.confirm()
	_attempt(c, c.lineup[0], [1])
	_attempt(c, c.lineup[0], [1])
	c.select_target(c.lineup[0].id)
	assert_eq(c.roll(1)[0].type, "error", "no attempts left")

func test_enemy_response_block_and_cleanup() -> void:
	var c := _combat(["2S", "3D", "7D", "8D", "9D"], 3, 1, ["4C", "4C", "4C"])
	var hand_ids := c.piles.hand.map(func(x): return x.uid)
	c.play_card(hand_ids[0], {"type": "guard"})
	assert_eq(c.player.block, 2)
	var ev := c.end_turn()
	var dmg: Dictionary = ev.filter(func(e): return e.type == "damage")[0]
	assert_eq(dmg.amount, 5)
	assert_eq(dmg.blocked, 2)
	assert_eq(dmg.taken, 3)
	assert_eq(c.player.health, c.player.max_health - 3)
	assert_eq(c.player.block, 0, "block resets")
	assert_eq(c.piles.hand.size(), 3, "new hand drawn")
	assert_eq(c.turn, 2)
	assert_eq(c.attempts_left, 3)

func test_refill_after_catch() -> void:
	var c := _combat(["2S", "3D", "7D", "8D", "9D"])
	_attempt(c, c.lineup[0], [2])
	c.end_turn()
	assert_eq(c.lineup.size(), 3)
	assert_eq(c.encounter_deck.size(), 1)

func test_intent_equals_damage_dealt_random() -> void:
	for seed in 30:
		var rng := Rng.new(seed)
		var codes := []
		for i in 6:
			codes.append(Card.rank_key(rng.range_int(2, 14)) + Card.SUIT_LETTERS[rng.range_int(0, 3)])
		var c := _combat(codes, 4, seed)
		var expected := c.total_intent()
		var hp := c.player.health
		c.end_turn()
		if c.phase != Combat.Phase.LOST:
			assert_eq(hp - c.player.health, expected, "seed %d" % seed)

func test_victory_immediately_when_cleared() -> void:
	var c := _combat(["2D", "3D"], 3)
	_attempt(c, c.lineup[0], [2])
	var ev := _attempt(c, c.lineup[0], [3])
	assert_true(_types(ev).has("victory"))
	assert_eq(c.phase, Combat.Phase.WON)
	assert_eq(c.end_turn()[0].type, "error", "combat is over")

func test_defeat() -> void:
	var c := _combat(["AS", "AS", "AS"])
	c.player.health = 5
	var ev := c.end_turn()
	assert_true(_types(ev).has("defeat"))
	assert_eq(c.phase, Combat.Phase.LOST)

func test_armored_two_catches() -> void:
	var c := _combat(["5C", "2D", "3D"])
	var m := c.lineup[0]
	var ev := _attempt(c, m, [5])
	assert_true(_types(ev).has("armor_broken"))
	assert_false(_types(ev).has("caught"))
	ev = _attempt(c, m, [6])
	assert_true(_types(ev).has("caught"))

func test_regenerate_returns_last_caught() -> void:
	var c := _combat(["5H", "2D", "3S", "9S"])
	var a := c.lineup[1]
	var b := c.lineup[2]
	_attempt(c, a, [2])
	_attempt(c, b, [3])
	var ev := c.end_turn()
	assert_true(_types(ev).has("regenerate"))
	assert_eq(c.caught, [a])
	# b went to the bottom of the encounter deck, after 9♠; lineup refilled with 9♠ then b
	assert_true(c.lineup.has(b))
	assert_eq(c.points_earned(), 1)

## KAN-107 (playtest): two ♥ in the lineup still return only one Monster per turn.
func test_regenerate_capped_per_turn() -> void:
	var c := _combat(["5H", "6H", "2D", "3S", "9S"], 4)
	_attempt(c, c.lineup[2], [2])
	_attempt(c, c.lineup[2], [3])
	assert_eq(c.caught.size(), 2)
	var ev := c.end_turn()
	assert_eq(_types(ev).count("regenerate"), cfg.num("traits.regenerate_per_turn"), "one per turn")
	assert_eq(c.caught.size(), 1)
	# 0 = no cap: each ♥ returns one, as before.
	var c2 := cfg.duplicate_config()
	c2.set_value("balance.traits.regenerate_per_turn", 0)
	var p := PlayerState.new_run(c2)
	var d := Combat.new(c2, Rng.new(1), p, _monsters(["5H", "6H", "2D", "3S", "9S"]), 4)
	d.start()
	_attempt(d, d.lineup[2], [2])
	_attempt(d, d.lineup[2], [3])
	assert_eq(_types(d.end_turn()).count("regenerate"), 2)

func test_regenerate_nothing_to_return() -> void:
	var c := _combat(["5H", "2D", "3S"])
	var ev := c.end_turn()
	assert_false(_types(ev).has("regenerate"))

func test_ace_only_critical() -> void:
	var c := _combat(["AD", "2D", "3D"])
	var ev := _attempt(c, c.lineup[0], [5, 6])
	assert_false(ev[0].success)
	ev = _attempt(c, c.lineup[0], [4, 4])
	assert_true(_types(ev).has("caught"))

func test_play_fix_then_catch() -> void:
	var c := _combat(["5D", "2D", "3D"], 3, 1, ["5S", "5S", "5S"])
	var m := c.lineup[0]
	c.select_target(m.id)
	c.roll(1)
	c.dice = [1]
	var card: Card = c.piles.hand[0]
	var ev := c.play_card(card.uid, {"type": "fix", "die": 0})
	assert_eq(c.dice, [5])
	assert_true(c.preview().success)
	assert_true(c.piles.discard_pile.has(card))
	assert_eq(c.play_card(card.uid, {"type": "fix", "die": 0})[0].type, "error", "played once")
	assert_true(_types(c.confirm()).has("caught"))

func test_dice_play_needs_roll_but_power_does_not() -> void:
	var c := _combat(["5D", "2D", "3D"], 3, 1, ["3S", "4D", "8H"])
	var by_code := {}
	for h in c.piles.hand:
		by_code[h.code()] = h
	assert_eq(c.play_card(by_code["3S"].uid, {"type": "fix", "die": 0})[0].type, "error")
	c.play_card(by_code["4D"].uid, {"type": "loot"})
	assert_eq(c.player.gold, 4)
	c.player.health = c.player.max_health - 1
	c.play_card(by_code["8H"].uid, {"type": "mend"})
	assert_eq(c.player.health, c.player.max_health, "heal capped at max")

func test_end_turn_resolves_pending_roll() -> void:
	var c := _combat(["5D", "2D", "3D", "4D"])
	c.select_target(c.lineup[0].id)
	c.roll(1)
	c.dice = [5]
	var ev := c.end_turn()
	assert_true(_types(ev).has("caught"))

func test_mods_hand_and_attempts() -> void:
	var p := PlayerState.new_run(cfg)
	var c := Combat.new(cfg, Rng.new(1), p, _monsters(["5D", "2D", "3D"]), 3)
	c.mods.hand_size_delta = 1
	c.mods.attempts_delta = 1
	c.mods.start_block = 2
	c.start()
	assert_eq(c.piles.hand.size(), 4)
	assert_eq(c.attempts_left, 4)
	assert_eq(c.player.block, 2)

func test_deterministic_replay() -> void:
	var logs := []
	for run in 2:
		var c := _combat(["2S", "3D", "7D", "8D", "9D", "4S"], 3, 77)
		var log := []
		while not c.is_over() and c.turn < 20:
			while c.attempts_left > 0 and not c.is_over():
				c.select_target(c.lineup[0].id)
				log.append(c.roll(2))
				log.append(c.confirm().map(func(e): return e.type))
			if not c.is_over():
				log.append(c.end_turn().map(func(e): return e.type))
		logs.append(str(log))
	assert_eq(logs[0], logs[1])

## KAN-047: a lethal hit leaves health at 0, never negative; `taken` still reports the whole hit.
func test_health_never_negative() -> void:
	var p := PlayerState.new_run(GameConfig.default_config())
	p.health = 3
	p.block = 1
	var r := p.take_damage(10)
	assert_eq(r, {"blocked": 1, "taken": 9})
	assert_eq(p.health, 0)
	assert_true(p.is_dead())

## KAN-081: a Sharpen reroll picks the die whose reroll catches on the most faces (ties: lowest index).
func _best_die(target_code: String, dice: Array) -> int:
	var c := _combat([target_code, "2C", "4C"])
	c.select_target(c.lineup[0].id)
	c.roll(dice.size())
	c.dice = dice.duplicate()
	var best := c.best_reroll_die()
	assert_eq(c.dice, dice, "query only")
	return best

func test_best_reroll_die() -> void:
	# 3♦ (exact 3 or doubles). [6, 2]: rerolling the 6 hits on 1 and 2; rerolling the 2 only on 6.
	assert_eq(_best_die("3D", [6, 2]), 0)
	assert_eq(_best_die("3D", [2, 6]), 1, "same dice, other order")
	# 7♦: [6, 3] → reroll the 6 hits 4 and 3; reroll the 3 hits 1 and 6. Tie → die 0.
	assert_eq(_best_die("7D", [6, 3]), 0)
	# 8♦: [5, 1] → reroll the 5 hits only 1 (doubles); reroll the 1 hits 3 and 5.
	assert_eq(_best_die("8D", [5, 1]), 1)
	assert_eq(_best_die("3D", [4]), 0, "one die")

## KAN-085: catching_plays lists the single card plays that make a sure catch.
func test_catching_plays_find_fix_and_shift() -> void:
	var c := _combat(["7D", "2C", "4C"], 3, 1, ["4H", "9H", "2S"])
	c.select_target(c.lineup[0].id)
	c.roll(2)
	c.dice = [1, 2]  # 7♦: +4 on the 1 → [5, 2] = 7; nothing else gets there
	var found := c.catching_plays()
	var four: Card = c.piles.hand.filter(func(cd): return cd.rank == 4)[0]
	assert_true(found.any(func(cp): return cp.card == four.uid and cp.play == {"type": "shift", "die": 0, "delta": 4}), str(found))
	assert_false(found.any(func(cp): return cp.play.type == "reroll"), "never a reroll")
	for cp in found:
		var cd: Card = c.piles.find_in_hand(cp.card)
		assert_true(CatchRules.evaluate(CardPlay.apply_dice(cd, cp.play, c.dice, Rng.new(0)), c.catch_context(c.target())).success)
	c.dice = [3, 4]
	assert_eq(c.catching_plays(), [], "already a catch: nothing to suggest")
	c.dice = [1, 2]
	c.catching_plays()
	assert_eq(c.dice, [1, 2], "query only")
