## Achievements (§17): checked when a finished run is recorded, from the run summary and the updated
## profile. Each unlocks once; rewards go into the Card Vault (§16). Pure: works on dictionaries.
class_name Achievements
extends RefCounted

static func list(cfg: GameConfig) -> Array:
	return cfg.get_value("achievements.list", [])

static func get_def(cfg: GameConfig, id: String) -> Dictionary:
	for a in list(cfg):
		if str(a.id) == id:
			return a
	return {}

## Everything a condition can test: this run's facts plus the profile's (already updated by the run).
static func facts(cfg: GameConfig, summary: Dictionary, profile: Dictionary) -> Dictionary:
	var f := {
		"win": summary.get("result", "") == "victory",
		"challenge": int(summary.get("setup", {}).get("challenge", 0)),
		"exact_catches": int(summary.get("exact_catches", 0)),
		"critical_catches": int(summary.get("critical_catches", 0)),
		"companion_rank": int(summary.get("companion_rank", 0)),
		"boss_damage": int(summary.get("boss_damage_min", -1)) if int(summary.get("boss_damage_min", -1)) >= 0 else 9999,
		"final_boss_damage": int(summary.get("final_boss_damage", -1)) if int(summary.get("final_boss_damage", -1)) >= 0 else 9999,
		"gold_left": int(summary.get("gold_left", 0)),
		"relic_count": (summary.get("relics", []) as Array).size(),
		"relics": (summary.get("relics", []) as Array).map(func(x): return str(x)),
		"lowest_health": int(summary.get("lowest_health", 0)),
		"shop_buys": int(summary.get("shop_buys", 0)),
		"damage_taken": int(summary.get("damage_taken", 0)),
	}
	var hands := 0
	var th: Dictionary = summary.get("trophy_hands", {})
	for h in cfg.get_value("trophies.order", []):
		f["hand_" + str(h)] = int(th.get(str(h), 0))
		hands += int(th.get(str(h), 0))
	f.hands = hands
	var b: Dictionary = profile.get("bestiary", {})
	f.trainer_level = Meta.level_for(cfg, int(profile.get("trainer_xp", 0)))
	f.caught = Meta.caught_count(profile)
	var times := 1 << 30  # every Monster caught at least this many times (0 if one is missing)
	for si in 4:
		for rk in range(2, 15):
			times = mini(times, int(b.get("caught", {}).get(Card.new(rk, si).code(), 0)))
	f.caught_times = times
	var kept := {}
	for code in b.get("kept", {}):
		kept[str(code).right(1)] = true
	f.families_kept = kept.size()
	var mastered := 0
	for s in b.get("best", {}):
		var e: Dictionary = b.best[s]
		if int(e.get("rank", 0)) >= Card.A and int(e.get("stars", 0)) >= 3:
			mastered += 1
	f.mastered = mastered
	f.runs = int(profile.get("runs", 0))
	return f

## Whether every condition in `when` holds.
static func met(when: Dictionary, f: Dictionary) -> bool:
	for k in when:
		var want = when[k]
		if k == "relics":
			for r in want:
				if not (f.relics as Array).has(str(r)):
					return false
			continue
		var have = f.get(k, 0)
		if want is bool:
			if bool(have) != want:
				return false
		elif want is Dictionary:
			if want.has("max") and int(have) > int(want.max):
				return false
			if want.has("min") and int(have) < int(want.min):
				return false
		elif int(have) < int(want):
			return false
	return true

## Unlocks every achievement the run earned (mutates profile.achievements and profile.vault).
## Returns the new ones: [{id, name, text, reward: {deck, item} or {gold}, granted: bool}].
static func check(cfg: GameConfig, profile: Dictionary, summary: Dictionary) -> Array:
	if not profile.has("achievements"):
		profile.achievements = []
	if not profile.has("vault"):
		profile.vault = Vault.empty()
	var f := facts(cfg, summary, profile)
	var out := []
	for a in list(cfg):
		if profile.achievements.has(str(a.id)) or not met(a.when, f):
			continue
		profile.achievements.append(str(a.id))
		out.append({"id": str(a.id), "name": str(a.name), "text": str(a.text), "reward": a.reward,
			"granted": reward(cfg, profile.vault, a.reward)})
	return out

## Applies a reward: an earn-only Vault item (put in use at once) or Vault gold. False if already owned.
static func reward(cfg: GameConfig, v: Dictionary, r: Dictionary) -> bool:
	if r.has("gold"):
		v.gold = int(v.gold) + int(r.gold)
		return true
	var deck := str(r.deck)
	var item := str(r.item)
	if not Vault.grant(cfg, v, deck, item):
		return false
	if item == Vault.BACK:
		Vault.set_back(v, deck)
	else:
		Vault.equip(v, item, deck)
	return true

## Short reward text for summaries and the achievements page.
static func reward_text(r: Dictionary) -> String:
	if r.has("gold"):
		return "%d Vault gold" % int(r.gold)
	var deck := str(r.deck).capitalize()
	var item := str(r.item)
	if item == Vault.BACK:
		return deck + " card back"
	return "%s %s" % [deck, Card.from_code(item).label()]
