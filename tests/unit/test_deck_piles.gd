extends TestCase

var cfg := GameConfig.default_config()

func _deck(codes: Array) -> Array[Card]:
	var out: Array[Card] = []
	for c in codes:
		out.append(Card.from_code(c))
	return out

func test_starting_deck() -> void:
	var d := DeckPiles.starting_deck(cfg)
	assert_eq(d.map(func(c): return c.code()), ["2S", "3H", "4C", "5D", "6S"])

func test_draw_hand_size() -> void:
	var rng := Rng.new(1)
	var p := DeckPiles.new(DeckPiles.starting_deck(cfg), rng)
	var drawn := p.draw(3, rng)
	assert_eq(drawn.size(), 3)
	assert_eq(p.hand.size(), 3)
	assert_eq(p.draw_pile.size(), 2)
	assert_eq(p.total_count(), 5)

func test_reshuffle_when_draw_empty() -> void:
	var rng := Rng.new(2)
	var p := DeckPiles.new(DeckPiles.starting_deck(cfg), rng)
	p.draw(3, rng)
	p.discard_hand()
	assert_eq(p.discard_pile.size(), 3)
	p.draw(3, rng)  # 2 from draw pile, then reshuffle 3 discards, draw 1
	assert_eq(p.hand.size(), 3)
	assert_eq(p.reshuffles, 1)
	assert_eq(p.total_count(), 5)
	assert_eq(p.discard_pile.size(), 0)

func test_no_duplicates_across_piles() -> void:
	var rng := Rng.new(3)
	var p := DeckPiles.new(DeckPiles.starting_deck(cfg), rng)
	for turn in 20:
		p.draw(3, rng)
		p.discard_hand()
		var uids := {}
		for c in p.all_cards():
			assert_false(uids.has(c.uid), "duplicate card")
			uids[c.uid] = true
		assert_eq(uids.size(), 5)

func test_draw_more_than_deck() -> void:
	var rng := Rng.new(4)
	var p := DeckPiles.new(_deck(["2S", "3S"]), rng)
	assert_eq(p.draw(3, rng).size(), 2, "only two cards exist")

func test_discard_from_hand() -> void:
	var rng := Rng.new(5)
	var p := DeckPiles.new(_deck(["2S", "3S", "4S"]), rng)
	p.draw(3, rng)
	var c := p.hand[0]
	assert_true(p.discard_from_hand(c))
	assert_false(p.discard_from_hand(c))
	assert_eq(p.find_in_hand(c.uid), null)
	assert_eq(p.discard_pile, [c])

func test_deterministic_order() -> void:
	var a := DeckPiles.new(_deck(["2S", "3S", "4S", "5S", "6S"]), Rng.new(9))
	var b := DeckPiles.new(_deck(["2S", "3S", "4S", "5S", "6S"]), Rng.new(9))
	assert_eq(a.draw_pile.map(func(c): return c.code()), b.draw_pile.map(func(c): return c.code()))
