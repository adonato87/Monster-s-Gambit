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
	assert_eq([r.player.gold, r.player.max_health], [15, 47])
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

# ---- KAN-072: title, run setup, Bestiary, Past runs, rules ----------------------------------------

func _title():
	var game = load("res://scenes/main.tscn").instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	return game

func _unlocked_profile() -> Dictionary:
	var p := Meta.empty_profile()
	p.trainer_xp = 80  # level 4: starter rank 4, 15 gold
	p.challenge_unlocked = 2
	p.bestiary.kept["9S"] = 1
	p.bestiary.kept["3D"] = 1
	p.bestiary.caught["9S"] = 2
	p.milestones = ["evolve_S"]
	return p

func test_title_shows_trainer_and_bestiary() -> void:
	Profile.save_profile(_unlocked_profile())
	var game = _title()
	var t = game.current
	assert_eq(t.trainer_label.text, "TRAINER Lv 4")
	var b: Button = t.find_child("BestiaryButton", true, false)
	assert_eq(b.text, "Bestiary  1/52")
	b.pressed.emit()
	var panel: Control = game.find_child("Bestiary", true, false)
	assert_true(panel != null, "Bestiary opens")
	var caught: TextureRect = panel.find_child("Card_9S", true, false)
	var missing: TextureRect = panel.find_child("Card_9H", true, false)
	assert_true(caught.tooltip_text.contains("caught 2×"), caught.tooltip_text)
	assert_true(missing.modulate.r < 0.2, "uncaught is a silhouette")
	var ms: Label = panel.find_child("Milestone_evolve_S", true, false)
	assert_true(ms.text.begins_with("⭑"), ms.text)
	assert_false(ms.is_visible_in_tree(), "on the Milestones tab")
	(panel.find_child("TabMilestones", true, false) as Button).pressed.emit()
	assert_true(ms.is_visible_in_tree())
	game.queue_free()

func test_new_run_opens_setup_only_when_something_is_unlocked() -> void:
	var game = _title()
	game.choose_and_start(5)
	assert_true(game.find_child("RunSetup", true, false) == null, "nothing unlocked: straight in")
	assert_eq(game.run.seed_value, 5)
	game.queue_free()
	Profile.save_profile(_unlocked_profile())
	game = _title()
	game.choose_and_start(6)
	var panel: Control = game.find_child("RunSetup", true, false)
	assert_true(panel != null, "setup panel")
	assert_true(game.run == null, "no run until Start")
	(panel.find_child("Starter_S", true, false) as Button).pressed.emit()
	(panel.find_child("Challenge_2", true, false) as Button).pressed.emit()
	assert_true(panel.find_child("Starter_H", true, false) == null, "never kept a Bloomslime")
	assert_true(panel.find_child("Challenge_3", true, false) == null, "not unlocked")
	(panel.find_child("Start", true, false) as Button).pressed.emit()
	var r: Run = game.run
	assert_eq([r.seed_value, r.setup.challenge, r.setup.starter], [6, 2, "S"])
	assert_eq(r.player.companions, ["4S"] as Array[String])
	assert_eq(r.player.gold, 15)
	assert_eq(Profile.load_profile().last_setup, {"challenge": 2, "starter": "S"}, "remembered")
	game.queue_free()

func test_setup_panel_remembers_and_cancel_starts_nothing() -> void:
	var p := _unlocked_profile()
	p.last_setup = {"challenge": 1, "starter": "D"}
	Profile.save_profile(p)
	var game = _title()
	game.choose_and_start(9)
	var panel: Control = game.find_child("RunSetup", true, false)
	(panel.find_child("Start", true, false) as Button).pressed.emit()
	assert_eq([game.run.setup.challenge, game.run.setup.starter], [1, "D"], "last choice preselected")
	game.queue_free()
	game = _title()
	game.choose_and_start(9)
	panel = game.find_child("RunSetup", true, false)
	var cancel: Array = panel.find_children("*", "Button", true, false).filter(func(b): return b.text == "Cancel")
	cancel[0].pressed.emit()
	assert_true(game.run == null)
	game.queue_free()

func test_past_runs_replays_the_recorded_setup() -> void:
	Profile.save_profile(_unlocked_profile())
	var s := {"result": "defeat", "seed": 321, "highest_act": 1, "total_points": 3, "monsters_caught": 1,
		"setup": {"challenge": 2, "starter": "S"}}
	RunHistory.record(s)
	var game = _title()
	var panel := HistoryPanel.open(game)
	var play: Array = panel.find_children("*", "Button", true, false).filter(func(b): return b.text == "Play seed 321")
	play[0].pressed.emit()
	assert_eq([game.run.seed_value, game.run.setup.challenge, game.run.setup.starter], [321, 2, "S"])
	game.queue_free()
	RunHistory.clear()

func test_rules_book_progression_page() -> void:
	var page: Dictionary = RulesBook.build_pages(GameConfig.default_config())[8]
	assert_eq(page.title, "PROGRESSION")
	for w in ["Trainer XP", "Bestiary", "Challenge", "Sharp Claws", "starter companion"]:
		assert_true(page.text.contains(w), w)

## KAN-095: each starter button says what the companion does, and the panel describes the pick.
func test_starter_buttons_explain_the_companion() -> void:
	Profile.save_profile(_unlocked_profile())
	var game = _title()
	game.choose_and_start(7)
	var panel: Control = game.find_child("RunSetup", true, false)
	var s: Button = panel.find_child("Starter_S", true, false)
	var desc := Companions.describe(game.cfg, "4S")
	assert_true(s.tooltip_text.contains(desc), s.tooltip_text)
	assert_true((panel.find_child("Starter_none", true, false) as Button).tooltip_text.contains("empty team"))
	s.pressed.emit()
	var text: Label = panel.find_child("StarterText", true, false)
	assert_true(text.text.contains(desc), text.text)
	assert_true(text.is_visible_in_tree())
	game.queue_free()
