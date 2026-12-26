extends Node

var _players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _heli: AudioStreamPlayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load("click", "res://assets/audio/ui_click.wav")
	_load("radio", "res://assets/audio/radio_confirm.wav")
	_load("rifle", "res://assets/audio/rifle_burst.wav")
	_load("cannon", "res://assets/audio/tank_cannon.wav")
	_load("rocket", "res://assets/audio/rocket_launch.wav")
	_load("explode", "res://assets/audio/explosion.wav")
	_load("explode_heavy", "res://assets/audio/explosion_heavy.wav")
	_load("heli", "res://assets/audio/heli_rotor.wav")
	_load("place", "res://assets/audio/building_place.wav")
	_load("victory", "res://assets/audio/victory.wav")
	_load("defeat", "res://assets/audio/defeat.wav")
	_load("harvest", "res://assets/audio/harvest.wav")
	_load("autocannon", "res://assets/audio/autocannon.wav")
	for i in 12:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)
	_heli = AudioStreamPlayer.new()
	_heli.volume_db = -10.0
	add_child(_heli)
	if _streams.has("heli"):
		var stream: AudioStream = _streams["heli"]
		if stream is AudioStreamWAV:
			(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		_heli.stream = stream

func _load(key: String, path: String) -> void:
	if ResourceLoader.exists(path):
		_streams[key] = load(path)

func play(key: String, volume_db: float = 0.0) -> void:
	if GameState.muted:
		return
	if not _streams.has(key):
		return
	for p in _players:
		if not p.playing:
			p.stream = _streams[key]
			p.volume_db = volume_db
			p.play()
			return
	_players[0].stream = _streams[key]
	_players[0].volume_db = volume_db
	_players[0].play()

func set_heli_active(active: bool) -> void:
	if GameState.muted:
		if _heli.playing:
			_heli.stop()
		return
	if active and not _heli.playing:
		_heli.play()
	elif not active and _heli.playing:
		_heli.stop()

func toggle_mute() -> void:
	GameState.muted = not GameState.muted
	if GameState.muted:
		for p in _players:
			p.stop()
		_heli.stop()

func shutdown() -> void:
	for p in _players:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	if is_instance_valid(_heli):
		_heli.stop()
		_heli.stream = null
	_streams.clear()

func _exit_tree() -> void:
	shutdown()
