## Game root (KAN-018): owns the Run, the shared background and theme, and shows the screen that
## matches run.screen. Screens call game.show_current() after they change the run.
extends Control

const W := 1280
const H := 720
const SCREENS := {
	"combat": "res://scripts/ui/combat_screen.gd",
	"map": "res://scripts/ui/map_screen.gd",
	"reward": "res://scripts/ui/node_screen.gd",
	"shop": "res://scripts/ui/node_screen.gd",
	"rest": "res://scripts/ui/node_screen.gd",
	"treasure": "res://scripts/ui/node_screen.gd",
	"victory": "res://scripts/ui/summary_screen.gd",
	"defeat": "res://scripts/ui/summary_screen.gd",
}
const TITLE := "res://scripts/ui/title_screen.gd"

## Tests set this before adding the node to skip the title screen.
var skip_title := false

var cfg: GameConfig
var run: Run
var current: Control
var bg: ColorRect
var audio: GameAudio
var settings_button: Button
var help_button: Button
var crt: CanvasLayer
var palette_index := -1
## Autosave after every action (KAN-034). Off for debug starts (--goto, --relics), which bend the run.
var autosave := true
var _saved_actions := -1
var _recorded := false  # this run's result is in RunHistory (KAN-036) and the profile (KAN-071)
## §14: what this finished run did for the profile (Meta.record_run's report), for the summary.
var _report := {}

## Background palettes (dark, mid, light, accent): title, then one per Act.
const PALETTES := [
	["0c0618", "221040", "3c1a66", "7a5a1a"],   # title: royal purple behind the gold logo (KAN-115)
	["111c17", "213626", "3e4f2e", "5c4024"],   # Act 1 Wilderness: moss and bark
	["150f22", "2a1d40", "4a2f5e", "2f5a52"],   # Act 2 Cursed Forest: violet with sickly teal
	["1a0a0d", "3a1016", "6a1c1c", "a04a1a"],   # Act 3 Monster Realm: crimson and ember
]

func _ready() -> void:
	get_tree().auto_accept_quit = false
	# KAN-038: a clicked button must not keep keyboard focus, or Space/Enter would press it again
	# (End Turn instead of CATCH!, ? reopening the rules) and arrows would move focus instead of
	# reaching the screens' shortcuts. Every button is mouse-only; text fields keep focus.
	if not get_tree().node_added.is_connected(_no_button_focus):  # static: shared by every Game
		get_tree().node_added.connect(_no_button_focus)
	theme = UITheme.build()
	size = Vector2(W, H)
	cfg = GameConfig.default_config()
	bg = ColorRect.new()
	bg.size = Vector2(W, H)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/swirl_background.gdshader")
	bg.material = mat
	add_child(bg)
	LegacyData.migrate()  # KAN-115: bring saves over from the "Monster's Gambit" data folder
	Settings.load_settings()
	Art.use_vault(Profile.load_profile().vault)  # §16.4: chosen Card Vault looks
	audio = GameAudio.new()
	add_child(audio)
	apply_window_mode()
	if DisplayServer.get_name() != "headless":
		audio.play_music()
	crt = CanvasLayer.new()
	crt.layer = 100
	var post := ColorRect.new()
	post.size = Vector2(W, H)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pm := ShaderMaterial.new()
	pm.shader = load("res://shaders/crt_post.gdshader")
	post.material = pm
	crt.add_child(post)
	add_child(crt)
	apply_post_fx()
	settings_button = Button.new()
	settings_button.text = "Settings"
	settings_button.add_theme_font_size_override("font_size", 18)
	settings_button.position = Vector2(W - 96, 6)
	settings_button.pressed.connect(_on_settings_button)
	add_child(settings_button)
	help_button = Button.new()
	help_button.text = "?"
	help_button.tooltip_text = "How to play"
	help_button.add_theme_font_size_override("font_size", 20)
	help_button.custom_minimum_size = Vector2(34, 0)
	help_button.position = Vector2(W - 136, 6)
	help_button.pressed.connect(open_rules)
	add_child(help_button)
	if _arg("goto") not in ["", "title", "rules", "history", "settings"] or _arg("relics") != "" or _arg("combo") != "":
		autosave = false
	if _arg("continue") != "" and continue_run():
		pass
	elif skip_title or _arg("combo") != "" or (_arg("seed") != "" and _arg("goto") != "title") or (_arg("goto") not in ["", "title", "rules", "history", "settings"]):
		new_run(_seed_from_args())
	else:
		show_title()
	if _arg("combo") != "":
		_combo_test(_arg("combo"), _arg("combo-auto") != "")
	if _arg("shot") != "":
		_screenshot_mode(_arg("shot"))
	elif _arg("goto") in ["act2", "act3"]:
		# Playtesting a later Act (`./play.sh act2`): a fresh run starts there; autosave is off (above).
		DebugJump.go(self, run, _arg("goto"))
		show_current()

static func _no_button_focus(n: Node) -> void:
	if n is BaseButton:
		(n as BaseButton).focus_mode = Control.FOCUS_NONE

func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_no_button_focus):
		get_tree().node_added.disconnect(_no_button_focus)

## `setup` (§14.5) comes from the New Run panel. Left out, a real game uses the profile's perks and
## last choices; debug starts and tests play the plain game.
func new_run(seed_value: int, setup = null) -> void:
	_close_game_overlays()
	if setup == null:
		setup = default_setup() if autosave else {}
	run = Run.start(cfg, seed_value, setup)
	for id in _arg("relics").split(",", false):  # debug/testing
		Relics.acquire(cfg, run.player, id)
	_saved_actions = -1
	_recorded = false
	_report = {}
	show_current()

## The setup a new run gets without the panel: Trainer perks plus the last Challenge/starter choice.
func default_setup() -> Dictionary:
	var p := Profile.load_profile()
	return Meta.make_setup(cfg, p, int(p.last_setup.get("challenge", 0)), str(p.last_setup.get("starter", "")))

## Starts a new run, but first asks before replacing a saved run (KAN-045). Returns the question
## box, or null when the run started straight away.
func confirm_new_run(seed_value: int, setup = null) -> Control:
	if autosave and SaveGame.exists():
		return ConfirmBox.open(self, "Start a new run?\nYour saved run will be lost.", "Start new run",
			func(): new_run(seed_value, setup), "Keep my run")
	new_run(seed_value, setup)
	return null

## New Run / Seeded Run / the summary's New Run (§14.5): the setup panel when there is a choice to
## make, otherwise straight to the run (with the perks).
func choose_and_start(seed_value: int) -> void:
	if autosave and RunSetup.needed(cfg, Profile.load_profile()):
		RunSetup.open(self, seed_value)
	else:
		confirm_new_run(seed_value)

## A new run replaces whatever was on screen: overlays opened on the game itself (Past runs, a
## confirm box) close with it (KAN-052).
func _close_game_overlays() -> void:
	for n in get_children():
		if n.is_in_group(Modal.GROUP) and not n.is_queued_for_deletion():
			n.queue_free()

## Resumes the saved run. False (and the save is dropped) if it can't be restored.
func continue_run() -> bool:
	var r := SaveGame.read(cfg)
	if r == null:
		return false
	run = r
	_saved_actions = run.actions.size()
	_recorded = false
	_report = {}
	show_current()
	return true

## Writes the save once the run has changed; actions resolve synchronously, so by the next frame the
## state matches the log. A finished run removes the save.
func _process(_delta: float) -> void:
	if autosave and run != null and run.actions.size() != _saved_actions:
		_saved_actions = run.actions.size()
		SaveGame.write(run)
		if run.is_over():
			progress_report()

## Records a finished run once (history + profile, §14.1) and returns its progress report. Debug
## starts and tests get a preview that is never saved.
func progress_report() -> Dictionary:
	if run == null or not run.is_over():
		return {}
	if not _recorded:
		_recorded = true
		var s := run.summary()
		if autosave:
			RunHistory.record(s, cfg.act_count())
			_report = Profile.record(cfg, s)
			# KAN-173: an achievement may have granted a card look or back (§17.1) and put it in use;
			# show it from now on, not only after a restart or a Vault visit.
			Art.use_vault(Profile.load_profile().vault)
		else:
			_report = Profile.preview(cfg, s)
	return _report

func apply_window_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var fs := bool(Settings.get_value("fullscreen"))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fs else DisplayServer.WINDOW_MODE_WINDOWED)

## Esc closes the topmost overlay (KAN-039). Screens see keys first and ignore them while one is open.
## With nothing open, Esc during a run opens the pause menu (KAN-046).
func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if Modal.close_top(get_tree()):
			get_viewport().set_input_as_handled()
		elif in_run():
			PauseMenu.open(self)
			get_viewport().set_input_as_handled()

## A run is on screen (map, fight, reward, shop, rest, treasure), not the title or a summary.
func in_run() -> bool:
	return run != null and current != null and not run.is_over() \
		and current.get_script().resource_path != TITLE

## Top-right button: "Menu" (pause menu) during a run, "Settings" elsewhere.
func _on_settings_button() -> void:
	if in_run():
		PauseMenu.open(self)
	else:
		SettingsPanel.open(self)

func _update_settings_button() -> void:
	settings_button.text = "Menu" if in_run() else "Settings"
	settings_button.tooltip_text = "Pause menu (Esc)" if in_run() else ""

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()

## Stops audio first so the audio thread releases its streams, then quits on the next frame.
func quit_game() -> void:
	if audio:
		audio.stop_all()
	await get_tree().process_frame
	get_tree().quit()

func open_rules(start := 0) -> RulesBook:
	return RulesBook.open(self, rules_cfg(), start)

## The numbers the rules book shows: the run's own (Challenge levels change health, rest healing,
## prices...) while a run is on screen, the plain game's on the title (KAN-089).
func rules_cfg() -> GameConfig:
	var on_title: bool = current == null or current.get_script() == load(TITLE)
	return run.cfg if run != null and not on_title else cfg

func apply_post_fx() -> void:
	crt.visible = bool(Settings.get_value("crt"))

## Tweens the background towards palette i (0 = title, 1.. = Act).
func set_palette(i: int) -> void:
	if i == palette_index:
		return
	var instant := palette_index < 0
	palette_index = i
	var mat: ShaderMaterial = bg.material
	var names := ["col_dark", "col_mid", "col_light", "col_accent"]
	for k in 4:
		var target := Color(PALETTES[i][k])
		if instant:
			mat.set_shader_parameter(names[k], target)
		else:
			var from: Color = mat.get_shader_parameter(names[k])
			var tw := create_tween()
			tw.tween_method(func(c): mat.set_shader_parameter(names[k], c), from, target, 1.5)

func show_title() -> void:
	set_palette(0)
	audio.set_mood("title")
	_show(TITLE)

## Rebuilds the screen for run.screen.
func show_current() -> void:
	set_palette(1 + clampi(run.act_index, 0, PALETTES.size() - 2))
	audio.set_mood(music_mood())
	_show(SCREENS[run.screen])

## KAN-093/094: the music key for the current screen; data/music.json maps it to a file.
## KAN-095: keys carry the act ("combat:act1"); music.json may set per-act entries, else the plain key is used.
func music_mood() -> String:
	var key: String = run.screen
	if run.screen == "combat" and run.combat != null:
		key = "combat"
		if run.combat.lineup.any(func(m): return m.is_boss):
			key = "boss"
		elif run.map != null and run.current_node >= 0 and run.map.node(run.current_node).type == "elite":
			key = "elite"
	return "%s:act%d" % [key, run.act_index + 1]

func _show(script_path: String) -> void:
	if current:
		current.queue_free()
		current = null
	var node: Control = Control.new()
	node.set_script(load(script_path))
	node.setup(self, run)
	current = node
	current.size = Vector2(W, H)
	add_child(current)
	move_child(settings_button, -1)  # keep Settings and ? above every screen for drawing and input
	_update_settings_button()
	move_child(help_button, -1)

# ---- args / screenshots ------------------------------------------------------------------------------

func _arg(name: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.split("=", true, 1)[1]
		if a == "--" + name:
			return "1"
	return ""

func _seed_from_args() -> int:
	var s := _arg("seed")
	if s != "":
		return Run.seed_from_text(s)
	randomize()
	return randi() % 1000000

## KAN-131: `--combo=<hand>|all [--combo-auto]` (`./play.sh combo <hand> [auto]`) opens an unsaved Act 2
## fight with two of the hand's cards already in the Trophy row (DebugJump.COMBOS) and the third in the
## lineup. You catch it yourself (10 attempts a turn), or with --combo-auto the game catches it and
## prints PASS/FAIL per hand ("all" runs every hand that way, one fight each).
func _combo_test(name: String, auto: bool) -> void:
	var hands: Array = DebugJump.COMBOS.keys() if name == "all" else [DebugJump.combo_hand(name)]
	if hands.has(""):
		print("Unknown hand '%s'. Use one of: %s, all" % [name, ", ".join(DebugJump.COMBOS.keys())])
		get_tree().quit(1)
		return
	if name == "all":
		auto = true  # one fight per hand, one after another
	var passed := 0
	for hand in hands:
		var cards: Array = DebugJump.COMBOS[hand]
		var shown := "%s %s in the row; catch %s" % [Card.from_code(cards[0]).label(), Card.from_code(cards[1]).label(), Card.from_code(cards[2]).label()]
		DebugJump.combo_fight(run, hand)
		show_current()
		var want := "no hand" if hand == "none" else Trophies.hand_name(cfg, hand)
		current._log("COMBO TEST: %s → %s" % [shown, want])
		if not auto:
			return
		await get_tree().create_timer(1.5).timeout
		var got := ""
		var paid := {}
		for code in [cards[2]]:
			var ev: Array = DebugJump.combo_catch(run, code)
			for e in ev:
				if e.get("type", "") == "trophy_hand":
					got = str(e.hand)
					paid = e.get("paid", {})
			current._handle(ev)
			await get_tree().create_timer(1.0).timeout
		var ok: bool = got == ("" if hand == "none" else str(hand))
		passed += 1 if ok else 0
		print("COMBO %-16s %s  cards %s  scored %s  paid %s" % [hand, "PASS" if ok else "FAIL", " ".join(cards), got if got != "" else "nothing", paid])
		await get_tree().create_timer(TrophyCombo.duration(hand) + 1.0).timeout
	print("COMBO TEST: %d/%d passed" % [passed, hands.size()])

## `--shot=path` saves a screenshot and quits. `--goto=map|combat|boss|shop|rest|treasure|reward`
## moves the run to that screen first; `--demo` also targets/rolls in combat.
func _screenshot_mode(path: String) -> void:
	await get_tree().create_timer(0.3).timeout
	var goto := _arg("goto")
	if goto == "rules":
		open_rules(int(_arg("page")) if _arg("page") != "" else 0)
		await get_tree().create_timer(0.3).timeout
	if goto == "history":
		HistoryPanel.open(self)
		await get_tree().create_timer(0.3).timeout
	if goto == "settings":
		SettingsPanel.open(self)
		await get_tree().create_timer(0.3).timeout
	if goto != "" and goto not in ["map", "title", "rules", "history", "settings"]:
		DebugJump.go(self, run, goto)
		show_current()
		await get_tree().create_timer(1.7 if goto.begins_with("act") else 0.5).timeout  # let palette fades finish
	if _arg("demo") != "" and run.screen == "combat":
		await current.demo()
		await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	quit_game()
