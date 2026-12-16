extends TestCase

var cfg := GameConfig.default_config()

func test_bots_finish_runs_without_errors() -> void:
	for kind in ["simple", "strong"]:
		for s in 5:
			var r := Run.start(cfg, 500 + s)
			Bots.play_run(r, kind)
			assert_true(r.is_over(), "%s seed %d" % [kind, s])

func test_strong_beats_simple() -> void:
	var wins := {"simple": 0, "strong": 0}
	for kind in wins:
		for s in 30:
			var r := Run.start(cfg, 900 + s)
			Bots.play_run(r, kind)
			if r.screen == "victory":
				wins[kind] += 1
	assert_true(wins.strong > wins.simple, "strong %d vs simple %d" % [wins.strong, wins.simple])

# ---- companions (KAN-059, §13) -------------------------------------------------------------------

func _reward_run(offer: Array, team: Array) -> Run:
	var r := Run.start(cfg, 1)
	r.screen = "reward"
	r.reward = {"card_choices": [], "companion_choices": offer, "companion_kept": ""}
	for code in team:
		r.player.companions.append(code)
	return r

func test_simple_bot_keeps_first_offer_only_while_a_slot_is_free() -> void:
	var r := _reward_run(["9D", "KS"], [])
	Bots._keep_companion(r, "simple")
	assert_eq(r.player.companions, ["9D"] as Array[String])
	r = _reward_run(["KS"], ["2D", "3D"])
	Bots._keep_companion(r, "simple")
	assert_eq(r.player.companions, ["2D", "3D"] as Array[String], "never releases")

func test_strong_bot_keeps_the_best_and_releases_the_weakest_for_a_clear_upgrade() -> void:
	var r := _reward_run(["9D", "KS", "4C"], [])
	Bots._keep_companion(r, "strong")
	assert_eq(r.player.companions, ["KS"] as Array[String])
	r = _reward_run(["KS"], ["9H", "2D"])
	Bots._keep_companion(r, "strong")
	assert_eq(r.player.companions, ["9H", "KS"] as Array[String], "the Gemling goes")
	r = _reward_run(["3D"], ["9H", "2D"])
	Bots._keep_companion(r, "strong")
	assert_eq(r.player.companions, ["9H", "2D"] as Array[String], "not worth a swap")

func test_bots_use_a_predator_nudge_that_completes_the_catch() -> void:
	var p := PlayerState.new_run(cfg)
	p.companions.append("9S")
	var ms: Array[Monster] = [Monster.from_code("5S", cfg), Monster.from_code("8S", cfg)]
	var c := Combat.new(cfg, Rng.new(1), p, ms, 3)
	Companions.apply_to_combat(cfg, c)
	c.start()
	c.piles.discard_hand()  # no cards: only the companion can help
	var t: Monster = c.lineup[0]
	c.select_target(t.id)
	c.dice = [4]
	Bots._improve_roll(c, cfg, t, "simple")
	assert_eq(c.dice, [5])
	assert_eq(c.companion_uses[0], 1)

func test_strong_bot_trains_the_companion_that_gains_most() -> void:
	var r := Run.start(cfg, 1)
	r.player.companions.append("4D")
	r.player.companions.append("10S")  # 10 → J evolves a Prowler: the bigger gain
	assert_eq(Bots._best_train_target(r), 1)
	r.player.companions[1] = "AS"
	assert_eq(Bots._best_train_target(r), 1, "an Ace trains into a star (+1 nudge beats +1 gold rank)")
	r.player.companion_stars.assign([0, 3])
	assert_eq(Bots._best_train_target(r), 0, "a fully mastered Ace can't train")
