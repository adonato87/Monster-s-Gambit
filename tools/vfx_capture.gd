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

## Combat with real number changes: the capture changes the player's numbers itself (this is a
## recording tool, not game code), then lets the screen handle the matching events as usual.
func _combat() -> Control:
	return game.current

func _start_combat() -> void:
	game.run.enter_node(game.run.available_nodes()[0])
	game.show_current()

func _event(e: Dictionary, change: Callable) -> void:
	change.call(game.run.player)
	_combat()._handle([e])
	_combat()._refresh()

func _scene_counter_pop() -> void:
	game.skip_title = true
	root.add_child(game)
	length = 96
	crop = Rect2i(0, 0, 290, 360)
	steps[-10] = _start_combat
	steps[10] = func(): _event({"type": "gold", "amount": 3, "source": "Midas"}, func(p): p.gold += 3)
	steps[36] = func(): _event({"type": "damage", "amount": 4, "taken": 4, "blocked": 0}, func(p): p.health -= 4)
	steps[64] = func(): _event({"type": "heal", "amount": 2}, func(p): p.health += 2)

func _scene_damage_splatter() -> void:
	game.skip_title = true
	root.add_child(game)
	length = 84
	crop = Rect2i(0, 60, 420, 300)
	steps[-10] = _start_combat
	steps[8] = func(): _event({"type": "damage", "amount": 2, "taken": 2, "blocked": 0}, func(p): p.health -= 2)
	steps[44] = func(): _event({"type": "damage", "amount": 7, "taken": 7, "blocked": 0}, func(p): p.health -= 7)

func _scene_boss_shimmer() -> void:
	root.add_child(game)
	length = 120
	crop = Rect2i(420, 190, 460, 290)

func _scene_logo_bob() -> void:
	root.add_child(game)
	length = 90
	crop = Rect2i(330, 0, 620, 200)

func _scene_treasure_burst() -> void:
	game.skip_title = true
	root.add_child(game)
	length = 75
	crop = Rect2i(430, 110, 720, 470)
	steps[-12] = func():
		DebugJump.go(game, game.run, "treasure")
		game.run.treasure = {"kind": "relic", "relic": "lucky_coin"}
	steps[6] = func(): game.show_current()

func _scene_reward_flip() -> void:
	game.skip_title = true
	root.add_child(game)
	length = 45
	crop = Rect2i(280, 60, 760, 420)
	steps[-12] = func(): DebugJump.go(game, game.run, "reward")
	steps[6] = func(): game.show_current()

func _scene_monster_fly_in() -> void:
	game.skip_title = true
	root.add_child(game)
	length = 80
	crop = Rect2i(280, 0, 1000, 400)
	steps[6] = _start_combat
	# a Monster leaves the board and the next one comes in (as when a turn starts after a catch)
	steps[44] = func():
		var c = _combat().combat
		c.lineup.pop_front()
		_combat()._handle(c._refill_lineup())
		_combat()._refresh()

func _scene_boss_intro() -> void:
	game.skip_title = true
	root.add_child(game)
	length = 60
	crop = Rect2i(270, 0, 1010, 400)
	steps[-12] = func(): DebugJump.go(game, game.run, "boss")
	steps[6] = func(): game.show_current()
