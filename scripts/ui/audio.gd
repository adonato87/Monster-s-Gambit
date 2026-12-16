## Sound effects + music (KAN-025, KAN-093). Owned by Game; screens call game.audio.play("name").
## Music (KAN-093/094): data/music.json maps each screen to a file "set/mix" under MUSIC_DIR;
## set_mood(screen) crossfades to it. Mixes of one set play in lockstep (AudioStreamSynchronized).
## Uses "Music" and "SFX" buses (created at runtime) so the settings sliders map to bus volumes.
class_name GameAudio
extends Node

const SFX_DIR := "res://Assets/Audio/sfx/"
const MUSIC_DIR := "res://Assets/Audio/music/"
const MUSIC_CONFIG := "res://data/music.json"
const SETS: Array[String] = ["lounge", "velvet", "drift", "jackpot"]
const MIXES: Array[String] = ["main", "combat", "boss", "calm"]
const DEFAULT_SCREENS := {"title": "drift/calm", "map": "drift/calm", "combat": "velvet/combat", "elite": "jackpot/combat", "boss": "lounge/main", "shop": "drift/main", "rest": "lounge/calm", "reward": "velvet/calm", "treasure": "velvet/calm", "victory": "jackpot/main", "defeat": "lounge/calm", "combat:act1": "drift/calm", "elite:act1": "drift/calm"}
const SILENT_DB := -60.0
const FADE := 1.2
const VOICES := 8

var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _cache := {}
var _groups := {}  # set name -> {player, sync, files}
## Screen key whose music is (or is fading to be) audible.
var mood := "title"
## Screen key -> "set/mix" (from data/music.json).
var screens := {}
var _gains := {}  # "set/mix" -> linear gain 0..1
## Names of every sound played (tests read this).
var history: Array[String] = []

func _ready() -> void:
	for bus in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	apply_settings()

func apply_settings() -> void:
	_set_bus("Master", float(Settings.get_value("master")))
	_set_bus("Music", float(Settings.get_value("music")))
	_set_bus("SFX", float(Settings.get_value("sfx")))

func _set_bus(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
		AudioServer.set_bus_mute(i, v <= 0.001)

func play(name: String, pitch_jitter := 0.04) -> void:
	history.append(name)
	var s := _stream(SFX_DIR + name + ".wav")
	if s == null:
		return
	var p := _players[_next]
	_next = (_next + 1) % VOICES
	p.stream = s
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()

func play_music() -> void:
	if not _groups.is_empty():
		return
	_build()
	for set_name in _groups:
		_groups[set_name].player.play()

## One AudioStreamPlayer per music set in use; its mixes sit in one AudioStreamSynchronized so they
## stay sample-locked. Different sets have different lengths and loop on their own.
func _build() -> void:
	if not _groups.is_empty():
		return
	if screens.is_empty():
		screens = load_screens()
	var files: Array[String] = []
	for f in screens.values():
		if not f in files and _stream(MUSIC_DIR + f + ".ogg") != null:
			files.append(f)
	for f in files:
		var set_name := f.get_slice("/", 0)
		if not _groups.has(set_name):
			var p := AudioStreamPlayer.new()
			p.bus = "Music"
			add_child(p)
			_groups[set_name] = {"player": p, "sync": AudioStreamSynchronized.new(), "files": []}
		_groups[set_name].files.append(f)
	for set_name in _groups:
		var grp: Dictionary = _groups[set_name]
		var sync: AudioStreamSynchronized = grp.sync
		sync.stream_count = grp.files.size()
		for i in grp.files.size():
			var s := _stream(MUSIC_DIR + grp.files[i] + ".ogg")
			if s is AudioStreamOggVorbis:
				s.loop = true
			sync.set_sync_stream(i, s)
			_gains[grp.files[i]] = 1.0 if grp.files[i] == file_for(mood) else 0.0
			sync.set_sync_stream_volume(i, _db(_gains[grp.files[i]]))
		grp.player.stream = sync

## The screen -> file table from data/music.json (missing or bad entries fall back to DEFAULT_SCREENS).
static func load_screens() -> Dictionary:
	var out := DEFAULT_SCREENS.duplicate()
	var f := FileAccess.open(MUSIC_CONFIG, FileAccess.READ)
	if f:
		var data = JSON.parse_string(f.get_as_text())
		if data is Dictionary and data.get("screens") is Dictionary:
			for k in data.screens:
				out[k] = str(data.screens[k])
	return out

## The music file ("set/mix") a mood (screen key) plays.
func file_for(m: String) -> String:
	if screens.is_empty():
		screens = load_screens()
	if screens.has(m):
		return screens[m]
	return screens.get(m.get_slice(":", 0), screens.get("map", ""))  # "combat:act2" -> "combat"

## Crossfades the music to the file for a screen key (title, map, combat, elite, boss, shop, ...),
## optionally with an act suffix ("combat:act1").
func set_mood(name: String) -> void:
	if name == mood:
		return
	mood = name
	set_process(true)

func _process(delta: float) -> void:
	var target_file := file_for(mood)
	var busy := false
	for set_name in _groups:
		var grp: Dictionary = _groups[set_name]
		for i in grp.files.size():
			var f: String = grp.files[i]
			var target := 1.0 if f == target_file else 0.0
			var g: float = move_toward(_gains.get(f, 0.0), target, delta / FADE)
			_gains[f] = g
			busy = busy or g != target
			grp.sync.set_sync_stream_volume(i, _db(g))
	if not busy:
		set_process(false)

## Current linear gain of a music file "set/mix" (tests read this).
func gain(file: String) -> float:
	return _gains.get(file, 0.0)

func _db(g: float) -> float:
	# equal-power-ish curve so the crossfade has no dip
	return SILENT_DB if g <= 0.001 else maxf(SILENT_DB, linear_to_db(sin(g * PI / 2)))

func _stop_music() -> void:
	for set_name in _groups:
		_groups[set_name].player.stop()
		_groups[set_name].player.stream = null
	_groups.clear()

## True while any music set is playing.
func music_playing() -> bool:
	return _groups.values().any(func(g): return g.player.playing)

func _stream(path: String) -> AudioStream:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]

## Stops every voice and drops stream references (call before quitting).
func stop_all() -> void:
	_stop_music()
	for p in _players:
		p.stop()
		p.stream = null

func _exit_tree() -> void:
	_stop_music()
	for p in _players:
		p.stop()
		p.stream = null
	_cache.clear()
