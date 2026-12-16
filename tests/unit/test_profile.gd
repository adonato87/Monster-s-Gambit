## §14.1 profile storage and the end-of-run progress report (KAN-071).
extends TestCase

var cfg := GameConfig.default_config()

func _game(autosave := true):
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	game.autosave = autosave
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	return game

func _finish(game, win: bool) -> void:
	var r: Run = game.run
	r.stats.encounters_completed = 9
	r.stats.bosses_defeated = 3 if win else 0
	r.stats.bosses_beaten = [0, 1, 2] if win else []
	r.stats.caught_codes = ["5S", "9H"]
	r.screen = "victory" if win else "defeat"
	game.show_current()

func test_profile_round_trip_and_reset() -> void:
	var p := Meta.empty_profile()
	p.trainer_xp = 77
	p.bestiary.caught["5S"] = 2
	Profile.save_profile(p)
	var back := Profile.load_profile()
	assert_eq(back.trainer_xp, 77)
	assert_eq(back.bestiary.caught, {"5S": 2})
	Profile.reset()
	assert_eq(Profile.load_profile(), Meta.empty_profile())

func test_broken_profile_file_loads_as_empty() -> void:
	var f := FileAccess.open(Profile.path, FileAccess.WRITE)
	f.store_string("{not json")
	f.close()
	assert_eq(Profile.load_profile(), Meta.empty_profile())

func test_a_finished_run_is_recorded_once_with_a_report() -> void:
	var game = _game()
	_finish(game, true)
	var rep: Dictionary = game.progress_report()
	assert_eq(int(rep.xp_before), 0)
	assert_true(int(rep.xp_after) >= 18 + 30 + 15, "fights + bosses + victory")
	assert_eq(int(rep.challenge_unlocked), 1)
	var p := Profile.load_profile()
	assert_eq(int(p.trainer_xp), int(rep.xp_after), "saved")
	assert_eq(p.bestiary.caught, {"5S": 1, "9H": 1})
	game._process(0.0)
	game.progress_report()
	assert_eq(int(Profile.load_profile().trainer_xp), int(rep.xp_after), "never counted twice")
	assert_true(RunHistory.runs().size() >= 1, "history recorded too")
	game.queue_free()

func test_debug_runs_preview_but_never_save() -> void:
	var game = _game(false)
	_finish(game, false)
	var rep: Dictionary = game.progress_report()
	assert_true(int(rep.xp_after) > 0, "a preview report")
	assert_eq(Profile.load_profile(), Meta.empty_profile(), "nothing written")
	game.queue_free()

func test_summary_shows_the_trainer_panel() -> void:
	var game = _game()
	_finish(game, true)
	var s = game.current
	assert_true(s.trainer_box != null, "panel shown")
	var texts: Array = s.trainer_box.find_children("*", "Label", true, false).map(func(l): return l.text)
	var all := "\n".join(PackedStringArray(texts))
	assert_true(all.contains("Trainer XP"), all)
	assert_true(all.contains("LEVEL UP! Lv 1 → "), all)
	assert_true(all.contains("Defeat the King of Beasts"), all)
	assert_true(all.contains("Challenge 1 unlocked: Sharp Claws"), all)
	assert_true(all.contains("Bestiary: 2 new"), all)
	game.queue_free()

func test_new_runs_use_the_profile_perks_and_last_choices() -> void:
	var p := Meta.empty_profile()
	p.trainer_xp = 130  # level 5: starter rank 4, 15 gold, +3 health
	p.challenge_unlocked = 1
	p.bestiary.kept["7C"] = 1
	p.last_setup = {"challenge": 1, "starter": "C"}
	Profile.save_profile(p)
	var game = _game()
	game.new_run(42)
	var r: Run = game.run
	assert_eq(r.setup.challenge, 1)
	assert_eq(r.player.companions, ["4C"] as Array[String])
	assert_eq([r.player.gold, r.player.max_health], [15, 33])
	game.queue_free()
	var dbg = _game(false)
	dbg.new_run(42)
	assert_eq(dbg.run.player.gold, 0, "debug starts play the plain game")
	dbg.queue_free()

func test_settings_reset_progress_asks_first() -> void:
	var p := Meta.empty_profile()
	p.trainer_xp = 50
	Profile.save_profile(p)
	var game = _game()
	var panel: Control = SettingsPanel.open(game)
	var btn: Button = panel.find_child("ResetProgress", true, false)
	btn.pressed.emit()
	assert_eq(int(Profile.load_profile().trainer_xp), 50, "nothing until confirmed")
	var yes: Array = game.find_children("*", "Button", true, false).filter(func(b): return b.text == "Reset" and Modal._alive(b))
	assert_eq(yes.size(), 1)
	yes[0].pressed.emit()
	assert_eq(Profile.load_profile(), Meta.empty_profile())
	game.queue_free()
