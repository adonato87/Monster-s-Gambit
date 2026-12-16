extends TestCase

var cfg := GameConfig.default_config()

func _ranks(def: Dictionary) -> Array:
	return def.monsters.map(func(c): return c.left(c.length() - 1))

func test_normal_sizes_per_act() -> void:
	var rng := Rng.new(1)
	for a in 3:
		var d := Encounter.generate(cfg, rng, a, Encounter.NORMAL)
		assert_eq(d.monsters.size(), int(cfg.act(a).normal_deck_size), "act %d" % a)

func test_rank_pools() -> void:
	var rng := Rng.new(2)
	for a in 3:
		for i in 30:
			var d := Encounter.generate(cfg, rng, a, Encounter.NORMAL)
			for r in _ranks(d):
				assert_true(cfg.act(a).rank_pool.has(r), "act %d rank %s" % [a, r])

func test_no_duplicate_cards() -> void:
	var rng := Rng.new(3)
	for i in 50:
		var d := Encounter.generate(cfg, rng, 2, Encounter.ELITE)
		var seen := {}
		for c in d.monsters:
			assert_false(seen.has(c), "duplicate " + c)
			seen[c] = true

func test_elite_definition() -> void:
	var rng := Rng.new(4)
	for i in 30:
		var d := Encounter.generate(cfg, rng, 1, Encounter.ELITE)
		assert_eq(d.monsters.size(), int(cfg.act(1).elite_deck_size))
		var ecard := Card.from_code(d.elite.card)
		assert_true(ecard.is_face(), "elite is a face card")
		assert_true(d.monsters.has(d.elite.card))
		var ms := Encounter.build_monsters(cfg, d)
		var elites := ms.filter(func(m): return m.is_elite)
		assert_eq(elites.size(), 1)
		assert_eq(elites[0].traits.size(), 2, "two traits")
		assert_ne(elites[0].traits[0], elites[0].traits[1])

func test_act1_traits_limited() -> void:
	var rng := Rng.new(5)
	for i in 20:
		for m in Encounter.build_monsters(cfg, Encounter.generate(cfg, rng, 0, Encounter.NORMAL)):
			for t in m.traits:
				assert_true(t == Monster.FIERCE or t == Monster.TREASURE, t)

func test_deterministic() -> void:
	assert_eq(Encounter.generate(cfg, Rng.new(9), 1, Encounter.NORMAL), Encounter.generate(cfg, Rng.new(9), 1, Encounter.NORMAL))

func test_fixed_first_fight_and_combat() -> void:
	var d := Encounter.fixed(cfg, "first_fight")
	assert_eq(d.monsters.size(), 5)
	var p := PlayerState.new_run(cfg)
	var c := Encounter.make_combat(cfg, Rng.new(1), p, d)
	c.start()
	assert_eq(c.lineup.size(), 3)
	assert_eq(c.lineup[0].card.code(), "7C")
	assert_eq(c.attempts_per_turn(), 3, "KAN-084: the first fight has 3 attempts")

func test_lineup_size_override() -> void:
	var d := {"id": "x", "act": 0, "type": "normal", "monsters": ["2S", "3S", "4S", "5S"], "lineupSize": 2}
	assert_eq(Encounter.lineup_size(cfg, d), 2)
	assert_eq(Encounter.lineup_size(cfg, {"act": 2}), 6)

## A whole Act 1 fight played by a naive policy terminates.
func test_generated_fight_terminates() -> void:
	for seed in 10:
		var rng := Rng.new(seed)
		var p := PlayerState.new_run(cfg)
		var c := Encounter.make_combat(cfg, rng, p, Encounter.generate(cfg, rng, 0, Encounter.NORMAL))
		c.start()
		while not c.is_over() and c.turn < 60:
			while c.attempts_left > 0 and not c.is_over():
				c.select_target(c.lineup[0].id)
				c.roll(1)
				c.confirm()
			if not c.is_over():
				c.end_turn()
		assert_true(c.is_over(), "seed %d" % seed)

func test_act_catch_attempts_override() -> void:
	var cfg := GameConfig.default_config().duplicate_config()
	var p := PlayerState.new_run(cfg)
	var def := Encounter.generate(cfg, Rng.new(1), 0, Encounter.NORMAL)
	var c := Encounter.make_combat(cfg, Rng.new(1), p, def)
	assert_eq(c.attempts_per_turn(), 2, "Act 1 default override (KAN-033)")
	var def2 := Encounter.generate(cfg, Rng.new(1), 1, Encounter.NORMAL)
	c = Encounter.make_combat(cfg, Rng.new(1), p, def2)
	assert_eq(c.attempts_per_turn(), cfg.num("player.catch_attempts"), "no override in Act 2: player value")
	cfg.set_value("balance.acts.0.catch_attempts", -1)
	c = Encounter.make_combat(cfg, Rng.new(1), p, def)
	assert_eq(c.attempts_per_turn(), cfg.num("player.catch_attempts"), "-1 means no override")

## §5.4 / KAN-082: the stage ladder.
func _count_rank(def: Dictionary, rank: int) -> int:
	return def.monsters.filter(func(c): return Card.from_code(c).rank == rank).size()

func test_stage_lookup_by_row() -> void:
	assert_eq(Encounter.stage(cfg, 0, 0).name, "Warm-up", "row 1")
	assert_eq(Encounter.stage(cfg, 0, 2).name, "Warm-up", "row 3")
	assert_eq(Encounter.stage(cfg, 0, 3).name, "Step up", "row 4")
	assert_eq(Encounter.stage(cfg, 0, cfg.num("map.rows")).name, "Step up", "the boss row")
	assert_eq(Encounter.stage(cfg, 0, -1), {}, "no row, no stage")
	assert_eq(Encounter.stage(cfg, 2, 3).name, "Landing", "Act 3 row 4")
	assert_eq(Encounter.stage(cfg, 2, 4).name, "Hard", "Act 3 row 5")

func test_guaranteed_sevens_taper() -> void:
	for seed in 60:
		var warm := Encounter.generate(cfg, Rng.new(seed), 0, Encounter.NORMAL, "", 1)
		# KAN-084 (owner playtest): warm-up decks are all 6-8, at least two 7s, with 3 catch attempts.
		assert_true(_count_rank(warm, 7) >= 2, "Act 1 warm-up: two 7s %s" % [warm.monsters])
		assert_true(_count_rank(warm, 6) + _count_rank(warm, 8) >= 2, "and two 6/8s")
		for c in warm.monsters:
			var r := Card.from_code(c).rank
			assert_true(r >= 6 and r <= 8, "a warm-up deck is all 6-8: " + c)
		assert_eq(int(warm.catchAttempts), 3)
		var wc := Encounter.make_combat(cfg, Rng.new(seed), PlayerState.new_run(cfg), warm)
		assert_eq(wc.attempts_per_turn(), 3, "the fight gets 3 attempts")
		assert_eq(warm.monsters.size(), int(cfg.act(0).normal_deck_size))
		var late := Encounter.generate(cfg, Rng.new(seed), 0, Encounter.NORMAL, "", 5)
		assert_true(_count_rank(late, 7) >= 1, "Act 1 later rows: one 7")
		assert_false(late.has("catchAttempts"), "later rows use the Act's attempts")
		assert_eq(Encounter.make_combat(cfg, Rng.new(seed), PlayerState.new_run(cfg), late).attempts_per_turn(), 2)
		var a2 := Encounter.generate(cfg, Rng.new(seed), 1, Encounter.ELITE, "", 0)
		assert_true(_count_rank(a2, 7) >= 1, "Act 2 rows 1-3: one 7, elites too")
		assert_eq(a2.monsters.size(), int(cfg.act(1).elite_deck_size))
		assert_true(a2.monsters.has(a2.elite.card), "the Elite is still in its deck")
		var seen := {}
		for c in warm.monsters:
			assert_false(seen.has(c), "no duplicate cards " + c)
			seen[c] = true

func test_act3_sevens_are_rarer() -> void:
	var weighted := 0
	var plain := 0
	var flat := cfg.duplicate_config()
	flat.set_value("balance.acts.2.stages", [])
	for seed in 300:
		weighted += _count_rank(Encounter.generate(cfg, Rng.new(seed), 2, Encounter.NORMAL, "", 3), 7)
		plain += _count_rank(Encounter.generate(flat, Rng.new(seed), 2, Encounter.NORMAL, "", 3), 7)
	assert_true(weighted < plain * 0.75, "half weight on 7s: %d vs %d" % [weighted, plain])

func test_boss_minions_keep_the_stage() -> void:
	var with_minions := cfg.duplicate_config()
	with_minions.set_value("bosses.list.0.minions", 4)
	for seed in 30:
		var d := Bosses.encounter_def(with_minions, Rng.new(seed), 0)
		assert_eq(d.monsters.size(), 4)
		assert_true(_count_rank(d, 7) >= 1, "King's minions include a 7 %s" % [d.monsters])

func test_first_fight_has_two_sevens() -> void:
	var d := Encounter.fixed(cfg, "first_fight")
	assert_eq(_count_rank(d, 7), 2)
	assert_eq(_count_rank(d, 6) + _count_rank(d, 8), 2)

func test_stage_lineup_delta() -> void:
	var c2 := cfg.duplicate_config()
	c2.set_value("balance.acts.0.stages.0.lineup_delta", -1)
	var d := Encounter.generate(c2, Rng.new(3), 0, Encounter.NORMAL, "", 0)
	assert_eq(Encounter.lineup_size(c2, d), int(cfg.act(0).lineup_size) - 1)

## KAN-090: Challenge 5 gives each lineup a 50% chance of a 7; with the chance at 0 nothing changes.
func test_lineup_seven_chance() -> void:
	var c5 := Meta.challenge_config(cfg, 5)
	assert_eq(float(c5.act(2).lineup_seven_chance), 0.5)
	var with_7 := 0
	var plain_7 := 0
	for s in 400:
		for pair in [[c5, true], [Meta.challenge_config(cfg, 4), false]]:
			var cc: GameConfig = pair[0]
			var d := Encounter.generate(cc, Rng.new(s), 2, Encounter.NORMAL, "x", 5)
			var n := int(d.get("lineupSize", cc.act(2).lineup_size))
			var has := false
			for i in mini(n, d.monsters.size()):
				has = has or Card.from_code(d.monsters[i]).rank == 7
			if has:
				if pair[1]: with_7 += 1
				else: plain_7 += 1
	assert_true(with_7 >= 200, "at least half the Challenge 5 lineups have a 7 (%d/400)" % with_7)
	assert_true(with_7 > plain_7 + 60, "clearly more than without (%d vs %d)" % [with_7, plain_7])
	# chance 0: generation is unchanged (same codes for the same seed)
	var a := Encounter.generate(cfg, Rng.new(9), 2, Encounter.NORMAL, "x", 5)
	var off := cfg.duplicate_config()
	off.set_value("balance.acts.2.lineup_seven_chance", 0)
	assert_eq(Encounter.generate(off, Rng.new(9), 2, Encounter.NORMAL, "x", 5).monsters, a.monsters)

## KAN-091: Act 3's first four rows are a landing zone (4 catches, lineup 5); later rows are the full 6.
func test_act3_landing_zone() -> void:
	for row in 8:
		var d := Encounter.generate(cfg, Rng.new(row + 3), 2, Encounter.NORMAL, "", row)
		var c := Encounter.make_combat(cfg, Rng.new(1), PlayerState.new_run(cfg), d)
		if row < 4:
			assert_eq(c.lineup_size, 5, "row %d lineup" % (row + 1))
			assert_eq(c.attempts_per_turn(), 4, "row %d catches" % (row + 1))
		else:
			assert_eq(c.lineup_size, 6, "row %d lineup" % (row + 1))
			assert_eq(c.attempts_per_turn(), 3, "row %d catches" % (row + 1))
