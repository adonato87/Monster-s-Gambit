## Run history (KAN-036): the last MAX finished runs (§11.2 / §11.3 summaries) and lifetime bests,
## stored as JSON in user://. Debug starts and tests never write the player's real history.
class_name RunHistory
extends RefCounted

const DEFAULT_PATH := "user://history.json"
const MAX := 30
static var path := DEFAULT_PATH

static func _load() -> Dictionary:
	var data := {"runs": [], "totals": {"runs": 0, "wins": 0, "best_points": 0, "best_act": 0}}
	if not FileAccess.file_exists(path):
		return data
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return data
	if json.data.get("runs") is Array:
		data.runs = json.data.runs.filter(func(e): return e is Dictionary)
	if json.data.get("totals") is Dictionary:
		for k in data.totals:
			data.totals[k] = int(json.data.totals.get(k, 0))
	return data

## Newest first. Each entry is a Run.summary() plus "date" and "act" (the Act reached, 1-based).
static func runs() -> Array:
	return _load().runs

## Lifetime totals: {runs, wins, best_points, best_act} (kept even when old entries drop off).
static func best() -> Dictionary:
	return _load().totals

static func record(summary: Dictionary, act_count := 3) -> void:
	var data := _load()
	var e := summary.duplicate()
	var won: bool = e.get("result") == "victory"
	e["act"] = act_count if won else int(e.get("highest_act", 1))
	e["date"] = Time.get_date_string_from_system()
	data.runs.push_front(e)
	if data.runs.size() > MAX:
		data.runs.resize(MAX)
	var t: Dictionary = data.totals
	t.runs += 1
	t.wins += 1 if won else 0
	t.best_points = maxi(t.best_points, int(e.get("total_points", 0)))
	t.best_act = maxi(t.best_act, int(e.act))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))

static func clear() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

## One line per run for the history panel.
static func describe(e: Dictionary) -> String:
	var how := "Victory!" if e.get("result") == "victory" else "Fell in Act %d" % int(e.get("act", 1))
	return "%s  %s  ·  %d pts  ·  %d caught" % [str(e.get("date", "")), how, int(e.get("total_points", 0)),
		int(e.get("monsters_caught", 0))]
