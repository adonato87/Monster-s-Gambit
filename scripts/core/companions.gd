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

## Everything about one companion: {code, label, name, family, effect, amount, uses, per, suit, band,
## stars, text}. `name` is the band's form (§13.6), `family` the suit's name. `uses` 0 = unlimited.
## `stars` (an Ace's Mastery, §13.7) add the suit's star bonus to its numbers.
static func get_def(cfg: GameConfig, code: String, stars := 0) -> Dictionary:
	var card := Card.from_code(code)
	var s: Dictionary = cfg.get_value("companions.suits." + Card.SUIT_LETTERS[card.suit])
	var b := band(cfg, card.rank)
	var p: Dictionary = s.bands[b]
	var forms: Dictionary = s.get("forms", {})
	var d := {
		"code": card.code(), "label": card.label(), "name": str(forms.get(b, s.name)), "family": str(s.name),
		"effect": s.effect, "band": b,
		"amount": int(p.get("amount", 0)), "uses": int(p.get("uses", 0)), "per": str(p.get("per", "")),
		# Optional trigger filter: only catches of this suit count (-1 = any).
		"suit": Card.SUIT_LETTERS.find(str(s.get("trigger_suit", ""))),
		"stars": 0,
	}
	if stars > 0 and not card.can_rank_up():
		d.stars = mini(stars, max_stars(cfg))
		var bonus: Dictionary = s.get("star", {})
		d.amount += int(bonus.get("amount", 0)) * d.stars
		d.uses += int(bonus.get("uses", 0)) * d.stars
	d["text"] = str(s.text).format({"amount": d.amount, "uses": _times(d.uses), "per": d.per})
	return d

## The companion in `slot`, with its stars (§13.7).
static func slot_def(cfg: GameConfig, player: PlayerState, slot: int) -> Dictionary:
	sync_bonds(player)
	return get_def(cfg, player.companions[slot], player.companion_stars[slot])

## "9♠ Stalker" / "A♠ Nightfang ⭑⭑".
static func title(d: Dictionary) -> String:
	return "%s %s%s" % [d.label, d.name, (" " + "⭑".repeat(d.stars)) if int(d.stars) > 0 else ""]

static func _times(n: int) -> String:
	match n:
		1: return "once"
		2: return "twice"
	return "%d times" % n

## "9♠ Prowler: Nudge a rolled die ±1 for free, once per turn."
static func describe(cfg: GameConfig, code: String) -> String:
	var d := get_def(cfg, code)
	return "%s: %s" % [title(d), d.text]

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
	sync_bonds(player)
	if player.companions.size() < slots(cfg):
		player.companions.append(code)
		player.companion_xp.append(0)
		player.companion_stars.append(0)
		player.companion_origin.append(code)
		return ""
	if replace_slot < 0 or replace_slot >= player.companions.size():
		return "team is full: choose a companion to release"
	player.companions[replace_slot] = code  # the released one's progress is lost (§13.5)
	player.companion_xp[replace_slot] = 0
	player.companion_stars[replace_slot] = 0
	player.companion_origin[replace_slot] = code
	return ""

# ---- Bonds (§13.5) -------------------------------------------------------------------------------

static func xp_per_level(cfg: GameConfig) -> int:
	return maxi(1, int(cfg.get_value("companions.bonds.xp_per_level", 3)))

## Keeps the per-slot Bonds arrays the same length as the team (a companion added directly, as
## tests do, starts at 0 XP, caught as its current code).
static func sync_bonds(player: PlayerState) -> void:
	while player.companion_xp.size() < player.companions.size():
		player.companion_xp.append(0)
	while player.companion_origin.size() < player.companions.size():
		player.companion_origin.append(player.companions[player.companion_origin.size()])
	while player.companion_stars.size() < player.companions.size():
		player.companion_stars.append(0)
	player.companion_xp.resize(player.companions.size())
	player.companion_origin.resize(player.companions.size())
	player.companion_stars.resize(player.companions.size())

static func max_stars(cfg: GameConfig) -> int:
	return int(cfg.get_value("companions.mastery.max_stars", 0))

static func xp_per_star(cfg: GameConfig) -> int:
	return maxi(1, int(cfg.get_value("companions.mastery.xp_per_star", 3)))

## Still growing: below Ace, or an Ace short of max stars (§13.7).
static func can_grow(cfg: GameConfig, player: PlayerState, slot: int) -> bool:
	sync_bonds(player)
	return can_rank_up(player.companions[slot]) or player.companion_stars[slot] < max_stars(cfg)

## XP needed for the companion's next step: a rank, or a star once it is an Ace.
static func xp_to_next(cfg: GameConfig, player: PlayerState, slot: int) -> int:
	return xp_per_level(cfg) if can_rank_up(player.companions[slot]) else xp_per_star(cfg)

static func can_rank_up(code: String) -> bool:
	return Card.from_code(code).can_rank_up()

## +ranks to the companion in `slot` (capped at Ace). Returns {slot, from, to, evolved} or {}.
static func rank_up(cfg: GameConfig, player: PlayerState, slot: int, ranks := 1) -> Dictionary:
	var c := Card.from_code(player.companions[slot])
	var from := c.code()
	for i in ranks:
		c.rank_up()
	if c.code() == from:
		return {}
	player.companions[slot] = c.code()
	if not c.can_rank_up():
		player.companion_xp[slot] = 0  # an Ace starts on Mastery stars from 0 (§13.7)
	var b0 := band(cfg, Card.from_code(from).rank)
	return {"slot": slot, "from": from, "to": c.code(), "evolved": band(cfg, c.rank) != b0}

## XP for a won encounter of `type` to every companion on the team. Returns the level-ups:
## {slot, from, to, evolved} for a rank, {slot, from, to, evolved: false, star: n} for a star (§13.7).
static func grant_xp(cfg: GameConfig, player: PlayerState, type: String) -> Array:
	sync_bonds(player)
	var gain := int(cfg.get_value("companions.bonds.xp_per_win." + type, 0))
	var out := []
	for i in player.companions.size():
		if gain <= 0 or not can_grow(cfg, player, i):
			continue
		player.companion_xp[i] += gain
		while can_grow(cfg, player, i) and player.companion_xp[i] >= xp_to_next(cfg, player, i):
			player.companion_xp[i] -= xp_to_next(cfg, player, i)
			if can_rank_up(player.companions[i]):
				out.append(rank_up(cfg, player, i))
			else:
				out.append(add_star(cfg, player, i))
		if not can_grow(cfg, player, i):
			player.companion_xp[i] = 0  # fully mastered: XP stops
	return out

## +1 star to an Ace companion (§13.7). Returns {slot, from, to, evolved: false, star} or {}.
static func add_star(cfg: GameConfig, player: PlayerState, slot: int) -> Dictionary:
	if can_rank_up(player.companions[slot]) or player.companion_stars[slot] >= max_stars(cfg):
		return {}
	player.companion_stars[slot] += 1
	var code := player.companions[slot]
	return {"slot": slot, "from": code, "to": code, "evolved": false, "star": player.companion_stars[slot]}

## Rest: train one companion: +rest_train_ranks, or +1 star for an Ace (§13.7). XP is kept.
## Returns "" or a reason.
static func train(cfg: GameConfig, player: PlayerState, slot: int) -> String:
	sync_bonds(player)
	if slot < 0 or slot >= player.companions.size():
		return "no such companion"
	if not can_grow(cfg, player, slot):
		return "fully mastered"
	if can_rank_up(player.companions[slot]):
		rank_up(cfg, player, slot, int(cfg.get_value("companions.bonds.rest_train_ranks", 1)))
	else:
		add_star(cfg, player, slot)
	if not can_grow(cfg, player, slot):
		player.companion_xp[slot] = 0
	return ""

## Installs every companion's ability into a combat (call before combat.start()).
static func apply_to_combat(cfg: GameConfig, combat: Combat) -> void:
	combat.companion_uses.clear()
	for i in combat.player.companions.size():
		var d := slot_def(cfg, combat.player, i)
		if combat.companion_sealed(i):
			combat.companion_uses.append(0)  # KAN-099: sealed by the boss, sits this fight out
			continue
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
				and slot_def(combat.cfg, combat.player, i).effect == NUDGE:
			return i
	return -1

## Nudges left across all Prowlers this combat (for the UI).
static func nudges_left(combat: Combat) -> int:
	var n := 0
	for i in mini(combat.player.companions.size(), combat.companion_uses.size()):
		if slot_def(combat.cfg, combat.player, i).effect == NUDGE:
			n += int(combat.companion_uses[i])
	return n

## A ready Prowler nudge that alone turns the current roll into a success against `target`:
## {slot, die, delta}, or {} if there is none.
static func catching_nudge(combat: Combat, target: Monster) -> Dictionary:
	var slot := ready_nudge_slot(combat)
	if slot < 0 or target == null or combat.dice.is_empty():
		return {}
	var amount := int(slot_def(combat.cfg, combat.player, slot).amount)
	for i in combat.dice.size():
		for delta in [-amount, amount]:
			var nd: Array = combat.dice.duplicate()
			nd[i] = clampi(int(nd[i]) + delta, 1, 6)
			if nd[i] != combat.dice[i] and CatchRules.evaluate(nd, combat.catch_context(target)).success:
				return {"slot": slot, "die": i, "delta": delta}
	return {}

## Bonds progress for display: "●●○" toward the next rank; for an Ace "⭑⭒⭒ ●○○" toward the next
## star; "⭑⭑⭑ MAX" when fully mastered (§13.5, §13.7).
static func xp_pips(cfg: GameConfig, player: PlayerState, slot: int) -> String:
	sync_bonds(player)
	return pips(cfg, player.companions[slot], player.companion_xp[slot], player.companion_stars[slot])

## The same display for any state (the reward screen animates through in-between states).
static func pips(cfg: GameConfig, code: String, xp: int, stars: int) -> String:
	var ace := not can_rank_up(code)
	var need := xp_per_star(cfg) if ace else xp_per_level(cfg)
	var dots := "●".repeat(xp) + "○".repeat(maxi(0, need - xp))
	if not ace:
		return dots
	var st := "⭑".repeat(stars) + "⭒".repeat(maxi(0, max_stars(cfg) - stars))
	return st + (" MAX" if stars >= max_stars(cfg) else " " + dots)

## §13.8: the steps of one companion's XP fill after a win, from its reward growth entry:
## [{code, xp, stars, event}] where event is "", "level", "evolve" or "star".
static func growth_steps(cfg: GameConfig, g: Dictionary) -> Array:
	var code := str(g.from)
	var xp := int(g.xp_from)
	var stars := int(g.stars_from)
	var steps := [{"code": code, "xp": xp, "stars": stars, "event": ""}]
	for k in int(g.gain):
		var ace := not can_rank_up(code)
		if ace and stars >= max_stars(cfg):
			break
		xp += 1
		var event := ""
		if xp >= (xp_per_star(cfg) if ace else xp_per_level(cfg)):
			xp = 0
			if ace:
				stars += 1
				event = "star"
			else:
				var c := Card.from_code(code)
				var b0 := band(cfg, c.rank)
				c.rank_up()
				code = c.code()
				event = "evolve" if band(cfg, c.rank) != b0 else "level"
		steps.append({"code": code, "xp": xp, "stars": stars, "event": event})
	return steps

## Tooltip line for one companion: name, ability and Bonds progress.
static func tooltip(cfg: GameConfig, player: PlayerState, slot: int) -> String:
	var d := slot_def(cfg, player, slot)
	var lines := ["%s: %s" % [title(d), d.text]]
	var xp := int(player.companion_xp[slot])
	if can_rank_up(d.code):
		var per_level := xp_per_level(cfg)
		var next := Card.from_code(d.code)
		next.rank_up()
		lines.append("Level: XP %d/%d → %s" % [xp, per_level, next.label()])
		# KAN-098: say what the levels are for – the ability only changes when the companion evolves.
		var evo := next_evolution(cfg, d.code)
		if not evo.is_empty():
			var need: int = int(evo.levels) * per_level - xp
			var nd: Dictionary = evo.def
			lines.append("%s → EVOLVES at %s into %s: %s" % [
				"Next level" if int(evo.levels) == 1 else "%d more levels (%d XP)" % [evo.levels, need],
				nd.label, nd.name, nd.text])
		else:
			var card := Card.from_code(d.code)
			var to_ace := Card.A - card.rank
			lines.append("%s → %s: then every %d XP adds a Mastery star (%s)" % [
				"Next level" if to_ace == 1 else "%d more levels" % to_ace, Card.new(Card.A, card.suit).label(),
				xp_per_star(cfg), _star_text(cfg, d.code)])
	elif can_grow(cfg, player, slot):
		lines.append("Mastery: XP %d/%d → star %d: %s" % [xp, xp_per_star(cfg), d.stars + 1, _star_text(cfg, d.code)])
	else:
		lines.append("Fully mastered")
	if can_grow(cfg, player, slot):
		lines.append("XP per win: +%d fight, +%d elite, +%d boss" % [int(cfg.get_value("companions.bonds.xp_per_win.normal", 0)),
			int(cfg.get_value("companions.bonds.xp_per_win.elite", 0)), int(cfg.get_value("companions.bonds.xp_per_win.boss", 0))])
	if player.companion_origin[slot] != d.code:
		lines.append("Caught as %s" % Card.from_code(player.companion_origin[slot]).label())
	return "\n".join(PackedStringArray(lines))

## KAN-100: what training this companion at a Rest changes, for the Train picker. "" if fully mastered.
static func train_preview(cfg: GameConfig, player: PlayerState, slot: int) -> String:
	if not can_grow(cfg, player, slot):
		return ""
	var d := slot_def(cfg, player, slot)
	var code: String = d.code
	if not can_rank_up(code):
		var after := get_def(cfg, code, int(d.stars) + 1)
		return "⭑%d Mastery: %s (now: %s)" % [int(d.stars) + 1, after.text, d.text]
	var c := Card.from_code(code)
	for k in int(cfg.get_value("companions.bonds.rest_train_ranks", 1)):
		if c.can_rank_up():
			c.rank_up()
	var nd := get_def(cfg, c.code())
	if nd.band != d.band:
		return "EVOLVES into %s %s: %s (now: %s)" % [nd.label, nd.name, nd.text, d.text]
	if not c.can_rank_up():
		return "Reaches %s: unlocks Mastery stars, each %s" % [nd.label, _star_text(cfg, code)]
	var evo := next_evolution(cfg, c.code())
	if evo.is_empty():
		return "→ %s: same ability; %d more to %s, then Mastery stars (%s each)" % [nd.label, Card.A - c.rank,
			Card.new(Card.A, c.suit).label(), _star_text(cfg, code)]
	var ed: Dictionary = evo.def
	return "→ %s: same ability for now; %s at %s into %s: %s" % [nd.label,
		"evolves next level" if int(evo.levels) == 1 else "evolves in %d levels" % int(evo.levels), ed.label, ed.name, ed.text]

## KAN-098: the first rank above `code` where the companion evolves into a new form (its ability
## numbers change): {levels, code, def}, or {} when no evolution is left (already in the top band).
static func next_evolution(cfg: GameConfig, code: String) -> Dictionary:
	var c := Card.from_code(code)
	var b0 := band(cfg, c.rank)
	var levels := 0
	while c.can_rank_up():
		c.rank_up()
		levels += 1
		if band(cfg, c.rank) != b0:
			return {"levels": levels, "code": c.code(), "def": get_def(cfg, c.code())}
	return {}

static func _star_text(cfg: GameConfig, code: String) -> String:
	return str(cfg.get_value("companions.suits.%s.star_text" % Card.SUIT_LETTERS[Card.from_code(code).suit], ""))
