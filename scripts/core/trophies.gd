## §15 Trophy row (KAN-130): reading three caught Monsters as a poker hand, and what each hand pays.
## Pure rules; Combat keeps the row and calls best_hand / payout. Numbers come from data/trophies.json.
class_name Trophies
extends RefCounted

static func enabled(cfg: GameConfig) -> bool:
	return bool(cfg.get_value("trophies.enabled", false))

static func row_size(cfg: GameConfig) -> int:
	return int(cfg.get_value("trophies.row_size", 3))

## Hand ids, best first.
static func order(cfg: GameConfig) -> Array:
	return cfg.get_value("trophies.order", [])

static func def(cfg: GameConfig, hand: String) -> Dictionary:
	return cfg.get_value("trophies.hands", {}).get(hand, {})

static func hand_name(cfg: GameConfig, hand: String) -> String:
	return str(def(cfg, hand).get("name", hand.capitalize()))

## Whether a set of cards matches one hand. Every rank is its own (J, Q, K differ); a straight is
## row_size ranks in a row, the Ace high (Q-K-A) or low (A-2-3).
static func matches(hand: String, cards: Array) -> bool:
	match hand:
		"straight_flush":
			return is_straight(cards) and is_flush(cards)
		"three_of_a_kind":
			return _most_of_a_rank(cards) >= 3
		"flush":
			return is_flush(cards)
		"straight":
			return is_straight(cards)
		"pair":
			return _most_of_a_rank(cards) >= 2
	return false

static func is_flush(cards: Array) -> bool:
	if cards.size() < 2:
		return false
	for c in cards:
		if c.suit != cards[0].suit:
			return false
	return true

static func is_straight(cards: Array) -> bool:
	if cards.size() < 2:
		return false
	var ranks := []
	for c in cards:
		ranks.append(int(c.rank))
	ranks.sort()
	if _in_a_row(ranks):
		return true
	if ranks.has(Card.A):  # the Ace low: A-2-3
		var low := ranks.map(func(r): return 1 if r == Card.A else r)
		low.sort()
		return _in_a_row(low)
	return false

static func _in_a_row(sorted_ranks: Array) -> bool:
	for i in range(1, sorted_ranks.size()):
		if int(sorted_ranks[i]) != int(sorted_ranks[i - 1]) + 1:
			return false
	return true

static func _most_of_a_rank(cards: Array) -> int:
	var n := {}
	var best := 0
	for c in cards:
		n[c.rank] = int(n.get(c.rank, 0)) + 1
		best = maxi(best, n[c.rank])
	return best

## The best hand the cards make (the first match in `order`), or "" for none.
static func best_hand(cfg: GameConfig, cards: Array) -> String:
	for h in order(cfg):
		if matches(h, cards):
			return h
	return ""

## A hand's payout with `also` folded in: {gold, block, heal, max_health, attempts, relic, fallback_gold}.
static func payout(cfg: GameConfig, hand: String) -> Dictionary:
	var out := {"gold": 0, "block": 0, "heal": 0, "max_health": 0, "attempts": 0, "relic": 0, "fallback_gold": 0}
	var parts := [hand]
	parts.append_array(def(cfg, hand).get("also", []))
	for h in parts:
		var d := def(cfg, h)
		for k in out:
			out[k] = int(out[k]) + int(d.get(k, 0))
	return out

## KAN-130 bots: the hand (best first) that adding `extra` to a partial row would complete, or ""
## when the row would still not be full. A query only.
static func completes(cfg: GameConfig, row_cards: Array, extra: Card) -> String:
	if row_cards.size() + 1 != row_size(cfg):
		return ""
	var cards := row_cards.duplicate()
	cards.append(extra)
	return best_hand(cfg, cards)

## Rough worth of each hand for the strong bot's targeting (catch-attempt equivalents). Unlisted = 0.
const BOT_VALUE := {"straight_flush": 12.0, "three_of_a_kind": 6.0, "flush": 2.0, "straight": 2.5, "pair": 0.3}
