extends TestCase

var cfg := GameConfig.default_config()

func _p(gold := 500) -> PlayerState:
	var p := PlayerState.new_run(cfg)
	p.gold = gold
	return p

func test_upgrade_rank_and_suit() -> void:
	var c := Card.from_code("10S")
	assert_eq(Services.upgrade(c, "rank"), "")
	assert_eq(c.code(), "JS")
	assert_eq(Services.upgrade(c, "suit", Card.Suit.HEARTS), "")
	assert_eq(c.code(), "JH")
	assert_ne(Services.upgrade(Card.from_code("AS"), "rank"), "")
	assert_ne(Services.upgrade(c, "suit", Card.Suit.HEARTS), "")

func test_shop_stock_and_prices() -> void:
	var p := _p()
	var s := Services.make_shop(cfg, Rng.new(1), p, 0)
	assert_eq(s.cards.size(), 3)
	assert_eq(s.relics.size(), 2)
	for c in s.cards:
		assert_true(c.price >= 20 and c.price <= 50)
	for r in s.relics:
		assert_true(r.price >= 75 and r.price <= 150)

func test_buy_card_and_relic() -> void:
	var p := _p(200)
	var s := Services.make_shop(cfg, Rng.new(2), p, 0)
	var price: int = s.cards[0].price
	assert_eq(Services.buy_card(s, p, 0), "")
	assert_eq(p.gold, 200 - price)
	assert_eq(p.deck.size(), 6)
	assert_ne(Services.buy_card(s, p, 0), "", "sold out")
	var rp: int = s.relics[0].price
	var before := p.gold
	if before >= rp:
		assert_eq(Services.buy_relic(cfg, s, p, 0), "")
		assert_true(p.has_relic(s.relics[0].id))

func test_not_enough_gold_changes_nothing() -> void:
	var p := _p(5)
	var s := Services.make_shop(cfg, Rng.new(3), p, 0)
	assert_eq(Services.buy_card(s, p, 0), "not enough gold")
	assert_eq(p.gold, 5)
	assert_eq(p.deck.size(), 5)
	assert_false(s.cards[0].sold)

func test_heal() -> void:
	var p := _p(100)
	assert_ne(Services.buy_heal(cfg, p), "", "full health")
	p.health = 15
	assert_eq(Services.buy_heal(cfg, p), "")
	assert_eq(p.health, 25)
	assert_eq(p.gold, 75)

func test_removal_price_increases() -> void:
	var p := _p(500)
	assert_eq(Services.remove_price(cfg, p), 50)
	assert_eq(Services.buy_removal(cfg, p, p.deck[0].uid), "")
	assert_eq(p.gold, 450)
	assert_eq(Services.remove_price(cfg, p), 75)
	assert_eq(Services.buy_removal(cfg, p, p.deck[0].uid), "")
	assert_eq(p.gold, 375)
	assert_eq(p.deck.size(), 3)

func test_cannot_remove_last_card() -> void:
	var p := _p(500)
	p.deck = [Card.from_code("2S")]
	assert_ne(Services.buy_removal(cfg, p, p.deck[0].uid), "")

func test_shop_upgrade_keeps_identity() -> void:
	var p := _p(100)
	var c: Card = p.deck[0]
	assert_eq(Services.buy_upgrade(cfg, p, c.uid, "rank"), "")
	assert_eq(p.gold, 60)
	assert_true(p.deck[0] == c and c.upgraded)

func test_rest() -> void:
	var p := _p()
	p.health = 10
	var amount := int(p.max_health * 0.3)
	assert_eq(Services.rest_heal_amount(cfg, p), amount, "30% of max health")
	assert_eq(Services.rest_heal(cfg, p), amount)
	assert_eq(p.health, 10 + amount)
	assert_eq(Services.rest_upgrade(p, p.deck[1].uid, "rank"), "")

func test_treasure_kinds() -> void:
	var kinds := {}
	for s in 60:
		var p := _p(0)
		var r := Services.open_treasure(cfg, Rng.new(s), p)
		kinds[r.kind] = true
		match r.kind:
			"gold": assert_true(r.gold >= 30 and r.gold <= 60 and p.gold == r.gold)
			"relic": assert_true(p.has_relic(r.relic))
			"rare_card": assert_eq(p.deck.size(), 6)
	assert_eq(kinds.size(), 3)
