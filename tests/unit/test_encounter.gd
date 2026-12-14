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
	assert_eq(c.lineup[0].card.code(), "3D")

func test_lineup_size_override() -> void:
	var d := {"id": "x", "act": 0, "type": "normal", "monsters": ["2S", "3S", "4S", "5S"], "lineupSize": 2}
	assert_eq(Encounter.lineup_size(cfg, d), 2)
	assert_eq(Encounter.lineup_size(cfg, {"act": 2}), 5)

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
