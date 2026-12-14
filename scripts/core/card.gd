## A playing card (§2.1). Ranks are stored as ints: 2–10, J=11, Q=12, K=13, A=14.
## The same class is used for player-deck cards and Monster cards; Monster-specific state lives in
## Monster (KAN-008). Cards keep their identity (uid) through upgrades (§6.6).
class_name Card
extends RefCounted

enum Suit { SPADES, CLUBS, HEARTS, DIAMONDS }

const J := 11
const Q := 12
const K := 13
const A := 14
const MIN_RANK := 2
const MAX_RANK := 14

const SUIT_LETTERS := ["S", "C", "H", "D"]
const SUIT_SYMBOLS := ["♠", "♣", "♥", "♦"]
const SUIT_NAMES := ["spades", "clubs", "hearts", "diamonds"]

static var _next_uid := 1

var uid: int
var rank: int
var suit: int
var upgraded := false
## Set while a Witch Queen curse applies (§9.3). Cleared at encounter end.
var cursed := false

func _init(rank_in: int = 2, suit_in: int = Suit.SPADES) -> void:
	assert(rank_in >= MIN_RANK and rank_in <= MAX_RANK, "invalid rank %d" % rank_in)
	rank = rank_in
	suit = suit_in
	uid = _next_uid
	_next_uid += 1

## Parses codes like "2S", "10H", "QD", "AC".
static func from_code(code: String) -> Card:
	code = code.strip_edges().to_upper()
	var suit_letter := code.right(1)
	var s := SUIT_LETTERS.find(suit_letter)
	assert(s >= 0, "bad suit in card code " + code)
	return Card.new(rank_from_key(code.left(code.length() - 1)), s)

static func rank_from_key(key: String) -> int:
	match key:
		"J": return J
		"Q": return Q
		"K": return K
		"A": return A
	assert(key.is_valid_int(), "bad rank key " + key)
	return int(key)

## Rank as used in data files: "2".."10", "J", "Q", "K", "A".
static func rank_key(r: int) -> String:
	match r:
		J: return "J"
		Q: return "Q"
		K: return "K"
		A: return "A"
	return str(r)

func key() -> String:
	return rank_key(rank)

func code() -> String:
	return key() + SUIT_LETTERS[suit]

func label() -> String:
	return key() + SUIT_SYMBOLS[suit]

func is_face() -> bool:
	return rank >= J and rank <= K

func is_ace() -> bool:
	return rank == A

## Numeric value (§2.2): face value, J/Q/K = 10, A = 11.
func value(cfg: GameConfig) -> int:
	return int(cfg.balance("cards.numeric_value." + key()))

func monster_points(cfg: GameConfig) -> int:
	return int(cfg.balance("cards.monster_points." + key()))

## Base Monster damage before traits (§2.2).
func base_damage(cfg: GameConfig) -> int:
	return int(cfg.balance("cards.monster_damage." + key()))

## Upgrade: +1 rank (§6.6). 10 → J → Q → K → A allowed; an Ace cannot go higher.
func can_rank_up() -> bool:
	return rank < A

func rank_up() -> bool:
	if not can_rank_up():
		return false
	rank += 1
	upgraded = true
	return true

## Upgrade: change suit (§6.6).
func change_suit(new_suit: int) -> bool:
	if new_suit == suit:
		return false
	suit = new_suit
	upgraded = true
	return true

func copy_new() -> Card:
	var c := Card.new(rank, suit)
	c.upgraded = upgraded
	return c

func to_dict() -> Dictionary:
	return {"uid": uid, "code": code(), "upgraded": upgraded, "cursed": cursed}

func _to_string() -> String:
	return label() + ("+" if upgraded else "")
