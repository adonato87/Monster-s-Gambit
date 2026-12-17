## Non-combat map nodes: Shop (§6.3), Rest (§6.4), Treasure (§6.5) and card upgrades (§6.6).
## All functions return "" on success or a reason string, and never change state on failure.
class_name Services
extends RefCounted

# ---- upgrades (§6.6) ---------------------------------------------------------------------------

## mode "rank": +1 rank (10→J→Q→K→A, Ace capped). mode "suit": change to new_suit.
static func upgrade(card: Card, mode: String, new_suit := -1) -> String:
	match mode:
		"rank":
			return "" if card.rank_up() else "an Ace cannot go higher"
		"suit":
			if new_suit < 0 or new_suit > 3:
				return "choose a suit"
			return "" if card.change_suit(new_suit) else "already that suit"
	return "unknown upgrade"

static func find_card(player: PlayerState, uid: int) -> Card:
	for c in player.deck:
		if c.uid == uid:
			return c
	return null

# ---- shop (§6.3) --------------------------------------------------------------------------------

static func card_price(cfg: GameConfig, code: String) -> int:
	return int(cfg.balance("shop.card_price_by_rank." + code.left(code.length() - 1)))

static func relic_price(cfg: GameConfig, id: String) -> int:
	return int(cfg.balance("shop.relic_price_by_rarity." + str(Relics.get_def(cfg, id).get("rarity", "common"))))

static func remove_price(cfg: GameConfig, player: PlayerState) -> int:
	return cfg.num("shop.remove_base_price") + cfg.num("shop.remove_price_step") * player.removals

## Shop stock: {cards: [{code, price, sold}], relics: [{id, price, sold}]}.
static func make_shop(cfg: GameConfig, rng: Rng, player: PlayerState, act_index: int) -> Dictionary:
	var cards := []
	var off := 1.0 - Relics.shop_discount(cfg, player)  # KAN-105: Merchant's Token
	for code in Rewards.draft(cfg, rng, act_index, cfg.num("shop.cards_shown")):
		cards.append({"code": code, "price": roundi(card_price(cfg, code) * off), "sold": false})
	var relics := []
	for id in Relics.random_ids(cfg, rng, player, cfg.num("shop.relics_shown"), act_index):
		relics.append({"id": id, "price": roundi(relic_price(cfg, id) * off), "sold": false})
	return {"cards": cards, "relics": relics}

static func _pay(player: PlayerState, price: int) -> String:
	if player.gold < price:
		return "not enough gold"
	player.gold -= price
	return ""

static func buy_card(shop: Dictionary, player: PlayerState, index: int) -> String:
	if index < 0 or index >= shop.cards.size() or shop.cards[index].sold:
		return "not for sale"
	var err := _pay(player, int(shop.cards[index].price))
	if err == "":
		shop.cards[index].sold = true
		Rewards.take_card(player, shop.cards[index].code)
	return err

static func buy_relic(cfg: GameConfig, shop: Dictionary, player: PlayerState, index: int) -> String:
	if index < 0 or index >= shop.relics.size() or shop.relics[index].sold:
		return "not for sale"
	var id: String = shop.relics[index].id
	if player.has_relic(id) and not bool(cfg.balance("relics.allow_duplicates")):
		return "already owned"
	var err := _pay(player, int(shop.relics[index].price))
	if err == "":
		shop.relics[index].sold = true
		Relics.acquire(cfg, player, id)
	return err

static func buy_heal(cfg: GameConfig, player: PlayerState) -> String:
	if player.health >= player.max_health:
		return "already at full health"
	var err := _pay(player, cfg.num("shop.heal_price"))
	if err == "":
		player.heal(cfg.num("shop.heal_amount"))
	return err

static func buy_removal(cfg: GameConfig, player: PlayerState, uid: int) -> String:
	var c := find_card(player, uid)
	if c == null:
		return "no such card"
	if player.deck.size() <= 1:
		return "can't remove your last card"
	var err := _pay(player, remove_price(cfg, player))
	if err == "":
		player.deck.erase(c)
		player.removals += 1
	return err

static func buy_upgrade(cfg: GameConfig, player: PlayerState, uid: int, mode: String, new_suit := -1) -> String:
	var c := find_card(player, uid)
	if c == null:
		return "no such card"
	if player.gold < cfg.num("shop.upgrade_price"):
		return "not enough gold"
	var err := upgrade(c, mode, new_suit)
	if err == "":
		player.gold -= cfg.num("shop.upgrade_price")
	return err

# ---- rest (§6.4) ----------------------------------------------------------------------------------

static func rest_heal_amount(cfg: GameConfig, player: PlayerState) -> int:
	return int(floor(player.max_health * float(cfg.balance("rest.heal_fraction"))))

static func rest_heal(cfg: GameConfig, player: PlayerState) -> int:
	return player.heal(rest_heal_amount(cfg, player))

static func rest_upgrade(player: PlayerState, uid: int, mode: String, new_suit := -1) -> String:
	var c := find_card(player, uid)
	return "no such card" if c == null else upgrade(c, mode, new_suit)

# ---- treasure (§6.5) ------------------------------------------------------------------------------

## Gives one random reward. Returns {kind: relic|gold|rare_card, relic?, gold?, card?}.
static func open_treasure(cfg: GameConfig, rng: Rng, player: PlayerState, act_index := -1) -> Dictionary:
	var kind: String = rng.weighted_key(cfg.balance("treasure.weights"))
	if kind == "relic":
		var ids := Relics.random_ids(cfg, rng, player, 1, act_index)
		if ids.is_empty():
			kind = "gold"  # nothing left to find
		else:
			Relics.acquire(cfg, player, ids[0])
			return {"kind": "relic", "relic": ids[0]}
	if kind == "rare_card":
		var code: String = Rewards.draft(cfg, rng, 0, 1, true)[0]
		Rewards.take_card(player, code)
		return {"kind": "rare_card", "card": code}
	var g := rng.range_int(cfg.num("treasure.gold_min"), cfg.num("treasure.gold_max"))
	player.gold += g
	return {"kind": "gold", "gold": g}
