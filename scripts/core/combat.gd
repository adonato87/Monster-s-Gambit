## Combat turn state machine (§3). Pure rules: the UI and bots call the action methods and read
## state; every action returns an Array of event Dictionaries describing what happened.
##
## Turn: INTENTS → DRAW → ACTION (catch attempts + card play) → ENEMY → CLEANUP → next turn,
## until WON (lineup and encounter deck empty, or boss caught) or LOST (health ≤ 0).
class_name Combat
extends RefCounted

enum Phase { NOT_STARTED, ACTION, WON, LOST }

var cfg: GameConfig
var rng: Rng
var player: PlayerState
var piles: DeckPiles
## KAN-099: what the boss sealed for this fight: {kind: relic|companion|suit|card, id, label}, or {}.
var seal := {}
## KAN-107: every seal this fight (a boss with a seal_set seals more than one); seal is the first.
var seals: Array = []

var lineup: Array[Monster] = []
var encounter_deck: Array[Monster] = []
var lineup_size := 3
## Base catch attempts per turn (player.catch_attempts, or the Act's optional override).
var base_attempts := -1
var enabled_traits: Array = Monster.ALL_TRAITS

var phase := Phase.NOT_STARTED
var turn := 0
var attempts_left := 0
## monster id → damage shown as intent this turn (§4.3).
var intents: Dictionary = {}

## Current catch attempt.
var target_id := -1
var dice: Array = []

## Monsters caught in this encounter, in catch order (Regenerate pops from the end, §4.4).
var caught: Array[Monster] = []
var gold_gained := 0
var damage_taken := 0
## KAN-101 run highlights: times each relic helped (id → n), cards played (code → n), catch kinds.
var relic_triggers := {}
var cards_played := {}
var exact_catches := 0
var critical_catches := 0
## §15 Trophy row (KAN-130): Monsters caught since the row last emptied, in catch order. Bosses never
## enter it. When it fills, the best hand pays at once and it empties. Off when trophy_enabled is false.
var trophy_enabled := false
var trophy_row: Array[Monster] = []
## Hands scored this encounter: hand id → count (run highlights, simulator).
var trophy_hands := {}
## Full rows this encounter, hand or not (simulator: share of rows per hand).
var trophy_rows_full := 0
## The Act this fight is in (Straight Flush relics use the Act's rarity weights).
var act_index := 0

## Rule modifiers set by relics / bosses (KAN-011, KAN-012). Read every turn.
var mods := {
	"hand_size_delta": 0,
	"attempts_delta": 0,
	"damage_bonus": 0,
	"start_block": 0,
	"doubles_critical": true,
	"one_die_coin_critical_faces": [],  # KAN-102: Lucky Coin (a heads makes it a Critical)
	"exact_tolerance": 0,
	"swap_traits": false,
	"nudge_amount": -1,
	"one_die_crit_needs_confirm": false,
	"first_turn_attempts": 0,  # KAN-105: Hourglass
}
## Mods as set by relics before the fight; rule breaks are applied on top each turn.
var base_mods := {}
## Joker rule break active this turn ({} if none).
var active_rule := {}
## Remaining uses of active relics this encounter (id → uses), filled by Relics.apply_to_combat.
var relic_uses: Dictionary = {}
## Callables run at turn start, before intents: func(combat) -> Array[events]. Used by bosses.
var turn_start_hooks: Array[Callable] = []
## Callables that can adjust a catch context: func(combat, monster, ctx) -> void.
var catch_context_hooks: Array[Callable] = []
## Callables run on a successful catch: func(combat, monster, result) -> Array[events].
var catch_hooks: Array[Callable] = []
## Callables run when a catch attempt misses: func(combat, monster, result) -> Array[events] (§13).
var miss_hooks: Array[Callable] = []
## Callables run after every catch attempt that did not end the fight: func(combat, monster, result)
## -> Array[events]. Used by boss strikes (KAN-087).
var attempt_hooks: Array[Callable] = []
## Uses left per companion slot (§13): Prowler nudges, Bloomslime heals. Filled by Companions.apply_to_combat.
var companion_uses: Array = []
## Called with every player action as an Array (["roll", 2] …) so a Run can log it for saves (KAN-034).
## Monsters and cards are logged by position (lineup / hand index), not by id: ids come from global
## counters that anything creating a throwaway Card (UI previews, bots) moves on.
var recorder: Callable = Callable()

func _init(cfg_in: GameConfig, rng_in: Rng, player_in: PlayerState, monsters: Array[Monster], lineup_size_in: int) -> void:
	cfg = cfg_in
	rng = rng_in
	player = player_in
	encounter_deck = monsters.duplicate()
	lineup_size = lineup_size_in
	piles = DeckPiles.new(player.deck, rng)

# ---- queries ------------------------------------------------------------------------------------

## KAN-099: true when the boss's seal forbids playing this card (its suit is sealed).
func card_sealed(card: Card) -> bool:
	return seals.any(func(s): return str(s.kind) == "suit" and card.suit == int(s.id))

## KAN-099: true when the boss sealed this relic / companion slot for the fight.
func relic_sealed(id: String) -> bool:
	return seals.any(func(s): return str(s.kind) == "relic" and str(s.id) == id)

func companion_sealed(slot: int) -> bool:
	return seals.any(func(s): return str(s.kind) == "companion" and int(s.id) == slot)

## KAN-101: counts one use for every owned relic whose mods set `mod_key`.
func _credit_relics(mod_key: String) -> void:
	for id in player.relics:
		if not relic_sealed(id) and (Relics.get_def(cfg, id).get("mods", {}) as Dictionary).has(mod_key):
			relic_triggers[id] = int(relic_triggers.get(id, 0)) + 1

func is_over() -> bool:
	return phase == Phase.WON or phase == Phase.LOST

func hand_size() -> int:
	return maxi(0, cfg.num("player.hand_size") + int(mods.hand_size_delta))

func attempts_per_turn() -> int:
	var base := base_attempts if base_attempts >= 0 else cfg.num("player.catch_attempts")
	return maxi(0, base + int(mods.attempts_delta) + (int(mods.first_turn_attempts) if turn <= 1 else 0))

func find_monster(id: int) -> Monster:
	for m in lineup:
		if m.id == id:
			return m
	return null

func target() -> Monster:
	return find_monster(target_id)

func has_roll() -> bool:
	return not dice.is_empty()

func points_earned() -> int:
	var p := 0
	for m in caught:
		p += m.points(cfg)
	return p

func monster_damage(m: Monster) -> int:
	return m.damage(cfg, bool(mods.swap_traits), int(mods.damage_bonus))

func catch_context(m: Monster) -> CatchRules.CatchContext:
	var ctx := m.catch_context(cfg)
	ctx.doubles_critical = ctx.doubles_critical and bool(mods.doubles_critical)
	# JSON gives the faces as floats (5.0): store whole numbers.
	for f in mods.one_die_coin_critical_faces:
		if not ctx.coin_flip_faces.has(int(f)):
			ctx.coin_flip_faces.append(int(f))
	ctx.exact_tolerance = int(mods.exact_tolerance)
	for h in catch_context_hooks:
		h.call(self, m, ctx)
	return ctx

## What the current dice would do if confirmed now (the UI preview, §3 step 3.4).
func preview() -> Dictionary:
	var m := target()
	if m == null or dice.is_empty():
		return {}
	var r := CatchRules.evaluate(dice, catch_context(m))
	# Joker "6 twice in a row" (A-11, KAN-041): a one-die Critical is only a chance until the
	# confirmation roll, so `success` stays true only when the roll is also an exact match.
	if _needs_confirm(r):
		r["needs_confirm"] = true
		r["chance"] = 1.0 if r.exact else 1.0 / 6.0
		r.success = r.exact
	# KAN-102: Lucky Coin. A heads makes it a Critical (and the Joker's second 6 may still be needed).
	if r.coin_flip and not r.success:
		r["needs_coin"] = true
		r["chance"] = coin_heads_chance() * (1.0 / 6.0 if bool(mods.one_die_crit_needs_confirm) else 1.0)
	return r

## KAN-102: chance that the Lucky Coin lands heads [T].
func coin_heads_chance() -> float:
	return float(cfg.balance("catch.coin_flip_heads_chance"))

func _needs_confirm(result: Dictionary) -> bool:
	return bool(mods.one_die_crit_needs_confirm) and dice.size() == 1 and bool(result.critical)

## Success chance if the target were rolled now with n dice and no cards (UI hint).
func odds(monster_id: int, dice_count: int) -> float:
	var m := find_monster(monster_id)
	if m == null:
		return 0.0
	var ctx := catch_context(m)
	if dice_count == 1:
		# KAN-041: a one-die Critical also needs a 6 on the confirmation roll (unless it is exact too).
		# KAN-102: a Lucky Coin face catches on heads.
		var crit_p := 1.0 / 6.0 if bool(mods.one_die_crit_needs_confirm) else 1.0
		var p := 0.0
		for face in range(1, 7):
			var r := CatchRules.evaluate([face], ctx)
			if r.exact:
				p += 1.0 / 6.0
			elif r.critical:
				p += crit_p / 6.0
			elif r.coin_flip:
				p += coin_heads_chance() * crit_p / 6.0
		return p
	return CatchRules.success_probability(dice_count, ctx)

## KAN-085: every single card play that turns the current roll into a sure catch of the target
## (Fix, shift or nudge; never a reroll). [{card: uid, play}], in hand order. A query only.
func catching_plays() -> Array:
	var out := []
	var m := target()
	if m == null or dice.is_empty() or preview().get("success", false):
		return out
	var ctx := catch_context(m)
	for card in piles.hand:
		if card_sealed(card):
			continue
		for play in CardPlay.legal_plays(card, dice, cfg, int(mods.nudge_amount)):
			if play.type == "reroll" or not CardPlay.needs_dice(play):
				continue
			var nd := CardPlay.apply_dice(card, play, dice, Rng.new(0))
			var r := CatchRules.evaluate(nd, ctx)
			# Joker "6 twice" (A-11): a one-die Critical is not sure unless it is also exact.
			if r.success and not (_needs_confirm(r) and not r.exact):
				out.append({"card": card.uid, "play": play})
	return out

## KAN-081: which die a ♠ Sharpen reroll should change, so the UI can reroll without a die click.
## Picks the die whose reroll gives the most catching faces against the target (ties: lowest index).
## A query only: no state change and no RNG.
func best_reroll_die() -> int:
	if dice.size() <= 1:
		return 0
	var m := target()
	if m == null:
		return 0
	var ctx := catch_context(m)
	var best := 0
	var best_hits := -1
	for i in dice.size():
		var hits := 0
		for face in range(1, 7):
			var nd := dice.duplicate()
			nd[i] = face
			if CatchRules.evaluate(nd, ctx).success:
				hits += 1
		if hits > best_hits:
			best = i
			best_hits = hits
	return best

func total_intent() -> int:
	var t := 0
	for m in lineup:
		t += int(intents.get(m.id, 0))
	return t

# ---- flow ---------------------------------------------------------------------------------------

## Fills the lineup (A-02) and starts turn 1.
func start() -> Array:
	assert(phase == Phase.NOT_STARTED)
	base_mods = mods.duplicate(true)
	var ev := [{"type": "combat_start"}]
	ev.append_array(_refill_lineup())
	ev.append_array(_begin_turn())
	return ev

func _begin_turn() -> Array:
	turn += 1
	var ev := [{"type": "turn_start", "turn": turn}]
	for h in turn_start_hooks:
		ev.append_array(h.call(self))
	# 1. Intents
	intents.clear()
	for m in lineup:
		intents[m.id] = monster_damage(m)
	ev.append({"type": "intents", "intents": intents.duplicate()})
	# Start-of-turn block (Thick Shell)
	if int(mods.start_block) > 0:
		_credit_relics("start_block")
		player.block += int(mods.start_block)
		ev.append({"type": "block", "amount": int(mods.start_block), "source": "relic"})
	# 2. Draw
	if int(mods.hand_size_delta) > 0:
		_credit_relics("hand_size_delta")
	var drawn := piles.draw(hand_size(), rng)
	ev.append({"type": "draw", "cards": drawn.map(func(c): return c.uid)})
	# 3. Action
	attempts_left = attempts_per_turn()
	target_id = -1
	dice = []
	phase = Phase.ACTION
	return ev

func _refill_lineup() -> Array:
	var ev := []
	while lineup.size() < lineup_size and not encounter_deck.is_empty():
		var m: Monster = encounter_deck.pop_front()
		lineup.append(m)
		ev.append({"type": "monster_enters", "monster": m.id})
	return ev

# ---- player actions ---------------------------------------------------------------------------------
## Each returns an Array of events; on an illegal action it returns [{"type": "error", "reason": ...}].

static func _err(reason: String) -> Array:
	return [{"type": "error", "reason": reason}]

func _rec(action: Array) -> void:
	if recorder.is_valid():
		recorder.call(action)

func select_target(monster_id: int) -> Array:
	_rec(["target", lineup.find(find_monster(monster_id)) if find_monster(monster_id) else -1])
	if phase != Phase.ACTION:
		return _err("not in action step")
	if has_roll():
		return _err("finish the current roll first")
	if find_monster(monster_id) == null:
		return _err("no such monster")
	target_id = monster_id
	return [{"type": "target", "monster": monster_id}]

func roll(dice_count: int) -> Array:
	_rec(["roll", dice_count])
	if phase != Phase.ACTION:
		return _err("not in action step")
	if target() == null:
		return _err("select a target first")
	if has_roll():
		return _err("already rolled")
	if attempts_left <= 0:
		return _err("no catch attempts left")
	if dice_count != 1 and dice_count != 2:
		return _err("roll 1 or 2 dice")
	dice = CatchRules.roll(rng, dice_count)
	return [{"type": "roll", "dice": dice.duplicate()}]

func play_card(card_uid: int, play: Dictionary) -> Array:
	_rec(["card", piles.hand.find(piles.find_in_hand(card_uid)) if piles.find_in_hand(card_uid) else -1, play.duplicate()])
	if phase != Phase.ACTION:
		return _err("not in action step")
	var card := piles.find_in_hand(card_uid)
	if card == null:
		return _err("card not in hand")
	if card_sealed(card):
		return _err("sealed by the boss")
	var reason := CardPlay.validate(card, play, dice, cfg, int(mods.nudge_amount))
	if reason != "":
		return _err(reason)
	cards_played[card.code()] = int(cards_played.get(card.code(), 0)) + 1
	if play.type == "nudge" and absi(int(play.get("delta", 0))) > 1:
		_credit_relics("nudge_amount")
	var ev := [{"type": "card_played", "card": card_uid, "play": play.duplicate()}]
	match play.type:
		"fix", "reroll", "nudge", "shift":
			dice = CardPlay.apply_dice(card, play, dice, rng)
			ev.append({"type": "dice", "dice": dice.duplicate()})
		"guard":
			var b := CardPlay.guard_amount(card, cfg)
			player.block += b
			ev.append({"type": "block", "amount": b, "source": "card"})
		"mend":
			ev.append({"type": "heal", "amount": player.heal(CardPlay.mend_amount(card, cfg))})
		"loot":
			var g := CardPlay.loot_amount(card, cfg)
			player.gold += g
			gold_gained += g
			ev.append({"type": "gold", "amount": g, "source": "loot"})
	piles.discard_from_hand(card)
	return ev

## KAN-107: the die an active "set_die" relic (Loaded Die) would turn into a catch on the current
## roll, or -1 (not ready, sealed, no roll, or no die works).
func catching_relic_die(id: String) -> int:
	var t := target()
	if t == null or phase != Phase.ACTION or not has_roll() or int(relic_uses.get(id, 0)) <= 0 or relic_sealed(id):
		return -1
	var active: Dictionary = Relics.get_def(cfg, id).get("active", {})
	if active.get("type", "") != "set_die":
		return -1
	for i in dice.size():
		var nd: Array = dice.duplicate()
		nd[i] = int(active.face)
		if nd[i] != int(dice[i]) and CatchRules.evaluate(nd, catch_context(t)).success:
			return i
	return -1

## Uses an active relic (e.g. Loaded Die: set one die to 6, once per encounter).
func use_relic(id: String, die: int) -> Array:
	_rec(["relic", id, die])
	if phase != Phase.ACTION:
		return _err("not in action step")
	if int(relic_uses.get(id, 0)) <= 0:
		return _err("relic not ready")
	if not has_roll() or die < 0 or die >= dice.size():
		return _err("roll first")
	var active: Dictionary = Relics.get_def(cfg, id).get("active", {})
	match active.get("type", ""):
		"set_die":
			dice[die] = int(active.face)
		_:
			return _err("unknown relic ability")
	relic_uses[id] = int(relic_uses[id]) - 1
	relic_triggers[id] = int(relic_triggers.get(id, 0)) + 1
	return [{"type": "relic_used", "relic": id}, {"type": "dice", "dice": dice.duplicate()}]

## §13 Prowler: nudges one die by `delta` without a card, using one of the companion's uses.
func use_companion(slot: int, die: int, delta: int) -> Array:
	_rec(["companion", slot, die, delta])
	if phase != Phase.ACTION:
		return _err("not in action step")
	if slot < 0 or slot >= player.companions.size() or slot >= companion_uses.size():
		return _err("no such companion")
	var d := Companions.slot_def(cfg, player, slot)
	if d.effect != Companions.NUDGE:
		return _err("this companion has no active ability")
	if int(companion_uses[slot]) <= 0:
		return _err("companion not ready")
	if not has_roll() or die < 0 or die >= dice.size():
		return _err("roll first")
	if delta == 0 or absi(delta) > int(d.amount):
		return _err("nudge must be ±1..%d" % int(d.amount))
	var nd := clampi(int(dice[die]) + delta, 1, 6)
	if nd == int(dice[die]):
		return _err("die cannot move that way")
	dice[die] = nd
	companion_uses[slot] = int(companion_uses[slot]) - 1
	if absi(delta) > 1:
		_credit_relics("nudge_amount")
	return [{"type": "companion_used", "slot": slot, "code": player.companions[slot]}, {"type": "dice", "dice": dice.duplicate()}]

## Resolves the current roll against the target (§3.1).
func confirm() -> Array:
	_rec(["confirm"])
	return _confirm()

func _confirm() -> Array:
	if phase != Phase.ACTION:
		return _err("not in action step")
	if not has_roll():
		return _err("roll first")
	var m := target()
	var result := CatchRules.evaluate(dice, catch_context(m))
	attempts_left -= 1
	if attempts_left < int(mods.attempts_delta):
		_credit_relics("attempts_delta")  # an attempt only a relic gave
	var ev := []
	# KAN-102: Lucky Coin. A one-die 5 that would miss flips the coin; heads makes it a Critical.
	if result.coin_flip and not result.success:
		var heads := rng.chance(coin_heads_chance())
		ev.append({"type": "coin_flip", "die": int(dice[0]), "heads": heads})
		if heads:
			result.critical = true
			result.success = true
			_credit_relics("one_die_coin_critical_faces")
	# Joker "6 twice in a row" (A-11): a one-die Critical needs a confirmation 6.
	if _needs_confirm(result):
		var confirm_die := rng.roll_die()
		ev.append({"type": "confirm_roll", "die": confirm_die})
		if confirm_die != 6:
			result.critical = false
			result.success = result.exact
	ev.append({"type": "catch_attempt", "monster": m.id, "dice": dice.duplicate(),
		"success": result.success, "exact": result.exact, "critical": result.critical})
	if result.success:
		exact_catches += 1 if result.exact else 0
		critical_catches += 1 if result.critical else 0
	dice = []
	if result.success:
		ev.append_array(_hit(m, result))
	else:
		for h in miss_hooks:
			ev.append_array(h.call(self, m, result))
	if phase == Phase.ACTION:
		for h in attempt_hooks:
			ev.append_array(h.call(self, m, result))
	if phase == Phase.ACTION and find_monster(target_id) == null:
		target_id = -1
	return ev

func _hit(m: Monster, result: Dictionary) -> Array:
	var hit := m.register_hit()
	var ev := []
	if hit.armor_broken:
		ev.append({"type": "armor_broken", "monster": m.id})
	if not hit.caught:
		ev.append({"type": "monster_hit", "monster": m.id, "remaining": hit.remaining})
		return ev
	lineup.erase(m)
	caught.append(m)
	ev.append({"type": "caught", "monster": m.id, "points": m.points(cfg)})
	var g := m.treasure_gold(cfg, bool(mods.swap_traits))
	if g > 0:
		player.gold += g
		gold_gained += g
		ev.append({"type": "gold", "amount": g, "source": "treasure"})
	for h in catch_hooks:
		ev.append_array(h.call(self, m, result))
	if trophy_enabled and not m.is_boss and m.card != null:
		ev.append_array(_add_to_row(m))
	if m.is_boss:
		ev.append_array(_win("boss_caught"))
	elif lineup.is_empty() and encounter_deck.is_empty():
		ev.append_array(_win("cleared"))
	return ev

## §15: a caught Monster joins the Trophy row; a full row pays its best hand and empties.
func _add_to_row(m: Monster) -> Array:
	trophy_row.append(m)
	var ev := [{"type": "trophy_row", "monster": m.id, "code": m.card.code(), "row": trophy_row.map(func(t): return t.card.code())}]
	if trophy_row.size() < Trophies.row_size(cfg):
		return ev
	var cards := trophy_row.map(func(t): return t.card)
	var hand := Trophies.best_hand(cfg, cards)
	var codes := cards.map(func(c): return c.code())
	trophy_row.clear()
	trophy_rows_full += 1
	if hand == "":
		ev.append({"type": "trophy_hand", "hand": "", "cards": codes})
		return ev
	trophy_hands[hand] = int(trophy_hands.get(hand, 0)) + 1
	var pay := Trophies.payout(cfg, hand)
	var got := {"gold": 0, "block": 0, "heal": 0, "max_health": 0, "attempts": 0, "relic": ""}
	if int(pay.max_health) > 0:
		player.max_health += int(pay.max_health)
		got.max_health = int(pay.max_health)
	if int(pay.heal) > 0:
		got.heal = player.heal(int(pay.heal))
	if int(pay.block) > 0:
		player.block += int(pay.block)
		got.block = int(pay.block)
	if int(pay.attempts) > 0:
		attempts_left += int(pay.attempts)
		got.attempts = int(pay.attempts)
	var gold := int(pay.gold)
	if int(pay.relic) > 0:
		# The run's RNG (§12.2), drawn only on a Straight Flush; the relic works at once (start-of-fight
		# effects such as starting Block wait for the next fight).
		var ids := Relics.random_ids(cfg, rng, player, 1, act_index)
		if not ids.is_empty() and Relics.acquire(cfg, player, ids[0]):
			Relics.apply_one(cfg, self, ids[0])
			got.relic = ids[0]
		else:
			gold += int(pay.fallback_gold)
	if gold > 0:
		player.gold += gold
		gold_gained += gold
		got.gold = gold
	ev.append({"type": "trophy_hand", "hand": hand, "cards": codes, "paid": got})
	return ev

## Damage outside the Enemy response (boss strikes, KAN-087). Block absorbs it; may end the run.
func strike_player(amount: int, source: String) -> Array:
	var r := player.take_damage(amount)
	damage_taken += r.taken
	var ev := [{"type": "damage", "amount": amount, "blocked": r.blocked, "taken": r.taken, "source": source}]
	if player.is_dead():
		phase = Phase.LOST
		ev.append({"type": "defeat"})
	return ev

func _win(reason: String) -> Array:
	phase = Phase.WON
	piles.discard_hand()
	player.block = 0
	return [{"type": "victory", "reason": reason}]

## Ends the Action step (resolving any pending roll), then runs Enemy response and Cleanup, and
## starts the next turn unless the encounter is over.
func end_turn() -> Array:
	_rec(["end_turn"])
	if phase != Phase.ACTION:
		return _err("not in action step")
	var ev := []
	if has_roll():
		ev.append_array(_confirm())
		if is_over():
			return ev
	# 4. Enemy response
	var total := 0
	for m in lineup:
		total += int(intents.get(m.id, 0))
	if total > 0:
		var r := player.take_damage(total)
		damage_taken += r.taken
		ev.append({"type": "damage", "amount": total, "blocked": r.blocked, "taken": r.taken})
	if player.is_dead():  # A-22
		phase = Phase.LOST
		ev.append({"type": "defeat"})
		return ev
	ev.append_array(_regenerate())
	# 5. Cleanup
	piles.discard_hand()
	player.block = 0
	ev.append_array(_refill_lineup())
	# 6. Encounter check
	if lineup.is_empty() and encounter_deck.is_empty():
		ev.append_array(_win("cleared"))
		return ev
	ev.append_array(_begin_turn())
	return ev

## §4.4 Regenerate: each ♥ Monster still in the lineup returns the most recently caught Monster of
## this encounter to the bottom of the encounter deck (A-06, A-07).
## KAN-107 (playtest): at most `traits.regenerate_per_turn` Monsters come back per turn, however
## many ♥ are in the lineup (three ♥ in an Act 2 Elite undid every catch). 0 or less = no cap.
var regenerations := 0

func _regenerate() -> Array:
	var ev := []
	var cap := int(cfg.balance("traits.regenerate_per_turn", 0))
	var done := 0
	for m in lineup:
		if cap > 0 and done >= cap:
			break
		if not m.has_trait(Monster.REGENERATE, bool(mods.swap_traits)):
			continue
		var idx := caught.size() - 1
		while idx >= 0 and caught[idx].is_boss:
			idx -= 1
		if idx < 0:
			continue
		var back: Monster = caught[idx]
		caught.remove_at(idx)
		if trophy_row.has(back):  # §15: it leaves the unfinished Trophy row too
			trophy_row.erase(back)
			ev.append({"type": "trophy_row", "monster": back.id, "removed": true, "row": trophy_row.map(func(t): return t.card.code())})
		_reset_monster(back)
		encounter_deck.append(back)
		done += 1
		regenerations += 1
		ev.append({"type": "regenerate", "by": m.id, "monster": back.id})
	return ev

func _reset_monster(m: Monster) -> void:
	m.catches_needed = 1
	m.armored_intact = false
	if m.traits.has(Monster.ARMORED):
		m.catches_needed = cfg.num("traits.armored_catches")
		m.armored_intact = true

## Clears per-encounter card state (curses, A-19).
func finish() -> void:
	for c in player.deck:
		c.cursed = false
