## Visual QA driver (autoload "QA"). Does nothing unless the game is launched with `-- --qa`.
##
##   godot4 --path . --resolution 1280x720 --fixed-fps 60 --audio-driver Dummy -- --qa \
##       --qa-seeds=1-50 --qa-out=qa_out/pilot --qa-tag=p0 [--qa-vfx=on|off|mixed] [--qa-steps=300]
##       [--qa-mode=monkey|assist|jump:act2|...]   (every run in that mode; default: a random mix)
##
## Plays seeded runs with seeded random-but-legal input (real mouse/key events on visible, enabled
## controls), waits for each animation to settle, screenshots every new state and runs the layout
## checks (qa/layout_check.gd) on it. Gameplay randomness stays in the run's own Rng (the seed);
## QA's choices come from its own RandomNumberGenerator, never the global one.
## Saves, settings, profile and history go to a scratch folder inside the output, reset per run, so
## the player's own files are never touched and every run starts from the same blank profile.
extends Node

const Layout := preload("res://qa/layout_check.gd")
const HASH_W := 17
const HASH_H := 16
const DUP_BITS := 6          # screenshots this close (of 256 bits) to one already kept are duplicates
const SAMPLE := 5          # unflagged unique states kept per screen (per process) for visual review
const JUMPS := ["act2", "act3", "boss", "shop", "treasure", "rest", "reward", "victory", "defeat"]

var active := false
var rng := RandomNumberGenerator.new()
var game: Node
var out := ""
var tag := "p0"
var seeds: Array = []
var vfx_mode := "on"
var max_steps := 300
var forced_mode := ""  # --qa-mode: every run uses this mode instead of the random mix
var run_seed := 0
var step := 0
var mode := ""
var res := ""
var _kept := {}        # screen -> [[hash bytes, file]]
var _sigs := {}        # layout signature -> file
var _keys := {}        # finding key -> true
var _logs := {}        # name -> FileAccess
var _last_action := ""
var _shots := 0
var _run_files := {}   # file -> true when it shows a finding (this run)
var _sampled := {}     # screen -> unflagged files kept
var keep_all := false  # --qa-keep=all: no pruning (before/after evidence)

func _ready() -> void:
	if not OS.get_cmdline_user_args().has("--qa"):
		set_process(false)
		return
	active = true
	var a := _args()
	tag = a.get("qa-tag", "p0")
	vfx_mode = a.get("qa-vfx", "on")
	max_steps = int(a.get("qa-steps", "300"))
	keep_all = a.get("qa-keep", "") == "all"
	forced_mode = a.get("qa-mode", "")
	out = a.get("qa-out", "qa_out/run")
	if not out.is_absolute_path():
		out = ProjectSettings.globalize_path("res://").path_join(out)
	for part in str(a.get("qa-seeds", "1-5")).split(","):
		if "-" in part:
			for s in range(int(part.get_slice("-", 0)), int(part.get_slice("-", 1)) + 1):
				seeds.append(s)
		else:
			seeds.append(int(part))
	DirAccess.make_dir_recursive_absolute(out.path_join("shots"))
	_redirect_saves()
	_main.call_deferred()

func _args() -> Dictionary:
	var d := {}
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--") and "=" in s:
			d[s.substr(2).get_slice("=", 0)] = s.get_slice("=", 1)
	return d

func _scratch() -> String:
	return out.path_join("user_" + tag)

## Before the game loads anything: point every save file at the scratch folder.
func _redirect_saves() -> void:
	DirAccess.make_dir_recursive_absolute(_scratch())
	SaveGame.path = _scratch().path_join("run_save.json")
	RunHistory.path = _scratch().path_join("history.json")
	Profile.path = _scratch().path_join("profile.json")
	Settings.path = _scratch().path_join("settings.cfg")
	VFXSettings.path = _scratch().path_join("vfx.cfg")

func _reset_scratch() -> void:
	for f in DirAccess.get_files_at(_scratch()):
		DirAccess.remove_absolute(_scratch().path_join(f))
	Settings.load_settings()

func _log(name: String, d: Dictionary) -> void:
	if not _logs.has(name):
		_logs[name] = FileAccess.open(out.path_join("%s_%s.jsonl" % [name, tag]), FileAccess.WRITE)
	_logs[name].store_line(JSON.stringify(d))

# ---- main loop ------------------------------------------------------------------------------------

func _main() -> void:
	for i in 5:
		await get_tree().process_frame
	game = get_tree().current_scene
	var ws := get_window().size
	res = "%dx%d" % [ws.x, ws.y]
	for s in seeds:
		await _play(s)
	for f in _logs.values():
		f.close()
	get_tree().quit()

func _play(s: int) -> void:
	run_seed = s
	step = 0
	rng.seed = hash("cavaldo-qa-input:%d" % s)
	_reset_scratch()
	Card._next_uid = 1     # uids/ids start fresh each run, as in a new game process
	Monster._next_id = 1
	var vfx := _apply_vfx()
	mode = _pick_mode()
	var stress := mode.ends_with("+stress")
	_log("runs", {"seed": s, "res": res, "mode": mode, "vfx": vfx, "event": "start"})
	game.autosave = true
	_close_all()
	game.run = null  # the title shows no run: the previous run in this process must not leak in
	game.show_title()
	await _settle()
	await _capture("start")
	for k in rng.randi_range(0, 2):
		await _act(true)
	_close_all()
	game.new_run(s)
	var jump := mode.get_slice(":", 1).get_slice("+", 0) if mode.begins_with("jump:") else ""
	if jump != "":
		DebugJump.go(game, game.run, jump)
	if stress:
		_stress()
	if jump != "" or stress:
		game.show_current()
	await _settle()
	await _capture("run start")
	var assist := mode.begins_with("assist") or mode.begins_with("jump") or stress
	var fight_steps := 0
	var assist_at := rng.randi_range(3, 14)
	var end := "steps"
	while step < max_steps:
		var scr := _screen()
		if scr.begins_with("summary"):
			for k in 3:
				await _act(true)
			end = "summary"
			break
		if scr.begins_with("title"):
			end = "left to title"
			break
		if scr.begins_with("combat") and not Modal.any_open(get_tree()):
			fight_steps += 1
			var c: Combat = game.run.combat
			if assist and fight_steps >= assist_at and c != null and not c.is_over() \
					and c.phase == Combat.Phase.ACTION and not c.has_roll() and not game.current.get("rolling"):
				Bots.play_combat(c, game.run.cfg, "strong")
				_last_action = "assist: bot finished the fight"
				game.show_current()
				fight_steps = 0
				assist_at = rng.randi_range(3, 14)
				await _settle()
				await _capture(_last_action)
				continue
		else:
			fight_steps = 0
		await _act(false)
	_prune()
	_log("runs", {"seed": s, "res": res, "mode": mode, "event": "end", "why": end, "steps": step,
		"screen": _screen(), "actions": game.run.actions.size() if game.run else 0,
		"actions_hash": hash(JSON.stringify(game.run.actions)) if game.run else 0})

## Disk: a run's screenshots are kept only if they show a finding, or as one of the first SAMPLE
## unflagged unique states of their screen; the rest are deleted when the run ends.
func _prune() -> void:
	if keep_all:
		_run_files.clear()
		return
	for file in _run_files:
		if _run_files[file]:
			continue
		var scr := str(file).split("_", true, 2)[2].get_basename()
		if int(_sampled.get(scr, 0)) < SAMPLE:
			_sampled[scr] = int(_sampled.get(scr, 0)) + 1
			continue
		DirAccess.remove_absolute(out.path_join("shots").path_join(file))
		_log("pruned", {"seed": run_seed, "file": file})
	_run_files.clear()

func _pick_mode() -> String:
	var r := rng.randf()  # drawn even when forced, so a seed's later input stays the same
	if forced_mode != "":
		return forced_mode
	if r < 0.4:
		return "monkey"
	if r < 0.7:
		return "assist"
	if r < 0.9:
		return "jump:" + JUMPS[rng.randi() % JUMPS.size()]
	return "assist+stress"

func _apply_vfx() -> String:
	match vfx_mode:
		"off":
			VFXSettings.set_all(false)
			return "off"
		"mixed":
			var on := []
			for t in VFXSettings.DEFAULTS:
				var e := rng.randf() < 0.5
				VFXSettings.set_enabled(t, e)
				if e:
					on.append(t)
			return ",".join(on) if not on.is_empty() else "none"
	VFXSettings.set_all(true)
	return "on"

## Long/extreme values: the most gold, health and points a run can plausibly show, every relic.
func _stress() -> void:
	var p: PlayerState = game.run.player
	p.gold = 9999
	p.max_health = 999
	p.health = 999
	game.run.stats.points = 99999
	for d in Relics.all(game.run.cfg):
		Relics.acquire(game.run.cfg, p, str(d.get("id", "")))
	var codes := p.deck.map(func(c): return c.code())
	for i in 40:
		p.deck.append(Card.from_code(codes[i % codes.size()]))

func _close_all() -> void:
	for k in 4:
		if not Modal.close_top(get_tree()):
			break

# ---- input ----------------------------------------------------------------------------------------

## One random-but-legal input, then wait for it to settle and capture.
func _act(no_new_run: bool) -> void:
	var r := rng.randf()
	if r < 0.04:
		_key(KEY_ESCAPE)
		_last_action = "key Esc"
	elif r < 0.10 and await _hover_tip():
		pass
	else:
		var cands := _candidates(no_new_run)
		if cands.is_empty():
			_key(KEY_ESCAPE)
			_last_action = "key Esc (nothing to click)"
		else:
			var pick: Control = _weighted(cands)
			_last_action = "click %s \"%s\"" % [Layout._norm(str(pick.get_path())), Layout._text_of(pick)]
			_click(pick)
	step += 1
	await _settle()
	await _capture(_last_action)

func _candidates(no_new_run: bool) -> Array:
	var open := Modal._open(get_tree())
	var scope: Node = open[-1] if not open.is_empty() else get_tree().root
	var outl := []
	_collect(scope, outl, no_new_run)
	return outl

func _collect(n: Node, outl: Array, no_new_run: bool) -> void:
	if n is CanvasLayer and n.name == "VFXLayer":
		return
	if n is CanvasItem and not n.visible:
		return
	if n is Control and n.is_visible_in_tree() and Modal._alive(n):
		var w := _weight(n, no_new_run)
		if w > 0.0:
			var r: Rect2 = n.get_global_rect()
			if r.has_area() and Rect2(0, 0, 1280, 720).has_point(r.get_center()):
				outl.append([n, w])
	for ch in n.get_children():
		_collect(ch, outl, no_new_run)

func _weight(c: Control, no_new_run: bool) -> float:
	if c is OptionButton or c is MenuButton:
		return 0.0
	if c is BaseButton:
		if c.disabled:
			return 0.0
		var t := str(c.get("text")).strip_edges().to_lower()
		if t.begins_with("quit") or "fullscreen" in t:
			return 0.0
		if no_new_run and (t.contains("new run") or t.contains("continue") or t.contains("seeded") or t.contains("play again")):
			return 0.0
		if t.contains("main menu") or t.contains("abandon") or t.contains("give up") or t.contains("reset"):
			return 0.03
		if t in ["menu", "settings", "?"] or t.contains("deck") or t.contains("rules") or t.contains("past runs") or t.contains("bestiary"):
			return 0.3
		if t.contains("end turn"):
			return 0.7
		if t.contains("catch") or t.contains("continue") or t.begins_with("roll") or t.contains("take") or t.contains("leave"):
			return 3.0
		return 1.5
	if c is CardView:
		return 2.5 if c.clicked.get_connections().size() > 0 else 0.0
	if c.mouse_filter == Control.MOUSE_FILTER_STOP and c.gui_input.get_connections().size() > 0:
		return 0.2 if c is RichTextLabel or c is TextureRect else 2.0  # dice; log/relic icons rarely
	return 0.0

func _weighted(cands: Array) -> Control:
	var total := 0.0
	for c in cands:
		total += c[1]
	var x := rng.randf() * total
	for c in cands:
		x -= c[1]
		if x <= 0.0:
			return c[0]
	return cands[-1][0]

func _screen_pos(c: Control) -> Vector2:
	var root := get_tree().root
	return root.get_final_transform() * (c.get_global_transform_with_canvas() * (c.size / 2.0))

func _click(c: Control) -> void:
	var p := _screen_pos(c)
	var mv := InputEventMouseMotion.new()
	mv.position = p
	mv.global_position = p
	get_tree().root.push_input(mv)
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = p
		e.global_position = p
		get_tree().root.push_input(e)

func _key(k: Key) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = pressed
		get_tree().root.push_input(e)

## Rests the mouse on something with a tooltip and waits for it to show.
func _hover_tip() -> bool:
	var tips := []
	var open := Modal._open(get_tree())
	_tips(open[-1] if not open.is_empty() else get_tree().root, tips)
	if tips.is_empty():
		return false
	var c: Control = tips[rng.randi() % tips.size()]
	var mv := InputEventMouseMotion.new()
	mv.position = _screen_pos(c)
	mv.global_position = mv.position
	get_tree().root.push_input(mv)
	_last_action = "hover %s" % Layout._norm(str(c.get_path()))
	for i in 50:
		await get_tree().process_frame
	return true

func _tips(n: Node, outl: Array) -> void:
	if n is CanvasItem and not n.visible:
		return
	if n is Control and n.tooltip_text != "" and n.is_visible_in_tree() and Modal._alive(n):
		outl.append(n)
	for ch in n.get_children():
		_tips(ch, outl)

# ---- settle / capture -----------------------------------------------------------------------------

func _busy() -> bool:
	for t in get_tree().get_processed_tweens():
		if t.is_valid() and t.is_running() and t.get_loops_left() != -1:
			return true
	if game and game.current and game.current.get("rolling"):
		return true
	var layer: Node = VFX.get("layer")
	if layer:
		for ch in layer.get_children():
			if ch is VFXBurst:
				return true
	return false

## Waits until no tween, dice roll or particle burst is running (at most 4.5 s of game time: the
## companion LEVEL UP banner holds 2.6 s and fades for 0.6 s), then
## for the frame to be fully drawn.
func _settle() -> void:
	var calm := 0
	for i in 270:
		await get_tree().process_frame
		if i < 6:
			continue
		calm = 0 if _busy() else calm + 1
		if calm >= 3:
			break
	await RenderingServer.frame_post_draw
	await get_tree().process_frame

func _screen() -> String:
	if game == null or game.current == null:
		return "none"
	var s: String = game.current.get_script().resource_path.get_file().get_basename().trim_suffix("_screen")
	if s == "node" and game.run:
		s = game.run.screen
	var open := Modal._open(get_tree())
	if not open.is_empty():
		var top: Node = open[-1]
		var scr: Script = top.get_script()
		s += "+" + (scr.resource_path.get_file().get_basename() if scr else _overlay_name(top))
	if _tooltip_open():
		s += "+tooltip"
	return s

func _overlay_name(n: Node) -> String:
	for ch in n.find_children("*", "Label", true, false):
		if ch.text.strip_edges() != "":
			return ch.text.strip_edges().to_snake_case().left(24)
	return str(n.name).to_snake_case()

func _tooltip_open() -> bool:
	for w in get_tree().root.get_children():
		if w is Window and w.visible and w is PopupPanel:
			return true
	for w in get_tree().root.find_children("*", "PopupPanel", true, false):
		if w.visible:
			return true
	return false

func _capture(action: String) -> void:
	var scr := _screen()
	var img := get_viewport().get_texture().get_image()
	var h := _dhash(img)
	var view := Rect2(Vector2.ZERO, Vector2(1280, 720))
	var found := Layout.check(get_tree().root, view)
	var file := ""
	var new_finding := false
	for f in found:
		var key := "%s|%s|%s|%s" % [scr.get_slice("+", 0), f.check, f.path, f.get("other", "")]
		if not _keys.has(key):
			_keys[key] = true
			new_finding = true
	# Duplicate: the same layout (every visible control's rect and text, digits masked) as a kept
	# state, or a near-identical image. The animated background alone never makes a state new.
	var sig := hash(scr + _signature(get_tree().root))
	var dup: String = _sigs.get(sig, "")
	if dup == "":
		dup = _dup_of(scr, h)
	if keep_all:
		dup = ""  # evidence runs: every step is saved
	if dup == "" or new_finding:
		file = "run%d_step%d_%s.png" % [run_seed, step, scr.replace("+", "__")]
		img.save_png(out.path_join("shots").path_join(file))
		_shots += 1
		_run_files[file] = not found.is_empty()
		if dup == "":
			_kept[scr].append([h, file])
			_sigs[sig] = file
	var r: Run = game.run if game else null
	_log("steps", {"seed": run_seed, "step": step, "res": res, "screen": scr, "action": action,
		"file": file, "dup_of": dup, "findings": found.size(),
		"fp": r.fingerprint() if r else "", "actions": r.actions.size() if r else 0,
		"act": r.act_index if r else -1})
	for f in found:
		f.seed = run_seed
		f.step = step
		f.res = res
		f.screen = scr
		f.file = file if file != "" else dup
		_log("findings", f)

static var _digits := RegEx.create_from_string("\\d+")

func _signature(n: Node) -> String:
	if n is CanvasLayer and n.name == "VFXLayer":
		return ""
	if n is CanvasItem and not n.visible:
		return ""
	var s := ""
	if n is Control:
		var r: Rect2 = n.get_global_rect()
		s = "%s%d,%d,%d,%d" % [n.get_class(), roundi(r.position.x / 4), roundi(r.position.y / 4), roundi(r.size.x / 4), roundi(r.size.y / 4)]
		var t = n.get("text") if not (n is RichTextLabel) else ""  # the combat log grows every action
		if t is String and t != "":
			s += _digits.sub(t, "#", true)
		s += ";"
	for ch in n.get_children():
		s += _signature(ch)
	return s

func _dup_of(scr: String, h: PackedByteArray) -> String:
	if not _kept.has(scr):
		_kept[scr] = []
	for k in _kept[scr]:
		var d := 0
		for i in h.size():
			d += 1 if h[i] != k[0][i] else 0
		if d <= DUP_BITS:
			return k[1]
	return ""

## Difference hash: 256 bits from a 17x16 greyscale thumbnail.
func _dhash(img: Image) -> PackedByteArray:
	var t := img.duplicate() as Image
	t.convert(Image.FORMAT_L8)
	t.resize(HASH_W * 8, HASH_H * 8, Image.INTERPOLATE_BILINEAR)
	t.resize(HASH_W, HASH_H, Image.INTERPOLATE_BILINEAR)
	var bits := PackedByteArray()
	for y in HASH_H:
		for x in HASH_W - 1:
			bits.append(1 if t.get_pixel(x, y).r > t.get_pixel(x + 1, y).r else 0)
	return bits
