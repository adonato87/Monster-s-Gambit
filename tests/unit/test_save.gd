## KAN-034: save & continue = seed + action log, replayed through the deterministic core (§12.2).
extends TestCase

var cfg := GameConfig.default_config()

func _json(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d))

## Replays the first k logged actions of `src` into a fresh run.
func _prefix(src: Run, k: int) -> Run:
	var r := Run.start(cfg, src.seed_value)
	for i in k:
		assert_true(r.apply(src.actions[i]), "action %d applies" % i)
	return r

func test_actions_are_logged() -> void:
	var r := Run.start(cfg, 5)
	Card.from_code("AS")  # throwaway cards (UI previews, bots) must not affect the log
	r.enter_node(r.available_nodes()[0])
	r.start_combat()
	var m: Monster = r.combat.lineup[0]
	r.combat.select_target(m.id)
	r.combat.roll(2)
	r.combat.end_turn()
	assert_eq(r.actions.slice(0, 2), [["enter", r.current_node], ["start_combat"]])
	assert_eq(r.actions.slice(2), [["c", "target", 0], ["c", "roll", 2], ["c", "end_turn"]],
		"end_turn's internal confirm is not logged twice")

func test_whole_bot_runs_replay_identically() -> void:
	for kind in ["simple", "strong"]:
		for seed in [3, 11, 42]:
			var a := Run.start(cfg, seed)
			Bots.play_run(a, kind)
			assert_true(a.is_over(), "%s %d finished" % [kind, seed])
			var b := Run.from_save(cfg, _json(a.to_save()))
			assert_true(b != null, "%s %d restores" % [kind, seed])
			if b:
				assert_eq(b.fingerprint(), a.fingerprint())
				assert_eq(b.summary(), a.summary())

## Saving at any point (including mid-combat and mid-roll) and continuing gives the same run.
func test_resume_mid_run_and_continue() -> void:
	var a := Run.start(cfg, 7)
	Bots.play_run(a, "strong")
	var n := a.actions.size()
	for k in [1, 2, 5, n / 4, n / 2, n - 3]:
		var p := _prefix(a, k)
		var restored := Run.from_save(cfg, _json(p.to_save()))
		assert_true(restored != null, "restores at %d" % k)
		if restored == null:
			continue
		assert_eq(restored.fingerprint(), p.fingerprint(), "same state at %d" % k)
		if restored.combat and p.combat:
			assert_eq(restored.combat.dice, p.combat.dice)
			assert_eq(restored.combat.piles.hand.map(func(c): return c.code()), p.combat.piles.hand.map(func(c): return c.code()))
		for i in range(k, n):  # the rest of the original run plays out the same
			restored.apply(a.actions[i])
		assert_eq(restored.fingerprint(), a.fingerprint(), "same ending from %d" % k)

func test_bad_saves_are_rejected() -> void:
	var a := Run.start(cfg, 9)
	Bots.play_run(a, "simple", 40)
	var good := _json(a.to_save())
	assert_true(Run.from_save(cfg, good) != null)
	var wrong_check := good.duplicate(true)
	wrong_check.check = "nope"
	assert_eq(Run.from_save(cfg, wrong_check), null, "state mismatch")
	var wrong_version := good.duplicate(true)
	wrong_version.version = 99
	assert_eq(Run.from_save(cfg, wrong_version), null, "unknown version")
	var junk := good.duplicate(true)
	junk.actions.insert(0, ["teleport", 3])
	assert_eq(Run.from_save(cfg, junk), null, "unknown action")
	assert_eq(Run.from_save(cfg, {}), null, "empty")
	# Different balance data replays differently, so the check catches it.
	var other := cfg.duplicate_config()
	other.set_value("balance.player.max_health", 31)
	assert_eq(Run.from_save(other, good), null, "config changed since saving")

func test_savegame_file_round_trip() -> void:
	var a := Run.start(cfg, 21)
	Bots.play_run(a, "strong", 25)
	SaveGame.write(a)
	assert_true(SaveGame.exists())
	var b := SaveGame.read(cfg)
	assert_true(b != null and b.fingerprint() == a.fingerprint())
	var f := FileAccess.open(SaveGame.path, FileAccess.WRITE)
	f.store_string("{not json")
	f = null
	assert_eq(SaveGame.read(cfg), null)
	assert_false(SaveGame.exists(), "an unusable save is removed")
	Bots.play_run(a, "strong")
	SaveGame.write(a)
	assert_false(SaveGame.exists(), "a finished run leaves no save")

## KAN-054: a typed seed above 2^53 used to be rounded by the JSON save, so Continue (and Past runs)
## silently resumed a different run: another map and other draws, with a matching fingerprint.
func test_long_seed_continues_the_same_run() -> void:
	var a := Run.start(cfg, 12345678901234567)
	a.enter_node(a.available_nodes()[0])
	a.start_combat()
	var b := Run.from_save(cfg, _json(a.to_save()))
	assert_true(b != null, "the save restores")
	if b:
		assert_eq(b.seed_value, a.seed_value)
		assert_eq(b.combat.piles.hand.map(func(c): return c.code()), a.combat.piles.hand.map(func(c): return c.code()), "same hand")
		assert_eq(b.map.nodes.map(func(n): return n.type), a.map.nodes.map(func(n): return n.type), "same map")
	assert_eq(int(_json(a.summary()).seed), a.seed_value, "Past runs keeps the exact seed")

func test_seed_is_stored_in_rng_form_and_plays_the_same() -> void:
	for s in [12345678901234567, -5, 4294967296 + 7]:
		var a := Run.start(cfg, s)
		var b := Run.start(cfg, s & Rng.MASK32)
		assert_eq(a.seed_value, s & Rng.MASK32)
		assert_true(a.seed_value >= 0 and a.seed_value <= Rng.MASK32)
		Bots.play_run(a, "strong")
		Bots.play_run(b, "strong")
		assert_eq(a.fingerprint(), b.fingerprint(), "seed %d plays exactly as its 32-bit form" % s)

func test_seed_from_text() -> void:
	assert_eq(Run.seed_from_text("1234"), 1234)
	assert_eq(Run.seed_from_text("  77 "), 77)
	assert_eq(Run.seed_from_text("-5"), -5)
	assert_eq(Run.seed_from_text("monster"), Rng.hash_string("monster"))
	# 20 digits don't fit a 64-bit number: hashed instead of an engine error and a clamped value
	var big := "99999999999999999999"
	assert_eq(Run.seed_from_text(big), Rng.hash_string(big))
	assert_true(Run.seed_from_text("999999999999999999") == 999999999999999999, "18 digits still parse")

func test_old_save_with_rounded_seed_is_refused() -> void:
	var a := Run.start(cfg, 5)
	var d := _json(a.to_save())
	d.seed = 12345678901234568.0  # what an old save of a 17-digit seed holds after JSON
	assert_true(Run.from_save(cfg, d) == null, "not trusted: it would replay another run")
	d.seed = "5"
	assert_true(Run.from_save(cfg, d) == null, "a seed must be a number")

## KAN-130: the Trophy row (cards in it, hands scored, and a Straight Flush relic that joins the
## fight at once) comes back the same after Save and Continue, at any point of a run.
func test_trophy_row_survives_save_and_continue() -> void:
	var a: Run = null
	for seed in range(1, 80):
		var r := Run.start(cfg, seed)
		Bots.play_run(r, "strong")
		if int(r.stats.trophy_hands.get("straight_flush", 0)) > 0 and r.stats.trophy_hands.size() >= 4:
			a = r
			break
	assert_true(a != null, "some seed scores a Straight Flush")
	if a == null:
		return
	var n := a.actions.size()
	var checked := 0
	for k in range(1, n, 5):
		var p := _prefix(a, k)
		if p.combat == null:
			continue
		var restored := Run.from_save(cfg, _json(p.to_save()))
		assert_true(restored != null, "restores at %d" % k)
		if restored == null:
			continue
		checked += 1
		assert_eq(restored.fingerprint(), p.fingerprint(), "same state at %d" % k)
		assert_eq(restored.combat.trophy_row.map(func(m): return m.card.code()), p.combat.trophy_row.map(func(m): return m.card.code()), "same row at %d" % k)
		assert_eq(restored.combat.trophy_hands, p.combat.trophy_hands, "same hands at %d" % k)
		assert_eq(restored.combat.mods, p.combat.mods, "same relic mods at %d" % k)
		assert_eq(restored.combat.relic_uses, p.combat.relic_uses, "same relic uses at %d" % k)
		assert_eq(restored.player.relics, p.player.relics, "same relics at %d" % k)
	assert_true(checked > 20, "checked mid-fight saves (%d)" % checked)
	var b := Run.from_save(cfg, _json(a.to_save()))
	assert_eq(b.stats.trophy_hands, a.stats.trophy_hands)
	assert_eq(b.summary(), a.summary())
