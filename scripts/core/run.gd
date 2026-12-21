## A whole run (§11): Acts, maps, node flow, rewards, and the victory/defeat summaries.
## Screens: "map" → (combat → reward) | shop | rest | treasure → "map" … → "victory" | "defeat".
class_name Run
extends RefCounted

var cfg: GameConfig
var seed_value: int
var rng: Rng
var player: PlayerState
var act_index := 0
var map: ActMap
## Current node id on the map (-1 before the first choice of an Act).
var current_node := -1
var screen := "map"

var combat: Combat
var encounter_def := {}
var reward := {}      # pending reward from Rewards.grant (card_choices etc.)
var shop := {}        # current shop stock
var treasure := {}    # result of the current treasure
## Every action taken this run, in order (KAN-034). Seed + actions replay to the same state (§12.2).
var actions: Array = []
## §14.5: Challenge level, starter family and Trainer perks, fixed at the start. cfg already has the
## Challenge changes applied.
var setup := {}

## 2: companions (KAN-058) add actions and change the fingerprint. 3: Bonds XP (KAN-062).
## 4: Mastery stars (KAN-068) change the fingerprint. 5: run setup (KAN-070, §14.5).
## 6: stage ladder (KAN-082) changes generated encounter decks.
## 7: no back-to-back Rests/Shops (KAN-086) changes generated maps.
## 8: the Trophy row (KAN-130) pays out during fights.
const SAVE_VERSION := 8
## Largest whole number a JSON (double) value holds exactly (KAN-054).
const MAX_EXACT_SEED := 9007199254740992.0

var stats := {
	"points": 0, "monsters_caught": 0, "gold_earned": 0, "cards_acquired": 0,
	"bosses_defeated": 0, "encounters_completed": 0, "highest_act": 1,
	"damage_taken": 0, "turns": 0,
	# §14.3 Bestiary inputs
	"elites_defeated": 0, "evolutions": 0, "caught_codes": [], "kept_codes": [], "bosses_beaten": [],
	"family_best": {},
	# KAN-101 run highlights
	"relic_uses": {}, "cards_played": {}, "exact_catches": 0, "critical_catches": 0,
	# §15 Trophy row (KAN-130): hand id → times scored
	"trophy_hands": {}, "trophy_rows": 0,
	# §17 achievement facts (KAN-142)
	"shop_buys": 0, "boss_damage_min": -1, "final_boss_damage": -1,
}

## A seed from typed text (title screen, --seed): whole numbers as they are, anything else (words,
## or digits too long for a 64-bit number, KAN-054) hashed into a seed.
static func seed_from_text(text: String) -> int:
	var s := text.strip_edges()
	if s.is_valid_int() and s.lstrip("+-").length() <= 18:
		return int(s)
	return Rng.hash_string(s)

static func start(cfg_in: GameConfig, seed_in: int, setup_in = {}) -> Run:
	var r := Run.new()
	r.setup = Meta.normalize_setup(cfg_in, setup_in)
	r.cfg = Meta.challenge_config(cfg_in, int(r.setup.challenge))
	# KAN-054: the Rng only uses the low 32 bits, so store the seed in that form. Larger numbers
	# play the same run but don't survive the JSON save (floats are exact only up to 2^53).
	r.seed_value = seed_in & Rng.MASK32
	r.rng = Rng.new(seed_in)
	r.player = PlayerState.new_run(r.cfg)  # §11.1
	Meta.apply_setup(r.cfg, r.rng, r.player, r.setup)  # §14.5
	r._note_family_best()
	r._begin_act(0)
	return r

func _begin_act(a: int) -> void:
	act_index = a
	stats.highest_act = maxi(int(stats.highest_act), a + 1)
	map = ActMap.generate(cfg, rng, a)
	current_node = -1
	screen = "map"

## Node ids the player may enter next.
func available_nodes() -> Array:
	if screen != "map":
		return []
	return map.start_ids() if current_node < 0 else map.node(current_node).next

func is_over() -> bool:
	return screen == "victory" or screen == "defeat"

## Moves onto a node and opens its screen. Returns "" or a reason.
func enter_node(id: int) -> String:
	actions.append(["enter", id])
	if not available_nodes().has(id):
		return "not reachable"
	current_node = id
	var t: String = map.node(id).type
	match t:
		"normal", "elite":
			var first: bool = act_index == 0 and map.node(id).row == 0 and bool(cfg.get_value("encounters.use_first_fight", false))
			encounter_def = Encounter.fixed(cfg, "first_fight") if first else Encounter.generate(cfg, rng, act_index, t, "", int(map.node(id).row))
			_start_combat()
		"boss":
			encounter_def = Bosses.encounter_def(cfg, rng, act_index)
			_start_combat()
		"shop":
			shop = Services.make_shop(cfg, rng, player, act_index)
			screen = "shop"
		"rest":
			screen = "rest"
		"treasure":
			var gold_before := player.gold
			var cards_before := player.deck.size()
			treasure = Services.open_treasure(cfg, rng, player, act_index)
			stats.gold_earned += maxi(0, player.gold - gold_before)
			stats.cards_acquired += player.deck.size() - cards_before
			screen = "treasure"
	return ""

func _start_combat() -> void:
	combat = Encounter.make_combat(cfg, rng, player, encounter_def)
	combat.recorder = func(a: Array): actions.append(["c"] + a)
	if encounter_def.get("type", "") == Encounter.BOSS:
		Bosses.choose_seal(cfg, rng, combat)  # KAN-099
	Relics.apply_to_combat(cfg, combat)
	Companions.apply_to_combat(cfg, combat)
	screen = "combat"

## Starts the combat (returns its first events). Separate so the UI can animate them.
func start_combat() -> Array:
	actions.append(["start_combat"])
	return combat.start()

## Call after the combat reports victory or defeat.
func finish_combat() -> void:
	actions.append(["finish_combat"])
	stats.turns += combat.turn
	stats.damage_taken += combat.damage_taken
	stats.gold_earned += combat.gold_gained
	_add_counts(stats.relic_uses, combat.relic_triggers)
	_add_counts(stats.cards_played, combat.cards_played)
	_add_counts(stats.trophy_hands, combat.trophy_hands)
	stats.trophy_rows += combat.trophy_rows_full
	stats.exact_catches += combat.exact_catches
	stats.critical_catches += combat.critical_catches
	if combat.phase == Combat.Phase.LOST:
		screen = "defeat"
		return
	combat.finish()
	var pts := combat.points_earned()
	stats.points += pts
	stats.monsters_caught += combat.caught.size()
	stats.encounters_completed += 1
	var type: String = encounter_def.get("type", Encounter.NORMAL)
	if type == Encounter.BOSS:
		stats.bosses_defeated += 1
		stats.bosses_beaten.append(act_index)
		var bd := int(stats.boss_damage_min)
		stats.boss_damage_min = combat.damage_taken if bd < 0 else mini(bd, combat.damage_taken)
		if act_index == cfg.act_count() - 1:
			stats.final_boss_damage = combat.damage_taken
	elif type == Encounter.ELITE:
		stats.elites_defeated += 1
	for m in combat.caught:
		if not m.is_boss and m.card != null:
			stats.caught_codes.append(m.card.code())
	reward = Rewards.grant(cfg, rng, player, type, act_index, pts)
	reward["relic_heal"] = player.heal(Relics.encounter_end_heal(cfg, player, combat.caught.size()))  # KAN-105
	stats.gold_earned += int(reward.gold)
	if int(reward.relic_gold) > 0:
		for id in player.relics:
			if int(Relics.get_def(cfg, id).get("encounter_end", {}).get("gold_per_point", 0)) > 0 or int(Relics.get_def(cfg, id).get("encounter_end", {}).get("gold", 0)) > 0:
				stats.relic_uses[id] = int(stats.relic_uses.get(id, 0)) + 1
	# §13.5 Bonds: the team gains XP first, so a Monster kept from this fight starts at 0.
	var before := []
	for i in player.companions.size():
		before.append({"code": player.companions[i], "xp": player.companion_xp[i] if i < player.companion_xp.size() else 0,
			"stars": player.companion_stars[i] if i < player.companion_stars.size() else 0,
			"grows": Companions.can_grow(cfg, player, i)})
	reward["companion_levels"] = Companions.grant_xp(cfg, player, type)
	# §13.8: what each companion gained, for the reward screen's XP fill.
	var growth := []
	for i in before.size():
		growth.append({"slot": i, "from": before[i].code, "xp_from": before[i].xp, "stars_from": before[i].stars,
			"gain": int(cfg.get_value("companions.bonds.xp_per_win." + type, 0)) if before[i].grows else 0,
			"to": player.companions[i], "xp": player.companion_xp[i], "stars": player.companion_stars[i]})
	reward["companion_growth"] = growth
	stats.evolutions += reward.companion_levels.filter(func(e): return e.evolved).size()
	_note_family_best()
	# §13.2: keep one caught Monster (not after the final boss: the run ends there).
	var final_boss := type == Encounter.BOSS and act_index + 1 >= cfg.act_count()
	reward["companion_choices"] = [] if final_boss else Companions.offer(cfg, combat.caught)
	reward["companion_kept"] = ""
	screen = "reward"
	if final_boss:
		# KAN-101: the run is won; no card pick or "next Act" screen, straight to the summary.
		reward = {}
		screen = "victory"

## KAN-104: takes one of the Boss's offered relics. Required before leaving a Boss reward.
func pick_relic(id: String) -> String:
	actions.append(["pick_relic", id])
	if screen != "reward":
		return "no reward"
	if str(reward.get("relic", "")) != "":
		return "already picked a relic"
	if not reward.get("relic_choices", []).has(id):
		return "not offered"
	if not Relics.acquire(cfg, player, id):
		return "can't take that relic"
	reward.relic = id
	return ""

## Whether the reward still waits for a relic pick (KAN-104).
func relic_pick_pending() -> bool:
	return screen == "reward" and not reward.get("relic_choices", []).is_empty() and str(reward.get("relic", "")) == ""

## Takes a drafted card ("" = skip) and continues.
func take_reward(code: String) -> String:
	actions.append(["reward", code])
	if screen != "reward":
		return "no reward"
	if relic_pick_pending():
		return "choose a relic first"
	if code != "":
		if not reward.card_choices.has(code):
			return "not offered"
		Rewards.take_card(player, code)
		stats.cards_acquired += 1
	var was_boss: bool = encounter_def.get("type", "") == Encounter.BOSS
	reward = {}
	if was_boss:
		if act_index + 1 >= cfg.act_count():
			screen = "victory"
		else:
			player.heal(player.max_health)  # §5.2 heal to full when moving to the next Act
			_begin_act(act_index + 1)
	else:
		screen = "map"
	return ""

## §13: keeps one offered Monster as a companion. With a full team, `replace_slot` is released.
## Optional, at most once per reward, before taking or skipping the card.
func keep_companion(code: String, replace_slot := -1) -> String:
	actions.append(["keep", code, replace_slot])
	if screen != "reward":
		return "no reward"
	if str(reward.get("companion_kept", "")) != "":
		return "already kept one"
	if not reward.get("companion_choices", []).has(code):
		return "not offered"
	var err := Companions.keep(cfg, player, code, replace_slot)
	if err == "":
		reward.companion_kept = code
		stats.kept_codes.append(code)
		_note_family_best()
	return err

## §14.3: the best rank (and stars) each family reached on this run's team.
func _note_family_best() -> void:
	Companions.sync_bonds(player)
	for i in player.companions.size():
		var c := Card.from_code(player.companions[i])
		var s: String = Card.SUIT_LETTERS[c.suit]
		var cur: Dictionary = stats.family_best.get(s, {"rank": 0, "stars": 0})
		var st: int = player.companion_stars[i]
		if c.rank > int(cur.rank) or (c.rank == int(cur.rank) and st > int(cur.stars)):
			stats.family_best[s] = {"rank": c.rank, "stars": st}

# ---- non-combat nodes -------------------------------------------------------------------------

func shop_buy(kind: String, index_or_uid: int, mode := "", suit := -1) -> String:
	# remove/upgrade name a deck card: logged by deck position (see Combat.recorder)
	actions.append(["shop", kind, _deck_index(index_or_uid) if kind in ["remove", "upgrade"] else index_or_uid, mode, suit])
	if screen != "shop":
		return "not in a shop"
	var cards_before := player.deck.size()
	var err := ""
	match kind:
		"card": err = Services.buy_card(shop, player, index_or_uid)
		"relic": err = Services.buy_relic(cfg, shop, player, index_or_uid)
		"heal": err = Services.buy_heal(cfg, player)
		"remove": err = Services.buy_removal(cfg, player, index_or_uid)
		"upgrade": err = Services.buy_upgrade(cfg, player, index_or_uid, mode, suit)
		_: err = "unknown item"
	if err == "" and kind == "card":
		stats.cards_acquired += player.deck.size() - cards_before
	if err == "":
		stats.shop_buys += 1  # §17 Window Shopper
	return err

## Rest: "heal", "upgrade" a card, or "train" a companion (uid = its slot, §13.5). One choice, then leave.
func rest(choice: String, uid := -1, mode := "", suit := -1) -> String:
	actions.append(["rest", choice, _deck_index(uid) if choice == "upgrade" else uid, mode, suit])
	if screen != "rest":
		return "not resting"
	var err := ""
	if choice == "heal":
		Services.rest_heal(cfg, player)
	elif choice == "upgrade":
		err = Services.rest_upgrade(player, uid, mode, suit)
	elif choice == "train":
		err = Companions.train(cfg, player, uid)
		_note_family_best()
	else:
		err = "unknown choice"
	if err == "":
		screen = "map"
	return err

func leave_node() -> String:
	actions.append(["leave"])
	if screen in ["shop", "treasure"]:
		screen = "map"
		return ""
	return "can't leave now"

# ---- summaries (§11.2, §11.3) -------------------------------------------------------------------

static func _add_counts(into: Dictionary, add: Dictionary) -> void:
	for k in add:
		into[k] = int(into.get(k, 0)) + int(add[k])

## KAN-101: the run's highlights for the summary: [{label, value}] in display order, only those that
## happened (no "Most used relic" without relics).
func highlights() -> Array:
	var out := []
	var top := func(d: Dictionary) -> String:
		var best := ""
		for k in d:
			if best == "" or int(d[k]) > int(d[best]):
				best = k
		return best
	var rid: String = top.call(stats.relic_uses)
	if rid != "":
		out.append({"label": "Most used relic", "value": "%s (%d×)" % [Relics.get_def(cfg, rid).get("name", rid), int(stats.relic_uses[rid])]})
	var cc: String = top.call(stats.cards_played)
	if cc != "":
		out.append({"label": "Favourite card", "value": "%s (played %d×)" % [Card.from_code(cc).label(), int(stats.cards_played[cc])]})
	var fam := {}
	var biggest := ""
	for code in stats.caught_codes:
		var c := Card.from_code(code)
		var n := str(cfg.get_value("companions.suits.%s.name" % Card.SUIT_LETTERS[c.suit], Card.SUIT_NAMES[c.suit]))
		fam[n] = int(fam.get(n, 0)) + 1
		if biggest == "" or c.rank > Card.from_code(biggest).rank:
			biggest = code
	var f: String = top.call(fam)
	if f != "":
		out.append({"label": "Most caught", "value": "%s (%d)" % [f, int(fam[f])]})
	if biggest != "":
		out.append({"label": "Biggest catch", "value": Card.from_code(biggest).label()})
	out.append({"label": "Exact / Critical catches", "value": "%d / %d" % [int(stats.exact_catches), int(stats.critical_catches)]})
	out.append({"label": "Damage taken", "value": str(stats.damage_taken)})
	out.append({"label": "Turns played", "value": str(stats.turns)})
	return out

func summary() -> Dictionary:
	var s := {
		"result": screen,
		"total_points": stats.points,
		"monsters_caught": stats.monsters_caught,
		"encounters_completed": stats.encounters_completed,
		"cards_acquired": stats.cards_acquired,
		"relics_collected": player.relics.size(),
		"companions": player.companions.duplicate(),
		"companions_caught_as": player.companion_origin.duplicate(),
		"companions_stars": player.companion_stars.duplicate(),
		"seed": seed_value,
		# §14: what the profile records, and the setup the run was played with.
		"setup": setup.duplicate(true),
		"bosses_defeated": stats.bosses_defeated,
		"elites_defeated": stats.elites_defeated,
		"evolutions": stats.evolutions,
		"caught_codes": stats.caught_codes.duplicate(),
		"kept_codes": stats.kept_codes.duplicate(),
		"bosses_beaten": stats.bosses_beaten.duplicate(),
		"family_best": stats.family_best.duplicate(true),
		"gold_left": player.gold,  # §16.1: banked into the Vault
		# §17 achievement facts
		"trophy_hands": stats.trophy_hands.duplicate(),
		"exact_catches": stats.exact_catches,
		"critical_catches": stats.critical_catches,
		"boss_damage_min": stats.boss_damage_min,  # least damage in a won boss fight, -1 = none
		"final_boss_damage": stats.final_boss_damage,  # damage in the won final boss fight, -1 = not won
		"shop_buys": stats.shop_buys,
		"damage_taken": stats.damage_taken,
		"relics": Array(player.relics),
		"lowest_health": player.lowest_health if player.lowest_health >= 0 else player.health,
		"companion_rank": _best_companion_rank(),
	}
	if screen == "victory":
		s["total_gold_earned"] = stats.gold_earned
	else:
		s["highest_act"] = stats.highest_act
	return s

func _best_companion_rank() -> int:
	var best := 0
	for code in player.companions:
		best = maxi(best, Card.from_code(code).rank)
	return best

# ---- save / continue (KAN-034) ------------------------------------------------------------------

## A save is the seed plus the action log; loading replays it. `check` catches a save that no longer
## replays to the same state (e.g. the balance data changed since it was written).
func to_save() -> Dictionary:
	return {"version": SAVE_VERSION, "seed": seed_value, "setup": setup.duplicate(true), "actions": actions.duplicate(true), "check": fingerprint()}

## Rebuilds a run from to_save() data (also after a JSON round trip). Returns null if it is unusable.
static func from_save(cfg_in: GameConfig, data: Dictionary) -> Run:
	if int(data.get("version", 0)) != SAVE_VERSION or not data.has("seed") or not data.get("actions") is Array:
		return null
	# KAN-054: a seed above 2^53 was rounded by JSON, so it would replay a different run.
	if not (data.seed is int or data.seed is float) or absf(float(data.seed)) > MAX_EXACT_SEED:
		return null
	var r := Run.start(cfg_in, int(data.seed), _whole_numbers(data.get("setup", {})))
	for a in _whole_numbers(data.actions):
		if not a is Array or a.is_empty() or not r.apply(a):
			return null
	if r.fingerprint() != str(data.get("check", "")):
		return null
	return r

## Applies one logged action. False if it can't apply in the current state.
func apply(a: Array) -> bool:
	match [str(a[0]), a.size()]:
		["enter", 2]: enter_node(int(a[1]))
		["start_combat", 1]:
			if screen != "combat" or combat == null or combat.phase != Combat.Phase.NOT_STARTED:
				return false
			start_combat()
		["finish_combat", 1]:
			if screen != "combat" or combat == null or not combat.is_over():
				return false
			finish_combat()
		["reward", 2]: take_reward(str(a[1]))
		["pick_relic", 2]: pick_relic(str(a[1]))
		["keep", 3]: keep_companion(str(a[1]), int(a[2]))
		["shop", 5]:
			var kind := str(a[1])
			shop_buy(kind, _deck_uid(int(a[2])) if kind in ["remove", "upgrade"] else int(a[2]), str(a[3]), int(a[4]))
		["rest", 5]: rest(str(a[1]), _deck_uid(int(a[2])) if str(a[1]) == "upgrade" else int(a[2]), str(a[3]), int(a[4]))
		["leave", 1]: leave_node()
		_:
			if a[0] != "c" or screen != "combat" or combat == null or combat.phase == Combat.Phase.NOT_STARTED:
				return false
			return _apply_combat(a.slice(1))
	return true

func _apply_combat(a: Array) -> bool:
	match [str(a[0]) if a.size() > 0 else "", a.size()]:
		["target", 2]:
			var i := int(a[1])
			combat.select_target(combat.lineup[i].id if i >= 0 and i < combat.lineup.size() else -1)
		["roll", 2]: combat.roll(int(a[1]))
		["card", 3]:
			if not a[2] is Dictionary:
				return false
			var i := int(a[1])
			var hand := combat.piles.hand
			combat.play_card(hand[i].uid if i >= 0 and i < hand.size() else -1, a[2])
		["relic", 3]: combat.use_relic(str(a[1]), int(a[2]))
		["companion", 4]: combat.use_companion(int(a[1]), int(a[2]), int(a[3]))
		["confirm", 1]: combat.confirm()
		["end_turn", 1]: combat.end_turn()
		_: return false
	return true

func _deck_index(uid: int) -> int:
	for i in player.deck.size():
		if player.deck[i].uid == uid:
			return i
	return -1

func _deck_uid(i: int) -> int:
	return player.deck[i].uid if i >= 0 and i < player.deck.size() else -1

## A short summary of the run state used to check a replay.
func fingerprint() -> String:
	var deck := player.deck.map(func(c): return c.code())
	return "%s|%d|%d|%d/%d|%d|%d|%s|%s|%s|%d" % [screen, act_index, current_node, player.health, player.max_health,
		player.gold, int(stats.points), ",".join(PackedStringArray(deck)), ",".join(PackedStringArray(player.relics)),
		",".join(PackedStringArray(player.companions)) + ":" + ",".join(PackedStringArray(player.companion_xp.map(func(x): return str(x)))) + ":" + ",".join(PackedStringArray(player.companion_stars.map(func(x): return str(x)))),
		actions.size()]

## JSON turns every number into a float; logged actions only ever hold whole numbers.
static func _whole_numbers(v):
	if v is float and v == floorf(v):
		return int(v)
	if v is Array:
		return v.map(func(x): return _whole_numbers(x))
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = _whole_numbers(v[k])
		return d
	return v
