## §16.4 Collection screen (KAN-139): opening from the title, prices and earn-only cards, buying with
## a confirm, switching looks, gates, the card back, and the "+N banked" summary line.
extends TestCase

var cfg := GameConfig.default_config()

func _title():
	var game = load("res://scenes/main.tscn").instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	return game

func _profile(gold: int) -> Dictionary:
	var p := Meta.empty_profile()
	p.vault.gold = gold
	return p

func _open(gold: int):
	Profile.save_profile(_profile(gold))
	var game = _title()
	var b: Button = game.current.find_child("VaultButton", true, false)
	assert_eq(b.text, "Vault %d" % gold)
	b.pressed.emit()
	var panel: CollectionPanel = game.find_child("Collection", true, false)
	assert_true(panel != null, "Collection opens")
	return [game, panel]

func _text(panel: Node, name: String) -> String:
	return (panel.find_child(name, true, false) as Label).text

func test_grid_shows_prices_and_earn_only() -> void:
	var gp = _open(500)
	var panel: CollectionPanel = gp[1]
	assert_eq(panel.deck, "frostbite")
	assert_eq(_text(panel, "VaultGold"), "500 gold banked")
	assert_eq(_text(panel, "Price_7H"), str(Vault.price(cfg, "frostbite", "7H")))
	assert_eq(_text(panel, "Price_KS"), str(Vault.price(cfg, "frostbite", "KS")))
	assert_eq(_text(panel, "Price_AD"), "Achieve")
	assert_eq((panel.find_child("Card_7H", true, false) as TextureRect).texture, Art.vault_card("frostbite", Card.from_code("7H"), true))
	assert_true((panel.find_child("BackButton", true, false) as Button).disabled, "no back owned")
	gp[0].queue_free()

func test_buy_with_confirm_then_toggle_look() -> void:
	var gp = _open(500)
	var game = gp[0]
	var panel: CollectionPanel = gp[1]
	panel.click("7H")
	var yes: Button = null
	for b in panel.find_children("*", "Button", true, false):
		if (b as Button).text == "Buy":
			yes = b
	assert_true(yes != null, "confirm box")
	yes.pressed.emit()
	var p := Profile.load_profile()
	assert_eq(int(p.vault.gold), 500 - Vault.price(cfg, "frostbite", "7H"), "saved")
	assert_eq(Vault.look(p.vault, "7H"), "frostbite", "a new look is put in use")
	assert_eq(_text(panel, "Price_7H"), "in use")
	panel.click("7H")
	assert_eq(Vault.look(Profile.load_profile().vault, "7H"), "", "click again: base art")
	assert_eq(_text(panel, "Price_7H"), "owned")
	game.queue_free()

func test_cannot_buy_without_gold_or_when_locked() -> void:
	var gp = _open(10)
	var panel: CollectionPanel = gp[1]
	panel.click("7H")
	assert_eq(panel.find_children("*", "Button", true, false).filter(func(b): return b.text == "Buy").size(), 0, "no confirm")
	panel.show_deck("ember")
	assert_true(panel.gate_label.text.begins_with("Locked"), panel.gate_label.text)
	panel.buy("7H")
	assert_false(Vault.owns(Profile.load_profile().vault, "ember", "7H"))
	gp[0].queue_free()

func test_whole_deck_base_art_and_back() -> void:
	var p := _profile(0)
	for code in ["7H", "QS"]:
		Vault.grant(cfg, p.vault, "ember", code)
	Vault.grant(cfg, p.vault, "ember", "back")
	Profile.save_profile(p)
	var game = _title()
	game.current.find_child("VaultButton", true, false).pressed.emit()
	var panel: CollectionPanel = game.find_child("Collection", true, false)
	panel.show_deck("ember")
	(panel.find_child("UseDeck", true, false) as Button).pressed.emit()
	assert_eq(Vault.look(Profile.load_profile().vault, "QS"), "ember")
	(panel.find_child("UseBase", true, false) as Button).pressed.emit()
	assert_eq(Profile.load_profile().vault.equipped, {})
	var back: Button = panel.find_child("BackButton", true, false)
	assert_false(back.disabled)
	back.pressed.emit()
	assert_eq(str(Profile.load_profile().vault.back), "ember")
	assert_eq(back.text, "Card back: this deck")
	game.queue_free()

func test_summary_shows_banked_gold() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	game.autosave = true
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	game.run.player.gold = 123
	game.run.screen = "defeat"
	game.show_current()
	var texts: Array = game.current.trainer_box.find_children("*", "Label", true, false).map(func(l): return l.text)
	assert_true("\n".join(PackedStringArray(texts)).contains("Vault: +123 gold banked (123)"), str(texts))
	assert_eq(int(Profile.load_profile().vault.gold), 123)
	game.queue_free()
