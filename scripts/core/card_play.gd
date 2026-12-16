## Playing a card from hand (§2.3): Fix or the card's suit power.
## Pure rules: validation, dice changes and power amounts. Combat (KAN-009) applies the results to
## player state and moves the card to the discard pile.
##
## A play is a Dictionary:
##   {"type": "fix",    "die": i, "face": f}   # face only for Aces (wild); otherwise the card's rank
##   {"type": "reroll", "die": i}              # ♠ Sharpen
##   {"type": "nudge",  "die": i, "delta": d}  # ♠ Sharpen, rank value ≥ 7, |d| ≤ nudge amount
##   {"type": "shift",  "die": i, "delta": ±rank}  # KAN-085: a 2-6 card moves a die by its rank (stays 1-6)
##   {"type": "guard"} / {"type": "mend"} / {"type": "loot"}   # ♣ / ♥ / ♦
class_name CardPlay
extends RefCounted

const DICE_TYPES := ["fix", "reroll", "nudge", "shift"]
const SUIT_POWER := ["sharpen", "guard", "mend", "loot"]  # indexed by Card.Suit

static func power_name(card: Card) -> String:
	return SUIT_POWER[card.suit]

static func needs_dice(play: Dictionary) -> bool:
	return DICE_TYPES.has(play.get("type", ""))

## Fix allowed for ranks 2..fix_max_rank (valid die faces); Aces are wild (§2.3).
static func can_fix(card: Card, cfg: GameConfig) -> bool:
	if card.is_ace():
		return bool(cfg.balance("card_play.ace_is_wild_fix"))
	return card.rank <= cfg.num("card_play.fix_max_rank")

## KAN-085: a card that can Fix (not the Ace) may instead shift a die up or down by its rank.
static func can_shift(card: Card, cfg: GameConfig) -> bool:
	return bool(cfg.balance("card_play.shift_enabled", false)) and not card.is_ace() and can_fix(card, cfg)

static func can_nudge(card: Card, cfg: GameConfig) -> bool:
	return card.suit == Card.Suit.SPADES and card.value(cfg) >= cfg.num("card_play.sharpen_nudge_min_value")

static func guard_amount(card: Card, cfg: GameConfig) -> int:
	return card.value(cfg) / cfg.num("card_play.guard_divisor")

static func mend_amount(card: Card, cfg: GameConfig) -> int:
	return cfg.num("card_play.mend_base") + card.value(cfg) / cfg.num("card_play.mend_divisor")

static func loot_amount(card: Card, cfg: GameConfig) -> int:
	return card.value(cfg) * cfg.num("card_play.loot_multiplier")

## Returns "" when legal, otherwise a short reason.
## `dice` is the current roll ([] when no roll is active). `nudge_amount` defaults to config
## (Whetstone raises it to 2).
static func validate(card: Card, play: Dictionary, dice: Array, cfg: GameConfig, nudge_amount := -1) -> String:
	if card.cursed:
		return "card is cursed"
	var t: String = play.get("type", "")
	if needs_dice(play):
		if dice.is_empty():
			return "no dice rolled"
		var die := int(play.get("die", -1))
		if die < 0 or die >= dice.size():
			return "no such die"
	match t:
		"fix":
			if not can_fix(card, cfg):
				return "only ranks 2-6 and Aces can Fix"
			if card.is_ace():
				var face := int(play.get("face", 0))
				if face < 1 or face > 6:
					return "choose a face 1-6"
		"reroll":
			if card.suit != Card.Suit.SPADES:
				return "only ♠ can Sharpen"
		"nudge":
			if not can_nudge(card, cfg):
				return "only ♠ rank 7+ can nudge"
			var amount := nudge_amount if nudge_amount > 0 else cfg.num("card_play.sharpen_nudge_amount")
			var delta := int(play.get("delta", 0))
			if delta == 0 or absi(delta) > amount:
				return "nudge must be ±1..%d" % amount
			var d := int(dice[int(play.die)])
			if clampi(d + delta, 1, 6) == d:
				return "die cannot move that way"
		"shift":
			if not can_shift(card, cfg):
				return "only ranks 2-6 can shift"
			var delta := int(play.get("delta", 0))
			if absi(delta) != card.rank:
				return "shift must be ±%d" % card.rank
			var nd := int(dice[int(play.die)]) + delta
			if nd < 1 or nd > 6:
				return "the die must stay 1-6"
		"guard", "mend", "loot":
			if power_name(card) != t:
				return "wrong suit for " + t
		_:
			return "unknown play type"
	return ""

## Returns the new dice after a dice-changing play (input array is not modified).
static func apply_dice(card: Card, play: Dictionary, dice: Array, rng: Rng) -> Array:
	var out := dice.duplicate()
	var i := int(play.die)
	match play.type:
		"fix":
			out[i] = int(play.face) if card.is_ace() else card.rank
		"reroll":
			out[i] = rng.roll_die()
		"nudge":
			out[i] = clampi(int(out[i]) + int(play.delta), 1, 6)
		"shift":
			out[i] = int(out[i]) + int(play.delta)
	return out

## Every legal play for a card given the current dice — used by bots and UI hints.
static func legal_plays(card: Card, dice: Array, cfg: GameConfig, nudge_amount := -1) -> Array:
	var cands := []
	for i in dice.size():
		if card.is_ace():
			for f in range(1, 7):
				cands.append({"type": "fix", "die": i, "face": f})
		else:
			cands.append({"type": "fix", "die": i})
			cands.append({"type": "shift", "die": i, "delta": card.rank})
			cands.append({"type": "shift", "die": i, "delta": -card.rank})
		cands.append({"type": "reroll", "die": i})
		var amount := nudge_amount if nudge_amount > 0 else cfg.num("card_play.sharpen_nudge_amount")
		for d in range(-amount, amount + 1):
			if d != 0:
				cands.append({"type": "nudge", "die": i, "delta": d})
	cands.append({"type": power_name(card)})
	return cands.filter(func(p): return validate(card, p, dice, cfg, nudge_amount) == "")
