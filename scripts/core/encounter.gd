## Encounter definitions and generation (§5.1, §5.3).
## A definition is plain data: {id, act, type, monsters: [codes], lineupSize?, rules?, elite?}
## so encounters can be hand-written in data/encounters.json or generated from Act config.
class_name Encounter
extends RefCounted

const NORMAL := "normal"
const ELITE := "elite"
const BOSS := "boss"

## Generates a normal or elite encounter definition for an Act (0-based) from config.
## `row` is the 0-based map row (the boss row is `map.rows`); -1 = no stage (§5.4).
## `size` overrides the deck size (boss minions).
static func generate(cfg: GameConfig, rng: Rng, act_index: int, type: String, id := "", row := -1, size := -1) -> Dictionary:
	var act := cfg.act(act_index)
	if size < 0:
		size = int(act.elite_deck_size if type == ELITE else act.normal_deck_size)
	var used := {}
	var codes := []
	var def := {"id": id if id != "" else "%s_a%d_%d" % [type, act_index, rng.next_u32() % 100000],
		"act": act_index, "type": type, "monsters": codes}
	var elite_code := ""
	if type == ELITE:
		# §5.3: one Elite Monster (face card) with its own suit trait plus one more (A-18).
		elite_code = _unique_code(rng, act.elite_ranks, used)
		var own: String = Monster.SUIT_TRAIT[Card.from_code(elite_code).suit]
		var others: Array = act.traits_enabled.filter(func(t): return t != own)
		def["elite"] = {"card": elite_code, "extra_trait": rng.pick(others) if not others.is_empty() else ""}
		size -= 1
	# §5.4 stage ladder: guaranteed ranks first (e.g. two 7s early in Act 1), then the weighted pool.
	var st := stage(cfg, act_index, row)
	# KAN-084: a stage may also shrink the lineup (on top of the Act's, so Challenge still adds)
	# and set the catch attempts, so early fights full of 7s stay gentle.
	if st.has("lineup_delta"):
		def["lineupSize"] = maxi(1, int(act.lineup_size) + int(st.lineup_delta))
	if st.has("catch_attempts"):
		def["catchAttempts"] = int(st.catch_attempts)
	if st.has("trophy_row"):
		def["trophyRow"] = bool(st.trophy_row)  # §15: no Trophy row in Act 1's warm-up
	for g in st.get("guaranteed", []):
		for n in int(g.count):
			if codes.size() < size:
				codes.append(_unique_code(rng, g.ranks, used))
	var guaranteed := codes.size()
	var pool: Array = act.rank_pool
	var weights := []
	var rw: Dictionary = st.get("rank_weights", {})
	for r in pool:
		weights.append(float(rw.get(str(r), 1.0)))
	while codes.size() < size:
		codes.append(_unique_code(rng, pool, used, weights if not rw.is_empty() else []))
	if guaranteed > 0:
		rng.shuffle(codes)  # spread the guaranteed Monsters through the deck
	if type == ELITE:
		# Elite enters somewhere in the deck, not always first.
		codes.insert(rng.range_int(0, codes.size()), elite_code)
	_maybe_add_seven(cfg, rng, act, def, used, elite_code)
	return def

## KAN-090: with chance `lineup_seven_chance` [T] (Challenge 5 sets it), a starting lineup without a 7
## gets one in place of a random non-Elite Monster, so a crowded lineup still has an easy target.
## Draws nothing from the RNG when the chance is 0, so other runs (and their saves) are unchanged.
static func _maybe_add_seven(cfg: GameConfig, rng: Rng, act: Dictionary, def: Dictionary, used: Dictionary, elite_code: String) -> void:
	var chance := float(act.get("lineup_seven_chance", 0.0))
	if chance <= 0.0:
		return
	var codes: Array = def.monsters
	var first := mini(codes.size(), int(def.get("lineupSize", act.lineup_size)))
	var slots := []
	for i in first:
		if Card.from_code(codes[i]).rank == 7:
			return  # already has one
		if codes[i] != elite_code:
			slots.append(i)
	if slots.is_empty() or not rng.chance(chance):
		return
	var i: int = rng.pick(slots)
	used.erase(codes[i])
	codes[i] = _unique_code(rng, ["7"], used)

## §5.4: the stage of `acts[act].stages` whose 1-based `rows` [first, last] holds this 0-based
## map row (the boss is row map.rows + 1 in 1-based terms). {} when none matches or row < 0.
static func stage(cfg: GameConfig, act_index: int, row: int) -> Dictionary:
	if row < 0:
		return {}
	for st in cfg.act(act_index).get("stages", []):
		if row + 1 >= int(st.rows[0]) and row + 1 <= int(st.rows[1]):
			return st
	return {}

static func _unique_code(rng: Rng, rank_pool: Array, used: Dictionary, weights: Array = []) -> String:
	for attempt in 200:
		var code := _random_code(rng, rank_pool, weights)
		if not used.has(code):
			used[code] = true
			return code
	return _random_code(rng, rank_pool, weights)

static func _random_code(rng: Rng, rank_pool: Array, weights: Array) -> String:
	var rank: String = str(rank_pool[rng.weighted_index(weights)] if not weights.is_empty() else rng.pick(rank_pool))
	return rank + Card.SUIT_LETTERS[rng.range_int(0, 3)]

## Builds the Monster deck for a definition, in order (front = first into the lineup).
static func build_monsters(cfg: GameConfig, def: Dictionary) -> Array[Monster]:
	var traits: Array = cfg.act(int(def.act)).traits_enabled
	var out: Array[Monster] = []
	if def.get("boss", "") != "":
		out.append(Bosses.make_monster(cfg, def.boss))
	var elite_code: String = def.get("elite", {}).get("card", "")
	var elite_done := false
	for code in def.monsters:
		var m := Monster.from_code(code, cfg, traits)
		if code == elite_code and not elite_done:
			elite_done = true
			m.is_elite = true
			var extra: String = def.elite.get("extra_trait", "")
			if extra != "":
				m.add_trait(extra, cfg)
		out.append(m)
	return out

static func lineup_size(cfg: GameConfig, def: Dictionary) -> int:
	return int(def.get("lineupSize", cfg.act(int(def.act)).lineup_size))

static func fixed(cfg: GameConfig, id: String) -> Dictionary:
	for d in cfg.get_value("encounters.fixed", []):
		if d.id == id:
			return d.duplicate(true)
	return {}

## Ready-to-start Combat for a definition.
static func make_combat(cfg: GameConfig, rng: Rng, player: PlayerState, def: Dictionary) -> Combat:
	var ms := build_monsters(cfg, def)
	var c := Combat.new(cfg, rng, player, ms, lineup_size(cfg, def))
	c.enabled_traits = cfg.act(int(def.act)).traits_enabled
	c.act_index = int(def.act)
	c.trophy_enabled = Trophies.enabled(cfg) and bool(def.get("trophyRow", true))
	# Optional per-Act override of §3 catch attempts (KAN-023 tuning hook; absent = player value).
	c.base_attempts = int(def.get("catchAttempts", cfg.act(int(def.act)).get("catch_attempts", -1)))
	for m in ms:
		if m.is_boss:
			Bosses.install(cfg, c, m)
	return c
