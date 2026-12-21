## §16.2 (KAN-134–136): every built Vault deck has all 52 card faces, all 52 Monster cards and a
## back, each the same size as the base art, so a chosen look can never show a missing texture.
extends TestCase

## Decks whose art is in Assets/Vault/<deck>/. Grows as KAN-134..136 land.
const BUILT := ["frostbite", "ember", "spectral"]
const SUITS := ["hearts", "diamonds", "clubs", "spades"]

func test_built_decks_are_complete() -> void:
	var cfg := GameConfig.default_config()
	for deck in BUILT:
		assert_true(deck in Vault.deck_ids(cfg), deck + " is a Vault deck")
		var dir := "res://Assets/Vault/%s/" % deck
		for s in SUITS:
			for r in range(1, 14):
				for kind in ["card", "monster"]:
					var path := "%s%s-%s-%d.png" % [dir, kind, s, r]
					assert_true(ResourceLoader.exists(path), path)
					if ResourceLoader.exists(path):
						var t: Texture2D = load(path)
						assert_eq(t.get_size(), Vector2(96, 144), path)
		assert_true(ResourceLoader.exists(dir + "card-back.png"), deck + " back")
