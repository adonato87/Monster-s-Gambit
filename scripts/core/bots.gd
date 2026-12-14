## Bots that play runs through the public Run/Combat API (§12.4). Used by the simulator and tests.
##  - "simple": targets the first Monster, rolls 2 dice, only plays a Fix that completes the catch,
##    dumps leftover cards into their suit power, always takes the first reward / heals at rests.
##  - "strong": picks the best target by expected value, chooses 1 or 2 dice by odds, searches card
##    plays (Fix / nudge / Loaded Die) for a success, rerolls as a last resort, buys and upgrades.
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
				r.take_reward(_choose_card(r, kind))
			"shop":
				if kind == "strong":
					_shop(r)
				r.leave_node()
			"treasure":
				r.leave_node()
			"rest":
				if kind == "strong" and r.player.health > r.player.max_health * 0.7:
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
			for card in c.piles.hand.duplicate():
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
		if score > best_score:
			best_score = score
			best = m
	return best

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
	var nudge := int(c.mods.nudge_amount)
	# Search single plays, then pairs, for a success (deterministic plays only).
	for card in c.piles.hand.duplicate():
		for play in CardPlay.legal_plays(card, c.dice, cfg, nudge):
			if play.type == "reroll" or not CardPlay.needs_dice(play):
				continue
			var nd := CardPlay.apply_dice(card, play, c.dice, Rng.new(0))
			if CatchRules.evaluate(nd, c.catch_context(t)).success:
				c.play_card(card.uid, play)
				return
	if kind != "strong":
		return
	var hand := c.piles.hand.duplicate()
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
	if int(c.relic_uses.get("loaded_die", 0)) > 0:
		for i in c.dice.size():
			var nd := c.dice.duplicate()
			nd[i] = 6
			if CatchRules.evaluate(nd, c.catch_context(t)).success:
				c.use_relic("loaded_die", i)
				return
	for card in c.piles.hand.duplicate():  # last resort: reroll with a spade
		if card.suit == Card.Suit.SPADES and not card.cursed:
			c.play_card(card.uid, {"type": "reroll", "die": 0})
			return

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

static func _best_upgrade_target(p: PlayerState) -> Card:
	for c in p.deck:
		if c.rank >= 10 and c.rank < Card.A:
			return c
	return null

static func _shop(r: Run) -> void:
	if r.player.health < r.player.max_health * 0.6:
		r.shop_buy("heal", 0)
	for i in r.shop.relics.size():
		r.shop_buy("relic", i)
	for i in r.shop.cards.size():
		if Card.from_code(r.shop.cards[i].code).is_ace():
			r.shop_buy("card", i)
