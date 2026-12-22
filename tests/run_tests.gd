## Headless test runner.
## Usage: godot4 --headless --path . --script res://tests/run_tests.gd [-- filter]
## Exits with code 0 when all tests pass, 1 otherwise.
extends SceneTree

const TEST_DIR := "res://tests/unit"
## Seconds an async test may run before it fails (it would otherwise hang the run).
const ASYNC_TIMEOUT := 300.0

var _started := false

## Tests run on the first frame (not in _initialize) so the root is inside the tree and UI smoke
## tests can add scenes and get _ready callbacks.
func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run_all()
	return false

func _run_all() -> void:
	SaveGame.path = "user://test_run_save.json"  # never touch the player's real save
	SaveGame.clear()
	RunHistory.path = "user://test_history.json"
	RunHistory.clear()
	Profile.path = "user://test_profile.json"  # never touch the player's real progress (§14.1)
	Profile.reset()
	Settings.path = "user://test_runner_settings.cfg"  # never touch the player's real settings
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.path))
	Settings.load_settings()
	var filter := ""
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		filter = args[0]
	var files := _collect(TEST_DIR)
	files.sort()
	var passed := 0
	var failed := 0
	var total_assertions := 0
	for path in files:
		if filter != "" and not path.contains(filter):
			continue
		var script: GDScript = load(path)
		if script == null or not script.can_instantiate():
			print("LOAD FAIL  ", path)
			failed += 1
			continue
		for m in script.get_script_method_list():
			var name: String = m["name"]
			if not name.begins_with("test_"):
				continue
			# KAN-174: games an earlier test left in the tree keep running (and autosaving) under later
			# tests; each test starts with none, and with no saved run.
			for n in root.get_children():
				if n.get_script() != null and str(n.get_script().resource_path).ends_with("ui/game.gd"):
					root.remove_child(n)
					n.free()
			SaveGame.clear()
			Profile.reset()  # each test starts with no progress, so Trainer perks never leak between tests
			Art.use_vault({})  # §16.4: chosen Vault looks never leak between tests
			var inst: TestCase = script.new()
			inst.before_each()
			inst.call(name)
			if inst.pending and not inst.is_done:
				# An async test that stops on a script error never calls done(): fail it after a
				# time limit instead of hanging the whole run.
				# Real seconds: tests may speed the engine up (Engine.time_scale).
				var limit := create_timer(ASYNC_TIMEOUT, true, false, true)
				limit.timeout.connect(func():
					if not inst.is_done:
						inst.failures.append("timed out after %ds (script error before done()?)" % ASYNC_TIMEOUT)
						inst.done())
				await inst.finished
			total_assertions += inst.assertions
			if inst.failures.is_empty():
				passed += 1
			else:
				failed += 1
				print("FAIL  %s::%s" % [path.get_file(), name])
				for f in inst.failures:
					print("      - ", f)
	print("\n%d passed, %d failed, %d assertions" % [passed, failed, total_assertions])
	quit(0 if failed == 0 else 1)

func _collect(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	for f in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd"):
			out.append(dir_path.path_join(f))
	for d in dir.get_directories():
		out.append_array(_collect(dir_path.path_join(d)))
	return out
