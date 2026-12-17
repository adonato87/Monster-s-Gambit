extends TestCase

var cfg := GameConfig.default_config()

func _ctx_for(code: String) -> CatchRules.CatchContext:
	var c := Card.from_code(code)
	return CatchRules.context(cfg, c.value(cfg), c.is_ace())

func test_exact_one_die() -> void:
	assert_true(CatchRules.evaluate([4], _ctx_for("4S")).success)
	assert_true(CatchRules.evaluate([4], _ctx_for("4S")).exact)
	assert_false(CatchRules.evaluate([3], _ctx_for("4S")).success)

func test_exact_two_dice() -> void:
	assert_true(CatchRules.evaluate([3, 5], _ctx_for("8H")).exact)
	assert_true(CatchRules.evaluate([4, 6], _ctx_for("KC")).exact, "face cards = 10")
	assert_false(CatchRules.evaluate([3, 4], _ctx_for("8H")).success)

func test_critical_one_die_six() -> void:
	var r := CatchRules.evaluate([6], _ctx_for("9D"))
	assert_true(r.success)
	assert_true(r.critical)
	assert_false(r.exact)

func test_critical_doubles() -> void:
	var r := CatchRules.evaluate([2, 2], _ctx_for("9D"))
	assert_true(r.critical and r.success)

func test_ace_only_by_critical() -> void:
	var ace := _ctx_for("AS")
	assert_false(CatchRules.evaluate([5, 6], ace).success, "exact 11 does not count")
	assert_true(CatchRules.evaluate([6], ace).success)
	assert_true(CatchRules.evaluate([3, 3], ace).success)
	assert_false(CatchRules.evaluate([5], ace).success)

func test_lucky_coin_and_rule_breaks() -> void:
	var c := _ctx_for("9D")
	c.coin_flip_faces = [5]  # KAN-102: a 5 is only a coin flip, never a Critical by itself
	var r := CatchRules.evaluate([5], c)
	assert_true(r.coin_flip)
	assert_false(r.success)
	assert_false(CatchRules.evaluate([6], c).coin_flip, "a 6 is a Critical already")
	assert_false(CatchRules.evaluate([5, 5], c).coin_flip, "one die only")
	var five := _ctx_for("5D")
	five.coin_flip_faces = [5]
	assert_true(CatchRules.evaluate([5], five).success, "an exact 5 catches without the coin")
	c.doubles_critical = false
	assert_false(CatchRules.evaluate([3, 3], c).success)
	var g := _ctx_for("8S")
	g.exact_tolerance = 1
	assert_true(CatchRules.evaluate([3, 4], g).success)
	assert_true(CatchRules.evaluate([4, 5], g).success)
	assert_false(CatchRules.evaluate([1, 5], g).success)

## §3.2 reference odds, verified by exhaustive enumeration (exact fractions out of 36).
func test_reference_odds_enumeration() -> void:
	var table := {
		"2S": [12, 6], "3S": [12, 8], "5S": [12, 10], "6S": [6, 10], "7S": [6, 12],
		"8S": [6, 10], "10S": [6, 8], "JS": [6, 8], "QS": [6, 8], "KS": [6, 8], "AS": [6, 6],
	}
	for code in table:
		var ctx := _ctx_for(code)
		assert_near(CatchRules.success_probability(1, ctx), table[code][0] / 36.0, 1e-9, code + " 1 die")
		assert_near(CatchRules.success_probability(2, ctx), table[code][1] / 36.0, 1e-9, code + " 2 dice")

## Every rounded percentage in the §3.2 table (corrected in KAN-027, see A-25).
func test_reference_odds_match_spec_percentages() -> void:
	var spec := {"2S": [33, 17], "3S": [33, 22], "5S": [33, 28], "6S": [17, 28], "7S": [17, 33], "8S": [17, 28], "10S": [17, 22], "KS": [17, 22], "AS": [17, 17]}
	for code in spec:
		var ctx := _ctx_for(code)
		assert_eq(roundi(CatchRules.success_probability(1, ctx) * 100), spec[code][0], code)
		assert_eq(roundi(CatchRules.success_probability(2, ctx) * 100), spec[code][1], code)

func test_roll_is_seeded() -> void:
	assert_eq(CatchRules.roll(Rng.new(1), 2), CatchRules.roll(Rng.new(1), 2))
	assert_eq(CatchRules.roll(Rng.new(1), 1).size(), 1)
