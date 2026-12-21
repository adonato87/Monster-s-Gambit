## §16 Card Vault (KAN-137): banking leftover gold, prices and earn-only items, deck gates, buying,
## achievement grants, choosing looks, and repairing a loaded profile.
extends TestCase

var cfg := GameConfig.default_config()

func _price(deck: String, tier: String) -> int:
	return int(cfg.get_value("vault.prices.%s.%s" % [deck, tier]))

func test_items_and_tiers() -> void:
	var items := Vault.all_items()
	assert_eq(items.size(), 53, "52 cards + back")
	assert_eq(Vault.tier("2H"), "number")
	assert_eq(Vault.tier("10S"), "number")
	assert_eq(Vault.tier("JD"), "face")
	assert_eq(Vault.tier("KC"), "face")
	assert_eq(Vault.tier("AS"), "ace")
	assert_eq(Vault.tier("back"), "back")
	assert_false(Vault.is_item("1H"))
	assert_false(Vault.is_item("7X"))

func test_prices_and_earn_only() -> void:
	assert_eq(Vault.price(cfg, "frostbite", "7H"), _price("frostbite", "number"))
	assert_eq(Vault.price(cfg, "spectral", "QS"), _price("spectral", "face"))
	assert_eq(Vault.price(cfg, "ember", "AD"), -1, "Aces are earn-only")
	assert_eq(Vault.price(cfg, "ember", "back"), -1, "backs are earn-only")
	var v := Vault.empty()
	v.gold = 99999
	assert_eq(Vault.buy(cfg, v, "frostbite", "AH"), "earn_only")
	assert_eq(Vault.buy(cfg, v, "nope", "7H"), "unknown")
	assert_eq(Vault.buy(cfg, v, "frostbite", "1H"), "unknown")

func test_bank_adds_leftover_gold() -> void:
	var v := Vault.empty()
	assert_eq(Vault.bank(cfg, v, 437), 437)
	assert_eq(Vault.bank(cfg, v, -5), 0, "never negative")
	assert_eq(v.gold, 437)
	assert_eq(v.banked_total, 437)

func test_challenge_bonus_banks_more() -> void:
	var bonus := float(cfg.get_value("vault.challenge_bonus"))
	assert_true(bonus > 0.0)
	var v := Vault.empty()
	assert_eq(Vault.bank(cfg, v, 400, 0), 400)
	assert_eq(Vault.bank(cfg, v, 400, 5), int(floor(400 * (1.0 + bonus * 5) + 0.0001)))
	var p := Meta.empty_profile()
	var s := {"result": "defeat", "caught_codes": [], "kept_codes": [], "family_best": {}, "bosses_beaten": [],
		"setup": {"challenge": 2, "starter": ""}, "gold_left": 100}
	assert_eq(Meta.record_run(cfg, p, s).banked, int(floor(100 * (1.0 + bonus * 2) + 0.0001)))

func test_buy_spends_gold_once() -> void:
	var v := Vault.empty()
	var p := _price("frostbite", "number")
	v.gold = p + 1
	assert_eq(Vault.buy(cfg, v, "frostbite", "7H"), "")
	assert_eq(v.gold, 1)
	assert_true(Vault.owns(v, "frostbite", "7H"))
	assert_eq(Vault.buy(cfg, v, "frostbite", "7H"), "owned")
	assert_eq(Vault.buy(cfg, v, "frostbite", "8H"), "gold")
	assert_eq(v.gold, 1, "a failed buy costs nothing")

func test_deck_gates() -> void:
	var v := Vault.empty()
	v.gold = 999999
	assert_true(Vault.is_open(cfg, v, "frostbite"))
	assert_false(Vault.is_open(cfg, v, "ember"))
	assert_eq(Vault.buy(cfg, v, "ember", "7H"), "locked")
	var need := int(cfg.get_value("vault.gates.ember.count"))
	var bought := 0
	for item in Vault.all_items():
		if bought == need:
			break
		if Vault.buy(cfg, v, "frostbite", item) == "":
			bought += 1
	assert_eq(Vault.owned_cards(v, "frostbite"), need)
	assert_true(Vault.is_open(cfg, v, "ember"))
	assert_false(Vault.is_open(cfg, v, "spectral"))
	assert_eq(Vault.buy(cfg, v, "ember", "7H"), "")

func test_backs_do_not_count_toward_gates() -> void:
	var v := Vault.empty()
	Vault.grant(cfg, v, "frostbite", "back")
	assert_eq(Vault.owned_cards(v, "frostbite"), 0)

func test_grant_is_free_and_ignores_gates() -> void:
	var v := Vault.empty()
	assert_true(Vault.grant(cfg, v, "spectral", "AS"))
	assert_false(Vault.grant(cfg, v, "spectral", "AS"), "already owned")
	assert_false(Vault.grant(cfg, v, "nope", "AS"))
	assert_eq(v.gold, 0)
	assert_true(Vault.owns(v, "spectral", "AS"))

func test_equip_looks_and_back() -> void:
	var v := Vault.empty()
	v.gold = 99999
	Vault.buy(cfg, v, "frostbite", "7H")
	Vault.buy(cfg, v, "frostbite", "QS")
	assert_false(Vault.equip(v, "8H", "frostbite"), "not owned")
	assert_true(Vault.equip(v, "7H", "frostbite"))
	assert_eq(Vault.look(v, "7H"), "frostbite")
	assert_eq(Vault.look(v, "8H"), "", "base art")
	assert_true(Vault.equip(v, "7H", ""))
	assert_eq(Vault.look(v, "7H"), "")
	assert_eq(Vault.equip_deck(v, "frostbite"), 2)
	assert_eq(Vault.look(v, "QS"), "frostbite")
	assert_false(Vault.set_back(v, "frostbite"), "back not owned")
	Vault.grant(cfg, v, "frostbite", "back")
	assert_true(Vault.set_back(v, "frostbite"))
	assert_false(Vault.equip(v, "back", "frostbite"), "backs use set_back")
	assert_true(Vault.set_back(v, ""))

func test_normalize_repairs_loaded_vault() -> void:
	var raw := {"gold": 120.0, "banked_total": -3, "owned": {"frostbite": ["7H", "7H", "bad"], "nope": ["7H"]},
		"equipped": {"7H": "frostbite", "8H": "frostbite"}, "back": "frostbite"}
	var v := Vault.normalize(cfg, raw)
	assert_eq(v.gold, 120)
	assert_eq(v.banked_total, 0)
	assert_eq(v.owned, {"frostbite": ["7H"]})
	assert_eq(v.equipped, {"7H": "frostbite"}, "unowned look dropped")
	assert_eq(v.back, "", "unowned back dropped")
	assert_eq(Vault.normalize(cfg, null), Vault.empty())

func test_profile_banks_on_record_run() -> void:
	var p := Meta.empty_profile()
	var s := {"result": "defeat", "encounters_completed": 3, "elites_defeated": 0, "bosses_defeated": 0,
		"evolutions": 0, "caught_codes": [], "kept_codes": [], "family_best": {}, "bosses_beaten": [],
		"setup": {"challenge": 0, "starter": ""}, "gold_left": 312}
	var rep := Meta.record_run(cfg, p, s)
	assert_eq(rep.banked, 312)
	assert_eq(rep.vault_gold, 312)
	rep = Meta.record_run(cfg, p, s)
	assert_eq(rep.vault_gold, 624)
	# An old profile without a vault loads with an empty one.
	var old := Meta.normalize({"trainer_xp": 5})
	assert_eq(old.vault, Vault.empty())
	# Round trip through JSON keeps it.
	var back := Meta.normalize(JSON.parse_string(JSON.stringify(p)))
	assert_eq(back.vault.gold, 624)

func test_run_summary_reports_leftover_gold() -> void:
	var r := Run.start(cfg, 7)
	r.player.gold = 55
	assert_eq(r.summary().gold_left, 55)
