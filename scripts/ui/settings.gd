## Persistent player settings (user://settings.cfg): volumes 0..1 and fullscreen.
class_name Settings
extends RefCounted

const PATH := "user://settings.cfg"
## hints / hint_wins: first-run combat tips (KAN-035), switched off after HINT_WINS won fights.
const DEFAULTS := {"master": 0.8, "music": 0.5, "sfx": 0.8, "fullscreen": false, "crt": true, "card_motion": true,
	"hints": true, "hint_wins": 0}
const HINT_WINS := 2

static var values := {}
## Where settings live; the test runner points this at a test file.
static var path := PATH

static func load_settings(p := "") -> void:
	values = DEFAULTS.duplicate()
	var f := ConfigFile.new()
	if f.load(p if p != "" else path) == OK:
		for k in DEFAULTS:
			values[k] = f.get_value("settings", k, DEFAULTS[k])

static func save_settings(p := "") -> void:
	var f := ConfigFile.new()
	for k in values:
		f.set_value("settings", k, values[k])
	f.save(p if p != "" else path)

static func get_value(key: String):
	if values.is_empty():
		load_settings()
	return values.get(key, DEFAULTS.get(key))

static func set_value(key: String, v) -> void:
	if values.is_empty():
		load_settings()
	values[key] = v
