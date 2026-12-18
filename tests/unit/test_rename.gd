extends TestCase
## KAN-115: the game is Cavaldo. Logo layout on the title screen and the side panels, and the
## one-time move of the player's files out of the old "Monster's Gambit" data folder.

func test_project_is_cavaldo() -> void:
	assert_eq(ProjectSettings.get_setting("application/config/name"), "Cavaldo")
	assert_true(ResourceLoader.exists(ProjectSettings.get_setting("application/config/icon")), "app icon exists")

func _title_game() -> Node:
	var game = load("res://scenes/main.tscn").instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	return game

func _tagline(screen: Control) -> Label:
	for ch in screen.get_children():
		if ch is Label and ch.text.begins_with("Roll the dice."):
			return ch
	return null

## Top of a (possibly rotated) control, in screen pixels.
func _top(c: Control) -> float:
	var t := c.get_global_transform()
	var ys := [Vector2.ZERO, Vector2(c.size.x, 0), Vector2(0, c.size.y), c.size].map(func(p): return (t * p).y)
	return ys.min()

func test_title_logo_is_big_and_clear_of_tagline_cards_and_buttons() -> void:
	var game = _title_game()
	var screen: Control = game.current
	var logo: LogoView = screen.get_node("Logo")
	var tag := _tagline(screen)
	assert_true(tag != null, "the tagline stays on the title screen")
	assert_eq(tag.text, "Roll the dice. Bend the odds. Catch the Monsters.")
	var r := logo.get_rect()
	assert_true(r.size.x >= 1280 * 0.4, "logo uses the width (%.0f px)" % r.size.x)
	assert_true(r.position.x >= 0 and r.end.x <= 1280, "logo on screen horizontally")
	assert_true(r.end.x < 1140 or r.position.y + r.size.y < 0, "logo clear of the ? / Settings buttons")
	var pad := LogoView._pad(logo.font_px)
	var letters_top := r.position.y + pad
	var letters_bottom := r.end.y - pad + logo.font_px / 16.0  # caps plus drop shadow
	assert_true(letters_top >= 0, "letters on screen (top %.0f)" % letters_top)
	assert_true(tag.position.y >= letters_bottom, "tagline under the letters (%.0f vs %.0f)" % [tag.position.y, letters_bottom])
	var tag_bottom := tag.position.y + tag.get_combined_minimum_size().y
	for cv: Control in screen.cards:
		assert_true(_top(cv) >= tag_bottom - 2, "card fan below the tagline (%.0f vs %.0f)" % [_top(cv), tag_bottom])
	game.queue_free()

func test_side_panel_logo_fills_the_panel_width() -> void:
	for px in [40, 84, 200]:
		var logo := LogoView.fit(230, px)
		assert_true(logo.size.x <= 230, "fits the panel at max %d" % px)
		logo.free()
	var big := LogoView.fit(230, 84)
	assert_true(big.size.x >= 200, "uses most of the 230 px (%.0f)" % big.size.x)
	big.free()

func _tmp(name: String) -> String:
	var d := OS.get_user_data_dir().path_join("test_legacy").path_join(name)
	DirAccess.make_dir_recursive_absolute(d)
	for f in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(d.path_join(f))
	return d

func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()

func test_legacy_files_move_to_the_new_folder_once() -> void:
	var old := _tmp("old")
	var new := _tmp("new")
	_write(old.path_join("run_save.json"), "old run")
	_write(old.path_join("profile.json"), "old profile")
	_write(old.path_join("notes.txt"), "not ours")
	_write(new.path_join("profile.json"), "new profile")
	assert_eq(LegacyData.migrate(old, new), 1, "only the missing save is copied")
	assert_eq(FileAccess.get_file_as_string(new.path_join("run_save.json")), "old run")
	assert_eq(FileAccess.get_file_as_string(new.path_join("profile.json")), "new profile", "newer data never overwritten")
	assert_false(FileAccess.file_exists(new.path_join("notes.txt")), "only the game's own files")
	assert_eq(LegacyData.migrate(old, new), 0, "second start copies nothing")
	assert_eq(LegacyData.migrate(old.path_join("missing"), new), 0, "no old folder: nothing to do")
