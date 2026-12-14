## Encounter definitions and generation (§5.1, §5.3).
## A definition is plain data: {id, act, type, monsters: [codes], lineupSize?, rules?, elite?}
## so encounters can be hand-written in data/encounters.json or generated from Act config.
class_name Encounter
extends RefCounted

const NORMAL := "normal"
const ELITE := "elite"
const BOSS := "boss"

## Generates a normal or elite encounter definition for an Act (0-based) from config.
static func generate(cfg: GameConfig, rng: Rng, act_index: int, type: String, id := "") -> Dictionary:
	var act := cfg.act(act_index)
	var size := int(act.elite_deck_size if type == ELITE else act.normal_deck_size)
	var used := {}
	var codes := []
	var def := {"id": id if id != "" else "%s_a%d_%d" % [type, act_index, rng.next_u32() % 100000],
		"act": act_index, "type": type, "monsters": codes}
	if type == ELITE:
		# §5.3: one Elite Monster (face card) with its own suit trait plus one more (A-18).
		var ecode := _unique_code(rng, act.elite_ranks, used)
		var own: String = Monster.SUIT_TRAIT[Card.from_code(ecode).suit]
		var others: Array = act.traits_enabled.filter(func(t): return t != own)
		def["elite"] = {"card": ecode, "extra_trait": rng.pick(others) if not others.is_empty() else ""}
		codes.append(ecode)
		size -= 1
	for i in size:
		codes.append(_unique_code(rng, act.rank_pool, used))
	if type == ELITE:
		# Elite enters somewhere in the deck, not always first.
		var e = codes.pop_front()
		codes.insert(rng.range_int(0, codes.size()), e)
	return def

static func _unique_code(rng: Rng, rank_pool: Array, used: Dictionary) -> String:
	for attempt in 200:
		var code: String = str(rng.pick(rank_pool)) + Card.SUIT_LETTERS[rng.range_int(0, 3)]
		if not used.has(code):
			used[code] = true
			return code
	return str(rng.pick(rank_pool)) + Card.SUIT_LETTERS[rng.range_int(0, 3)]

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
	# Optional per-Act override of §3 catch attempts (KAN-023 tuning hook; absent = player value).
	c.base_attempts = int(cfg.act(int(def.act)).get("catch_attempts", -1))
	for m in ms:
		if m.is_boss:
			Bosses.install(cfg, c, m)
	return c
