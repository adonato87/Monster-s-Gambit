extends TestCase

var cfg := GameConfig.default_config()

func test_parse_codes() -> void:
	var c := Card.from_code("10H")
	assert_eq(c.rank, 10)
	assert_eq(c.suit, Card.Suit.HEARTS)
	assert_eq(Card.from_code("QD").rank, Card.Q)
	assert_eq(Card.from_code("as").rank, Card.A)
	assert_eq(Card.from_code("AS").suit, Card.Suit.SPADES)
	assert_eq(Card.from_code("JC").code(), "JC")
	assert_eq(Card.from_code("2S").label(), "2♠")

func test_numeric_values() -> void:
	var expected := {"2": 2, "5": 5, "9": 9, "10": 10, "J": 10, "Q": 10, "K": 10, "A": 11}
	for k in expected:
		assert_eq(Card.from_code(k + "S").value(cfg), expected[k], "value " + k)

func test_monster_points() -> void:
	for r in range(2, 11):
		assert_eq(Card.new(r).monster_points(cfg), 1, "points %d" % r)
	for r in [Card.J, Card.Q, Card.K]:
		assert_eq(Card.new(r).monster_points(cfg), 2)
	assert_eq(Card.new(Card.A).monster_points(cfg), 3)

func test_monster_damage() -> void:
	for r in range(2, 6):
		assert_eq(Card.new(r).base_damage(cfg), 1)
	for r in range(6, 10):
		assert_eq(Card.new(r).base_damage(cfg), 2)
	for r in [10, Card.J, Card.Q, Card.K]:
		assert_eq(Card.new(r).base_damage(cfg), 3)
	assert_eq(Card.new(Card.A).base_damage(cfg), 4)

func test_rank_up_chain_and_identity() -> void:
	var c := Card.from_code("10S")
	var id := c.uid
	assert_true(c.rank_up()); assert_eq(c.key(), "J")
	assert_true(c.rank_up()); assert_eq(c.key(), "Q")
	assert_true(c.rank_up()); assert_eq(c.key(), "K")
	assert_true(c.rank_up()); assert_eq(c.key(), "A")
	assert_false(c.rank_up(), "Ace cannot go higher")
	assert_eq(c.uid, id, "same card object identity")
	assert_true(c.upgraded)

func test_change_suit() -> void:
	var c := Card.from_code("4C")
	assert_false(c.change_suit(Card.Suit.CLUBS))
	assert_true(c.change_suit(Card.Suit.HEARTS))
	assert_eq(c.code(), "4H")
	assert_true(c.upgraded)

func test_unique_uids() -> void:
	assert_ne(Card.new(2).uid, Card.new(2).uid)
