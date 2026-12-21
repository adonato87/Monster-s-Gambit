## Card Vault (§16): leftover gold banked between runs buys cosmetic looks for the 52 cards.
## Pure: works on the profile dictionary (profile.vault); Profile (UI layer) loads and saves it.
## Items are card codes ("7H", "QS", "AD") plus "back" for a deck's card back. Looks never touch rules.
class_name Vault
extends RefCounted

const BACK := "back"

## A fresh vault: banked gold, what is owned per deck, what is shown.
static func empty() -> Dictionary:
	return {"gold": 0, "banked_total": 0, "owned": {}, "equipped": {}, "back": ""}

## Repairs a loaded vault (missing, old or hand-edited). Unowned looks are dropped, and with a cfg
## so are unknown decks.
static func normalize(cfg: GameConfig, v) -> Dictionary:
	var out := empty()
	if not v is Dictionary:
		return out
	out.gold = maxi(0, int(v.get("gold", 0)))
	out.banked_total = maxi(0, int(v.get("banked_total", 0)))
	var decks := deck_ids(cfg) if cfg != null else []
	if v.get("owned") is Dictionary:
		for d in v.owned:
			if (cfg == null or str(d) in decks) and v.owned[d] is Array:
				var items := []
				for it in v.owned[d]:
					if is_item(str(it)) and not items.has(str(it)):
						items.append(str(it))
				out.owned[str(d)] = items
	if v.get("equipped") is Dictionary:
		for code in v.equipped:
			var d := str(v.equipped[code])
			if owns(out, d, str(code)) and str(code) != BACK:
				out.equipped[str(code)] = d
	var b := str(v.get("back", ""))
	out.back = b if owns(out, b, BACK) else ""
	return out

static func deck_ids(cfg: GameConfig) -> Array:
	return (cfg.get_value("vault.decks", []) as Array).map(func(x): return str(x))

## Every item a deck has: the 52 card codes, then its back.
static func all_items() -> Array:
	var out := []
	for s in Card.SUIT_LETTERS:
		for r in range(Card.MIN_RANK, Card.MAX_RANK + 1):
			out.append(Card.rank_key(r) + s)
	out.append(BACK)
	return out

static func is_item(item: String) -> bool:
	return item == BACK or all_items().has(item)

## "number" (2–10), "face" (J/Q/K), "ace" or "back".
static func tier(item: String) -> String:
	if item == BACK:
		return "back"
	var key := item.left(item.length() - 1)
	if key == "A":
		return "ace"
	return "face" if key in ["J", "Q", "K"] else "number"

## Gold price, or -1 when the item can't be bought (earn-only: Aces and backs, §16.3).
static func price(cfg: GameConfig, deck: String, item: String) -> int:
	var t := tier(item)
	if t in (cfg.get_value("vault.earn_only", []) as Array):
		return -1
	return int(cfg.get_value("vault.prices.%s.%s" % [deck, t], -1))

static func owns(v: Dictionary, deck: String, item: String) -> bool:
	return (v.owned.get(deck, []) as Array).has(item)

## Cards owned in a deck (the back doesn't count toward gates).
static func owned_cards(v: Dictionary, deck: String) -> int:
	return (v.owned.get(deck, []) as Array).filter(func(x): return x != BACK).size()

## Whether a deck is open for buying (§16.3 gates). Achievement grants ignore gates.
static func is_open(cfg: GameConfig, v: Dictionary, deck: String) -> bool:
	var g = cfg.get_value("vault.gates." + deck)
	if g == null:
		return deck in deck_ids(cfg)
	return owned_cards(v, str(g.deck)) >= int(g.count)

## Adds a finished run's leftover gold (§16.1), with the Challenge bonus. Returns the amount banked.
static func bank(cfg: GameConfig, v: Dictionary, leftover_gold: int, challenge := 0) -> int:
	var rate := float(cfg.get_value("vault.bank_rate", 1.0)) * (1.0 + float(cfg.get_value("vault.challenge_bonus", 0.0)) * maxi(0, challenge))
	var n := int(floor(maxi(0, leftover_gold) * rate + 0.0001))
	v.gold = int(v.gold) + n
	v.banked_total = int(v.banked_total) + n
	return n

## "" if the item can be bought now, otherwise why not: unknown, owned, earn_only, locked, gold.
static func buy_block(cfg: GameConfig, v: Dictionary, deck: String, item: String) -> String:
	if not deck in deck_ids(cfg) or not is_item(item):
		return "unknown"
	if owns(v, deck, item):
		return "owned"
	var p := price(cfg, deck, item)
	if p < 0:
		return "earn_only"
	if not is_open(cfg, v, deck):
		return "locked"
	if int(v.gold) < p:
		return "gold"
	return ""

## Buys an item: spends gold and adds it to the deck. Returns buy_block's reason ("" = bought).
static func buy(cfg: GameConfig, v: Dictionary, deck: String, item: String) -> String:
	var why := buy_block(cfg, v, deck, item)
	if why == "":
		v.gold = int(v.gold) - price(cfg, deck, item)
		_add(v, deck, item)
	return why

## Gives an item for free (achievement rewards, §17). Returns false if it was already owned.
static func grant(cfg: GameConfig, v: Dictionary, deck: String, item: String) -> bool:
	if not deck in deck_ids(cfg) or not is_item(item) or owns(v, deck, item):
		return false
	_add(v, deck, item)
	return true

static func _add(v: Dictionary, deck: String, item: String) -> void:
	if not v.owned.has(deck):
		v.owned[deck] = []
	v.owned[deck].append(item)

## Shows a card in a deck's look; deck "" = base art. Returns false if that look isn't owned.
static func equip(v: Dictionary, code: String, deck: String) -> bool:
	if deck == "":
		v.equipped.erase(code)
		return true
	if code == BACK or not owns(v, deck, code):
		return false
	v.equipped[code] = deck
	return true

## "Use whole deck": every owned card of the deck shows its look; others keep theirs.
static func equip_deck(v: Dictionary, deck: String) -> int:
	var n := 0
	for item in v.owned.get(deck, []):
		if item != BACK:
			v.equipped[item] = deck
			n += 1
	return n

## Chooses the card back; "" = the base back.
static func set_back(v: Dictionary, deck: String) -> bool:
	if deck != "" and not owns(v, deck, BACK):
		return false
	v.back = deck
	return true

## The deck whose look a card shows ("" = base art).
static func look(v: Dictionary, code: String) -> String:
	return str(v.equipped.get(code, ""))
