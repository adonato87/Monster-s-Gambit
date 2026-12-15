## Save & continue (KAN-034): one run in progress, stored as Run.to_save() JSON in user://.
## The game writes it after every action and deletes it when the run ends.
class_name SaveGame
extends RefCounted

const DEFAULT_PATH := "user://run_save.json"
## Tests point this somewhere else.
static var path := DEFAULT_PATH

static func exists() -> bool:
	return FileAccess.file_exists(path)

static func write(run: Run) -> void:
	if run == null or run.is_over():
		clear()
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(run.to_save()))

## The saved run, or null (and the bad save is removed) if there is none or it no longer replays.
static func read(cfg: GameConfig) -> Run:
	if not exists():
		return null
	var json := JSON.new()
	var ok := json.parse(FileAccess.get_file_as_string(path)) == OK  # JSON.new() parses quietly
	var r: Run = Run.from_save(cfg, json.data) if ok and json.data is Dictionary else null
	if r == null:
		clear()
	return r

static func clear() -> void:
	if exists():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path) if path.begins_with("user://") else path)
