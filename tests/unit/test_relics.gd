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

func test_relics_defined() -> void:
	assert_eq(Relics.all(cfg).size(), 18, "KAN-105: 8 + 10 new")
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
	assert_eq(p.max_health, cfg.num("player.max_health") + 6)
	assert_eq(p.health, 26)

func test_deep_pockets_steady_hand_thick_shell() -> void:
	# Given directly (offers never pair Steady Hand with these, KAN-106).
	var c := _combat(["deep_pockets", "steady_hand", "thick_shell"], ["5D", "2D", "3D", "4D", "6D", "7D", "8D"])
	assert_eq(c.piles.hand.size(), 4)
	assert_eq(c.attempts_left, 3, "Steady Hand starts on turn 2")
	assert_eq(c.player.block, 1)
	c.end_turn()
	assert_eq(c.player.block, 1, "each turn")
	assert_eq(c.attempts_left, 4)

func test_lucky_coin() -> void:
	var c := _combat(["lucky_coin"], ["9D", "2D", "3D"])
	c.select_target(c.lineup[0].id)
	c.roll(1)
	c.dice = [5]
	var p := c.preview()
	assert_false(p.success, "KAN-102: a 5 is a coin flip, not a sure Critical")
	assert_true(p.needs_coin)
	assert_near(float(p.chance), 0.5, 0.001)
	assert_near(c.odds(c.lineup[0].id, 1), 1.5 / 6.0, 0.001, "a 6, or a 5 and heads")
	var plain := _combat([], ["9D", "2D", "3D"])
	plain.select_target(plain.lineup[0].id)
	plain.roll(1)
	plain.dice = [5]
	assert_false(plain.preview().success)
	assert_false(plain.preview().has("needs_coin"))
	assert_near(plain.odds(plain.lineup[0].id, 1), 1.0 / 6.0, 0.001)

## KAN-102: Catch on a one-die 5 flips the coin; heads is a Critical, tails a miss. Both happen,
## and the relic counts a use only on heads.
func test_lucky_coin_flip_on_catch() -> void:
	var heads := 0
	var tails := 0
	for seed in 40:
		var c := _combat(["lucky_coin"], ["9D", "9C", "9H"])
		c.rng = Rng.new(seed)
		var m := c.lineup[0]
		c.select_target(m.id)
		c.roll(1)
		c.dice = [5]
		var ev := c.confirm()
		assert_eq(ev[0].type, "coin_flip")
		assert_eq(ev[0].die, 5)
		var attempt: Dictionary = ev.filter(func(e): return e.type == "catch_attempt")[0]
		assert_eq(attempt.success, ev[0].heads)
		assert_eq(attempt.critical, ev[0].heads)
		if ev[0].heads:
			heads += 1
			assert_eq(int(c.relic_triggers.get("lucky_coin", 0)), 1)
		else:
			tails += 1
			assert_eq(int(c.relic_triggers.get("lucky_coin", 0)), 0)
	assert_true(heads > 5 and tails > 5, "%d heads, %d tails" % [heads, tails])

func test_lucky_coin_no_flip_when_not_needed() -> void:
	var c := _combat(["lucky_coin"], ["5D", "9C", "9H"])
	c.select_target(c.lineup[0].id)
	c.roll(1)
	c.dice = [5]
	assert_false(c.preview().has("needs_coin"), "an exact 5 catches anyway")
	var ev := c.confirm()
	assert_false(ev.any(func(e): return e.type == "coin_flip"))
	c.select_target(c.lineup[0].id)
	c.roll(1)
	c.dice = [6]
	assert_false(c.confirm().any(func(e): return e.type == "coin_flip"), "a 6 is a Critical already")
	c.select_target(c.lineup[0].id)
	c.roll(2)
	c.dice = [5, 1]
	assert_false(c.confirm().any(func(e): return e.type == "coin_flip"), "two dice never flip")

func test_lucky_coin_heads_chance_is_config() -> void:
	var c2 := cfg.duplicate_config()
	c2.set_value("balance.catch.coin_flip_heads_chance", 1.0)
	var p := PlayerState.new_run(c2)
	Relics.acquire(c2, p, "lucky_coin")
	var ms: Array[Monster] = [Monster.from_code("9D", c2), Monster.from_code("9C", c2)]
	var c := Combat.new(c2, Rng.new(3), p, ms, 3)
	Relics.apply_to_combat(c2, c)
	c.start()
	c.select_target(c.lineup[0].id)
	c.roll(1)
	c.dice = [5]
	assert_true(c.confirm().filter(func(e): return e.type == "catch_attempt")[0].success)

func test_lucky_coin_with_joker_double_six() -> void:
	var c := _combat(["lucky_coin"], ["9D", "9C", "9H"])
	c.mods.one_die_crit_needs_confirm = true
	c.select_target(c.lineup[0].id)
	c.roll(1)
	c.dice = [5]
	assert_near(float(c.preview().chance), 0.5 / 6.0, 0.001, "heads, then a second 6")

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

## KAN-107 playtest: a 6 and a 5 → the Loaded Die sets the 5 to 6 for a doubles Critical.
func test_catching_relic_die_finds_the_loaded_die_catch() -> void:
	var c := _combat(["loaded_die"], ["5D", "2D", "3D", "4D"])
	c.select_target(c.lineup[0].id)
	c.roll(2)
	c.dice = [6, 5]
	assert_eq(c.catching_relic_die("loaded_die"), 1, "the 5 becomes a 6: doubles")
	c.dice = [3, 1]
	assert_eq(c.catching_relic_die("loaded_die"), -1, "6+1 or 3+6 is no catch on a 5")
	c.dice = [6, 5]
	c.use_relic("loaded_die", 1)
	c.dice = [6, 5]
	assert_eq(c.catching_relic_die("loaded_die"), -1, "used up")
	assert_eq(_combat([]).catching_relic_die("loaded_die"), -1, "not owned")

func test_trophy_case_gold() -> void:
	var p := PlayerState.new_run(cfg)
	assert_eq(Relics.encounter_end_gold(cfg, p, 5), 0)
	Relics.acquire(cfg, p, "trophy_case")
	assert_eq(Relics.encounter_end_gold(cfg, p, 5), 5)

func test_random_ids_respect_ownership() -> void:
	var p := PlayerState.new_run(cfg)
	Relics.acquire(cfg, p, "whetstone")
	var ids := Relics.random_ids(cfg, Rng.new(3), p, 50)
	assert_eq(ids.size(), Relics.all(cfg).size() - 1)
	assert_false(ids.has("whetstone"))

## KAN-103: rarity decides the drop odds per Act; rares cannot drop in Act 1.
func test_rarity_odds_by_act() -> void:
	var p := PlayerState.new_run(cfg)
	var rng := Rng.new(5)
	var seen := {"common": 0, "uncommon": 0, "rare": 0}
	for i in 300:
		for id in Relics.random_ids(cfg, rng, p, 2, 0):
			seen[Relics.get_def(cfg, id).rarity] += 1
	assert_eq(seen.uncommon + seen.rare, 0, "Act 1: commons only")
	seen = {"common": 0, "uncommon": 0, "rare": 0}
	for i in 3000:
		seen[Relics.get_def(cfg, Relics.random_ids(cfg, rng, p, 1, 1)[0]).rarity] += 1
	# Each relic weighs its rarity's Act 2 weight, so a rarity's share = count × weight / total.
	var w := Relics.rarity_weights(cfg, 1)
	var total := 0.0
	for r in Relics.all(cfg):
		total += float(w[r.rarity])
	for rarity in ["common", "rare"]:
		var n := Relics.all(cfg).filter(func(r): return r.rarity == rarity).size()
		assert_near(seen[rarity] / 3000.0, n * float(w[rarity]) / total, 0.04, str(seen))
	var ids := Relics.random_ids(cfg, rng, p, 50, 2)
	assert_eq(ids.size(), Relics.all(cfg).size(), "Act 3: every relic can appear")
	assert_eq(ids, ids.filter(func(id): return ids.count(id) == 1), "no repeats")

func test_rarity_odds_skip_owned_and_run_out() -> void:
	var p := PlayerState.new_run(cfg)
	for r in Relics.all(cfg):
		if r.rarity == "common":
			Relics.acquire(cfg, p, r.id)
	assert_eq(Relics.random_ids(cfg, Rng.new(1), p, 2, 0), [], "Act 1 has nothing left to find")
	assert_eq(Services.open_treasure(cfg, Rng.new(1), p, 0).kind != "relic", true)

# ---- KAN-105 new relics ---------------------------------------------------------------------------

## A held tag blocks other relics with that tag (no stacking the same resource).
func test_tags_block_same_kind() -> void:
	var p := PlayerState.new_run(cfg)
	Relics.acquire(cfg, p, "steady_hand")
	var avail := Relics.available(cfg, p)
	assert_false(avail.has("glass_charm"))
	assert_false(avail.has("hourglass"))
	assert_true(avail.has("iron_hide"))
	for i in 50:
		assert_false(Relics.random_ids(cfg, Rng.new(i), p, 3, 2).has("hourglass"))

func test_glass_charm() -> void:
	var p := PlayerState.new_run(cfg)
	var mh := p.max_health
	Relics.acquire(cfg, p, "glass_charm")
	assert_eq(p.max_health, mh - 12)
	assert_true(p.health <= p.max_health)
	var c := _combat(["glass_charm"])
	assert_eq(c.attempts_left, cfg.num("player.catch_attempts") + 1)

func test_heavy_satchel() -> void:
	var c := _combat(["heavy_satchel"])
	assert_eq(c.hand_size(), cfg.num("player.hand_size") + 1)
	assert_eq(c.player.max_health, cfg.num("player.max_health") - 12)

## KAN-106: Steady Hand also blocks hand and block relics (and they block it): its pairs broke the game.
func test_steady_hand_blocks_hand_and_block_relics() -> void:
	var p := PlayerState.new_run(cfg)
	Relics.acquire(cfg, p, "steady_hand")
	var avail := Relics.available(cfg, p)
	for id in ["deep_pockets", "heavy_satchel", "thick_shell", "spiked_collar", "glass_charm", "hourglass"]:
		assert_false(avail.has(id), id)
	assert_true(avail.has("iron_hide"))
	var q := PlayerState.new_run(cfg)
	Relics.acquire(cfg, q, "thick_shell")
	assert_false(Relics.available(cfg, q).has("steady_hand"), "both ways")

func test_spiked_collar() -> void:
	var c := _combat(["spiked_collar"])
	assert_eq(c.player.block, 3)
	assert_eq(c.hand_size(), cfg.num("player.hand_size") - 1)

func test_hourglass_first_turn_only() -> void:
	var c := _combat(["hourglass"], ["9D", "9C", "9H", "9S", "8D", "8C"])
	var base := cfg.num("player.catch_attempts")
	assert_eq(c.attempts_left, base + 1)
	c.end_turn()
	assert_eq(c.attempts_left, base)

func test_near_miss() -> void:
	var c := _combat(["near_miss"], ["8D", "9C", "9H"])
	c.select_target(c.lineup[0].id)
	c.roll(2)
	c.dice = [3, 4]
	assert_true(c.preview().success, "7 catches an 8")
	assert_eq(int(c.mods.damage_bonus), 0, "KAN-106: no downside")

func test_encounter_end_heal_and_gold() -> void:
	var p := PlayerState.new_run(cfg)
	Relics.acquire(cfg, p, "bandage_roll")
	Relics.acquire(cfg, p, "copper_tooth")
	assert_eq(Relics.encounter_end_heal(cfg, p, 3), 2)
	assert_eq(Relics.encounter_end_gold(cfg, p, 5), 8)
	var q := PlayerState.new_run(cfg)
	Relics.acquire(cfg, q, "leech_fang")
	assert_eq(Relics.encounter_end_heal(cfg, q, 4), 2, "1 per 2 catches")
	assert_eq(Relics.encounter_end_heal(cfg, q, 3), 1, "rounded down")

func test_tortoise_charm() -> void:
	var p := PlayerState.new_run(cfg)
	var mh := p.max_health
	Relics.acquire(cfg, p, "tortoise_charm")
	assert_eq(p.max_health, mh + 4)

func test_merchants_token() -> void:
	var p := PlayerState.new_run(cfg)
	var plain := Services.make_shop(cfg, Rng.new(4), p, 1)
	Relics.acquire(cfg, p, "merchants_token")
	var cheap := Services.make_shop(cfg, Rng.new(4), p, 1)
	assert_eq(cheap.cards[0].price, roundi(plain.cards[0].price * 0.8))
