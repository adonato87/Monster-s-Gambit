extends TestCase

var cfg := GameConfig.default_config()

func test_trait_from_suit() -> void:
	assert_eq(Monster.from_code("5S", cfg).traits, [Monster.FIERCE])
	assert_eq(Monster.from_code("5C", cfg).traits, [Monster.ARMORED])
	assert_eq(Monster.from_code("5H", cfg).traits, [Monster.REGENERATE])
	assert_eq(Monster.from_code("5D", cfg).traits, [Monster.TREASURE])

func test_disabled_traits() -> void:
	var act1: Array = cfg.act(0).traits_enabled
	assert_eq(Monster.from_code("5C", cfg, act1).traits, [], "Act 1 has no Armored")
	assert_eq(Monster.from_code("5H", cfg, act1).traits, [], "Act 1 has no Regenerate")
	assert_eq(Monster.from_code("5S", cfg, act1).traits, [Monster.FIERCE])

func test_damage_and_fierce() -> void:
	assert_eq(Monster.from_code("4H", cfg).damage(cfg), 1)
	assert_eq(Monster.from_code("4S", cfg).damage(cfg), 2, "Fierce +1")
	assert_eq(Monster.from_code("KS", cfg).damage(cfg), 4)
	assert_eq(Monster.from_code("AD", cfg).damage(cfg), 4)
	assert_eq(Monster.from_code("7D", cfg).damage(cfg, false, 1), 3, "global +1 (Joker)")

func test_intent_matches_damage_with_swap() -> void:
	var m := Monster.from_code("6C", cfg)  # Armored; swapped → Fierce
	assert_eq(m.damage(cfg), 2)
	assert_eq(m.damage(cfg, true), 3)
	assert_true(m.has_trait(Monster.FIERCE, true))

func test_points() -> void:
	assert_eq(Monster.from_code("9H", cfg).points(cfg), 1)
	assert_eq(Monster.from_code("QH", cfg).points(cfg), 2)
	assert_eq(Monster.from_code("AH", cfg).points(cfg), 3)

func test_normal_catch() -> void:
	var m := Monster.from_code("5S", cfg)
	var r := m.register_hit()
	assert_true(r.caught)
	assert_false(r.armor_broken)

func test_armored_needs_two() -> void:
	var m := Monster.from_code("5C", cfg)
	assert_true(m.armored_intact)
	var r := m.register_hit()
	assert_false(r.caught)
	assert_true(r.armor_broken)
	assert_false(m.armored_intact)
	assert_true(m.register_hit().caught)

func test_treasure_gold() -> void:
	assert_eq(Monster.from_code("7D", cfg).treasure_gold(cfg), 7)
	assert_eq(Monster.from_code("JD", cfg).treasure_gold(cfg), 10)
	assert_eq(Monster.from_code("7S", cfg).treasure_gold(cfg), 0)
	assert_eq(Monster.from_code("7H", cfg).treasure_gold(cfg, true), 7, "swapped Regenerate→Treasure")

func test_catch_context() -> void:
	assert_true(Monster.from_code("AS", cfg).catch_context(cfg).critical_only)
	assert_eq(Monster.from_code("QS", cfg).catch_context(cfg).target_value, 10)
	assert_false(Monster.from_code("9S", cfg).catch_context(cfg).critical_only)

func test_elite_two_traits() -> void:
	var m := Monster.from_code("KS", cfg)
	m.is_elite = true
	m.add_trait(Monster.ARMORED, cfg)
	assert_eq(m.traits, [Monster.FIERCE, Monster.ARMORED])
	assert_eq(m.catches_needed, 2)
	m.add_trait(Monster.ARMORED, cfg)
	assert_eq(m.traits.size(), 2, "no duplicate traits")
