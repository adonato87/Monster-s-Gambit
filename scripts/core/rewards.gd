## Encounter rewards (§4.5, §5.2) and the card draft (§6.1).
class_name Rewards
extends RefCounted

## Rolls the rewards for a won encounter. Gold is applied immediately; the card choice and relic
## are returned for the player/UI ({} relic → none).
## Returns {gold, point_gold, bonus_gold, relic_gold, card_choices: [codes], relic: id, heal_next_act}.
static func grant(cfg: GameConfig, rng: Rng, player: PlayerState, type: String, act_index: int, points: int) -> Dictionary:
	var point_gold := points * cfg.num("rewards.point_gold_multiplier")
	var relic_gold := Relics.encounter_end_gold(cfg, player, points)
	var bonus := 0
	match type:
		Encounter.ELITE:
			bonus = cfg.num("rewards.elite_gold")
		Encounter.BOSS:
			bonus = cfg.num("rewards.boss_gold")
	var gold := point_gold + relic_gold + bonus
	player.gold += gold
	var rare := type == Encounter.BOSS
	var out := {
		"gold": gold, "point_gold": point_gold, "bonus_gold": bonus, "relic_gold": relic_gold,
		"card_choices": draft(cfg, rng, act_index, cfg.num("rewards.draft_choices"), rare),
		"relic": "",
		"relic_choices": [],  # KAN-104: a Boss offers relics to pick one from (Run.pick_relic)
		"heal_next_act": type == Encounter.BOSS and bool(cfg.balance("rewards.boss_heal_to_full_on_next_act")),
	}
	# KAN-106: an Elite gives a relic only some of the time [T rewards.elite_relic_chance].
	var elite_chance := float(cfg.balance("rewards.elite_relic_chance", 1.0))
	if type == Encounter.ELITE and (elite_chance >= 1.0 or rng.chance(elite_chance)):
		var ids := Relics.random_ids(cfg, rng, player, 1, act_index)
		if not ids.is_empty():
			out.relic = ids[0]
			Relics.acquire(cfg, player, ids[0])
	elif type == Encounter.BOSS:
		out.relic_choices = Relics.random_ids(cfg, rng, player, cfg.num("rewards.boss_relic_choices"), act_index)
	return out

## n distinct card codes from the Act's reward pool (weighted by rank) or the rare pool.
static func draft(cfg: GameConfig, rng: Rng, act_index: int, n: int, rare := false) -> Array:
	var weights: Dictionary = {}
	if rare:
		for r in cfg.balance("rewards.rare_ranks"):
			weights[r] = 1
	else:
		weights = cfg.act(act_index).reward_rank_weights
	var out := []
	var guard := 0
	while out.size() < n and guard < 500:
		guard += 1
		var code: String = str(rng.weighted_key(weights)) + Card.SUIT_LETTERS[rng.range_int(0, 3)]
		if not out.has(code):
			out.append(code)
	return out

## Adds the chosen card to the permanent deck. "" = skip.
static func take_card(player: PlayerState, code: String) -> Card:
	if code == "":
		return null
	var c := Card.from_code(code)
	player.deck.append(c)
	return c
