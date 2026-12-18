extends TestCase
## VFX layer (docs/vfx-plan.md): every effect is visual only, has its own toggle, never touches the
## global random stream, and with all toggles off nothing changes.

func _vfx() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node_or_null("VFX")

func test_autoload_and_toggles() -> void:
	assert_true(_vfx() != null, "VFX autoload is loaded")
	var old := VFXSettings.path
	VFXSettings.path = "user://test_vfx.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(VFXSettings.path))
	VFXSettings.load_settings()
	for k in VFXSettings.DEFAULTS:
		assert_true(VFXSettings.enabled(k), "%s defaults on" % k)
	VFXSettings.set_enabled("button_squash", false, true)
	VFXSettings.load_settings()
	assert_false(VFXSettings.enabled("button_squash"), "saved and loaded")
	VFXSettings.set_all(true)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(VFXSettings.path))
	VFXSettings.path = old

func _button() -> Button:
	var b := Button.new()
	b.text = "Test"
	b.size = Vector2(120, 40)
	b.pivot_offset = Vector2(3, 4)
	(Engine.get_main_loop() as SceneTree).root.add_child(b)
	return b

func test_button_squash_is_visual_only_and_restores() -> void:
	VFXSettings.set_all(true)
	var b := _button()
	var presses := [0]
	b.pressed.connect(func(): presses[0] += 1)
	b.button_down.emit()
	assert_true(b.has_meta("vfx_tween"), "squash started")
	var tw: Tween = b.get_meta("vfx_tween")
	tw.custom_step(1.0)  # finish it
	assert_eq(b.scale, Vector2.ONE, "scale back to exactly 1")
	assert_eq(b.pivot_offset, Vector2(3, 4), "pivot restored")
	assert_eq(presses[0], 0, "the effect never presses the button itself")
	b.free()

func test_all_off_changes_nothing() -> void:
	VFXSettings.set_all(false)
	var b := _button()
	b.button_down.emit()
	assert_false(b.has_meta("vfx_tween"), "no tween with the toggle off")
	assert_eq(b.scale, Vector2.ONE)
	assert_eq(b.pivot_offset, Vector2(3, 4))
	b.free()
	VFXSettings.set_all(true)

func test_effects_never_touch_the_global_random_stream() -> void:
	VFXSettings.set_all(true)
	seed(424242)
	var expected := [randi(), randi(), randi()]
	seed(424242)
	var b := _button()
	for i in 5:
		b.button_down.emit()
	var vfx := _vfx()
	for i in 20:
		vfx.rng.randf()
	assert_eq([randi(), randi(), randi()], expected, "global randi() sequence unchanged by VFX")
	b.free()

func test_vfx_code_never_calls_global_random() -> void:
	for f in _files("res://vfx"):
		var src := FileAccess.get_file_as_string(f)
		for bad in ["randf(", "randi(", "randomize(", "randf_range(", "randi_range(", "shuffle(", "pick_random("]:
			for line in src.split("\n"):
				var code := line.split("#")[0]
				if code.contains(bad) and not code.contains("rng.") and not code.contains("## "):
					assert_true(false, "%s uses global %s: %s" % [f, bad, line.strip_edges()])

func _files(dir: String) -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_files(dir.path_join(d)))
	return out
