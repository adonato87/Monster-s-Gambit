extends TestCase

var cfg := GameConfig.default_config()

func test_normal_rewards() -> void:
	var p := PlayerState.new_run(cfg)
	var r := Rewards.grant(cfg, Rng.new(1), p, Encounter.NORMAL, 0, 5)
	assert_eq(r.gold, 10, "points x2")
	assert_eq(p.gold, 10)
	assert_eq(r.card_choices.size(), 3)
	assert_eq(r.relic, "")
	assert_false(r.heal_next_act)

func test_elite_rewards() -> void:
	var p := PlayerState.new_run(cfg)
	var r := Rewards.grant(cfg, Rng.new(2), p, Encounter.ELITE, 1, 4)
	assert_eq(r.gold, 8 + 15)
	assert_ne(r.relic, "")
	assert_true(p.has_relic(r.relic))

func test_boss_rewards_rare_pool() -> void:
	var p := PlayerState.new_run(cfg)
	var r := Rewards.grant(cfg, Rng.new(3), p, Encounter.BOSS, 0, 6)
	assert_eq(r.gold, 12 + 30)
	assert_eq(r.relic, "", "KAN-104: the Boss offers relics instead of giving one")
	assert_eq(r.relic_choices.size(), 3)
	for id in r.relic_choices:
		assert_eq(r.relic_choices.count(id), 1)
		assert_false(p.has_relic(id))
	assert_true(r.heal_next_act)
	for code in r.card_choices:
		assert_true(cfg.balance("rewards.rare_ranks").has(code.left(code.length() - 1)), code)

func test_trophy_case_adds() -> void:
	var p := PlayerState.new_run(cfg)
	Relics.acquire(cfg, p, "trophy_case")
	assert_eq(Rewards.grant(cfg, Rng.new(1), p, Encounter.NORMAL, 0, 5).gold, 15)

func test_draft_distinct_and_weighted() -> void:
	var rng := Rng.new(4)
	var counts := {}
	for i in 400:
		var d := Rewards.draft(cfg, rng, 0, 3)
		assert_eq(d.size(), 3)
		var uniq := {}
		for c in d:
			uniq[c] = true
			var k: String = c.left(c.length() - 1)
			counts[k] = counts.get(k, 0) + 1
		assert_eq(uniq.size(), 3)
	assert_true(counts.get("3", 0) > counts.get("A", 0) * 3, "Act 1 favours low ranks")

func test_take_or_skip() -> void:
	var p := PlayerState.new_run(cfg)
	assert_eq(Rewards.take_card(p, ""), null)
	assert_eq(p.deck.size(), 5)
	var c := Rewards.take_card(p, "QH")
	assert_eq(p.deck.size(), 6)
	assert_true(p.deck.has(c))

func test_no_relic_when_all_owned() -> void:
	var p := PlayerState.new_run(cfg)
	for r in Relics.all(cfg):
		Relics.acquire(cfg, p, r.id)
	assert_eq(Rewards.grant(cfg, Rng.new(1), p, Encounter.ELITE, 1, 1).relic, "")

## KAN-106: an Elite's relic comes with balance.rewards.elite_relic_chance.
func test_elite_relic_chance() -> void:
	var c2 := cfg.duplicate_config()
	c2.set_value("balance.rewards.elite_relic_chance", 0.0)
	var p := PlayerState.new_run(c2)
	assert_eq(Rewards.grant(c2, Rng.new(2), p, Encounter.ELITE, 1, 4).relic, "")
	assert_eq(float(cfg.balance("rewards.elite_relic_chance")), 1.0, "default: always")
