class_name Sfx
extends Node
## Plays effects from a small pool of players and limits repeats.

const VOICES := 20
const MIN_GAP := {"arrow": 0.06, "zap": 0.07, "wind": 0.18, "kill": 0.05, "water": 0.12, "explosion": 0.08, "freeze": 0.12, "steam": 0.1, "shatter": 0.08}

var _streams: Dictionary[String, AudioStream] = {}
var _players: Array[AudioStreamPlayer] = []
var _last: Dictionary[String, float] = {}
var _music := AudioStreamPlayer.new()
var _next := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus: String in ["Music", "Effects"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "Effects"
		add_child(p)
		_players.append(p)
	var music: AudioStreamOggVorbis = load("res://assets/audio/music.ogg")
	music.loop = true
	_music.stream = music
	_music.bus = "Music"
	_music.volume_db = -9.0
	add_child(_music)
	_music.play()


func play(id: String, volume_db := 0.0, pitch_spread := 0.08) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last.get(id, -10.0) < MIN_GAP.get(id, 0.03):
		return
	_last[id] = now
	if not _streams.has(id):
		_streams[id] = load("res://assets/audio/%s.wav" % id)
	var p := _players[_next]
	_next = (_next + 1) % VOICES
	p.stream = _streams[id]
	p.volume_db = volume_db
	p.pitch_scale = randf_range(1.0 - pitch_spread, 1.0 + pitch_spread)
	p.play()


static func set_volume(bus: String, value: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(value, 0.0001)))
