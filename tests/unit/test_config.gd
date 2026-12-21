extends TestCase

func test_loads_balance() -> void:
	var cfg := GameConfig.default_config()
	assert_eq(cfg.num("player.max_health"), 44, "KAN-106; KAN-107 tried 36, too hard for people")
	assert_eq(cfg.num("player.hand_size"), 3)
	assert_eq(cfg.num("player.catch_attempts"), 3)
	assert_eq(cfg.balance("player.starting_deck"), ["2S", "3H", "4C", "5D", "6S"])

func test_acts() -> void:
	var cfg := GameConfig.default_config()
	assert_eq(cfg.act_count(), 3)
	assert_eq([int(cfg.act(0).lineup_size), int(cfg.act(1).lineup_size), int(cfg.act(2).lineup_size)], [4, 5, 6])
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

## §13 / KAN-057: companions data covers every suit and every rank exactly once.
func test_companions_data() -> void:
	var cfg := GameConfig.default_config()
	assert_eq(int(cfg.get_value("companions.slots")), 2)
	assert_eq(int(cfg.get_value("companions.offer_count")), 3)
	var bands: Array = cfg.get_value("companions.bands")
	var covered := {}
	for b in bands:
		for r in range(int(b.min_rank), int(b.max_rank) + 1):
			assert_false(covered.has(r), "rank %d in two bands" % r)
			covered[r] = b.id
	for r in range(Card.MIN_RANK, Card.MAX_RANK + 1):
		assert_true(covered.has(r), "rank %d has no band" % r)
	for letter in Card.SUIT_LETTERS:
		var s: Dictionary = cfg.get_value("companions.suits." + letter)
		assert_true(s.has("name") and s.has("effect") and s.has("text"), letter)
		for b in bands:
			assert_true(s.bands.has(b.id), "%s missing band %s" % [letter, b.id])
			assert_true(int(s.bands[b.id].amount) > 0, letter + " " + b.id)

## §13.5 / KAN-061: Bonds numbers.
func test_bonds_data() -> void:
	var cfg := GameConfig.default_config()
	var b: Dictionary = cfg.get_value("companions.bonds")
	for t in ["normal", "elite", "boss"]:
		assert_true(int(b.xp_per_win[t]) > 0, t)
	assert_eq(int(b.xp_per_level), 3)
	assert_eq(int(b.rest_train_ranks), 1)

## §13.6 / §13.7: every family has a form per band and a star bonus.
func test_forms_and_mastery_data() -> void:
	var cfg := GameConfig.default_config()
	assert_eq(int(cfg.get_value("companions.mastery.xp_per_star")), 3)
	assert_eq(int(cfg.get_value("companions.mastery.max_stars")), 3)
	var names := {}
	for s in ["S", "C", "H", "D"]:
		var suit: Dictionary = cfg.get_value("companions.suits." + s)
		for b in ["low", "mid", "high"]:
			assert_true(str(suit.forms[b]) != "", s + b)
			names[str(suit.forms[b])] = true
		assert_eq(str(suit.forms.low), str(suit.name), "the first form is the family name")
		assert_false((suit.star as Dictionary).is_empty(), s + " star bonus")
	assert_eq(names.size(), 12, "12 distinct form names")

## §14: Trainer levels rise, milestones are unique, Challenge levels are well-formed.
func test_meta_data() -> void:
	var cfg := GameConfig.default_config()
	var levels: Array = cfg.get_value("meta.trainer.levels")
	assert_eq(levels.size(), 10)
	assert_eq(int(levels[0].xp), 0)
	for i in range(1, levels.size()):
		assert_true(int(levels[i].xp) > int(levels[i - 1].xp), "level %d xp rises" % i)
	var ids := {}
	for m in cfg.get_value("meta.bestiary.milestones"):
		assert_false(ids.has(m.id), "unique " + str(m.id))
		ids[m.id] = true
		assert_true(int(m.xp) > 0)
	var ch: Array = cfg.get_value("meta.challenge.levels")
	assert_eq(ch.size(), 5)
	for c in ch:
		assert_false((c.ops as Array).is_empty(), str(c.name))
		for o in c.ops:
			assert_true(str(o.op) in ["add", "mul", "set"], str(o))

## §16 / KAN-132: Vault prices rise with the deck's difficulty, face cards cost more than number
## cards, and each deck's gate names an earlier deck.
func test_vault_data() -> void:
	var cfg := GameConfig.default_config()
	assert_true(float(cfg.get_value("vault.bank_rate")) > 0.0)
	var decks: Array = cfg.get_value("vault.decks")
	assert_eq(decks.size(), 3)
	var last := 0
	for i in decks.size():
		var pr: Dictionary = cfg.get_value("vault.prices." + str(decks[i]))
		assert_true(int(pr.number) > last, "%s costs more than the deck before" % decks[i])
		assert_true(int(pr.face) > int(pr.number), "%s faces cost more" % decks[i])
		last = int(pr.number)
		var gate = cfg.get_value("vault.gates." + str(decks[i]))
		if i == 0:
			assert_true(gate == null, "first deck is open")
		else:
			assert_eq(str(gate.deck), str(decks[i - 1]))
			assert_true(int(gate.count) > 0)

## §17 / KAN-141: achievements have unique ids, known tiers and facts, legal relic combos, and every
## earn-only Vault item (each deck's Aces and back) is the reward of exactly one achievement.
func test_achievements_data() -> void:
	var cfg := GameConfig.default_config()
	var facts := ["win", "challenge", "hands", "exact_catches", "critical_catches", "companion_rank", "boss_damage", "final_boss_damage", "caught_times",
		"gold_left", "relic_count", "lowest_health", "shop_buys", "damage_taken", "trainer_level", "caught",
		"families_kept", "mastered", "runs", "relics"]
	for h in cfg.get_value("trophies.order", []):
		facts.append("hand_" + str(h))
	var ids := {}
	var earned := {}
	for a in cfg.get_value("achievements.list", []):
		assert_false(ids.has(a.id), "unique " + str(a.id))
		ids[a.id] = true
		assert_true(str(a.tier) in ["starter", "middle", "prestige"], str(a.id))
		assert_true(str(a.name) != "" and str(a.text) != "", str(a.id))
		for k in a.when:
			assert_true(k in facts, "%s: known fact %s" % [a.id, k])
		if a.when.has("relics"):
			var tags := {}
			for rid in a.when.relics:
				var d := Relics.get_def(cfg, str(rid))
				assert_false(d.is_empty(), "%s: relic %s" % [a.id, rid])
				for t in ([d.tag] if d.has("tag") else []) + Array(d.get("tags", [])):
					assert_false(tags.has(t), "%s: relics share tag %s" % [a.id, t])
					tags[t] = true
		if a.reward.has("gold"):
			assert_true(int(a.reward.gold) > 0, str(a.id))
		else:
			var key := "%s:%s" % [a.reward.deck, a.reward.item]
			assert_false(earned.has(key), "one achievement per item " + key)
			earned[key] = true
			assert_eq(Vault.price(cfg, str(a.reward.deck), str(a.reward.item)), -1, key + " is earn-only")
	for d in Vault.deck_ids(cfg):
		for item in ["AS", "AC", "AH", "AD", "back"]:
			assert_true(earned.has("%s:%s" % [d, item]), "%s %s can be earned" % [d, item])

## §15 / KAN-130: the Trophy row data: every hand in the order has a name, a chart line and a payout,
## and a Straight Flush's `also` names real hands.
func test_trophy_row_data() -> void:
	var cfg := GameConfig.default_config()
	assert_eq(Trophies.row_size(cfg), 3)
	assert_eq(Trophies.order(cfg), ["straight_flush", "three_of_a_kind", "flush", "straight", "pair"])
	for h in Trophies.order(cfg):
		var d := Trophies.def(cfg, h)
		assert_true(str(d.get("name", "")) != "" and str(d.get("text", "")) != "" and str(d.get("needs", "")) != "", h)
		var p := Trophies.payout(cfg, h)
		assert_true(p.values().any(func(v): return int(v) > 0), "pays something: " + h)
	for h in Trophies.def(cfg, "straight_flush").also:
		assert_true(Trophies.order(cfg).has(h), "also " + h)
