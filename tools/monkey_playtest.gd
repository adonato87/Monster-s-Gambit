## Monkey playtest (KAN-175): real mouse clicks on random visible buttons and cards, and random keys
## (Esc, Space, 1, 2, Enter, Tab, arrows), on whatever screen is showing, for as long as asked. Finds
## crashes and script errors a scripted player never reaches. A run that ends goes back to the title
## and starts again.
##
##   godot4 --resolution 1280x720 --path . --script tools/monkey_playtest.gd -- minutes=60 seed=1 \
##       out=/abs/qa_out/monkey
##
## Script errors print to the console (keep it: `> out/console.log 2>&1`); <out>/actions.log keeps the
## last 300 actions before every screenshot (one per new screen), so an error's lead-up can be found by
## time. Profile, history, save and settings go to <out>/data.
extends SceneTree

var out := ""
var minutes := 60.0
var game: Node
var rng := RandomNumberGenerator.new()
var actions: Array = []
var n_actions := 0
var last_screen := ""

func _init() -> void:
	rng.seed = 1
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() < 2:
			continue
		match kv[0]:
			"minutes": minutes = float(kv[1])
			"seed": rng.seed = int(kv[1])
			"out": out = kv[1]
	if out == "":
		out = ProjectSettings.globalize_path("res://qa_out/monkey")
	_main.call_deferred()

func _main() -> void:
	DirAccess.make_dir_recursive_absolute(out + "/data")
	DirAccess.make_dir_recursive_absolute(out + "/shots")
	Profile.path = out + "/data/profile.json"
	RunHistory.path = out + "/data/history.json"
	SaveGame.path = out + "/data/save.json"
	Settings.path = out + "/data/settings.json"
	Engine.time_scale = 3.0
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	# Quitting would end the test: the Quit buttons are never pressed (see _targets).
	var t_end := Time.get_ticks_msec() + int(minutes * 60000.0)
	while Time.get_ticks_msec() < t_end:
		await _act()
		for i in rng.randi_range(1, 6):
			await process_frame
	_save_log()
	print("MONKEY DONE actions %d" % n_actions)
	quit(0)

func _act() -> void:
	n_actions += 1
	var screen := _screen()
	if screen != last_screen:
		last_screen = screen
		_note("screen %s" % screen)
	var roll := rng.randf()
	if roll < 0.7:
		var ts := _targets()
		if ts.is_empty():
			return
		var c: Control = ts[rng.randi_range(0, ts.size() - 1)]
		var r := c.get_global_rect()
		var at := r.position + Vector2(rng.randf_range(0.2, 0.8) * r.size.x, rng.randf_range(0.2, 0.8) * r.size.y)
		if _on_forbidden(at):  # a covered target: the click would land on Quit Game on top of it
			return
		_note("click %s '%s' at %s" % [c.get_class(), _text(c), at])
		_click(at)
	elif roll < 0.85:
		var keys := [KEY_ESCAPE, KEY_SPACE, KEY_1, KEY_2, KEY_ENTER, KEY_TAB, KEY_LEFT, KEY_RIGHT, KEY_C]
		var k: Key = keys[rng.randi_range(0, keys.size() - 1)]
		_note("key %s" % OS.get_keycode_string(k))
		_key(k)
	else:
		var at := Vector2(rng.randf_range(0, 1280), rng.randf_range(0, 720))
		if _on_forbidden(at):
			return
		_note("click anywhere at %s" % at)
		_click(at)
	if n_actions % 500 == 0:
		_save_log()

## What a player could click now: visible, enabled buttons and card views, never Quit.
func _targets() -> Array:
	var ts := []
	for n in root.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.is_queued_for_deletion():
			continue
		if c is Button:
			var b := c as Button
			# Leaving the run is rare, so the monkey gets past fights to rewards, shops and rests.
			if (b.text == "Main Menu" or b.text == "Menu") and rng.randf() < 0.9:
				continue
			if b.disabled or b.text.begins_with("Quit") or b.text.begins_with("Reset") or b.text.contains("ullscreen") or str(b.name).contains("ullscreen"):
				continue
			ts.append(c)
		elif c is CardView:
			ts.append(c)
	return ts

## A random click must not land on Quit (it would end the test), Reset progress or Fullscreen.
func _on_forbidden(at: Vector2) -> bool:
	for n in root.find_children("*", "Button", true, false):
		var b := n as Button
		if b.is_visible_in_tree() and (b.text.begins_with("Quit") or b.text.begins_with("Reset") or b.text.contains("ullscreen") or str(b.name).contains("ullscreen")):
			if b.get_global_rect().grow(4).has_point(at):
				return true
	return false

func _click(at: Vector2) -> void:
	var pos: Vector2 = root.get_final_transform() * at
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = pos
		e.global_position = pos
		root.push_input(e)

func _key(k: Key) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = pressed
		root.push_input(e)

func _screen() -> String:
	if game.current == null or not is_instance_valid(game.current) or game.current.get_script() == null:
		return "?"
	return game.current.get_script().resource_path.get_file().get_basename()

func _text(c: Control) -> String:
	if c is Button:
		return (c as Button).text.replace("\n", " / ").left(40)
	if c is CardView and c.payload != null:
		return str(c.payload.card.label() if c.payload is Monster and c.payload.card else (c.payload.label() if c.payload is Card else "card"))
	return ""

func _note(line: String) -> void:
	var l := "%s #%d %s" % [Time.get_time_string_from_system(), n_actions, line]
	print("M ", l)  # in the console, right before any error it causes
	actions.append(l)
	if actions.size() > 300:
		actions.pop_front()

func _save_log() -> void:
	var f := FileAccess.open(out + "/actions.log", FileAccess.WRITE)
	f.store_string("\n".join(actions) + "\n")
	f.close()
