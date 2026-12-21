extends TestCase
## §15 Trophy row (KAN-130): hand reading, payouts, and the row inside a fight.

var cfg := GameConfig.default_config()

func _cards(codes: Array) -> Array:
	return codes.map(func(c): return Card.from_code(c))

func _hand(codes: Array) -> String:
	return Trophies.best_hand(cfg, _cards(codes))

func _monsters(codes: Array, traits: Array = Monster.ALL_TRAITS) -> Array[Monster]:
	var out: Array[Monster] = []
	for c in codes:
		out.append(Monster.from_code(c, cfg, traits))
	return out

func _combat(codes: Array, lineup := 3, traits: Array = ["fierce"]) -> Combat:
	var p := PlayerState.new_run(cfg)
	var c := Combat.new(cfg, Rng.new(7), p, _monsters(codes, traits), lineup)
	c.trophy_enabled = true
	c.start()
	return c

## Catches `code` from the lineup with an exact two-dice total (never doubles).
func _catch(c: Combat, code: String) -> Array:
	var m: Monster = null
	for x in c.lineup:
		if x.card.code() == code:
			m = x
	assert(m != null, "not in lineup: " + code)
	var v := m.value(cfg)
	c.select_target(m.id)
	c.roll(2)
	c.dice = [1, v - 1] if v <= 7 else [v - 6, 6]
	return c.confirm()

func _paid(ev: Array) -> Dictionary:
	for e in ev:
		if e.type == "trophy_hand":
			return e
	return {}

# ---- reading hands ------------------------------------------------------------------------------

func test_each_hand_is_read() -> void:
	assert_eq(_hand(["5H", "6H", "7H"]), "straight_flush")
	assert_eq(_hand(["9S", "9C", "9D"]), "three_of_a_kind")
	assert_eq(_hand(["2D", "8D", "KD"]), "flush")
	assert_eq(_hand(["4C", "5D", "6S"]), "straight")
	assert_eq(_hand(["7S", "7H", "2C"]), "pair")
	assert_eq(_hand(["2S", "8H", "KC"]), "")

func test_order_of_catches_does_not_matter() -> void:
	assert_eq(_hand(["7H", "5H", "6H"]), "straight_flush")
	assert_eq(_hand(["6S", "4C", "5D"]), "straight")

func test_ace_is_high_or_low_but_never_wraps() -> void:
	assert_eq(_hand(["QS", "KD", "AC"]), "straight")
	assert_eq(_hand(["AS", "2D", "3C"]), "straight")
	assert_eq(_hand(["KS", "AD", "2C"]), "")
	assert_eq(_hand(["AH", "2H", "3H"]), "straight_flush")

func test_face_cards_are_their_own_ranks() -> void:
	assert_eq(_hand(["JS", "QD", "KC"]), "straight")
	assert_eq(_hand(["10S", "JD", "QC"]), "straight")
	assert_eq(_hand(["JS", "QD", "2C"]), "")  # J and Q are not a pair, though both count as 10 to catch

## Every 3-card set of a 52-card deck, counted by best hand, matches the known three-card poker
## totals: 48 / 52 / 1 096 / 720 / 3 744, and 16 440 with nothing.
func test_exhaustive_three_card_counts() -> void:
	var deck := []
	for s in 4:
		for r in range(Card.MIN_RANK, Card.MAX_RANK + 1):
			deck.append(_make(r, s))
	var n := {}
	for i in deck.size():
		for j in range(i + 1, deck.size()):
			for k in range(j + 1, deck.size()):
				var h := Trophies.best_hand(cfg, [deck[i], deck[j], deck[k]])
				n[h] = int(n.get(h, 0)) + 1
	assert_eq(int(n.get("straight_flush", 0)), 48)
	assert_eq(int(n.get("three_of_a_kind", 0)), 52)
	assert_eq(int(n.get("flush", 0)), 1096)
	assert_eq(int(n.get("straight", 0)), 720)
	assert_eq(int(n.get("pair", 0)), 3744)
	assert_eq(int(n.get("", 0)), 16440)

func _make(rank: int, suit: int) -> Card:
	var labels := {11: "J", 12: "Q", 13: "K", 14: "A"}
	return Card.from_code(str(labels.get(rank, rank)) + Card.SUIT_LETTERS[suit])

func test_straight_flush_pays_straight_and_flush_too() -> void:
	var p := Trophies.payout(cfg, "straight_flush")
	var own := Trophies.def(cfg, "straight_flush")
	assert_eq(p.relic, 1)
	for k in ["attempts", "block", "heal", "gold"]:
		var want := int(own.get(k, 0)) + int(Trophies.def(cfg, "straight").get(k, 0)) + int(Trophies.def(cfg, "flush").get(k, 0))
		assert_eq(p[k], want)

# ---- the row in a fight ------------------------------------------------------------------------------

func test_row_fills_then_pays_and_empties() -> void:
	var c := _combat(["7S", "7H", "2C", "9D", "10D"])
	_catch(c, "7S")
	assert_eq(c.trophy_row.size(), 1)
	_catch(c, "7H")
	assert_eq(c.trophy_row.size(), 2)
	var gold := c.player.gold
	var ev := _catch(c, "2C")
	assert_eq(_paid(ev).hand, "pair")
	assert_eq(c.player.gold, gold + int(Trophies.def(cfg, "pair").gold))
	assert_eq(c.trophy_row.size(), 0)
	assert_eq(c.trophy_hands, {"pair": 1})

func test_straight_gives_a_catch_attempt_now() -> void:
	var c := _combat(["4C", "5D", "6S", "9D", "10D"])
	_catch(c, "4C")
	_catch(c, "5D")
	var left := c.attempts_left
	_catch(c, "6S")
	assert_eq(c.attempts_left, left - 1 + 1)

func test_flush_pays_its_block_and_heal() -> void:
	var c := _combat(["2D", "8D", "9D", "5C", "6C"])
	_catch(c, "2D")
	_catch(c, "8D")
	c.end_turn()  # the row carries over between turns
	c.player.health = 10
	_catch(c, "9D")
	var flush := Trophies.def(cfg, "flush")
	assert_eq(c.player.block, int(flush.get("block", 0)))
	assert_eq(c.player.health, 10 + int(flush.get("heal", 0)))

func test_three_of_a_kind_raises_max_health() -> void:
	var c := _combat(["9S", "9C", "9D", "5C", "6C"])
	var mh := c.player.max_health
	_catch(c, "9S")
	_catch(c, "9C")
	c.end_turn()
	_catch(c, "9D")
	assert_eq(c.player.max_health, mh + 3)

func test_straight_flush_gives_a_relic() -> void:
	var c := _combat(["5H", "6H", "7H", "2C", "3C"], 3, ["fierce"])
	_catch(c, "5H")
	_catch(c, "6H")
	var before := c.player.relics.size()
	var ev := _catch(c, "7H")
	assert_eq(_paid(ev).hand, "straight_flush")
	assert_eq(c.player.relics.size(), before + 1)
	assert_eq(str(_paid(ev).paid.relic), c.player.relics[-1])
	var won := Relics.get_def(cfg, c.player.relics[-1])
	if not won.get("active", {}).is_empty():
		assert_true(c.relic_uses.has(c.player.relics[-1]), "a won active relic can be used this fight")

## The Straight Flush relic works at once: its mods and uses join the fight that won it.
func test_a_relic_can_join_a_fight_mid_way() -> void:
	var c := _combat(["5H", "6H", "7H"])
	c.player.relics.append("whetstone")
	Relics.apply_one(cfg, c, "whetstone")
	assert_eq(int(c.mods.nudge_amount), 2)
	c.player.relics.append("loaded_die")
	Relics.apply_one(cfg, c, "loaded_die")
	assert_eq(int(c.relic_uses.get("loaded_die", 0)), 1)

func test_a_win_still_pays_the_hand_first() -> void:
	var c := _combat(["7S", "7H", "7D"])
	_catch(c, "7S")
	_catch(c, "7H")
	var ev := _catch(c, "7D")
	var types := ev.map(func(e): return e.type)
	assert_true(types.find("trophy_hand") >= 0 and types.find("trophy_hand") < types.find("victory"))

func test_regenerate_takes_a_monster_out_of_the_row() -> void:
	var c := _combat(["3S", "5H", "6S", "8C"], 2, ["regenerate"])
	_catch(c, "3S")  # 5H (Regenerate) stays in the lineup
	assert_eq(c.trophy_row.size(), 1)
	c.end_turn()
	assert_eq(c.trophy_row.size(), 0)

func test_off_by_default_in_a_bare_combat() -> void:
	var p := PlayerState.new_run(cfg)
	var c := Combat.new(cfg, Rng.new(1), p, _monsters(["7S", "7H", "7D"]), 3)
	c.start()
	assert_false(c.trophy_enabled)

func test_no_row_in_act_one_warm_up_but_later_yes() -> void:
	var first := Encounter.make_combat(cfg, Rng.new(1), PlayerState.new_run(cfg), Encounter.fixed(cfg, "first_fight"))
	assert_false(first.trophy_enabled)
	var warm := Encounter.make_combat(cfg, Rng.new(1), PlayerState.new_run(cfg), Encounter.generate(cfg, Rng.new(2), 0, "normal", "", 1))
	assert_false(warm.trophy_enabled)
	var later := Encounter.make_combat(cfg, Rng.new(1), PlayerState.new_run(cfg), Encounter.generate(cfg, Rng.new(2), 0, "normal", "", 4))
	assert_true(later.trophy_enabled)

func test_bosses_never_enter_the_row() -> void:
	var p := PlayerState.new_run(cfg)
	var boss := Bosses.make_monster(cfg, str(cfg.get_value("bosses.by_act")[0]))
	var c := Combat.new(cfg, Rng.new(1), p, [boss] as Array[Monster], 3)
	c.trophy_enabled = true
	c.start()
	c._hit(boss, {})
	assert_eq(c.trophy_row.size(), 0)
