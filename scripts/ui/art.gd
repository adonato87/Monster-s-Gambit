## Texture lookup for cards, monsters, dice and icons (falls back to plain cards, see ART_ASSETS.md).
class_name Art
extends RefCounted

const SUIT_FILE := ["spades", "clubs", "hearts", "diamonds"]
const DICE_COLOR := "white"
const DICE_MOD_COLOR := "yellow"
const DICE_CRIT_COLOR := "lime"

static var _cache := {}
## §16.4: the Card Vault looks in use: card code -> deck, and the card back's deck ("" = base).
## Set from the profile at start-up and when the Collection screen changes something.
static var looks := {}
static var back_deck := ""

static func use_vault(vault: Dictionary) -> void:
	looks = (vault.get("equipped", {}) as Dictionary).duplicate()
	back_deck = str(vault.get("back", ""))

static func tex(path: String) -> Texture2D:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]

static func _rank_num(card: Card) -> int:
	return 1 if card.is_ace() else card.rank

static func card(c: Card) -> Texture2D:
	var d := str(looks.get(c.code(), ""))
	if d != "":
		var v := vault_card(d, c)
		if v:
			return v
	return tex("res://Assets/Playing Cards/card-%s-%d.png" % [SUIT_FILE[c.suit], _rank_num(c)])

static func monster(m: Monster) -> Texture2D:
	if m.boss_id != "":
		var b := tex("res://Assets/Monsters/bosses/boss-%s.png" % m.boss_id.replace("_", "-"))
		if b:
			return b
	return monster_card(m.card)

## Monster art for a plain card (companions, §13), falling back to the playing card.
static func monster_card(c: Card) -> Texture2D:
	var d := str(looks.get(c.code(), ""))
	if d != "":
		var v := vault_card(d, c, true)
		if v:
			return v
	var t := tex("res://Assets/Monsters/cards/monster-%s-%d.png" % [SUIT_FILE[c.suit], _rank_num(c)])
	return t if t else card(c)

## §16 Card Vault art for one deck: the card face, or its Monster card with monster = true.
static func vault_card(deck: String, c: Card, monster := false) -> Texture2D:
	return tex("res://Assets/Vault/%s/%s-%s-%d.png" % [deck, "monster" if monster else "card", SUIT_FILE[c.suit], _rank_num(c)])

static func vault_back(deck: String) -> Texture2D:
	return tex("res://Assets/Vault/%s/card-back.png" % deck)

static func die(value: int, color := DICE_COLOR) -> Texture2D:
	return tex("res://Assets/dice/faces_128px/%s_%d.png" % [color, clampi(value, 1, 6)])

## KAN-102: Lucky Coin sprites: "heads", "tails" or "edge".
static func coin(face: String) -> Texture2D:
	return tex("res://Assets/coin/coin_%s.png" % face)

static func trait_icon(t: String) -> Texture2D:
	return tex("res://Assets/Monsters/traits/trait-%s.png" % t)

static func overlay(name: String) -> Texture2D:
	return tex("res://Assets/Monsters/overlays/overlay-%s.png" % name)

static func card_back() -> Texture2D:
	if back_deck != "":
		var v := vault_back(back_deck)
		if v:
			return v
	return tex("res://Assets/Playing Cards/card-back2.png")
