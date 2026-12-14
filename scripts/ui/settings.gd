## Persistent player settings (user://settings.cfg): volumes 0..1 and fullscreen.
class_name Settings
extends RefCounted

const PATH := "user://settings.cfg"
const DEFAULTS := {"master": 0.8, "music": 0.5, "sfx": 0.8, "fullscreen": false, "crt": true, "card_motion": true}

static var values := {}

static func load_settings(path := PATH) -> void:
	values = DEFAULTS.duplicate()
	var f := ConfigFile.new()
	if f.load(path) == OK:
		for k in DEFAULTS:
			values[k] = f.get_value("settings", k, DEFAULTS[k])

static func save_settings(path := PATH) -> void:
	var f := ConfigFile.new()
	for k in values:
		f.set_value("settings", k, values[k])
	f.save(path)

static func get_value(key: String):
	if values.is_empty():
		load_settings()
	return values.get(key, DEFAULTS.get(key))

static func set_value(key: String, v) -> void:
	if values.is_empty():
		load_settings()
	values[key] = v
