## Bosses (§9): data from data/bosses.json plus rule hooks installed into a Combat.
class_name Bosses
extends RefCounted

static func get_def(cfg: GameConfig, id: String) -> Dictionary:
	for b in cfg.get_value("bosses.list", []):
		if b.id == id:
			return b
	return {}

static func for_act(cfg: GameConfig, act_index: int) -> String:
	return cfg.get_value("bosses.by_act")[act_index]

## Builds the boss Monster (§9.1: sits in the lineup, intent like any Monster).
static func make_monster(cfg: GameConfig, id: String) -> Monster:
	var def := get_def(cfg, id)
	var card: Card = Card.from_code(def.card) if def.card != null else Card.new(Card.A, Card.Suit.SPADES)
	var m := Monster.new(card)
	m.is_boss = true
	m.boss_id = id
	m.display_name = def.name
	m.catches_needed = int(def.catch_health)
	if def.card == null:  # Joker: no rank value (A-12)
		m.value_override = 0
	if def.has("damage"):
		m.damage_override = int(def.damage)
	m.critical_only_override = bool(def.get("critical_only", false))
	for t in def.get("traits", []):
		m.add_trait(t, cfg)
	return m

## Boss encounter definition: boss first, then minions from the Act's pool.
static func encounter_def(cfg: GameConfig, rng: Rng, act_index: int, id := "") -> Dictionary:
	if id == "":
		id = for_act(cfg, act_index)
	var def := get_def(cfg, id)
	# §5.4: the minions use the boss row's stage (row map.rows).
	# KAN-087: bosses fight alone by default (minions 0); minions stay possible through data.
	var minions := {"monsters": []}
	if int(def.get("minions", 0)) > 0:
		minions = Encounter.generate(cfg, rng, act_index, Encounter.NORMAL, "", cfg.num("map.rows"), int(def.minions))
	return {"id": "boss_" + id, "act": act_index, "type": Encounter.BOSS, "boss": id, "monsters": minions.monsters}

## Installs the boss's rule hooks into a combat (call before start()).
static func install(cfg: GameConfig, combat: Combat, boss: Monster) -> void:
	var def := get_def(cfg, boss.boss_id)
	# KAN-087: the boss strikes back for `strike` health whenever you try to catch it, hit or miss
	# (not when the attempt catches it and ends the fight). Attempts at minions are not punished.
	if strike(cfg, boss.boss_id) > 0:
		combat.attempt_hooks.append(func(c: Combat, m: Monster, _r: Dictionary) -> Array:
			return c.strike_player(strike(cfg, boss.boss_id, c.turn), "boss_strike") if m == boss and _boss_present(c, boss) else [])
	for rule in def.get("rules", []):
		match rule:
			"summon_minion":
				combat.turn_start_hooks.append(func(c: Combat) -> Array: return _summon(cfg, c, boss, def))
			"curse_card":
				combat.turn_start_hooks.append(func(c: Combat) -> Array: return _curse(c, boss))
			"rule_break":
				combat.turn_start_hooks.append(func(c: Combat) -> Array: return _rule_break(c, boss, def))

## KAN-087: damage the boss deals after each catch attempt [T bosses.list[i].strike].
## KAN-107: `strike_growth` [T] adds that much more on every turn after the first (an escalating boss).
static func strike(cfg: GameConfig, id: String, turn := 1) -> int:
	var d := get_def(cfg, id)
	var base := int(d.get("strike", 0))
	return base + int(d.get("strike_growth", 0)) * maxi(0, turn - 1) if base > 0 else 0

static func _boss_present(c: Combat, boss: Monster) -> bool:
	return c.lineup.has(boss)

## §9.2: add a 2-rank minion if there is room (A-24).
static func _summon(cfg: GameConfig, c: Combat, boss: Monster, def: Dictionary) -> Array:
	if not _boss_present(c, boss) or c.lineup.size() >= c.lineup_size:
		return []
	var code: String = str(def.get("summon_rank", "2")) + Card.SUIT_LETTERS[c.rng.range_int(0, 3)]
	var m := Monster.from_code(code, cfg, c.enabled_traits)
	c.lineup.append(m)
	return [{"type": "monster_enters", "monster": m.id, "summoned_by": boss.id}]

## §9.3: curse a random uncursed card in the draw pile (else discard pile, A-10).
static func _curse(c: Combat, boss: Monster) -> Array:
	if not _boss_present(c, boss):
		return []
	for pile in [c.piles.draw_pile, c.piles.discard_pile]:
		var options: Array = pile.filter(func(x): return not x.cursed)
		if not options.is_empty():
			var card: Card = c.rng.pick(options)
			card.cursed = true
			return [{"type": "cursed", "card": card.uid}]
	return []

## §9.4: reset rule-break mods, then activate a random one for this turn.
static func _rule_break(c: Combat, boss: Monster, def: Dictionary) -> Array:
	for k in c.base_mods:
		c.mods[k] = c.base_mods[k] if not (c.base_mods[k] is Array) else c.base_mods[k].duplicate()
	c.active_rule = {}
	if not _boss_present(c, boss):
		return []
	var rb: Dictionary = c.rng.pick(def.rule_breaks)
	for k in rb.mods:
		var v = rb.mods[k]
		if (v is int or v is float) and c.mods.has(k) and not (c.mods[k] is bool):
			c.mods[k] = int(c.mods[k]) + int(v)
		else:
			c.mods[k] = v
	c.active_rule = rb
	return [{"type": "rule_break", "id": rb.id, "text": rb.text}]

## KAN-099: the boss seals one of the player's features for this fight: a random kind among those the
## player has, then the best item of that kind (see bosses.json "seal"). A sealed card is taken out of
## the draw pile here; relics and companions are skipped by their apply_to_combat, so call this first.
static func choose_seal(cfg: GameConfig, rng: Rng, combat: Combat) -> Dictionary:
	if not bool(cfg.get_value("bosses.seal.enabled", false)):
		return {}
	# KAN-107: a boss with "seal_set" seals each kind listed (e.g. card + relic) instead of one random
	# kind; "seal_fallback" is used when a kind in the set is missing (no relic → two cards).
	var boss := _boss_id(combat)
	var def := get_def(cfg, boss) if boss != "" else {}
	if def.has("seal_set"):
		var set_kinds: Array = def.seal_set
		if not set_kinds.all(func(k): return _seal_option(cfg, combat, k, []) != null):
			set_kinds = def.get("seal_fallback", [])
		for k in set_kinds:
			var taken: Array = combat.seals.filter(func(x): return x.kind == k).map(func(x): return x.id)
			var item = _seal_option(cfg, combat, k, taken)
			if item != null:
				_apply_seal(cfg, combat, k, item)
		return combat.seal
	var kinds := (cfg.get_value("bosses.seal.kinds", []) as Array).filter(func(k): return _seal_option(cfg, combat, k, []) != null)
	if kinds.is_empty():
		return {}
	var kind: String = rng.pick(kinds)
	_apply_seal(cfg, combat, kind, _seal_option(cfg, combat, kind, []))
	return combat.seal

static func _boss_id(combat: Combat) -> String:
	for m in combat.encounter_deck + combat.lineup:
		if m.is_boss:
			return m.boss_id
	return ""

## The best item of `kind` the player has (not one already in `taken`), or null. KAN-099 rules: relic =
## first owned in relic_priority; companion = highest rank, then stars; suit = most cards in the deck;
## card = highest rank (only with more than one card in the deck).
static func _seal_option(cfg: GameConfig, combat: Combat, kind: String, taken: Array):
	var p := combat.player
	match kind:
		"relic":
			for id in cfg.get_value("bosses.seal.relic_priority", []):
				if p.relics.has(id) and not taken.has(id):
					return id
		"companion":
			if p.companions.is_empty():
				return null
			var best := 0
			for i in p.companions.size():
				var a := Card.from_code(p.companions[i])
				var b := Card.from_code(p.companions[best])
				if a.rank > b.rank or (a.rank == b.rank and int(p.companion_stars[i]) > int(p.companion_stars[best])):
					best = i
			return best
		"suit":
			if p.deck.is_empty():
				return null
			var counts := {}
			for c in p.deck:
				counts[c.suit] = int(counts.get(c.suit, 0)) + 1
			var top := -1
			for su in range(4):
				if counts.has(su) and (top < 0 or counts[su] > counts[top]):
					top = su
			return top
		"card":
			if p.deck.size() - taken.size() <= 1:
				return null
			var bc: Card = null
			for c in p.deck:
				if not taken.has(c.uid) and (bc == null or c.rank > bc.rank):
					bc = c
			return bc.uid if bc else null
	return null

static func _apply_seal(cfg: GameConfig, combat: Combat, kind: String, id) -> void:
	var p := combat.player
	var label := ""
	match kind:
		"relic":
			label = str(Relics.get_def(cfg, id).get("name", id))
		"companion":
			var d := Companions.slot_def(cfg, p, int(id))
			label = "%s %s" % [d.label, d.name]
		"suit":
			label = Card.SUIT_SYMBOLS[int(id)] + " cards"
		"card":
			for c in combat.piles.draw_pile:
				if c.uid == int(id):
					label = c.label()
					combat.piles.draw_pile.erase(c)
					break
	var s := {"kind": kind, "id": id, "label": label}
	combat.seals.append(s)
	if combat.seal.is_empty():
		combat.seal = s
