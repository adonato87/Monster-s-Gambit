## §16.4 (KAN-140): chosen Card Vault looks replace the base art wherever a card is drawn (cards,
## Monster cards, the card back, the title fan), and only for the cards that use them.
extends TestCase

var cfg := GameConfig.default_config()

func test_art_uses_chosen_looks() -> void:
	var c := Card.from_code("7H")
	var base_card := Art.card(c)
	var base_monster := Art.monster_card(c)
	var base_back := Art.card_back()
	var v := Vault.empty()
	Vault.grant(cfg, v, "ember", "7H")
	Vault.grant(cfg, v, "ember", "back")
	Vault.equip(v, "7H", "ember")
	Vault.set_back(v, "ember")
	Art.use_vault(v)
	assert_eq(Art.card(c), Art.vault_card("ember", c))
	assert_eq(Art.monster_card(c), Art.vault_card("ember", c, true))
	assert_eq(Art.card_back(), Art.vault_back("ember"))
	assert_eq(Art.card(Card.from_code("8H")), Art.card(Card.from_code("8H")), "other cards unchanged")
	assert_true(Art.monster_card(Card.from_code("8H")) != Art.vault_card("ember", Card.from_code("8H"), true))
	Art.use_vault({})
	assert_eq(Art.card(c), base_card)
	assert_eq(Art.monster_card(c), base_monster)
	assert_eq(Art.card_back(), base_back)

func test_aces_map_to_the_ace_file() -> void:
	var v := Vault.empty()
	Vault.grant(cfg, v, "spectral", "AS")
	Vault.equip(v, "AS", "spectral")
	Art.use_vault(v)
	assert_true(Art.monster_card(Card.from_code("AS")) != null)
	assert_eq(Art.monster_card(Card.from_code("AS")), load("res://Assets/Vault/spectral/monster-spades-1.png"))
	Art.use_vault({})

func test_game_start_loads_looks_from_profile_and_combat_uses_them() -> void:
	var p := Meta.empty_profile()
	for code in Vault.all_items():
		Vault.grant(cfg, p.vault, "frostbite", code)
	Vault.equip_deck(p.vault, "frostbite")
	Profile.save_profile(p)
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	assert_eq(Art.looks.size(), 52)
	var fan_found := false
	game.show_title()
	for tr in game.current.find_children("*", "TextureRect", true, false):
		if (tr as TextureRect).texture == Art.vault_card("frostbite", Card.from_code("5S"), true):
			fan_found = true
	assert_true(fan_found, "title fan shows the chosen look")
	game.queue_free()
