## §17 Achievements (KAN-142): run facts tracked by the core, condition checks, unlocking once,
## rewards into the Vault (earn-only items put in use, gold), and the record_run report.
extends TestCase

var cfg := GameConfig.default_config()

func _summary(extra := {}) -> Dictionary:
	var s := {"result": "defeat", "encounters_completed": 0, "elites_defeated": 0, "bosses_defeated": 0,
		"evolutions": 0, "caught_codes": [], "kept_codes": [], "family_best": {}, "bosses_beaten": [],
		"setup": {"challenge": 0, "starter": ""}, "gold_left": 0}
	s.merge(extra, true)
	return s

func _ids(arr: Array) -> Array:
	return arr.map(func(a): return a.id)

func test_conditions_min_max_bool_and_relics() -> void:
	var f := {"win": true, "challenge": 3, "gold_left": 499, "lowest_health": 5, "relics": ["a", "b"]}
	assert_true(Achievements.met({"win": true, "challenge": 3}, f))
	assert_false(Achievements.met({"win": false}, f))
	assert_false(Achievements.met({"gold_left": 500}, f))
	assert_true(Achievements.met({"lowest_health": {"max": 5}}, f))
	assert_false(Achievements.met({"lowest_health": {"max": 4}}, f))
	assert_true(Achievements.met({"relics": ["a", "b"]}, f))
	assert_false(Achievements.met({"relics": ["a", "c"]}, f))

func test_first_win_unlocks_once_and_puts_the_back_in_use() -> void:
	var p := Meta.empty_profile()
	var rep := Meta.record_run(cfg, p, _summary({"result": "victory"}))
	assert_true(_ids(rep.achievements).has("first_win"), str(_ids(rep.achievements)))
	assert_true(Vault.owns(p.vault, "frostbite", "back"))
	assert_eq(str(p.vault.back), "frostbite", "earned back goes in use")
	rep = Meta.record_run(cfg, p, _summary({"result": "victory"}))
	assert_false(_ids(rep.achievements).has("first_win"), "only once")

func test_trophy_hand_aces_and_gold_rewards() -> void:
	var p := Meta.empty_profile()
	var crit := int(Achievements.get_def(cfg, "lucky_streak").when.critical_catches)
	var hands := int(Achievements.get_def(cfg, "trophy_hunter").when.hands)
	var rep := Meta.record_run(cfg, p, _summary({"trophy_hands": {"flush": 1, "straight": 2, "pair": hands - 3}, "critical_catches": crit}))
	var ids := _ids(rep.achievements)
	assert_true(ids.has("flush") and ids.has("straight") and ids.has("trophy_hunter") and ids.has("lucky_streak"), str(ids))
	assert_eq(Vault.look(p.vault, "AH"), "frostbite", "earned Ace goes in use")
	var gold := int(Achievements.get_def(cfg, "lucky_streak").reward.gold) + int(Achievements.get_def(cfg, "trophy_hunter").reward.gold)
	assert_eq(int(p.vault.gold), gold, "gold rewards, nothing banked")
	assert_eq(int(p.vault.banked_total), 0)

func test_relic_combo_needs_a_win_and_all_relics() -> void:
	var p := Meta.empty_profile()
	var relics := ["trophy_case", "copper_tooth", "merchants_token"]
	assert_false(_ids(Meta.record_run(cfg, p, _summary({"relics": relics})).achievements).has("gold_rush"), "needs a win")
	assert_false(_ids(Meta.record_run(cfg, p, _summary({"result": "victory", "relics": relics.slice(0, 2)})).achievements).has("gold_rush"))
	assert_true(_ids(Meta.record_run(cfg, p, _summary({"result": "victory", "relics": relics})).achievements).has("gold_rush"))

func test_profile_facts_unlock_from_the_profile() -> void:
	var p := Meta.empty_profile()
	for s in Card.SUIT_LETTERS:
		p.bestiary.kept["5" + s] = 1
	p.bestiary.best["H"] = {"rank": Card.A, "stars": 3}
	p.trainer_xp = 99999
	p.runs = 24
	var ids := _ids(Meta.record_run(cfg, p, _summary()).achievements)
	for id in ["four_families", "ace_trainer", "monster_master", "veteran"]:
		assert_true(ids.has(id), id + " in " + str(ids))
	assert_false(ids.has("full_bestiary"))

func test_debug_preview_does_not_save_achievements() -> void:
	var rep := Profile.preview(cfg, _summary({"result": "victory"}))
	assert_true(_ids(rep.achievements).has("first_win"), "shown in the preview")
	assert_eq(Profile.load_profile().achievements, [], "nothing saved")

func test_old_profiles_load_with_no_achievements() -> void:
	assert_eq(Meta.normalize({"trainer_xp": 3}).achievements, [])
	var p := Meta.empty_profile()
	p.achievements = ["first_win"]
	assert_eq(Meta.normalize(JSON.parse_string(JSON.stringify(p))).achievements, ["first_win"])

func test_catch_times_and_final_boss_facts() -> void:
	var p := Meta.empty_profile()
	var f := Achievements.facts(cfg, _summary(), p)
	assert_eq(f.caught_times, 0)
	assert_eq(f.final_boss_damage, 9999, "final boss not beaten")
	for si in 4:
		for rk in range(2, 15):
			p.bestiary.caught[Card.new(rk, si).code()] = 3
	p.bestiary.caught["7H"] = 5
	f = Achievements.facts(cfg, _summary({"final_boss_damage": 12}), p)
	assert_eq(f.caught_times, 3)
	assert_eq(f.final_boss_damage, 12)

func test_reward_texts() -> void:
	assert_eq(Achievements.reward_text({"deck": "ember", "item": "AS"}), "Ember A♠")
	assert_eq(Achievements.reward_text({"deck": "spectral", "item": "back"}), "Spectral card back")
	assert_eq(Achievements.reward_text({"gold": 300}), "300 Vault gold")

# ---- facts tracked by the run --------------------------------------------------------------------

func test_run_tracks_lowest_health_shop_buys_and_flawless_bosses() -> void:
	var r := Run.start(cfg, 11)
	assert_eq(r.summary().lowest_health, r.player.health, "unhurt: current health")
	r.player.take_damage(10)
	r.player.heal(5)
	assert_eq(r.summary().lowest_health, r.player.max_health - 10)
	r.player.block = 3
	r.player.take_damage(2)
	assert_eq(r.player.lowest_health, r.player.max_health - 10, "a fully blocked hit is no damage")
	assert_eq(r.summary().shop_buys, 0)
	assert_eq(r.summary().boss_damage_min, -1, "no boss beaten yet")
	assert_eq(Achievements.facts(cfg, r.summary(), Meta.empty_profile()).boss_damage, 9999, "no boss: never meets a max")
	assert_eq(r.summary().relics, [])

func test_a_bot_run_reports_every_fact() -> void:
	var r := Run.start(cfg, 21)
	Bots.play_run(r, "strong")
	var f := Achievements.facts(cfg, r.summary(), Meta.empty_profile())
	for k in ["win", "challenge", "hands", "exact_catches", "critical_catches", "companion_rank", "boss_damage",
			"gold_left", "relic_count", "lowest_health", "shop_buys", "damage_taken"]:
		assert_true(f.has(k), k)
	assert_true(int(f.damage_taken) == int(r.stats.damage_taken))
