## Sound effects + music (KAN-025, KAN-093). Owned by Game; screens call game.audio.play("name").
## Music: four mixes of one theme (tools/audio/generate_music.py) play in lockstep inside an
## AudioStreamSynchronized; set_mood() crossfades to the mix for the current screen.
## Uses "Music" and "SFX" buses (created at runtime) so the settings sliders map to bus volumes.
class_name GameAudio
extends Node

const SFX_DIR := "res://Assets/Audio/sfx/"
const MUSIC_DIR := "res://Assets/Audio/music/"
const MOODS: Array[String] = ["main", "combat", "boss", "calm"]
const SILENT_DB := -60.0
const FADE := 1.2
const VOICES := 8

var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _cache := {}
var _sync: AudioStreamSynchronized
## The mix that is (or is fading to be) audible.
var mood := "main"
var _gains := {}  # mood -> linear gain 0..1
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
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)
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
	if _music.playing:
		return
	_build_sync()
	if _sync == null:
		return
	_music.stream = _sync
	_music.play()

func _build_sync() -> void:
	if _sync != null:
		return
	var sync := AudioStreamSynchronized.new()
	sync.stream_count = MOODS.size()
	for i in MOODS.size():
		var s := _stream(MUSIC_DIR + MOODS[i] + ".ogg")
		if s == null:
			return
		if s is AudioStreamOggVorbis:
			s.loop = true
		sync.set_sync_stream(i, s)
		_gains[MOODS[i]] = 1.0 if MOODS[i] == mood else 0.0
		sync.set_sync_stream_volume(i, _db(_gains[MOODS[i]]))
	_sync = sync

## Crossfades the music to one of MOODS (unknown names are ignored).
func set_mood(name: String) -> void:
	if not name in MOODS or name == mood:
		return
	mood = name
	if _sync == null:
		for m in MOODS:
			_gains[m] = 1.0 if m == mood else 0.0
		return
	set_process(true)

func _process(delta: float) -> void:
	if _sync == null:
		set_process(false)
		return
	var busy := false
	for i in MOODS.size():
		var m: String = MOODS[i]
		var target := 1.0 if m == mood else 0.0
		var g: float = move_toward(_gains.get(m, 0.0), target, delta / FADE)
		_gains[m] = g
		busy = busy or g != target
		_sync.set_sync_stream_volume(i, _db(g))
	if not busy:
		set_process(false)

## Current linear gain of a mix (tests read this).
func gain(name: String) -> float:
	return _gains.get(name, 0.0)

func _db(g: float) -> float:
	# equal-power-ish curve so the crossfade has no dip
	return SILENT_DB if g <= 0.001 else maxf(SILENT_DB, linear_to_db(sin(g * PI / 2)))

func _stream(path: String) -> AudioStream:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]

## Stops every voice and drops stream references (call before quitting).
func stop_all() -> void:
	_music.stop()
	_music.stream = null
	for p in _players:
		p.stop()
		p.stream = null

func _exit_tree() -> void:
	_music.stop()
	_music.stream = null
	for p in _players:
		p.stop()
		p.stream = null
	_cache.clear()
