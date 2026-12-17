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
static func available(cfg: GameConfig, player: PlayerState) -> Array:
	var dup := bool(cfg.balance("relics.allow_duplicates"))
	return all(cfg).map(func(r): return r.id).filter(func(id): return dup or not player.has_relic(id))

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
		player.max_health += int(oa.max_health)
	if oa.has("heal"):
		player.heal(int(oa.heal))  # A-14
	return true

static func random_ids(cfg: GameConfig, rng: Rng, player: PlayerState, n: int) -> Array:
	var pool := available(cfg, player)
	rng.shuffle(pool)
	return pool.slice(0, n)

## Applies every owned relic's mods to a combat (call before combat.start()).
static func apply_to_combat(cfg: GameConfig, combat: Combat) -> void:
	for id in combat.player.relics:
		if combat.relic_sealed(id):
			continue  # KAN-099: sealed by the boss for this fight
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

## Extra gold at the end of a won encounter (Trophy Case).
static func encounter_end_gold(cfg: GameConfig, player: PlayerState, points: int) -> int:
	var g := 0
	for id in player.relics:
		var ee: Dictionary = get_def(cfg, id).get("encounter_end", {})
		g += int(ee.get("gold_per_point", 0)) * points
	return g
