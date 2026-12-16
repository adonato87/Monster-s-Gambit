extends TestCase

var cfg := GameConfig.default_config()
var rng := Rng.new(1)

func _ok(code: String, play: Dictionary, dice := [3, 4]) -> bool:
	return CardPlay.validate(Card.from_code(code), play, dice, cfg) == ""

func test_fix_ranks_2_to_6_only() -> void:
	for r in ["2", "3", "4", "5", "6"]:
		assert_true(_ok(r + "C", {"type": "fix", "die": 0}), "fix " + r)
	for r in ["7", "8", "9", "10", "J", "Q", "K"]:
		assert_false(_ok(r + "C", {"type": "fix", "die": 0}), "no fix " + r)

func test_fix_sets_die() -> void:
	var c := Card.from_code("5H")
	assert_eq(CardPlay.apply_dice(c, {"type": "fix", "die": 1}, [2, 2], rng), [2, 5])

func test_ace_wild_fix() -> void:
	var a := Card.from_code("AD")
	assert_false(_ok("AD", {"type": "fix", "die": 0}), "Ace needs a face")
	assert_false(_ok("AD", {"type": "fix", "die": 0, "face": 7}))
	assert_true(_ok("AD", {"type": "fix", "die": 0, "face": 1}))
	assert_eq(CardPlay.apply_dice(a, {"type": "fix", "die": 0, "face": 6}, [1], rng), [6])

func test_fix_needs_roll_and_valid_die() -> void:
	assert_false(_ok("3S", {"type": "fix", "die": 0}, []))
	assert_false(_ok("3S", {"type": "fix", "die": 1}, [4]))

func test_sharpen_reroll_spades_only() -> void:
	assert_true(_ok("2S", {"type": "reroll", "die": 0}))
	assert_false(_ok("2H", {"type": "reroll", "die": 0}))
	var out := CardPlay.apply_dice(Card.from_code("2S"), {"type": "reroll", "die": 0}, [3, 4], Rng.new(5))
	assert_eq(out[1], 4, "other die untouched")
	assert_true(out[0] >= 1 and out[0] <= 6)

func test_nudge_rank_7_plus() -> void:
	assert_false(_ok("6S", {"type": "nudge", "die": 0, "delta": 1}))
	assert_true(_ok("7S", {"type": "nudge", "die": 0, "delta": 1}))
	assert_true(_ok("KS", {"type": "nudge", "die": 0, "delta": -1}))
	assert_false(_ok("7S", {"type": "nudge", "die": 0, "delta": 2}), "default ±1")
	assert_false(_ok("7H", {"type": "nudge", "die": 0, "delta": 1}), "spades only")

func test_nudge_clamped() -> void:
	assert_false(_ok("8S", {"type": "nudge", "die": 0, "delta": 1}, [6]), "6 cannot go up")
	assert_false(_ok("8S", {"type": "nudge", "die": 0, "delta": -1}, [1]))
	assert_eq(CardPlay.apply_dice(Card.from_code("8S"), {"type": "nudge", "die": 0, "delta": -1}, [4], rng), [3])

func test_whetstone_nudge_two() -> void:
	var c := Card.from_code("9S")
	assert_eq(CardPlay.validate(c, {"type": "nudge", "die": 0, "delta": 2}, [3], cfg, 2), "")
	assert_eq(CardPlay.apply_dice(c, {"type": "nudge", "die": 0, "delta": 2}, [5], rng), [6], "clamped to 6")

func test_power_amounts() -> void:
	assert_eq(CardPlay.guard_amount(Card.from_code("5C"), cfg), 2)
	assert_eq(CardPlay.guard_amount(Card.from_code("KC"), cfg), 5, "face = 10")
	assert_eq(CardPlay.guard_amount(Card.from_code("AC"), cfg), 5, "ace = 11 -> 5")
	assert_eq(CardPlay.mend_amount(Card.from_code("3H"), cfg), 1)
	assert_eq(CardPlay.mend_amount(Card.from_code("8H"), cfg), 3)
	assert_eq(CardPlay.mend_amount(Card.from_code("AH"), cfg), 3)
	assert_eq(CardPlay.loot_amount(Card.from_code("5D"), cfg), 5)
	assert_eq(CardPlay.loot_amount(Card.from_code("QD"), cfg), 10)

func test_power_matches_suit_and_needs_no_dice() -> void:
	assert_true(_ok("4C", {"type": "guard"}, []))
	assert_true(_ok("4H", {"type": "mend"}, []))
	assert_true(_ok("4D", {"type": "loot"}, []))
	assert_false(_ok("4D", {"type": "guard"}, []))

func test_cursed_card_unplayable() -> void:
	var c := Card.from_code("4C")
	c.cursed = true
	assert_ne(CardPlay.validate(c, {"type": "guard"}, [], cfg), "")

func test_legal_plays() -> void:
	var plays := CardPlay.legal_plays(Card.from_code("3S"), [2, 5], cfg)
	var types := plays.map(func(p): return p.type)
	assert_eq(types.count("fix"), 2)
	assert_eq(types.count("reroll"), 2)
	assert_eq(types.count("nudge"), 0)
	assert_eq(types.count("sharpen"), 0, "sharpen is expressed as reroll/nudge")
	assert_eq(CardPlay.legal_plays(Card.from_code("3H"), [], cfg), [{"type": "mend"}])

## KAN-085: a 2-6 card may shift a die up or down by its rank; the die must stay 1-6.
func test_shift_both_ways() -> void:
	var c := Card.from_code("3C")
	assert_eq(CardPlay.apply_dice(c, {"type": "shift", "die": 0, "delta": 3}, [2, 4], rng), [5, 4])
	assert_eq(CardPlay.apply_dice(c, {"type": "shift", "die": 1, "delta": -3}, [2, 4], rng), [2, 1])
	assert_true(_ok("3C", {"type": "shift", "die": 0, "delta": 3}, [3, 4]), "3 + 3 = 6")
	assert_false(_ok("3C", {"type": "shift", "die": 1, "delta": 3}, [3, 4]), "4 + 3 = 7 is off the die")
	assert_false(_ok("3C", {"type": "shift", "die": 0, "delta": -3}, [3, 4]), "3 - 3 = 0 is off the die")
	assert_false(_ok("3C", {"type": "shift", "die": 0, "delta": 2}, [3, 4]), "only by the card's own rank")
	assert_false(_ok("7C", {"type": "shift", "die": 0, "delta": 7}, [3, 4]), "7+ cannot shift")
	assert_false(_ok("AC", {"type": "shift", "die": 0, "delta": 1}, [3, 4]), "Aces Fix any face instead")
	assert_false(_ok("3C", {"type": "shift", "die": 0, "delta": 3}, []), "needs a roll")

func test_shift_can_be_switched_off() -> void:
	var off := cfg.duplicate_config()
	off.set_value("balance.card_play.shift_enabled", false)
	assert_false(CardPlay.validate(Card.from_code("3C"), {"type": "shift", "die": 0, "delta": 3}, [2, 4], off) == "")
	assert_false(CardPlay.legal_plays(Card.from_code("3C"), [2, 4], off).any(func(p): return p.type == "shift"))

func test_shift_in_legal_plays() -> void:
	var plays := CardPlay.legal_plays(Card.from_code("2D"), [1, 6], cfg)
	assert_true(plays.has({"type": "shift", "die": 0, "delta": 2}), "1 → 3")
	assert_true(plays.has({"type": "shift", "die": 1, "delta": -2}), "6 → 4")
	assert_false(plays.has({"type": "shift", "die": 0, "delta": -2}), "1 → -1")
	assert_false(plays.has({"type": "shift", "die": 1, "delta": 2}), "6 → 8")
