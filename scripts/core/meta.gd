## Progression between runs (§14): Trainer XP and levels, perks, the Bestiary and its milestones,
## and Challenge levels. Pure: works on plain dictionaries (the profile) and run summaries; the UI
## layer (Profile) loads and saves the profile.
class_name Meta
extends RefCounted

const SUITS := ["S", "C", "H", "D"]

# ---- profile ------------------------------------------------------------------------------------

## A fresh profile. Every field is plain JSON.
static func empty_profile() -> Dictionary:
	var best := {}
	for s in SUITS:
		best[s] = {"rank": 0, "stars": 0}
	return {"trainer_xp": 0, "challenge_unlocked": 0, "runs": 0,
		"bestiary": {"caught": {}, "kept": {}, "best": best, "bosses": {}},
		"milestones": [], "last_setup": {}, "vault": Vault.empty(), "achievements": []}

## A loaded profile with any missing or broken field repaired (old or hand-edited files).
static func normalize(p) -> Dictionary:
	var out := empty_profile()
	if not p is Dictionary:
		return out
	out.trainer_xp = maxi(0, int(p.get("trainer_xp", 0)))
	out.challenge_unlocked = clampi(int(p.get("challenge_unlocked", 0)), 0, 99)
	out.runs = maxi(0, int(p.get("runs", 0)))
	var b = p.get("bestiary", {})
	if b is Dictionary:
		for k in ["caught", "kept", "bosses"]:
			if b.get(k) is Dictionary:
				for code in b[k]:
					out.bestiary[k][str(code)] = maxi(0, int(b[k][code]))
		if b.get("best") is Dictionary:
			for s in SUITS:
				var e = b.best.get(s)
				if e is Dictionary:
					out.bestiary.best[s] = {"rank": int(e.get("rank", 0)), "stars": int(e.get("stars", 0))}
	if p.get("milestones") is Array:
		out.milestones = p.milestones.map(func(x): return str(x))
	out.vault = Vault.normalize(null, p.get("vault"))  # §16; profiles from before KAN-137 start empty
	if p.get("achievements") is Array:  # §17
		out.achievements = p.achievements.map(func(x): return str(x))
	if p.get("last_setup") is Dictionary:  # JSON numbers come back as floats
		out.last_setup = {"challenge": int(p.last_setup.get("challenge", 0)), "starter": str(p.last_setup.get("starter", ""))}
	return out

# ---- Trainer Level (§14.2) ----------------------------------------------------------------------

static func levels(cfg: GameConfig) -> Array:
	return cfg.get_value("meta.trainer.levels", [{"xp": 0}])

## 1-based level for a Trainer XP total.
static func level_for(cfg: GameConfig, xp: int) -> int:
	var lv := 1
	var ls := levels(cfg)
	for i in ls.size():
		if xp >= int(ls[i].xp):
			lv = i + 1
	return lv

## XP needed for the next level, or -1 at the top.
static func next_level_xp(cfg: GameConfig, level: int) -> int:
	var ls := levels(cfg)
	return int(ls[level].xp) if level < ls.size() else -1

## The perks in effect at a level, accumulated: {starter_rank, start_gold, max_health, start_relic, title}.
static func perks(cfg: GameConfig, level: int) -> Dictionary:
	var out := {"starter_rank": 0, "start_gold": 0, "max_health": 0, "start_relic": "", "title": "Trainer"}
	var ls := levels(cfg)
	for i in mini(level, ls.size()):
		var l: Dictionary = ls[i]
		out.starter_rank = maxi(out.starter_rank, int(l.get("starter_rank", 0)))
		out.start_gold += int(l.get("start_gold", 0))
		out.max_health += int(l.get("max_health", 0))
		if str(l.get("start_relic", "")) != "":
			out.start_relic = str(l.start_relic)
		if l.has("title"):
			out.title = str(l.title)
	return out

## Trainer XP a finished run earns (milestones excluded): {total, parts: [[label, xp]]}.
static func run_xp(cfg: GameConfig, summary: Dictionary) -> Dictionary:
	var x: Dictionary = cfg.get_value("meta.trainer.xp", {})
	var parts := []
	var add := func(label: String, n: int, per: int) -> void:
		if n > 0 and per > 0:
			parts.append([label, n * per])
	add.call("%d encounters won" % int(summary.get("encounters_completed", 0)), int(summary.get("encounters_completed", 0)), int(x.get("encounter", 0)))
	add.call("%d Elites" % int(summary.get("elites_defeated", 0)), int(summary.get("elites_defeated", 0)), int(x.get("elite", 0)))
	add.call("%d bosses" % int(summary.get("bosses_defeated", 0)), int(summary.get("bosses_defeated", 0)), int(x.get("boss", 0)))
	add.call("%d evolutions" % int(summary.get("evolutions", 0)), int(summary.get("evolutions", 0)), int(x.get("evolution", 0)))
	if summary.get("result") == "victory":
		parts.append(["Victory", int(x.get("victory", 0))])
	var total := 0
	for p in parts:
		total += int(p[1])
	var ch := int(summary.get("setup", {}).get("challenge", 0))
	if ch > 0 and total > 0:
		var bonus := int(floor(total * float(cfg.get_value("meta.trainer.challenge_xp_bonus", 0.0)) * ch))
		if bonus > 0:
			parts.append(["Challenge %d bonus" % ch, bonus])
			total += bonus
	return {"total": total, "parts": parts}

# ---- Challenge levels (§14.4) -------------------------------------------------------------------

static func challenge_levels(cfg: GameConfig) -> Array:
	return cfg.get_value("meta.challenge.levels", [])

static func max_challenge(cfg: GameConfig) -> int:
	return challenge_levels(cfg).size()

## A copy of `cfg` with Challenge levels 1..n applied (n = 0 returns `cfg` itself).
static func challenge_config(cfg: GameConfig, n: int) -> GameConfig:
	n = clampi(n, 0, max_challenge(cfg))
	if n == 0:
		return cfg
	var out := cfg.duplicate_config()
	for i in n:
		for op in challenge_levels(cfg)[i].get("ops", []):
			_apply_op(out.data, str(op.path).split("."), str(op.op), op.value)
	return out

static func _apply_op(node, parts: PackedStringArray, op: String, value) -> void:
	var key := parts[0]
	var keys: Array = []
	if key == "*":
		keys = node.keys() if node is Dictionary else range(node.size())
	else:
		keys = [int(key) if node is Array else key]
	for k in keys:
		if node is Dictionary and not node.has(k):
			continue
		if parts.size() > 1:
			_apply_op(node[k], parts.slice(1), op, value)
			continue
		var cur = node[k]
		match op:
			"set": node[k] = value
			"add": node[k] = float(cur) + float(value)
			"mul":
				var v := float(cur) * float(value)
				node[k] = floorf(v) if float(cur) == floorf(float(cur)) else v  # whole numbers stay whole

# ---- run setup (§14.5) --------------------------------------------------------------------------

## Families the player may start with: those kept at least once (§14.2).
static func starter_families(profile: Dictionary) -> Array:
	var out := []
	for s in SUITS:
		for code in profile.bestiary.kept:
			if str(code).ends_with(s) and int(profile.bestiary.kept[code]) > 0:
				out.append(s)
				break
	return out

## The setup for a new run from the profile and the player's choices: challenge clamped to what is
## unlocked, the starter only if the perk and the family are available. {challenge, starter, perks}.
static func make_setup(cfg: GameConfig, profile: Dictionary, challenge := 0, starter := "") -> Dictionary:
	var level := level_for(cfg, int(profile.trainer_xp))
	var p := perks(cfg, level)
	var ch := clampi(challenge, 0, mini(int(profile.challenge_unlocked), max_challenge(cfg)))
	var st := starter if int(p.starter_rank) > 0 and starter_families(profile).has(starter) else ""
	return {"challenge": ch, "starter": st, "perks": p}

## A setup read back from a save or summary, with every field present and sane.
static func normalize_setup(cfg: GameConfig, setup) -> Dictionary:
	var out := {"challenge": 0, "starter": "", "perks": perks(cfg, 1)}
	if not setup is Dictionary:
		return out
	out.challenge = clampi(int(setup.get("challenge", 0)), 0, max_challenge(cfg))
	out.starter = str(setup.get("starter", "")) if SUITS.has(str(setup.get("starter", ""))) else ""
	var p = setup.get("perks", {})
	if p is Dictionary:
		out.perks.starter_rank = clampi(int(p.get("starter_rank", 0)), 0, 14)
		out.perks.start_gold = maxi(0, int(p.get("start_gold", 0)))
		out.perks.max_health = maxi(0, int(p.get("max_health", 0)))
		out.perks.start_relic = str(p.get("start_relic", ""))
		out.perks.title = str(p.get("title", "Trainer"))
	if out.starter != "" and int(out.perks.starter_rank) < 2:
		out.starter = ""
	return out

## Applies a setup's perks to a new run's player (before the first map). The common Relic is drawn
## from the run's own RNG (§14.5).
static func apply_setup(cfg: GameConfig, rng: Rng, player: PlayerState, setup: Dictionary) -> void:
	var p: Dictionary = setup.perks
	player.max_health += int(p.max_health)
	player.health = player.max_health
	player.gold += int(p.start_gold)
	if str(p.start_relic) != "":
		var pool := Relics.available(cfg, player).filter(func(id): return str(Relics.get_def(cfg, id).get("rarity", "")) == str(p.start_relic))
		if not pool.is_empty():
			Relics.acquire(cfg, player, rng.pick(pool))
	if setup.starter != "" and int(p.starter_rank) >= 2:
		var c := Card.new(int(p.starter_rank), Card.SUIT_LETTERS.find(setup.starter))
		Companions.keep(cfg, player, c.code())

# ---- Bestiary and recording a finished run (§14.3) ------------------------------------------------

## Records a finished run into the profile (mutates it) and returns what changed, for the summary:
## {xp_before, xp_after, level_before, level_after, run_xp, milestones: [{id, text, xp}], new_caught: [codes],
##  challenge_unlocked: n or -1, new_perks: [texts], banked: gold added to the Vault (§16.1), vault_gold,
##  achievements: newly unlocked (§17)}.
static func record_run(cfg: GameConfig, profile: Dictionary, summary: Dictionary) -> Dictionary:
	var b: Dictionary = profile.bestiary
	var xp_before := int(profile.trainer_xp)
	var level_before := level_for(cfg, xp_before)
	var new_caught := []
	for code in summary.get("caught_codes", []):
		code = str(code)
		if not b.caught.has(code):
			new_caught.append(code)
		b.caught[code] = int(b.caught.get(code, 0)) + 1
	for code in summary.get("kept_codes", []):
		b.kept[str(code)] = int(b.kept.get(str(code), 0)) + 1
	var fb = summary.get("family_best", {})
	if fb is Dictionary:
		for s in fb:
			if not b.best.has(s):
				continue
			var cur: Dictionary = b.best[s]
			var rank := int(fb[s].get("rank", 0))
			var stars := int(fb[s].get("stars", 0))
			if rank > int(cur.rank) or (rank == int(cur.rank) and stars > int(cur.stars)):
				b.best[s] = {"rank": rank, "stars": stars}
	for a in summary.get("bosses_beaten", []):
		b.bosses[str(a)] = int(b.bosses.get(str(a), 0)) + 1
	var rx := run_xp(cfg, summary)
	var reached := []
	for m in cfg.get_value("meta.bestiary.milestones", []):
		if profile.milestones.has(str(m.id)) or not _milestone_met(m, b):
			continue
		profile.milestones.append(str(m.id))
		reached.append({"id": str(m.id), "text": str(m.text), "xp": int(m.xp)})
	var gained := int(rx.total)
	for m in reached:
		gained += int(m.xp)
	profile.trainer_xp = xp_before + gained
	profile.runs = int(profile.runs) + 1
	var unlocked := -1
	var ch := int(summary.get("setup", {}).get("challenge", 0))
	if summary.get("result") == "victory" and ch >= int(profile.challenge_unlocked) and ch < max_challenge(cfg):
		profile.challenge_unlocked = ch + 1
		unlocked = ch + 1
	if not profile.has("vault"):
		profile.vault = Vault.empty()
	var banked := Vault.bank(cfg, profile.vault, int(summary.get("gold_left", 0)), ch)
	var new_achievements := Achievements.check(cfg, profile, summary)  # §17: after the profile is updated
	var level_after := level_for(cfg, int(profile.trainer_xp))
	var new_perks := []
	for i in range(level_before, level_after):
		new_perks.append(str(levels(cfg)[i].get("text", "")))
	return {"xp_before": xp_before, "xp_after": int(profile.trainer_xp), "level_before": level_before,
		"level_after": level_after, "run_xp": rx, "milestones": reached, "new_caught": new_caught,
		"challenge_unlocked": unlocked, "new_perks": new_perks, "banked": banked,
		"vault_gold": int(profile.vault.gold), "achievements": new_achievements}

static func _milestone_met(m: Dictionary, b: Dictionary) -> bool:
	match str(m.kind):
		"family_rank":
			return int(b.best.get(str(m.suit), {}).get("rank", 0)) >= int(m.rank)
		"stars":
			return b.best.values().any(func(e): return int(e.get("stars", 0)) >= int(m.stars))
		"suit_complete":
			for r in range(2, 15):
				if not b.caught.has(Card.new(r, Card.SUIT_LETTERS.find(str(m.suit))).code()):
					return false
			return true
		"boss":
			return int(b.bosses.get(str(int(m.act)), 0)) > 0
		"caught_total":
			return b.caught.size() >= int(m.count)
	return false

## Bestiary progress: cards caught out of 52.
static func caught_count(profile: Dictionary) -> int:
	return profile.bestiary.caught.size()
