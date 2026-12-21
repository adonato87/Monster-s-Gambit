## §17.1 (KAN-144): the Achievements page (title button, rows, previews, locked vs unlocked) and the
## run summary's achievement lines and pop-ups.
extends TestCase

var cfg := GameConfig.default_config()

func _title():
	var game = load("res://scenes/main.tscn").instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	return game

func test_page_lists_every_achievement_with_state_and_preview() -> void:
	var p := Meta.empty_profile()
	p.achievements = ["first_win", "gold_rush"]
	Profile.save_profile(p)
	var game = _title()
	var b: Button = game.current.find_child("AchievementsButton", true, false)
	assert_eq(b.text, "Achievements  2/%d" % Achievements.list(cfg).size())
	b.pressed.emit()
	var panel: Control = game.find_child("Achievements", true, false)
	assert_true(panel != null, "page opens")
	for a in Achievements.list(cfg):
		assert_true(panel.find_child("Ach_" + str(a.id), true, false) != null, str(a.id))
	var won: Label = panel.find_child("Ach_first_win", true, false).find_child("Title", true, false)
	var locked: Label = panel.find_child("Ach_flush", true, false).find_child("Title", true, false)
	assert_true(won.text.begins_with("⭑ First Victory"), won.text)
	assert_true(won.text.contains("Frostbite card back"), won.text)
	assert_true(locked.text.begins_with("⭒"), locked.text)
	var cond: Label = panel.find_child("Ach_flush", true, false).find_child("Condition", true, false)
	assert_true(cond.text.contains("Flush"), "locked ones still show the condition")
	var pic: TextureRect = panel.find_child("Ach_flush", true, false).find_child("Preview", true, false)
	assert_eq(pic.texture, Art.vault_card("frostbite", Card.from_code("AH"), true))
	assert_eq(AchievementsPanel.preview({"gold": 100}), Art.coin("heads"))
	assert_eq(AchievementsPanel.preview({"deck": "ember", "item": "back"}), Art.vault_back("ember"))
	game.queue_free()

func test_summary_shows_new_achievements_and_toasts() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	game.autosave = true
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	game.run.screen = "victory"
	game.show_current()
	var s = game.current
	var texts: Array = s.trainer_box.find_children("*", "Label", true, false).map(func(l): return l.text)
	var all := "\n".join(PackedStringArray(texts))
	assert_true(all.contains("⭑ First Victory: Frostbite card back"), all)
	assert_true(s.find_child("Toast_first_win", true, false) != null, "pop-up")
	assert_true(Profile.load_profile().achievements.has("first_win"))
	game.queue_free()
