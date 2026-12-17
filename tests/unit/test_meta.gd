## §14 progression between runs (KAN-070): Trainer XP and levels, perks, Bestiary, milestones,
## Challenge levels, and the run setup in saves.
extends TestCase

var cfg := GameConfig.default_config()

func _summary(extra := {}) -> Dictionary:
	var s := {"result": "defeat", "encounters_completed": 0, "elites_defeated": 0, "bosses_defeated": 0,
		"evolutions": 0, "caught_codes": [], "kept_codes": [], "family_best": {}, "bosses_beaten": [],
		"setup": {"challenge": 0, "starter": ""}}
	s.merge(extra, true)
	return s

# ---- Trainer Level ------------------------------------------------------------------------------

func test_levels_and_perks_accumulate() -> void:
	assert_eq(Meta.level_for(cfg, 0), 1)
	assert_eq(Meta.level_for(cfg, 14), 1)
	assert_eq(Meta.level_for(cfg, 15), 2)
	assert_eq(Meta.level_for(cfg, 99999), 10)
	assert_eq(Meta.next_level_xp(cfg, 1), 15)
	assert_eq(Meta.next_level_xp(cfg, 10), -1)
	assert_eq(Meta.perks(cfg, 1), {"starter_rank": 0, "start_gold": 0, "max_health": 0, "start_relic": "", "title": "Trainer"})
	var p := Meta.perks(cfg, 9)
	assert_eq([p.starter_rank, p.start_gold, p.max_health, p.start_relic], [6, 30, 6, "common"])
	assert_eq(Meta.perks(cfg, 10).title, "Monster Master")

func test_run_xp_parts_and_challenge_bonus() -> void:
	var rx := Meta.run_xp(cfg, _summary({"encounters_completed": 10, "elites_defeated": 2, "bosses_defeated": 1, "evolutions": 1}))
	assert_eq(rx.total, 20 + 6 + 10 + 3)
	assert_eq(rx.parts.size(), 4)
	var win := Meta.run_xp(cfg, _summary({"result": "victory", "encounters_completed": 10, "setup": {"challenge": 2}}))
	assert_eq(win.total, int((20 + 15) * 1.5), "victory +15, Challenge 2 = ×1.5")
	assert_eq(Meta.run_xp(cfg, _summary()).total, 0)

# ---- Challenge levels ---------------------------------------------------------------------------

func test_challenge_config_stacks_ops_without_touching_the_base() -> void:
	assert_true(Meta.challenge_config(cfg, 0) == cfg)
	var c5 := Meta.challenge_config(cfg, 5)
	assert_eq(int(c5.balance("cards.monster_damage.6")), int(cfg.balance("cards.monster_damage.6")) + 1)
	assert_eq(int(c5.balance("cards.monster_damage.5")), int(cfg.balance("cards.monster_damage.5")), "below 6 unchanged")
	assert_eq(c5.num("player.max_health"), cfg.num("player.max_health") - 5)
	assert_eq(float(c5.balance("rest.heal_fraction")), 0.2)
	assert_eq(int(c5.balance("shop.relic_price_by_rarity.common")), int(floor(cfg.num("shop.relic_price_by_rarity.common") * 1.25)))
	assert_eq(c5.num("shop.heal_price"), 31, "25 × 1.25 rounded down")
	for i in cfg.act_count():
		assert_eq(int(c5.act(i).lineup_size), int(cfg.act(i).lineup_size) + 1)
	assert_eq(cfg.num("player.max_health"), 44, "base config untouched")
	var c1 := Meta.challenge_config(cfg, 1)
	assert_eq(c1.num("player.max_health"), 44, "level 1 only adds damage")
	assert_eq(Meta.challenge_config(cfg, 99).num("player.max_health"), 39, "clamped to the top level")

# ---- setup ----------------------------------------------------------------------------------------

func test_make_setup_respects_unlocks() -> void:
	var prof := Meta.empty_profile()
	var s := Meta.make_setup(cfg, prof, 3, "S")
	assert_eq([s.challenge, s.starter], [0, ""], "nothing unlocked")
	prof.trainer_xp = 15
	prof.challenge_unlocked = 2
	assert_eq(Meta.make_setup(cfg, prof, 3, "S").starter, "", "never kept a Prowler")
	prof.bestiary.kept["5S"] = 1
	s = Meta.make_setup(cfg, prof, 3, "S")
	assert_eq([s.challenge, s.starter, s.perks.starter_rank], [2, "S", 2])
	assert_eq(Meta.starter_families(prof), ["S"])

func test_normalize_setup_repairs_junk() -> void:
	var n := Meta.normalize_setup(cfg, {"challenge": 77, "starter": "X", "perks": {"start_gold": -5, "starter_rank": 99}})
	assert_eq([n.challenge, n.starter, n.perks.start_gold, n.perks.starter_rank], [5, "", 0, 14])
	assert_eq(Meta.normalize_setup(cfg, "junk").challenge, 0)
	assert_eq(Meta.normalize_setup(cfg, {"starter": "S", "perks": {"starter_rank": 0}}).starter, "", "no perk, no starter")

func test_run_start_applies_setup_and_replays() -> void:
	var prof := Meta.empty_profile()
	prof.trainer_xp = 420
	prof.challenge_unlocked = 2
	prof.bestiary.kept["9H"] = 1
	var setup := Meta.make_setup(cfg, prof, 2, "H")
	var r := Run.start(cfg, 5, setup)
	var relic_hp := int(Relics.get_def(cfg, r.player.relics[0]).get("on_acquire", {}).get("max_health", 0))  # KAN-105
	assert_eq(r.player.max_health, 44 + 6 - 5 + relic_hp, "perk +6, Challenge 2 −5, plus the start relic")
	assert_eq(r.player.health, r.player.max_health)
	assert_eq(r.player.gold, 30)
	assert_eq(r.player.relics.size(), 1, "a random common Relic")
	assert_eq(Relics.get_def(cfg, r.player.relics[0]).rarity, "common")
	assert_eq(r.player.companions, ["6H"] as Array[String])
	assert_eq(r.summary().setup.challenge, 2)
	for i in 60:
		if r.is_over():
			break
		Bots.play_run(r, "strong", 1)
	var back := Run.from_save(cfg, JSON.parse_string(JSON.stringify(r.to_save())))
	assert_true(back != null, "save with a setup replays")
	assert_eq(back.fingerprint(), r.fingerprint())
	assert_eq(back.cfg.num("player.max_health"), 39, "Challenge config rebuilt from the save")

func test_same_seed_same_setup_same_run_and_default_unchanged() -> void:
	var a := Run.start(cfg, 77)
	var b := Run.start(cfg, 77, {})
	assert_eq(a.fingerprint(), b.fingerprint())
	assert_eq(a.rng.get_state(), b.rng.get_state(), "no setup = the old start, same dice")

# ---- Bestiary + record ------------------------------------------------------------------------------

func test_record_run_counts_catches_best_and_milestones() -> void:
	var prof := Meta.empty_profile()
	var rep := Meta.record_run(cfg, prof, _summary({"result": "victory", "encounters_completed": 12, "bosses_defeated": 3,
		"caught_codes": ["5S", "5S", "KD"], "kept_codes": ["5S"], "family_best": {"S": {"rank": 14, "stars": 3}},
		"bosses_beaten": [0, 1, 2]}))
	assert_eq(prof.bestiary.caught, {"5S": 2, "KD": 1})
	assert_eq(rep.new_caught, ["5S", "KD"])
	assert_eq(prof.bestiary.best.S, {"rank": 14, "stars": 3})
	var ids: Array = rep.milestones.map(func(m): return m.id)
	for id in ["evolve_S", "ace_S", "master", "boss_0", "boss_1", "boss_2"]:
		assert_true(ids.has(id), id)
	assert_false(ids.has("evolve_C"))
	assert_eq(rep.challenge_unlocked, 1, "a victory at Challenge 0 unlocks 1")
	assert_eq(prof.challenge_unlocked, 1)
	assert_true(rep.level_after > rep.level_before)
	assert_eq(rep.new_perks.size(), rep.level_after - rep.level_before)
	var again := Meta.record_run(cfg, prof, _summary({"caught_codes": ["5S"]}))
	assert_eq(again.milestones, [], "milestones count once")
	assert_eq(again.new_caught, [])
	assert_eq(prof.bestiary.caught["5S"], 3)
	assert_eq(prof.runs, 2)

func test_suit_and_full_deck_milestones() -> void:
	var prof := Meta.empty_profile()
	var codes := []
	for r in range(2, 15):
		codes.append(Card.new(r, Card.Suit.HEARTS).code())
	var rep := Meta.record_run(cfg, prof, _summary({"caught_codes": codes}))
	assert_true(rep.milestones.any(func(m): return m.id == "suit_H"))
	assert_false(rep.milestones.any(func(m): return m.id == "full_deck"))

func test_challenge_unlock_only_from_the_top_level_won() -> void:
	var prof := Meta.empty_profile()
	prof.challenge_unlocked = 3
	assert_eq(Meta.record_run(cfg, prof, _summary({"result": "victory", "setup": {"challenge": 1}})).challenge_unlocked, -1)
	assert_eq(prof.challenge_unlocked, 3)
	assert_eq(Meta.record_run(cfg, prof, _summary({"result": "victory", "setup": {"challenge": 3}})).challenge_unlocked, 4)
	prof.challenge_unlocked = 5
	assert_eq(Meta.record_run(cfg, prof, _summary({"result": "victory", "setup": {"challenge": 5}})).challenge_unlocked, -1, "capped")

func test_normalize_profile_repairs_junk() -> void:
	var p := Meta.normalize({"trainer_xp": -4, "bestiary": {"caught": {"5S": 2}, "best": {"S": {"rank": 9}}}, "milestones": ["x"]})
	assert_eq(p.trainer_xp, 0)
	assert_eq(p.bestiary.caught, {"5S": 2})
	assert_eq(p.bestiary.best.S, {"rank": 9, "stars": 0})
	assert_eq(p.bestiary.best.C, {"rank": 0, "stars": 0})
	assert_eq(Meta.normalize(null), Meta.empty_profile())

func test_run_summary_has_bestiary_fields() -> void:
	var r := Run.start(cfg, 3)
	for i in 200:
		if r.is_over():
			break
		Bots.play_run(r, "strong", 1)
	var s := r.summary()
	for k in ["caught_codes", "kept_codes", "family_best", "bosses_beaten", "elites_defeated", "evolutions", "setup", "bosses_defeated"]:
		assert_true(s.has(k), k)
	assert_eq(s.caught_codes.size(), int(s.monsters_caught) - (s.bosses_beaten.size()), "every non-boss catch listed")
