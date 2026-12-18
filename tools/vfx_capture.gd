## Records a short clip of one VFX effect for its PR (docs/vfx-plan.md).
## VFX_SCENE=<scenario> VFX_OUT=<dir> godot4 --resolution 1280x720 --fixed-fps 30 --path . --script tools/vfx_capture.gd
## Frames go to $VFX_OUT/f_0001.png ...; tools/vfx_gif.sh turns them into a GIF. The player's save,
## history and profile are never touched (scratch paths, like the test runner).
extends SceneTree

const WARM := 20  # frames to let the screen settle before recording

var scenario := ""
var out := ""
var game: Node
var frame := 0
var length := 60
var steps := {}  # frame -> Callable
var crop := Rect2i(0, 0, 1280, 720)

func _initialize() -> void:
	scenario = OS.get_environment("VFX_SCENE")
	out = OS.get_environment("VFX_OUT")
	DirAccess.make_dir_recursive_absolute(out)
	SaveGame.path = "user://capture_run_save.json"
	SaveGame.clear()
	RunHistory.path = "user://capture_history.json"
	Profile.path = "user://capture_profile.json"
	game = load("res://scenes/main.tscn").instantiate()
	call("_scene_" + scenario)

func _process(_d: float) -> bool:
	frame += 1
	var f := frame - WARM
	if steps.has(f):
		steps[f].call()
	if f >= 1 and f <= length:
		var img := root.get_texture().get_image()
		img = img.get_region(crop)
		img.save_png("%s/f_%04d.png" % [out, f])
	return f > length

## ---- scenarios ------------------------------------------------------------------------------

func _scene_button_squash() -> void:
	root.add_child(game)
	length = 66
	crop = Rect2i(380, 460, 520, 260)
	var names := ["New Run", "Seeded Run", "How to Play", "Quit", "New Run"]
	for i in names.size():
		steps[8 + i * 12] = func(): _find_button(game.current, names[i]).button_down.emit()

func _find_button(n: Node, text: String) -> BaseButton:
	if n is Button and n.text == text:
		return n
	for c in n.get_children():
		var r := _find_button(c, text)
		if r:
			return r
	return null
