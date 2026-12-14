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

func _ready() -> void:
	theme = UITheme.build()
	size = Vector2(W, H)
	cfg = GameConfig.default_config()
	bg = ColorRect.new()
	bg.size = Vector2(W, H)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/table_background.gdshader")
	bg.material = mat
	add_child(bg)
	Settings.load_settings()
	audio = GameAudio.new()
	add_child(audio)
	apply_window_mode()
	if DisplayServer.get_name() != "headless":
		audio.play_music()
	settings_button = Button.new()
	settings_button.text = "Settings"
	settings_button.add_theme_font_size_override("font_size", 18)
	settings_button.position = Vector2(W - 96, 6)
	settings_button.pressed.connect(func(): SettingsPanel.open(self))
	add_child(settings_button)
	if skip_title or (_arg("seed") != "" and _arg("goto") != "title") or (_arg("goto") not in ["", "title"]):
		new_run(_seed_from_args())
	else:
		show_title()
	if _arg("shot") != "":
		_screenshot_mode(_arg("shot"))

func new_run(seed_value: int) -> void:
	run = Run.start(cfg, seed_value)
	for id in _arg("relics").split(",", false):  # debug/testing
		Relics.acquire(cfg, run.player, id)
	show_current()

func apply_window_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var fs := bool(Settings.get_value("fullscreen"))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fs else DisplayServer.WINDOW_MODE_WINDOWED)

func show_title() -> void:
	_show(TITLE)

## Rebuilds the screen for run.screen.
func show_current() -> void:
	_show(SCREENS[run.screen])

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
	move_child(settings_button, -1)  # keep Settings above every screen for drawing and input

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
		return int(s) if s.is_valid_int() else Rng.hash_string(s)
	randomize()
	return randi() % 1000000

## `--shot=path` saves a screenshot and quits. `--goto=map|combat|boss|shop|rest|treasure|reward`
## moves the run to that screen first; `--demo` also targets/rolls in combat.
func _screenshot_mode(path: String) -> void:
	await get_tree().create_timer(0.3).timeout
	var goto := _arg("goto")
	if goto != "" and goto not in ["map", "title"]:
		DebugJump.go(self, run, goto)
		show_current()
		await get_tree().create_timer(0.5).timeout
	if _arg("demo") != "" and run.screen == "combat":
		await current.demo()
		await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()
