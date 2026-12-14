## Sound effects + music (KAN-025). Owned by Game; screens call game.audio.play("name").
## Uses "Music" and "SFX" buses (created at runtime) so the settings sliders map to bus volumes.
class_name GameAudio
extends Node

const SFX_DIR := "res://Assets/Audio/sfx/"
const MUSIC := "res://Assets/Audio/music_loop.wav"
const VOICES := 8

var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _cache := {}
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
	var s := _stream(MUSIC)
	if s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = s.data.size() / 2  # 16-bit mono samples
	_music.stream = s
	if s:
		_music.play()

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
