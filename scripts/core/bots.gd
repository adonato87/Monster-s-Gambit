## Bots that play runs through the public Run/Combat API (§12.4). Used by the simulator and tests.
##  - "simple": targets the first Monster, rolls 2 dice, only plays a Fix that completes the catch,
##    dumps leftover cards into their suit power, always takes the first reward / heals at rests,
##    keeps the first offered companion while a slot is free and uses a Prowler nudge only when it
##    alone completes the catch.
##  - "strong": picks the best target by expected value, chooses 1 or 2 dice by odds, searches card
##    plays (Fix / nudge / Prowler / Loaded Die) for a success, rerolls as a last resort, buys and
##    upgrades, keeps the strongest companions (releasing the weakest for a clearly better one) and
##    trains a companion at healthy Rests.
class_name Bots
extends RefCounted

static func play_run(r: Run, kind: String, max_steps := 600) -> void:
	for i in max_steps:
		if r.is_over():
			return
		match r.screen:
			"map":
				r.enter_node(_choose_node(r, kind))
			"combat":
				r.start_combat()
				play_combat(r.combat, r.cfg, kind)
				r.finish_combat()
			"reward":
				if r.relic_pick_pending():
					r.pick_relic(best_relic(r.cfg, r.reward.relic_choices))
				_keep_companion(r, kind)
				r.take_reward(_choose_card(r, kind))
			"shop":
				if kind == "strong":
					_shop(r)
				r.leave_node()
			"treasure":
				r.leave_node()
			"rest":
				if kind == "strong" and r.player.health > r.player.max_health * 0.7:
					var slot := _best_train_target(r)
					if slot >= 0 and r.rest("train", slot) == "":
						continue
					var c := _best_upgrade_target(r.player)
					if c != null and r.rest("upgrade", c.uid, "rank") == "":
						continue
				r.rest("heal")

static func play_combat(c: Combat, cfg: GameConfig, kind: String) -> void:
	while not c.is_over() and c.turn < 100:
		while c.attempts_left > 0 and not c.is_over() and not c.lineup.is_empty():
			var t := _choose_target(c, cfg, kind)
			c.select_target(t.id)
			var n := 2
			if kind == "strong":
				n = 1 if c.odds(t.id, 1) >= c.odds(t.id, 2) else 2
			c.roll(n)
			_improve_roll(c, cfg, t, kind)
			c.confirm()
		if not c.is_over():
			for card in _usable_hand(c):
				var p := CardPlay.power_name(card)
				if p != "sharpen" and CardPlay.validate(card, {"type": p}, [], cfg) == "":
					if p == "mend" and c.player.health >= c.player.max_health:
						p = ""
					if p != "":
						c.play_card(card.uid, {"type": p})
			c.end_turn()

static func _choose_target(c: Combat, cfg: GameConfig, kind: String) -> Monster:
	if kind != "strong":
		return c.lineup[0]
	var boss: Monster = null
	var best: Monster = c.lineup[0]
	var best_score := -1.0
	for m in c.lineup:
		if m.is_boss:
			boss = m
		var odds := maxf(c.odds(m.id, 1), c.odds(m.id, 2))
		# value catching dangerous monsters and the boss (ends the fight)
		var score := odds * (float(c.monster_damage(m)) + m.points(cfg) * 0.5 + (6.0 if m.is_boss else 0.0)) / float(m.catches_needed)
		if _fixable(c, cfg, m):
			score += 2.0
		if hand_aware and c.trophy_enabled and not m.is_boss:
			score += odds * _row_value(c, cfg, m)
		if score > best_score:
			best_score = score
			best = m
	return best

## KAN-130: the strong bot plans Trophy hands (off = ignores the row, to measure what planning is worth).
static var hand_aware := true

## §15: what catching `m` next is worth to the Trophy row: a hand it completes (Trophies.BOT_VALUE),
## or a little for keeping a straight, flush or pair possible on the second card.
static func _row_value(c: Combat, cfg: GameConfig, m: Monster) -> float:
	var row := c.trophy_row.map(func(t): return t.card)
	var done := Trophies.completes(cfg, row, m.card)
	if done != "":
		return float(Trophies.BOT_VALUE.get(done, 0.0))
	if row.size() != 1 or Trophies.row_size(cfg) != 3:
		return 0.0
	var a: Card = row[0]
	var v := 0.0
	if a.suit == m.card.suit:
		v += 0.6
	if a.rank == m.card.rank:
		v += 0.8
	elif absi(a.rank - m.card.rank) <= 2:
		v += 0.5
	return v

## Whether some hand card could make an exact/critical catch from a typical roll.
static func _fixable(c: Combat, cfg: GameConfig, m: Monster) -> bool:
	for card in c.piles.hand:
		if card.cursed:
			continue
		if card.is_ace():
			return true
		if CardPlay.can_fix(card, cfg) and not m.is_ace() and card.rank == m.value(cfg):
			return true
	return false

static func _improve_roll(c: Combat, cfg: GameConfig, t: Monster, kind: String) -> void:
	if c.preview().success:
		return
	if _companion_nudge(c, t):  # free, so tried before spending a card
		return
	var nudge := int(c.mods.nudge_amount)
	# Search single plays, then pairs, for a success (deterministic plays only).
	for card in _usable_hand(c):
		for play in CardPlay.legal_plays(card, c.dice, cfg, nudge):
			if play.type == "reroll" or not CardPlay.needs_dice(play):
				continue
			var nd := CardPlay.apply_dice(card, play, c.dice, Rng.new(0))
			if CatchRules.evaluate(nd, c.catch_context(t)).success:
				c.play_card(card.uid, play)
				return
	if kind != "strong":
		return
	var hand := _usable_hand(c)
	for a in hand:
		for pa in CardPlay.legal_plays(a, c.dice, cfg, nudge):
			if pa.type == "reroll" or not CardPlay.needs_dice(pa):
				continue
			var d1 := CardPlay.apply_dice(a, pa, c.dice, Rng.new(0))
			for b in hand:
				if b == a:
					continue
				for pb in CardPlay.legal_plays(b, d1, cfg, nudge):
					if pb.type == "reroll" or not CardPlay.needs_dice(pb):
						continue
					if CatchRules.evaluate(CardPlay.apply_dice(b, pb, d1, Rng.new(0)), c.catch_context(t)).success:
						c.play_card(a.uid, pa)
						c.play_card(b.uid, pb)
						return
	# A card play followed by a Prowler nudge.
	if Companions.ready_nudge_slot(c) >= 0:
		for a in _usable_hand(c):
			for pa in CardPlay.legal_plays(a, c.dice, cfg, nudge):
				if pa.type == "reroll" or not CardPlay.needs_dice(pa):
					continue
				var d1 := CardPlay.apply_dice(a, pa, c.dice, Rng.new(0))
				for i in d1.size():
					for delta in [-1, 1]:
						var nd := d1.duplicate()
						nd[i] = clampi(nd[i] + delta, 1, 6)
						if nd[i] != d1[i] and CatchRules.evaluate(nd, c.catch_context(t)).success:
							c.play_card(a.uid, pa)
							c.use_companion(Companions.ready_nudge_slot(c), i, delta)
							return
	var loaded := c.catching_relic_die("loaded_die")
	if loaded >= 0:
		c.use_relic("loaded_die", loaded)
		return
	for card in _usable_hand(c):  # last resort: reroll with a spade
		if card.suit == Card.Suit.SPADES and not card.cursed:
			c.play_card(card.uid, {"type": "reroll", "die": 0})
			return

## KAN-104/105: how much the strong bot values each relic (its win-rate gain when held from the
## start, measured before the KAN-106 tuning; docs/BALANCE.md). Used as a ranking and a "worth
## buying" line; KAN-106 kept it fixed so its measurements stay comparable. Unlisted = 0.
const RELIC_VALUE := {
	"steady_hand": 38, "leech_fang": 38, "iron_hide": 32, "spiked_collar": 30, "deep_pockets": 28,
	"thick_shell": 28, "bandage_roll": 27, "hourglass": 25, "loaded_die": 20, "tortoise_charm": 20,
	"copper_tooth": 18, "glass_charm": 17, "merchants_token": 17, "whetstone": 14, "trophy_case": 10,
	"lucky_coin": 8, "heavy_satchel": 5, "near_miss": -7,
}
## The strong bot only buys relics worth at least this much (a player skips the weak trade-offs).
const RELIC_BUY_MIN := 10

static func relic_value(id: String) -> int:
	return int(RELIC_VALUE.get(id, 0))

static func best_relic(_cfg: GameConfig, ids: Array) -> String:
	var best: String = ids[0]
	for id in ids:
		if relic_value(id) > relic_value(best):
			best = id
	return best

## Uses a Prowler nudge if that alone turns the roll into a success.
static func _companion_nudge(c: Combat, t: Monster) -> bool:
	var n := Companions.catching_nudge(c, t)
	if n.is_empty():
		return false
	c.use_companion(n.slot, n.die, n.delta)
	return true

## §13 keep policy. Simple: first offer while a slot is free. Strong: best by _companion_score,
## releasing the weakest companion only for a clearly better one.
static func _keep_companion(r: Run, kind: String) -> void:
	var offer: Array = r.reward.get("companion_choices", [])
	if offer.is_empty():
		return
	Companions.sync_bonds(r.player)
	var free := r.player.companions.size() < Companions.slots(r.cfg)
	if kind != "strong":
		if free:
			r.keep_companion(offer[0])
		return
	var best: String = offer[0]
	for code in offer:
		if _companion_score(r.cfg, code) > _companion_score(r.cfg, best):
			best = code
	if free:
		r.keep_companion(best)
		return
	# Stars count: a mastered Ace is worth what it does now (§13.7).
	var held := func(i: int) -> float: return _companion_score(r.cfg, r.player.companions[i], r.player.companion_stars[i])
	var worst := 0
	for i in r.player.companions.size():
		if held.call(i) < held.call(worst):
			worst = i
	if _companion_score(r.cfg, best) > held.call(worst) + 1.0:
		r.keep_companion(best, worst)

## Rough value of a companion for the strong bot: per-use worth × uses (per turn counts ~4×;
## a catch trigger limited to one suit fires ~1.5 times a fight, any catch ~6).
static func _companion_score(cfg: GameConfig, code: String, stars := 0) -> float:
	var d := Companions.get_def(cfg, code, stars)
	var per_turn := 4.0 if d.per == "turn" else 1.0
	match d.effect:
		Companions.NUDGE: return 2.5 * d.uses * per_turn
		Companions.HEAL_ON_MISS: return 1.5 * d.amount * d.uses * per_turn
		Companions.BLOCK_ON_CATCH: return 1.0 * d.amount * (1.5 if d.suit >= 0 else 6.0)
		Companions.GOLD_ON_EXACT: return 0.3 * d.amount * 3.0
	return 0.0

static func _choose_node(r: Run, kind: String) -> int:
	var opts := r.available_nodes()
	if kind != "strong":
		return opts[0]
	var pref := {"rest": 0, "shop": 1, "treasure": 2, "normal": 3, "elite": 4, "boss": 5}
	if r.player.health < r.player.max_health * 0.5:
		pref = {"rest": 0, "treasure": 1, "shop": 2, "normal": 3, "elite": 5, "boss": 5}
	else:
		pref = {"treasure": 0, "elite": 1, "normal": 2, "shop": 3, "rest": 4, "boss": 5}
	var best: int = opts[0]
	for id in opts:
		if int(pref.get(r.map.node(id).type, 9)) < int(pref.get(r.map.node(best).type, 9)):
			best = id
	return best

static func _choose_card(r: Run, kind: String) -> String:
	var choices: Array = r.reward.card_choices
	if choices.is_empty():
		return ""
	if kind != "strong":
		return choices[0]
	# Prefer Aces (wild Fix), then 6s and low ranks that Fix, then Clubs/Hearts for survival.
	var best := ""
	var best_score := -1.0
	for code in choices:
		var c := Card.from_code(code)
		var s := 0.0
		if c.is_ace(): s = 10
		elif c.rank <= 6: s = 5 + c.rank * 0.3
		elif c.suit == Card.Suit.SPADES and c.rank >= 7: s = 4
		else: s = 2
		if c.suit == Card.Suit.CLUBS or c.suit == Card.Suit.HEARTS: s += 1
		if s > best_score:
			best_score = s
			best = code
	return best

## §13.5 / §13.7: the companion whose training (+1 rank, or +1 star for an Ace) gains the most
## score (evolving counts most), or -1.
static func _best_train_target(r: Run) -> int:
	Companions.sync_bonds(r.player)
	var best := -1
	var best_gain := 0.0
	for i in r.player.companions.size():
		if not Companions.can_grow(r.cfg, r.player, i):
			continue
		var code: String = r.player.companions[i]
		var stars: int = r.player.companion_stars[i]
		var gain := 0.0
		if Companions.can_rank_up(code):
			var c := Card.from_code(code)
			c.rank_up()
			gain = _companion_score(r.cfg, c.code()) - _companion_score(r.cfg, code)
		else:
			gain = _companion_score(r.cfg, code, stars + 1) - _companion_score(r.cfg, code, stars)
		if gain > best_gain or best < 0:
			best_gain = gain
			best = i
	return best

static func _best_upgrade_target(p: PlayerState) -> Card:
	for c in p.deck:
		if c.rank >= 10 and c.rank < Card.A:
			return c
	return null

static func _shop(r: Run) -> void:
	if r.player.health < r.player.max_health * 0.6:
		r.shop_buy("heal", 0)
	for i in r.shop.relics.size():
		if relic_value(r.shop.relics[i].id) >= RELIC_BUY_MIN:
			r.shop_buy("relic", i)
	for i in r.shop.cards.size():
		if Card.from_code(r.shop.cards[i].code).is_ace():
			r.shop_buy("card", i)

## Hand cards the bot may play (KAN-099: not those of a suit the boss sealed).
static func _usable_hand(c: Combat) -> Array:
	return c.piles.hand.filter(func(card): return not c.card_sealed(card))
