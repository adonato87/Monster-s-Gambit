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

## ---- §15 Trophy row (KAN-130) -----------------------------------------------------------------
## An Act 2 fight with a hand-picked lineup; each step catches one Monster through the real combat
## API (dice set to an exact total, as the tests do) and lets the screen handle the events.

## Starts an Act 2 fight whose lineup and deck are the given card codes (in order).
func _trophy_fight(codes: Array) -> void:
	game.run._begin_act(1)
	game.run.enter_node(game.run.available_nodes()[0])
	var ms: Array[Monster] = []
	for code in codes:
		ms.append(Monster.from_code(code, game.run.cfg, ["fierce"]))
	game.run.combat.encounter_deck = ms
	game.run.combat.trophy_enabled = true
	game.run.player.health = game.run.player.max_health
	game.show_current()

func _trophy_catch(code: String) -> void:
	var c: Combat = _combat().combat
	for m in c.lineup:
		if m.card.code() == code:
			c.attempts_left = maxi(c.attempts_left, 1)
			c.select_target(m.id)
			c.roll(2)
			var v := m.value(game.run.cfg)
			c.dice = [1, v - 1] if v <= 7 else [v - 6, 6]
			_combat()._handle(c.confirm())
			return
	push_error("not in lineup: " + code)

func _trophy_scene(lineup: Array, catches: Array, gap: int, tail: int) -> void:
	game.skip_title = true
	root.add_child(game)
	steps[-12] = func(): _trophy_fight(lineup)
	for i in catches.size():
		var code: String = catches[i]
		steps[8 + i * gap] = func(): _trophy_catch(code)
	length = 8 + (catches.size() - 1) * gap + tail

func _scene_trophy_straight_flush() -> void:
	_trophy_scene(["5H", "6H", "9S", "2C", "7H"], ["5H", "6H", "7H"], 14, 90)
	crop = Rect2i(280, 0, 1000, 400)

func _scene_trophy_three() -> void:
	_trophy_scene(["9S", "2C", "9C", "4D", "9D"], ["9S", "9C", "9D"], 14, 72)
	crop = Rect2i(280, 0, 1000, 400)

func _scene_trophy_flush() -> void:
	_trophy_scene(["2D", "6S", "8D", "4C", "KD"], ["2D", "8D", "KD"], 14, 62)
	crop = Rect2i(280, 0, 1000, 400)

func _scene_trophy_pair() -> void:
	_trophy_scene(["7S", "3D", "7H", "QC", "2C"], ["7S", "7H", "2C"], 14, 50)
	crop = Rect2i(280, 0, 1000, 400)

func _scene_trophy_straight() -> void:
	_trophy_scene(["4C", "9H", "5D", "JS", "6S"], ["4C", "5D", "6S"], 14, 55)
	crop = Rect2i(280, 0, 1000, 400)

## The HANDS note swings the chart open, it stays a moment, then swings shut.
func _scene_trophy_drawer() -> void:
	_trophy_scene(["5H", "6H", "9S", "2C", "7H"], ["5H", "6H"], 10, 70)
	steps[30] = func(): _combat()._toggle_trophy_chart()
	steps[66] = func(): _combat()._toggle_trophy_chart()
	crop = Rect2i(0, 0, 1280, 720)
