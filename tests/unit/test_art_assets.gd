extends TestCase
## Validates the generated art set described in docs/ART_ASSETS.md.

const SUITS := ["spades", "clubs", "hearts", "diamonds"]

func _size(path: String) -> Vector2i:
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	return Vector2i(-1, -1) if img == null else img.get_size()

func test_all_52_monster_cards() -> void:
	var n := 0
	for s in SUITS:
		for r in range(1, 14):
			var p := "res://Assets/Monsters/cards/monster-%s-%d.png" % [s, r]
			assert_eq(_size(p), Vector2i(96, 144), p)
			n += 1
	assert_eq(n, 52)

func test_bosses_overlays_traits() -> void:
	for b in ["king-of-beasts", "witch-queen", "joker"]:
		assert_eq(_size("res://Assets/Monsters/bosses/boss-%s.png" % b), Vector2i(96, 144), b)
	for o in ["armor-broken", "cursed", "elite"]:
		assert_eq(_size("res://Assets/Monsters/overlays/overlay-%s.png" % o), Vector2i(96, 144), o)
	for t in ["fierce", "armored", "regenerate", "treasure"]:
		assert_eq(_size("res://Assets/Monsters/traits/trait-%s.png" % t), Vector2i(16, 16), t)
