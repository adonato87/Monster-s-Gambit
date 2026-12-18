extends TestCase

var cfg := GameConfig.default_config()

func _boss_combat(act: int, seed := 1, deck: Array = []) -> Combat:
	var rng := Rng.new(seed)
	var p := PlayerState.new_run(cfg)
	if not deck.is_empty():
		p.deck.clear()
		for c in deck:
			p.deck.append(Card.from_code(c))
	var def := Bosses.encounter_def(cfg, rng, act)
	var c := Encounter.make_combat(cfg, rng, p, def)
	c.start()
	return c

func _boss(c: Combat) -> Monster:
	for m in c.lineup:
		if m.is_boss:
			return m
	return null

func _hit_boss(c: Combat, dice: Array) -> Array:
	var b := _boss(c)
	c.select_target(b.id)
	c.roll(dice.size())
	c.dice = dice
	return c.confirm()

func test_boss_per_act() -> void:
	assert_eq(Bosses.for_act(cfg, 0), "king_of_beasts")
	assert_eq(Bosses.for_act(cfg, 1), "witch_queen")
	assert_eq(Bosses.for_act(cfg, 2), "joker")

func test_king_in_lineup_with_intent() -> void:
	var c := _boss_combat(0)
	var k := _boss(c)
	assert_true(k != null)
	assert_eq(k.card.code(), "KS")
	assert_eq(k.catches_needed, 3)
	assert_eq(c.intents[k.id], 3, "K damage, no boss traits by default")

func test_king_catch_health_and_victory() -> void:
	var c := _boss_combat(0)
	var ev := _hit_boss(c, [4, 6])
	assert_eq(_boss(c).catches_needed, 2)
	assert_false(c.is_over())
	_hit_boss(c, [3, 3])
	ev = _hit_boss(c, [6])
	assert_true(ev.map(func(e): return e.type).has("victory"))
	assert_eq(c.phase, Combat.Phase.WON)

func test_king_only_exact_ten_or_crit() -> void:
	var c := _boss_combat(0)
	assert_false(_hit_boss(c, [4, 5])[0].success)
	assert_true(_hit_boss(c, [5, 5])[0].success)

## KAN-087: bosses fight alone by default; the summon rule still works when data turns it on.
func test_king_summons_when_room() -> void:
	var saved := cfg
	cfg = cfg.duplicate_config()
	cfg.set_value("bosses.list.0.rules", ["summon_minion"])
	cfg.set_value("bosses.list.0.minions", 4)
	var c := _boss_combat(0)
	cfg = saved
	var k := _boss(c)
	# catch two minions to make room, then end turn: cleanup refills first, so empty the deck too
	c.encounter_deck.clear()
	for m in c.lineup.duplicate():
		if not m.is_boss:
			c.lineup.erase(m)
	var ev := c.end_turn()
	var summoned := ev.filter(func(e): return e.type == "monster_enters" and e.has("summoned_by"))
	assert_eq(summoned.size(), 1)
	var minion := c.lineup.filter(func(m): return not m.is_boss)
	assert_eq(minion[0].card.rank, 2)

func test_witch_queen_curses() -> void:
	var c := _boss_combat(1, 3, ["2S", "3H", "4C", "5D", "6S", "7S", "8S"])
	var cursed := c.player.deck.filter(func(x): return x.cursed)
	assert_eq(cursed.size(), 1, "one curse on turn 1")
	c.end_turn()
	assert_eq(c.player.deck.filter(func(x): return x.cursed).size(), 2)
	for card in c.piles.hand:
		if card.cursed:
			assert_ne(CardPlay.validate(card, {"type": "guard"}, [], cfg), "", "cursed unplayable")
	c.finish()
	assert_eq(c.player.deck.filter(func(x): return x.cursed).size(), 0, "cleared at encounter end")

func test_joker_basics() -> void:
	var c := _boss_combat(2)
	var j := _boss(c)
	assert_eq(j.label(), "The Joker")
	assert_eq(j.catches_needed, int(Bosses.get_def(c.cfg, "joker").catch_health), "catch_health [T]")
	assert_true(c.catch_context(j).critical_only)
	assert_false(c.active_rule.is_empty(), "a rule break is active")

func test_joker_rule_breaks_cover_all_and_reset() -> void:
	var seen := {}
	for seed in 60:
		var c := _boss_combat(2, seed)
		seen[c.active_rule.id] = true
		match c.active_rule.id:
			"no_doubles": assert_false(c.mods.doubles_critical)
			"swap_traits": assert_true(c.mods.swap_traits)
			"hand_minus_one": assert_eq(c.piles.hand.size(), 2)
			"damage_plus_one": assert_eq(c.mods.damage_bonus, 1)
			"gift": assert_eq(c.mods.exact_tolerance, 1)
			"double_six": assert_true(c.mods.one_die_crit_needs_confirm)
		# next turn resets before choosing again
		var before: String = c.active_rule.id
		c.end_turn()
		if not c.is_over() and c.active_rule.id != "hand_minus_one" and before == "hand_minus_one":
			assert_eq(c.piles.hand.size(), 3, "hand size restored")
	assert_eq(seen.size(), 6, "all rule breaks occur")

func test_double_six_confirmation() -> void:
	var c := _boss_combat(2)
	c.mods.one_die_crit_needs_confirm = true
	# KAN-087: bosses fight alone, so add a plain Monster to roll at.
	var m := Monster.from_code("9C", cfg, [])
	c.lineup.append(m)
	var successes := 0
	for i in 200:
		c.attempts_left = 3
		c.select_target(m.id)
		c.roll(1)
		c.dice = [6]
		var ev := c.confirm()
		assert_eq(ev[0].type, "confirm_roll")
		if ev[1].success:
			successes += 1
			break
	assert_true(successes <= 1)

func test_boss_never_regenerated() -> void:
	var c := _boss_combat(1)
	var b := _boss(c)
	_hit_boss(c, [6])
	assert_false(c.caught.has(b), "boss not caught after one hit")

## KAN-041: under "6 rolled twice", odds and the preview count the confirmation roll.
func test_double_six_odds_and_preview() -> void:
	var c := _boss_combat(2)
	c.mods.one_die_crit_needs_confirm = true
	var joker := _boss(c)
	assert_near(c.odds(joker.id, 1), 1.0 / 36.0, 0.0001, "Joker: a 6, then another 6")
	assert_near(c.odds(joker.id, 2), CatchRules.success_probability(2, c.catch_context(joker)), 0.0001, "2 dice unaffected")
	c.select_target(joker.id)
	c.roll(1)
	c.dice = [6]
	var p := c.preview()
	assert_true(p.needs_confirm)
	assert_false(p.success, "not a sure catch")
	assert_near(p.chance, 1.0 / 6.0, 0.0001)
	assert_eq(Hints.pick(c).id, "confirm", "the tip explains the second 6")
	c.mods.one_die_crit_needs_confirm = false
	assert_true(c.preview().success, "without the rule a 6 is a Critical")
	assert_false(c.preview().has("needs_confirm"))

func test_double_six_exact_six_is_still_sure() -> void:
	var c := _boss_combat(2)
	c.mods.one_die_crit_needs_confirm = true
	var six := Monster.from_code("6D", cfg, [])
	c.lineup.append(six)
	c.intents[six.id] = 0
	# faces 1-5 miss, a 6 is exact (sure); so 1 die = 1/6
	assert_near(c.odds(six.id, 1), 1.0 / 6.0, 0.0001)
	var three := Monster.from_code("3D", cfg, [])
	c.lineup.append(three)
	# a 3 is exact (1/6), a 6 is a Critical that needs a second 6 (1/36)
	assert_near(c.odds(three.id, 1), 7.0 / 36.0, 0.0001)
	c.select_target(six.id)
	c.roll(1)
	c.dice = [6]
	assert_true(c.preview().success, "exact 6 succeeds whatever the second roll")

## KAN-087: a boss fights alone (1 on 1) and strikes back on every try at it, hit or miss.
func test_bosses_fight_alone() -> void:
	for act in 3:
		var c := _boss_combat(act, 4)
		assert_eq(c.lineup.size(), 1, "act %d: only the boss" % (act + 1))
		assert_true(c.lineup[0].is_boss)
		assert_true(c.encounter_deck.is_empty())

func test_boss_strikes_on_every_try() -> void:
	var c := _boss_combat(0, 5)
	var hp := c.player.health
	var strike := Bosses.strike(cfg, _boss(c).boss_id)
	assert_eq(strike, 4)
	var ev := _hit_boss(c, [1, 2])  # a miss
	assert_false(ev[0].success)
	assert_eq(c.player.health, hp - strike, "a miss costs 4")
	assert_true(ev.any(func(e): return e.type == "damage" and e.get("source") == "boss_strike"))
	ev = _hit_boss(c, [5, 5])  # a hit that does not end the fight
	assert_true(ev[0].success)
	assert_eq(c.player.health, hp - 2 * strike, "a hit costs 4 too")
	c.player.block = 3
	_hit_boss(c, [1, 2])
	assert_eq(c.player.health, hp - 3 * strike + 3, "Block soaks the strike")

func test_boss_strike_skipped_when_the_catch_wins() -> void:
	var c := _boss_combat(0, 6)
	_boss(c).catches_needed = 1
	var hp := c.player.health
	var ev := _hit_boss(c, [5, 5])
	assert_true(ev.any(func(e): return e.type == "victory"))
	assert_eq(c.player.health, hp, "the winning catch is not punished")

func test_boss_strike_can_end_the_run() -> void:
	var c := _boss_combat(2, 7)
	c.player.health = 3
	var ev := _hit_boss(c, [1, 2])
	assert_eq(c.phase, Combat.Phase.LOST)
	assert_true(ev.any(func(e): return e.type == "defeat"))

## KAN-107: strike_growth makes the strike climb each turn (escalating boss); 0 keeps it flat.
func test_strike_growth_per_turn() -> void:
	var c2 := cfg.duplicate_config()
	c2.set_value("bosses.list.2.strike", 4)
	c2.set_value("bosses.list.2.strike_growth", 2)
	assert_eq(Bosses.strike(c2, "joker", 1), 4)
	assert_eq(Bosses.strike(c2, "joker", 3), 8)
	c2.set_value("bosses.list.2.strike_growth", 0)
	assert_eq(Bosses.strike(c2, "joker", 5), 4, "no growth")
	c2.set_value("bosses.list.2.strike", 0)
	c2.set_value("bosses.list.2.strike_growth", 2)
	assert_eq(Bosses.strike(c2, "joker", 5), 0, "no strike, nothing to grow")

## KAN-107: a seal_set seals each listed kind (best card + a relic); with no relic, the fallback
## (two cards: the two highest).
func test_seal_set_card_and_relic_or_two_cards() -> void:
	var c2 := cfg.duplicate_config()
	c2.set_value("bosses.list.2.seal_set", ["card", "relic"])
	c2.set_value("bosses.list.2.seal_fallback", ["card", "card"])
	for relics in [["loaded_die"], []]:
		var run := Run.start(c2, 5)
		for id in relics:
			Relics.acquire(c2, run.player, id)
		run.act_index = 2
		run.current_node = run.map.rows[6][0]
		run.encounter_def = Bosses.encounter_def(c2, run.rng, 2)
		run._start_combat()
		var c := run.combat
		var kinds: Array = c.seals.map(func(s): return s.kind)
		var ranks: Array = run.player.deck.map(func(x): return x.rank)
		ranks.sort()
		if relics.is_empty():
			assert_eq(kinds, ["card", "card"], "no relic: two cards")
			assert_ne(c.seals[0].id, c.seals[1].id, "two different cards")
			assert_eq(c.piles.draw_pile.size(), run.player.deck.size() - 2)
		else:
			assert_eq(kinds, ["card", "relic"])
			assert_true(c.relic_sealed("loaded_die"))
			assert_eq(c.piles.draw_pile.size(), run.player.deck.size() - 1)
		assert_eq(c.seal, c.seals[0], "seal is the first (UI)")
