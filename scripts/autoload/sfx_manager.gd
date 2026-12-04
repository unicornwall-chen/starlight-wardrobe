extends Node

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_idx: int = 0
var muted: bool = false

func _ready() -> void:
	var paths := {
		"click": "res://assets/audio/sfx_click.wav",
		"equip": "res://assets/audio/sfx_equip.wav",
		"shake": "res://assets/audio/sfx_gacha_shake.wav",
		"ssr": "res://assets/audio/sfx_gacha_ssr.wav",
		"shutter": "res://assets/audio/sfx_shutter.wav",
		"coin": "res://assets/audio/sfx_coin.wav",
	}
	for key in paths:
		if ResourceLoader.exists(paths[key]):
			_streams[key] = load(paths[key])

	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)

func play(sfx_name: String, volume_db: float = -4.0) -> void:
	if muted or not _streams.has(sfx_name):
		return
	var p := _players[_next_idx]
	_next_idx = (_next_idx + 1) % _players.size()
	p.stream = _streams[sfx_name]
	p.volume_db = volume_db
	p.play()
