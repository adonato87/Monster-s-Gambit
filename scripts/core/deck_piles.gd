## Combat-time card piles for the player's deck (§3 steps 2 and 5).
## The run's permanent deck is an Array[Card]; at the start of each encounter it is copied into a
## shuffled draw pile. Cards keep their object identity across piles.
class_name DeckPiles
extends RefCounted

var draw_pile: Array[Card] = []
var hand: Array[Card] = []
var discard_pile: Array[Card] = []
## Number of times the discard pile was reshuffled into the draw pile (stats / tests).
var reshuffles := 0

static func starting_deck(cfg: GameConfig) -> Array[Card]:
	var out: Array[Card] = []
	for code in cfg.balance("player.starting_deck"):
		out.append(Card.from_code(code))
	return out

func _init(deck: Array[Card] = [], rng: Rng = null) -> void:
	draw_pile = deck.duplicate()
	if rng != null:
		rng.shuffle(draw_pile)

## Draws up to `count` cards into the hand. When the draw pile is empty, the discard pile is shuffled
## into it. Returns the cards drawn (fewer if both piles run out, A-13).
func draw(count: int, rng: Rng) -> Array[Card]:
	var drawn: Array[Card] = []
	for i in count:
		if draw_pile.is_empty():
			if discard_pile.is_empty():
				break
			_reshuffle(rng)
		var c: Card = draw_pile.pop_back()
		hand.append(c)
		drawn.append(c)
	return drawn

func _reshuffle(rng: Rng) -> void:
	draw_pile.append_array(discard_pile)
	discard_pile.clear()
	rng.shuffle(draw_pile)
	reshuffles += 1

## Moves one card from hand to the discard pile (after it is played).
func discard_from_hand(card: Card) -> bool:
	var i := hand.find(card)
	if i < 0:
		return false
	hand.remove_at(i)
	discard_pile.append(card)
	return true

## Cleanup: discard the whole hand, played or not (§3 step 5).
func discard_hand() -> void:
	discard_pile.append_array(hand)
	hand.clear()

func find_in_hand(uid: int) -> Card:
	for c in hand:
		if c.uid == uid:
			return c
	return null

func all_cards() -> Array[Card]:
	var out: Array[Card] = []
	out.append_array(draw_pile)
	out.append_array(hand)
	out.append_array(discard_pile)
	return out

func total_count() -> int:
	return draw_pile.size() + hand.size() + discard_pile.size()
