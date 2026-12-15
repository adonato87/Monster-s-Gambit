## §13 Companions (KAN-058): definitions, the keep offer, combat abilities, run flow and saves.
extends TestCase

var cfg := GameConfig.default_config()

## A started 1-turn-ready combat against `codes` with the given companions.
func _combat(companions: Array, codes := ["5S", "2S", "3S", "4S"]) -> Combat:
	var p := PlayerState.new_run(cfg)
	for code in companions:
		p.companions.append(code)
	p.health = 20
	var ms: Array[Monster] = []
	for code in codes:
		ms.append(Monster.from_code(code, cfg))
	var c := Combat.new(cfg, Rng.new(1), p, ms, 3)
	Companions.apply_to_combat(cfg, c)
	c.start()
	return c

## Sets the roll directly (tests only) against the first lineup Monster.
func _set_roll(c: Combat, dice: Array) -> Monster:
	var m: Monster = c.lineup[0]
	c.select_target(m.id)
	c.dice = dice
	return m

func _mon(code: String, boss := false) -> Monster:
	var m := Monster.from_code(code, cfg)
	m.is_boss = boss
	return m

func _json(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d))

# ---- definitions ---------------------------------------------------------------------------------

func test_bands_and_definitions() -> void:
	assert_eq([Companions.band(cfg, 2), Companions.band(cfg, 6), Companions.band(cfg, 7), Companions.band(cfg, 10),
		Companions.band(cfg, Card.J), Companions.band(cfg, Card.A)], ["low", "low", "mid", "mid", "high", "high"])
	var d := Companions.get_def(cfg, "9S")
	assert_eq([d.name, d.effect, d.uses, d.per, d.amount], ["Prowler", "nudge", 2, "encounter", 1])
	assert_eq(d.text, "Nudge a rolled die ±1 for free, twice per encounter.")
	assert_eq(Companions.get_def(cfg, "KS").text, "Nudge a rolled die ±1 for free, 3 times per encounter.")
	assert_eq(Companions.describe(cfg, "QC"), "Q♣ Shellback: Gain 3 Block whenever you catch a ♣ Monster.")
	assert_eq(Companions.get_def(cfg, "QC").suit, Card.Suit.CLUBS)
	assert_eq(Companions.get_def(cfg, "QS").suit, -1)
	assert_eq(Companions.get_def(cfg, "4H").text, "Heal 1 when a catch attempt misses, twice per encounter.")
	assert_eq(Companions.get_def(cfg, "9H").text, "Heal 1 when a catch attempt misses, once per turn.")
	assert_eq(Companions.get_def(cfg, "8D").amount, 3)

# ---- offer and keep ------------------------------------------------------------------------------

func test_offer_best_of_each_suit_highest_first_no_bosses() -> void:
	var caught := [_mon("3S"), _mon("9S"), _mon("5C"), _mon("KD"), _mon("KH", true)]
	assert_eq(Companions.offer(cfg, caught), ["KD", "9S", "5C"])

func test_offer_caps_at_offer_count_and_keeps_catch_order_on_ties() -> void:
	var caught := [_mon("7C"), _mon("2H"), _mon("7S"), _mon("7D")]
	assert_eq(Companions.offer(cfg, caught), ["7C", "7S", "7D"])
	assert_eq(Companions.offer(cfg, []), [])
	assert_eq(Companions.offer(cfg, [_mon("QH", true)]), [], "a boss alone offers nothing")

func test_keep_fills_then_needs_a_slot_to_release() -> void:
	var p := PlayerState.new_run(cfg)
	assert_eq(Companions.keep(cfg, p, "3S"), "")
	assert_eq(Companions.keep(cfg, p, "4C"), "")
	assert_ne(Companions.keep(cfg, p, "5H"), "", "full team needs a slot")
	assert_ne(Companions.keep(cfg, p, "5H", 2), "")
	assert_eq(Companions.keep(cfg, p, "5H", 0), "")
	assert_eq(p.companions, ["5H", "4C"] as Array[String])

# ---- combat abilities ----------------------------------------------------------------------------

func test_predator_nudge_and_its_rules() -> void:
	var c := _combat(["3S"])
	assert_eq(c.use_companion(0, 0, 1)[0].type, "error", "needs a roll")
	_set_roll(c, [3, 6])
	assert_eq(c.use_companion(0, 1, 1)[0].type, "error", "6 cannot go up")
	assert_eq(c.use_companion(0, 0, 2)[0].type, "error", "only ±1")
	assert_eq(c.use_companion(1, 0, 1)[0].type, "error", "no such slot")
	var ev := c.use_companion(0, 0, 1)
	assert_eq(ev[0].type, "companion_used")
	assert_eq(c.dice, [4, 6])
	assert_eq(c.use_companion(0, 0, -1)[0].type, "error", "once per encounter")
	c.end_turn()
	_set_roll(c, [2])
	assert_eq(c.use_companion(0, 0, -1)[0].type, "error", "still spent next turn")

func test_stronger_predator_has_more_uses() -> void:
	var c := _combat(["9S"])
	_set_roll(c, [3])
	assert_eq(c.use_companion(0, 0, 1)[0].type, "companion_used")
	assert_eq(c.use_companion(0, 0, 1)[0].type, "companion_used")
	assert_eq(c.use_companion(0, 0, 1)[0].type, "error")
	assert_eq(c.dice, [5])

func test_predator_ignores_whetstone() -> void:
	var c := _combat(["3S"])
	c.mods.nudge_amount = 2  # Whetstone
	_set_roll(c, [3])
	assert_eq(c.use_companion(0, 0, 2)[0].type, "error", "Prowler nudge stays ±1")
	assert_eq(c.use_companion(0, 0, 1)[0].type, "companion_used")

func test_non_nudge_companion_has_no_active() -> void:
	var c := _combat(["9C"])
	_set_roll(c, [3])
	assert_eq(c.use_companion(0, 0, 1)[0].type, "error")

func test_shellback_blocks_on_clubs_catch_only() -> void:
	var c := _combat(["9C"], ["5C", "5S", "3S"])  # 5C is Armored: 2 catches
	var b0 := c.player.block
	_set_roll(c, [1])
	c.confirm()  # miss
	assert_eq(c.player.block, b0)
	_set_roll(c, [5])
	c.confirm()  # breaks the armor: a hit, not a catch
	assert_eq(c.player.block, b0)
	_set_roll(c, [5])
	var ev := c.confirm()
	assert_eq(c.player.block, b0 + 2, "♣ caught")
	assert_true(ev.any(func(e): return e.type == "block" and e.get("source") == "companion"))
	c.end_turn()
	b0 = c.player.block
	_set_roll(c, [5])  # 5S
	c.confirm()
	assert_eq(c.player.block, b0, "♠ catch gives nothing")

func test_gem_gold_on_exact_catch_only() -> void:
	var c := _combat(["2D"])
	var g0 := c.player.gold
	_set_roll(c, [6])  # Critical, not exact
	c.confirm()
	assert_eq(c.player.gold, g0)
	_set_roll(c, [2])  # 2S exact
	c.confirm()
	assert_eq(c.player.gold, g0 + 2)
	assert_eq(c.gold_gained, 2)

func test_sprout_heals_on_miss_up_to_cap_per_turn() -> void:
	var c := _combat(["9H"])  # heal 1, once per turn
	_set_roll(c, [1])
	var ev := c.confirm()
	assert_eq(c.player.health, 21)
	assert_true(ev.any(func(e): return e.type == "heal" and e.get("source") == "companion"))
	_set_roll(c, [1])
	c.confirm()
	assert_eq(c.player.health, 21, "cap of 1 per turn")
	c.end_turn()
	var h := c.player.health
	_set_roll(c, [1])
	c.confirm()
	assert_eq(c.player.health, mini(h + 1, c.player.max_health), "resets next turn")

func test_young_sprout_twice_per_encounter() -> void:
	var c := _combat(["4H"], ["5S", "4S", "3S"])
	for i in 2:
		_set_roll(c, [1])
		c.confirm()
	assert_eq(c.player.health, 22)
	c.end_turn()
	var h := c.player.health
	_set_roll(c, [1])
	c.confirm()
	assert_eq(c.player.health, h, "spent for the encounter")

func test_sprout_does_not_spend_at_full_health() -> void:
	var c := _combat(["KH"])  # heal 1, twice per turn
	c.player.health = c.player.max_health
	_set_roll(c, [1])
	c.confirm()
	assert_eq(c.companion_uses[0], 2)

func test_two_companions_stack() -> void:
	var c := _combat(["9C", "QC"], ["4C", "5S"])
	c.lineup[0].armored_intact = false
	c.lineup[0].catches_needed = 1
	var b0 := c.player.block
	_set_roll(c, [4])
	c.confirm()
	assert_eq(c.player.block, b0 + 5)

# ---- run flow and saves --------------------------------------------------------------------------

## Plays with the strong bot until the first reward screen.
func _to_reward(seed: int) -> Run:
	var r := Run.start(cfg, seed)
	for i in 50:
		if r.screen == "reward" or r.is_over():
			break
		Bots.play_run(r, "strong", 1)
	return r

func test_reward_offers_caught_monsters_and_keep_rules() -> void:
	var r := _to_reward(4)
	assert_eq(r.screen, "reward")
	var offer: Array = r.reward.companion_choices
	assert_true(offer.size() >= 1 and offer.size() <= 3)
	assert_eq(offer, Companions.offer(cfg, r.combat.caught))
	assert_ne(r.keep_companion("AS"), "", "not offered")
	assert_eq(r.keep_companion(offer[0]), "")
	assert_eq(r.player.companions, [offer[0]] as Array[String])
	assert_ne(r.keep_companion(offer[-1]), "", "only one per reward")
	r.take_reward("")
	assert_ne(r.keep_companion(offer[0]), "", "not on the map")

func test_no_offer_after_the_final_boss() -> void:
	var r := Run.start(cfg, 1)
	r.act_index = cfg.act_count() - 1
	r.encounter_def = Bosses.encounter_def(cfg, r.rng, r.act_index)
	r._start_combat()
	r.combat.phase = Combat.Phase.WON
	r.combat.caught.append(_mon("7S"))
	r.finish_combat()
	assert_eq(r.reward.companion_choices, [])

func test_keep_and_predator_nudge_replay_from_a_save() -> void:
	# Find a seed whose first offer has a ♠ (deterministic search).
	var r: Run = null
	var code := ""
	for seed in range(1, 80):
		r = _to_reward(seed)
		if r.screen != "reward":
			continue
		for x in r.reward.companion_choices:
			if x.ends_with("S"):
				code = x
		if code != "":
			break
	assert_ne(code, "", "some seed offers a ♠")
	r.keep_companion(code)
	r.take_reward("")
	for i in 50:
		if r.screen == "combat":
			break
		Bots.play_run(r, "strong", 1)
	assert_eq(r.screen, "combat")
	r.start_combat()
	r.combat.select_target(r.combat.lineup[0].id)
	r.combat.roll(1)
	var delta := 1 if r.combat.dice[0] < 6 else -1
	assert_eq(r.combat.use_companion(0, 0, delta)[0].type, "companion_used")
	var b := Run.from_save(cfg, _json(r.to_save()))
	assert_true(b != null, "save restores")
	if b:
		assert_eq(b.fingerprint(), r.fingerprint())
		assert_eq(b.player.companions, r.player.companions)
		assert_eq(b.combat.dice, r.combat.dice)
		assert_eq(b.combat.companion_uses, r.combat.companion_uses)

func test_summary_lists_companions() -> void:
	var r := _to_reward(4)
	r.keep_companion(r.reward.companion_choices[0])
	assert_eq(r.summary().companions, r.player.companions)

# ---- Bonds (§13.5, KAN-062) ----------------------------------------------------------------------

func _team(codes: Array) -> PlayerState:
	var p := PlayerState.new_run(cfg)
	for code in codes:
		Companions.keep(cfg, p, code)
	return p

func test_xp_per_win_and_level_up_every_three() -> void:
	var p := _team(["5S", "9C"])
	assert_eq(Companions.grant_xp(cfg, p, "normal"), [])
	assert_eq(Companions.grant_xp(cfg, p, "normal"), [])
	assert_eq(p.companion_xp, [2, 2] as Array[int])
	var ups := Companions.grant_xp(cfg, p, "normal")
	assert_eq(ups.size(), 2)
	assert_eq(ups[0], {"slot": 0, "from": "5S", "to": "6S", "evolved": false})
	assert_eq(p.companions, ["6S", "10C"] as Array[String])
	assert_eq(p.companion_xp, [0, 0] as Array[int])
	Companions.grant_xp(cfg, p, "elite")
	assert_eq(p.companion_xp, [2, 2] as Array[int], "Elites give 2")

func test_crossing_a_band_evolves() -> void:
	var p := _team(["6H"])
	p.companion_xp[0] = 2
	var ups := Companions.grant_xp(cfg, p, "normal")
	assert_eq(ups[0].to, "7H")
	assert_true(ups[0].evolved)
	assert_eq(Companions.get_def(cfg, "7H").band, "mid")

func test_ace_stops_leveling() -> void:
	var p := _team(["KD"])
	p.companion_xp[0] = 2
	assert_eq(Companions.grant_xp(cfg, p, "boss")[0].to, "AD")
	assert_eq(p.companion_xp[0], 0)
	assert_eq(Companions.grant_xp(cfg, p, "boss"), [])
	assert_eq(p.companion_xp[0], 0, "no XP at Ace")
	assert_ne(Companions.train(cfg, p, 0), "")

func test_train_ranks_up_and_keeps_xp() -> void:
	var p := _team(["3S"])
	p.companion_xp[0] = 2
	assert_eq(Companions.train(cfg, p, 0), "")
	assert_eq(p.companions[0], "4S")
	assert_eq(p.companion_xp[0], 2)
	assert_ne(Companions.train(cfg, p, 1), "", "no such slot")

func test_release_loses_progress() -> void:
	var p := _team(["3S", "4C"])
	p.companion_xp[1] = 2
	Companions.train(cfg, p, 1)
	assert_eq(Companions.keep(cfg, p, "8H", 1), "")
	assert_eq(p.companions[1], "8H")
	assert_eq(p.companion_xp[1], 0)
	assert_eq(p.companion_origin, ["3S", "8H"] as Array[String])

func test_run_grants_xp_before_the_keep_and_rest_trains() -> void:
	var r := _to_reward(4)
	assert_eq(r.reward.companion_levels, [], "nobody on the team yet")
	var code: String = r.reward.companion_choices[0]
	r.keep_companion(code)
	assert_eq(r.player.companion_xp, [0] as Array[int], "kept from this fight: starts at 0")
	r.take_reward("")
	for i in 80:  # walk on with the bot until a real Rest node
		if r.screen == "rest" or r.is_over():
			break
		Bots.play_run(r, "strong", 1)
	assert_eq(r.screen, "rest")
	var before: String = r.player.companions[0]
	assert_eq(r.rest("train", 0), "")
	assert_eq(r.player.companions[0], _up(before))
	assert_eq(r.screen, "map")
	assert_eq(r.summary().companions_caught_as, r.player.companion_origin)
	var b := Run.from_save(cfg, _json(r.to_save()))
	assert_true(b != null, "a Rest train replays")
	if b:
		assert_eq(b.player.companions, r.player.companions)
		assert_eq(b.player.companion_xp, r.player.companion_xp)

func _up(code: String) -> String:
	var c := Card.from_code(code)
	c.rank_up()
	return c.code()
