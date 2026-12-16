## The player's progression profile (§14.1): Trainer XP, Bestiary, Challenge unlocks, last setup.
## Stored as JSON in user://, separate from the run history. Debug starts and tests never write the
## player's real profile. The rules live in Meta (core); this is only loading and saving.
class_name Profile
extends RefCounted

const DEFAULT_PATH := "user://profile.json"
## Tests point this somewhere else.
static var path := DEFAULT_PATH

static func load_profile() -> Dictionary:
	if not FileAccess.file_exists(path):
		return Meta.empty_profile()
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return Meta.empty_profile()
	return Meta.normalize(json.data)

static func save_profile(p: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(p))

## Records a finished run and saves (real runs). Returns Meta.record_run's report.
static func record(cfg: GameConfig, summary: Dictionary) -> Dictionary:
	var p := load_profile()
	var rep := Meta.record_run(cfg, p, summary)
	save_profile(p)
	return rep

## What recording would do, without saving (debug starts and tests show the same summary).
static func preview(cfg: GameConfig, summary: Dictionary) -> Dictionary:
	return Meta.record_run(cfg, load_profile(), summary)

static func remember_setup(setup: Dictionary) -> void:
	var p := load_profile()
	p.last_setup = {"challenge": int(setup.get("challenge", 0)), "starter": str(setup.get("starter", ""))}
	save_profile(p)

## Settings → Reset progress (§14.1). The run history stays.
static func reset() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path) if path.begins_with("user://") else path)
