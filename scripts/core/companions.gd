## Companions (§13): caught Monsters kept after a fight. A companion is stored as its card code
## (PlayerState.companions). Its suit picks the ability and its rank band the strength, both from
## data/companions.json. Effects hook into Combat the way relics and bosses do.
class_name Companions
extends RefCounted

const NUDGE := "nudge"
const BLOCK_ON_CATCH := "block_on_catch"
const HEAL_ON_MISS := "heal_on_miss"
const GOLD_ON_EXACT := "gold_on_exact"

static func slots(cfg: GameConfig) -> int:
	return int(cfg.get_value("companions.slots", 0))

static func band(cfg: GameConfig, rank: int) -> String:
	for b in cfg.get_value("companions.bands", []):
		if rank >= int(b.min_rank) and rank <= int(b.max_rank):
			return b.id
	return ""

## Everything about one companion: {code, label, name, effect, amount, uses, per, suit, band, text}.
## `uses` 0 = unlimited.
static func get_def(cfg: GameConfig, code: String) -> Dictionary:
	var card := Card.from_code(code)
	var s: Dictionary = cfg.get_value("companions.suits." + Card.SUIT_LETTERS[card.suit])
	var b := band(cfg, card.rank)
	var p: Dictionary = s.bands[b]
	var d := {
		"code": card.code(), "label": card.label(), "name": s.name, "effect": s.effect, "band": b,
		"amount": int(p.get("amount", 0)), "uses": int(p.get("uses", 0)), "per": str(p.get("per", "")),
		# Optional trigger filter: only catches of this suit count (-1 = any).
		"suit": Card.SUIT_LETTERS.find(str(s.get("trigger_suit", ""))),
	}
	d["text"] = str(s.text).format({"amount": d.amount, "uses": _times(d.uses), "per": d.per})
	return d

static func _times(n: int) -> String:
	match n:
		1: return "once"
		2: return "twice"
	return "%d times" % n

## "9♠ Prowler: Nudge a rolled die ±1 for free, once per turn."
static func describe(cfg: GameConfig, code: String) -> String:
	var d := get_def(cfg, code)
	return "%s %s: %s" % [d.label, d.name, d.text]

## §13.2: up to offer_count codes from a fight's caught Monsters. Bosses never; the best of each
## suit, then highest rank first, ties in catch order. Uses no Rng.
static func offer(cfg: GameConfig, caught: Array) -> Array:
	var best := {}  # suit → Monster
	var order := []
	for m in caught:
		if m.is_boss or m.card == null:
			continue
		var s: int = m.card.suit
		if not best.has(s):
			order.append(s)
			best[s] = m
		elif m.card.rank > best[s].card.rank:
			best[s] = m
	var picks: Array = order.map(func(s): return best[s])
	# Stable sort by rank, high first (insertion sort keeps catch order on ties).
	var sorted := []
	for m in picks:
		var i := sorted.size()
		while i > 0 and sorted[i - 1].card.rank < m.card.rank:
			i -= 1
		sorted.insert(i, m)
	return sorted.slice(0, int(cfg.get_value("companions.offer_count", 0))).map(func(m): return m.card.code())

## Adds a companion; with a full team, `replace_slot` names the one released. Returns "" or a reason.
static func keep(cfg: GameConfig, player: PlayerState, code: String, replace_slot := -1) -> String:
	if player.companions.size() < slots(cfg):
		player.companions.append(code)
		return ""
	if replace_slot < 0 or replace_slot >= player.companions.size():
		return "team is full: choose a companion to release"
	player.companions[replace_slot] = code
	return ""

## Installs every companion's ability into a combat (call before combat.start()).
static func apply_to_combat(cfg: GameConfig, combat: Combat) -> void:
	combat.companion_uses.clear()
	for i in combat.player.companions.size():
		var d := get_def(cfg, combat.player.companions[i])
		combat.companion_uses.append(d.uses)
		var slot := i
		match d.effect:
			BLOCK_ON_CATCH:
				combat.catch_hooks.append(func(c: Combat, m: Monster, _r: Dictionary) -> Array:
					if d.suit >= 0 and m.card.suit != d.suit:
						return []
					if d.uses > 0:
						if int(c.companion_uses[slot]) <= 0:
							return []
						c.companion_uses[slot] = int(c.companion_uses[slot]) - 1
					c.player.block += d.amount
					return [{"type": "block", "amount": d.amount, "source": "companion", "slot": slot}])
			GOLD_ON_EXACT:
				combat.catch_hooks.append(func(c: Combat, _m: Monster, r: Dictionary) -> Array:
					if not bool(r.get("exact", false)):
						return []
					c.player.gold += d.amount
					c.gold_gained += d.amount
					return [{"type": "gold", "amount": d.amount, "source": "companion", "slot": slot}])
			HEAL_ON_MISS:
				combat.miss_hooks.append(func(c: Combat, _m: Monster, _r: Dictionary) -> Array:
					if int(c.companion_uses[slot]) <= 0 or c.player.health >= c.player.max_health:
						return []
					c.companion_uses[slot] = int(c.companion_uses[slot]) - 1
					return [{"type": "heal", "amount": c.player.heal(d.amount), "source": "companion", "slot": slot}])
		if d.per == "turn":
			combat.turn_start_hooks.append(func(c: Combat) -> Array:
				c.companion_uses[slot] = d.uses
				return [])

## A slot whose Prowler nudge is ready in this combat, or -1 (§13).
static func ready_nudge_slot(combat: Combat) -> int:
	for i in combat.player.companions.size():
		if i < combat.companion_uses.size() and int(combat.companion_uses[i]) > 0 \
				and get_def(combat.cfg, combat.player.companions[i]).effect == NUDGE:
			return i
	return -1

## Nudges left across all Prowlers this combat (for the UI).
static func nudges_left(combat: Combat) -> int:
	var n := 0
	for i in mini(combat.player.companions.size(), combat.companion_uses.size()):
		if get_def(combat.cfg, combat.player.companions[i]).effect == NUDGE:
			n += int(combat.companion_uses[i])
	return n

## A ready Prowler nudge that alone turns the current roll into a success against `target`:
## {slot, die, delta}, or {} if there is none.
static func catching_nudge(combat: Combat, target: Monster) -> Dictionary:
	var slot := ready_nudge_slot(combat)
	if slot < 0 or target == null or combat.dice.is_empty():
		return {}
	var amount := int(get_def(combat.cfg, combat.player.companions[slot]).amount)
	for i in combat.dice.size():
		for delta in [-amount, amount]:
			var nd: Array = combat.dice.duplicate()
			nd[i] = clampi(int(nd[i]) + delta, 1, 6)
			if nd[i] != combat.dice[i] and CatchRules.evaluate(nd, combat.catch_context(target)).success:
				return {"slot": slot, "die": i, "delta": delta}
	return {}
