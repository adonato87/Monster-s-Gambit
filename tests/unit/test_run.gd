extends TestCase

var cfg := GameConfig.default_config()

## Plays a combat with a simple policy: 2 dice at the lowest-value target, Fix if it completes an
## exact total, otherwise Guard/Mend/Loot.
static func play_combat(r: Run) -> void:
	var c := r.combat
	while not c.is_over() and c.turn < 80:
		while c.attempts_left > 0 and not c.is_over():
			var t: Monster = c.lineup[0]
			c.select_target(t.id)
			c.roll(2)
			for card in c.piles.hand.duplicate():
				if c.preview().success:
					break
				for play in CardPlay.legal_plays(card, c.dice, r.cfg):
					if play.type == "fix":
						var nd := CardPlay.apply_dice(card, play, c.dice, Rng.new(0))
						if CatchRules.evaluate(nd, c.catch_context(t)).success:
							c.play_card(card.uid, play)
							break
			c.confirm()
		if not c.is_over():
			for card in c.piles.hand.duplicate():
				var p := CardPlay.power_name(card)
				if p != "sharpen":
					c.play_card(card.uid, {"type": p})
			c.end_turn()

static func autoplay(r: Run, steps := 400) -> void:
	for i in steps:
		if r.is_over():
			return
		match r.screen:
			"map":
				r.enter_node(r.available_nodes()[0])
			"combat":
				r.start_combat()
				play_combat(r)
				r.finish_combat()
			"reward":
				r.take_reward(r.reward.card_choices[0] if not r.reward.card_choices.is_empty() else "")
			"shop", "treasure":
				r.leave_node()
			"rest":
				r.rest("heal")

func test_new_run_state() -> void:
	var r := Run.start(cfg, 1)
	assert_eq(r.player.health, 30)
	assert_eq(r.player.gold, 0)
	assert_eq(r.player.deck.size(), 5)
	assert_eq(r.player.relics.size(), 0)
	assert_eq(r.act_index, 0)
	assert_eq(r.screen, "map")
	assert_eq(r.available_nodes(), r.map.start_ids())

func test_cannot_skip_ahead() -> void:
	var r := Run.start(cfg, 2)
	assert_ne(r.enter_node(r.map.boss_id()), "")

func test_first_node_is_combat_with_first_fight() -> void:
	var r := Run.start(cfg, 3)
	r.enter_node(r.available_nodes()[0])
	assert_eq(r.screen, "combat")
	assert_eq(r.encounter_def.id, "first_fight")

func test_runs_finish_and_summaries() -> void:
	var results := {}
	for s in 6:
		var r := Run.start(cfg, 100 + s)
		autoplay(r)
		assert_true(r.is_over(), "seed %d finished" % s)
		results[r.screen] = true
		var sm := r.summary()
		for k in ["total_points", "monsters_caught", "encounters_completed", "cards_acquired", "relics_collected", "seed"]:
			assert_true(sm.has(k), k)
		if r.screen == "victory":
			assert_true(sm.has("bosses_defeated") and sm.has("total_gold_earned"))
			assert_eq(sm.bosses_defeated, 3)
		else:
			assert_true(sm.has("highest_act"))
	assert_true(results.size() >= 1)

func test_act_transition_heals_and_new_map() -> void:
	var r := Run.start(cfg, 7)
	# jump straight to the boss for the test
	r.current_node = r.map.rows[6][0]
	r.enter_node(r.map.boss_id())
	r.start_combat()
	var boss: Monster = r.combat.lineup.filter(func(m): return m.is_boss)[0]
	for i in boss.catches_needed:
		r.combat.attempts_left = 3
		r.combat.select_target(boss.id)
		r.combat.roll(1)
		r.combat.dice = [6]
		r.combat.confirm()
	assert_eq(r.combat.phase, Combat.Phase.WON)
	r.player.health = 5
	r.finish_combat()
	assert_eq(r.screen, "reward")
	assert_ne(r.reward.relic, "")
	r.take_reward("")
	assert_eq(r.act_index, 1)
	assert_eq(r.player.health, r.player.max_health)
	assert_eq(r.screen, "map")
	assert_eq(r.current_node, -1)

func test_deterministic_runs() -> void:
	var a := Run.start(cfg, 42)
	var b := Run.start(cfg, 42)
	autoplay(a)
	autoplay(b)
	assert_eq(a.summary(), b.summary())
	assert_eq(a.player.deck.map(func(c): return c.code()), b.player.deck.map(func(c): return c.code()))

func test_shop_and_rest_flow() -> void:
	var r := Run.start(cfg, 9)
	r.screen = "shop"
	r.shop = Services.make_shop(cfg, r.rng, r.player, 0)
	r.player.gold = 100
	assert_eq(r.shop_buy("card", 0), "")
	assert_eq(r.stats.cards_acquired, 1)
	assert_eq(r.leave_node(), "")
	r.screen = "rest"
	r.player.health = 10
	assert_eq(r.rest("heal"), "")
	assert_eq(r.player.health, 19)
	assert_eq(r.screen, "map")
