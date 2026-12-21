## On/off switch for every visual effect (docs/vfx-plan.md), saved to user://vfx.cfg. Default: all on.
## Visual only: no toggle changes rules, state, saves or randomness. Tests flip toggles in code
## without saving (set_enabled(..., false)).
class_name VFXSettings
extends RefCounted

const DEFAULTS := {
	"button_squash": true,
	"counter_pop": true,
	"damage_splatter": true,
	"boss_shimmer": true,
	"logo_bob": true,
	"treasure_burst": true,
	"reward_flip": true,
	"monster_fly_in": true,
	"boss_intro": true,
	"trophy_combo": true,
}

static var path := "user://vfx.cfg"
static var _values := {}
static var _loaded := false

static func enabled(toggle: String) -> bool:
	_ensure()
	return bool(_values.get(toggle, DEFAULTS.get(toggle, false)))

static func set_enabled(toggle: String, on: bool, save := false) -> void:
	_ensure()
	_values[toggle] = on
	if save:
		save_settings()

## Every toggle at once (tests: all off must look and play exactly like the game without VFX).
static func set_all(on: bool) -> void:
	_ensure()
	for k in DEFAULTS:
		_values[k] = on

static func load_settings() -> void:
	_loaded = true
	_values = DEFAULTS.duplicate()
	var cf := ConfigFile.new()
	if cf.load(path) != OK:
		return
	for k in DEFAULTS:
		_values[k] = bool(cf.get_value("vfx", k, DEFAULTS[k]))

static func save_settings() -> void:
	var cf := ConfigFile.new()
	for k in _values:
		cf.set_value("vfx", k, _values[k])
	cf.save(path)

static func _ensure() -> void:
	if not _loaded:
		load_settings()
