## Relic system (§10). Relics are data (data/relics.json) whose effects hook into events:
## on_acquire, combat mods (roll/catch/turn rules), active abilities, and encounter end.
class_name Relics
extends RefCounted

static func all(cfg: GameConfig) -> Array:
	return cfg.get_value("relics.list", [])

static func get_def(cfg: GameConfig, id: String) -> Dictionary:
	for r in all(cfg):
		if r.id == id:
			return r
	return {}

## Ids the player could still gain (duplicates only if balance.relics.allow_duplicates).
## KAN-105/106: a relic's kind tags: "tag" (one) plus "tags" (more, e.g. Steady Hand).
static func tags_of(def: Dictionary) -> Array:
	var out: Array = []
	if str(def.get("tag", "")) != "":
		out.append(str(def.tag))
	for t in def.get("tags", []):
		if not out.has(str(t)):
			out.append(str(t))
	return out

## KAN-105: a relic is not offered while the player holds another relic sharing one of its tags.
static func available(cfg: GameConfig, player: PlayerState) -> Array:
	var dup := bool(cfg.balance("relics.allow_duplicates"))
	var held_tags := {}
	for id in player.relics:
		for t in tags_of(get_def(cfg, id)):
			held_tags[t] = true
	return all(cfg).filter(func(r): return (dup or not player.has_relic(r.id)) \
		and not tags_of(r).any(func(t): return held_tags.has(t))).map(func(r): return r.id)

## Gives a relic and applies its on-acquire effect. Returns false if not allowed.
static func acquire(cfg: GameConfig, player: PlayerState, id: String) -> bool:
	var def := get_def(cfg, id)
	if def.is_empty():
		return false
	if player.has_relic(id) and not bool(cfg.balance("relics.allow_duplicates")):
		return false
	player.relics.append(id)
	var oa: Dictionary = def.get("on_acquire", {})
	if oa.has("max_health"):
		player.max_health = maxi(1, player.max_health + int(oa.max_health))
		player.health = mini(player.health, player.max_health)  # KAN-105: Glass Charm lowers it
	if oa.has("heal"):
		player.heal(int(oa.heal))  # A-14
	return true

## KAN-103: the drop weight of each rarity in an Act (balance.relics.rarity_weights_by_act; the last
## entry covers later Acts). {} = every relic equally likely.
static func rarity_weights(cfg: GameConfig, act_index: int) -> Dictionary:
	var by_act: Array = cfg.balance("relics.rarity_weights_by_act", [])
	if act_index < 0 or by_act.is_empty():
		return {}
	return by_act[mini(act_index, by_act.size() - 1)]

## Up to n distinct relics the player could gain. KAN-103: with an Act, drawn by rarity weight
## without replacement; a rarity with weight 0 cannot appear in that Act (rares wait for Act 2).
static func random_ids(cfg: GameConfig, rng: Rng, player: PlayerState, n: int, act_index := -1) -> Array:
	var pool := available(cfg, player)
	var w := rarity_weights(cfg, act_index)
	if w.is_empty():
		rng.shuffle(pool)
		return pool.slice(0, n)
	var weight_of := func(id): return float(w.get(str(get_def(cfg, id).get("rarity", "common")), 0))
	pool = pool.filter(func(id): return weight_of.call(id) > 0.0)
	var out := []
	while out.size() < n and not pool.is_empty():
		var i := rng.weighted_index(pool.map(weight_of))
		out.append(pool[i])
		pool.remove_at(i)
	return out

## Applies every owned relic's mods to a combat (call before combat.start()).
static func apply_to_combat(cfg: GameConfig, combat: Combat) -> void:
	for id in combat.player.relics:
		apply_one(cfg, combat, id)

## One relic's mods and active uses joining a fight: at its start, or mid-fight for a relic won from a
## Straight Flush (§15; start-of-fight effects such as starting Block then wait for the next fight).
static func apply_one(cfg: GameConfig, combat: Combat, id: String) -> void:
	if combat.relic_sealed(id):
		return  # KAN-099: sealed by the boss for this fight
	var mods: Dictionary = get_def(cfg, id).get("mods", {})
	for k in mods:
		var v = mods[k]
		if v is Array:
			var merged: Array = combat.mods.get(k, []).duplicate()
			for x in v:
				if not merged.has(x):
					merged.append(x)
			combat.mods[k] = merged
		elif k == "nudge_amount":
			combat.mods[k] = maxi(int(combat.mods[k]), int(v))
		elif (v is int or v is float) and not (combat.mods.get(k) is bool):
			combat.mods[k] = int(combat.mods.get(k, 0)) + int(v)
		else:
			combat.mods[k] = v
	var active: Dictionary = get_def(cfg, id).get("active", {})
	if not active.is_empty():
		combat.relic_uses[id] = int(active.get("uses_per_encounter", 1))

## Extra gold at the end of a won encounter (Trophy Case, Copper Tooth).
static func encounter_end_gold(cfg: GameConfig, player: PlayerState, points: int) -> int:
	var g := 0
	for id in player.relics:
		var ee: Dictionary = get_def(cfg, id).get("encounter_end", {})
		g += int(ee.get("gold_per_point", 0)) * points + int(ee.get("gold", 0))
	return g

## KAN-105: health healed at the end of a won encounter (Bandage Roll, Leech Fang).
static func encounter_end_heal(cfg: GameConfig, player: PlayerState, caught: int) -> int:
	var h := 0
	for id in player.relics:
		var ee: Dictionary = get_def(cfg, id).get("encounter_end", {})
		h += int(ee.get("heal", 0)) + floori(float(ee.get("heal_per_catch", 0)) * caught)
	return h

## KAN-105: fraction off shop prices (Merchant's Token), at most 90%.
static func shop_discount(cfg: GameConfig, player: PlayerState) -> float:
	var d := 0.0
	for id in player.relics:
		d += float(get_def(cfg, id).get("shop_discount", 0.0))
	return minf(d, 0.9)
