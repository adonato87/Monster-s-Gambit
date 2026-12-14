extends TestCase

var cfg := GameConfig.default_config()

func _combat(relics: Array, codes := ["5D", "2D", "3D", "4D"]) -> Combat:
	var p := PlayerState.new_run(cfg)
	for r in relics:
		assert_true(Relics.acquire(cfg, p, r), r)
	var ms: Array[Monster] = []
	for c in codes:
		ms.append(Monster.from_code(c, cfg))
	var c := Combat.new(cfg, Rng.new(1), p, ms, 3)
	Relics.apply_to_combat(cfg, c)
	c.start()
	return c

func test_eight_relics_defined() -> void:
	assert_eq(Relics.all(cfg).size(), 8)
	for r in Relics.all(cfg):
		assert_true(r.has("name") and r.has("text") and r.has("rarity"), r.id)

func test_no_duplicates() -> void:
	var p := PlayerState.new_run(cfg)
	assert_true(Relics.acquire(cfg, p, "lucky_coin"))
	assert_false(Relics.acquire(cfg, p, "lucky_coin"))
	assert_false(Relics.available(cfg, p).has("lucky_coin"))
	assert_false(Relics.acquire(cfg, p, "nope"))

func test_duplicates_when_allowed() -> void:
	var c2 := cfg.duplicate_config()
	c2.set_value("balance.relics.allow_duplicates", true)
	var p := PlayerState.new_run(c2)
	assert_true(Relics.acquire(c2, p, "lucky_coin"))
	assert_true(Relics.acquire(c2, p, "lucky_coin"))

func test_iron_hide() -> void:
	var p := PlayerState.new_run(cfg)
	p.health = 20
	Relics.acquire(cfg, p, "iron_hide")
	assert_eq(p.max_health, 40)
	assert_eq(p.health, 30)

func test_deep_pockets_steady_hand_thick_shell() -> void:
	var c := _combat(["deep_pockets", "steady_hand", "thick_shell"])
	assert_eq(c.piles.hand.size(), 4)
	assert_eq(c.attempts_left, 4)
	assert_eq(c.player.block, 2)
	c.end_turn()
	assert_eq(c.player.block, 2, "each turn")

func test_lucky_coin() -> void:
	var c := _combat(["lucky_coin"], ["9D", "2D", "3D"])
	c.select_target(c.lineup[0].id)
	c.roll(1)
	c.dice = [5]
	assert_true(c.preview().critical)
	c.dice = [5, 5]
	var plain := _combat([], ["9D", "2D", "3D"])
	plain.select_target(plain.lineup[0].id)
	plain.roll(1)
	plain.dice = [5]
	assert_false(plain.preview().success)

func test_whetstone() -> void:
	var p := PlayerState.new_run(cfg)
	p.deck = [Card.from_code("9S"), Card.from_code("9S"), Card.from_code("9S")]
	Relics.acquire(cfg, p, "whetstone")
	var ms: Array[Monster] = [Monster.from_code("5D", cfg), Monster.from_code("2D", cfg)]
	var c := Combat.new(cfg, Rng.new(1), p, ms, 3)
	Relics.apply_to_combat(cfg, c)
	c.start()
	c.select_target(c.lineup[0].id)
	c.roll(1)
	c.dice = [3]
	c.play_card(c.piles.hand[0].uid, {"type": "nudge", "die": 0, "delta": 2})
	assert_eq(c.dice, [5])

func test_loaded_die_once_per_encounter() -> void:
	var c := _combat(["loaded_die"], ["9D", "2D", "3D", "4D"])
	assert_eq(c.use_relic("loaded_die", 0)[0].type, "error", "needs a roll")
	c.select_target(c.lineup[0].id)
	c.roll(2)
	c.dice = [1, 2]
	c.use_relic("loaded_die", 1)
	assert_eq(c.dice, [1, 6])
	assert_eq(c.use_relic("loaded_die", 0)[0].type, "error", "used up")
	assert_eq(_combat([]).use_relic("loaded_die", 0)[0].type, "error", "not owned")

func test_trophy_case_gold() -> void:
	var p := PlayerState.new_run(cfg)
	assert_eq(Relics.encounter_end_gold(cfg, p, 5), 0)
	Relics.acquire(cfg, p, "trophy_case")
	assert_eq(Relics.encounter_end_gold(cfg, p, 5), 5)

func test_random_ids_respect_ownership() -> void:
	var p := PlayerState.new_run(cfg)
	Relics.acquire(cfg, p, "whetstone")
	var ids := Relics.random_ids(cfg, Rng.new(3), p, 10)
	assert_eq(ids.size(), 7)
	assert_false(ids.has("whetstone"))
