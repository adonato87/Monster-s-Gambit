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
