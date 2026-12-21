## Read-only access to the tunable numbers in data/*.json (§12.3).
## Core code receives a GameConfig instance instead of reading files itself, so tests can pass
## modified configs and balance can change without code changes.
class_name GameConfig
extends RefCounted

const DATA_DIR := "res://data"
const FILES := ["balance", "relics", "bosses", "encounters", "companions", "meta", "trophies", "vault", "achievements"]

## Merged data keyed by file name: data["balance"], data["relics"], ...
var data: Dictionary = {}

static var _default: GameConfig

## Shared instance loaded from res://data. Cached after the first call.
static func default_config() -> GameConfig:
	if _default == null:
		_default = load_from_dir(DATA_DIR)
	return _default

static func load_from_dir(dir: String) -> GameConfig:
	var cfg := GameConfig.new()
	for f in FILES:
		var path: String = dir.path_join(f + ".json")
		if not FileAccess.file_exists(path):
			continue
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
		assert(parsed is Dictionary, "Invalid JSON in " + path)
		cfg.data[f] = parsed
	return cfg

static func from_dict(d: Dictionary) -> GameConfig:
	var cfg := GameConfig.new()
	cfg.data = d.duplicate(true)
	return cfg

## Deep copy, for tests or relic effects that tweak values.
func duplicate_config() -> GameConfig:
	return GameConfig.from_dict(data)

## Path lookup, e.g. get_value("balance.player.hand_size").
func get_value(path: String, fallback = null):
	var node = data
	for part in path.split("."):
		if node is Dictionary and node.has(part):
			node = node[part]
		elif node is Array and part.is_valid_int() and int(part) < node.size():
			node = node[int(part)]
		else:
			assert(fallback != null, "Missing config value: " + path)
			return fallback
	return node

## Sets a value by path (tests / debug only).
func set_value(path: String, value) -> void:
	var parts := path.split(".")
	var node = data
	for i in parts.size() - 1:
		var part := parts[i]
		node = node[int(part)] if node is Array else node[part]
	var last := parts[parts.size() - 1]
	if node is Array:
		node[int(last)] = value
	else:
		node[last] = value

func balance(path: String, fallback = null):
	return get_value("balance." + path, fallback)

func num(path: String) -> int:
	return int(balance(path))

func act(act_index: int) -> Dictionary:
	return balance("acts")[act_index]

func act_count() -> int:
	return balance("acts").size()
