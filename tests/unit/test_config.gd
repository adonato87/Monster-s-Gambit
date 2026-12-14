extends TestCase

func test_loads_balance() -> void:
	var cfg := GameConfig.default_config()
	assert_eq(cfg.num("player.max_health"), 30)
	assert_eq(cfg.num("player.hand_size"), 3)
	assert_eq(cfg.num("player.catch_attempts"), 3)
	assert_eq(cfg.balance("player.starting_deck"), ["2S", "3H", "4C", "5D", "6S"])

func test_acts() -> void:
	var cfg := GameConfig.default_config()
	assert_eq(cfg.act_count(), 3)
	assert_eq([int(cfg.act(0).lineup_size), int(cfg.act(1).lineup_size), int(cfg.act(2).lineup_size)], [4, 4, 5])
	assert_eq(int(cfg.act(0).catch_attempts), 2, "KAN-033: Act 1 overrides catch attempts")
	assert_eq(int(cfg.act(0).normal_deck_size), 7, "KAN-033: Act 1 deck size")
	assert_false(cfg.act(1).has("catch_attempts"), "Acts 2-3 use the player value")
	assert_eq(int(cfg.act(0).node_weights.elite), 0, "Act 1 has no elites")
	assert_eq(cfg.act(0).traits_enabled, ["fierce", "treasure"])

func test_spec_tables() -> void:
	var cfg := GameConfig.default_config()
	assert_eq(int(cfg.balance("cards.numeric_value.A")), 11)
	assert_eq(int(cfg.balance("cards.monster_points.K")), 2)
	assert_eq(int(cfg.balance("cards.monster_damage.10")), 3)
	assert_eq(cfg.num("rewards.point_gold_multiplier"), 2)
	assert_near(float(cfg.balance("rest.heal_fraction")), 0.3, 0.0001)

func test_override_does_not_touch_default() -> void:
	var cfg := GameConfig.default_config().duplicate_config()
	cfg.set_value("balance.player.hand_size", 5)
	assert_eq(cfg.num("player.hand_size"), 5)
	assert_eq(GameConfig.default_config().num("player.hand_size"), 3)

func test_array_path_and_fallback() -> void:
	var cfg := GameConfig.default_config()
	assert_eq(cfg.get_value("balance.acts.2.name"), "The Monster Realm")
	assert_eq(cfg.get_value("balance.nope.nothing", 7), 7)
