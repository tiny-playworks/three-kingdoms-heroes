extends Node

var _bgm_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _streams: Dictionary = {}

func _ready() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -14.0
	add_child(_bgm_player)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.volume_db = -6.0
	add_child(_sfx_player)

	_load_stream("town_bgm", "res://assets/audio/town_bgm.wav", true)
	_load_stream("click", "res://assets/audio/ui_click.wav", false)
	_load_stream("hit", "res://assets/audio/combat_hit.wav", false)
	_load_stream("fanfare", "res://assets/audio/fanfare.wav", false)

func _load_stream(key: String, path: String, loop: bool) -> void:
	if ResourceLoader.exists(path):
		var s = load(path)
		if s is AudioStreamWAV and loop:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_end = int(s.get_length() * s.mix_rate)
		_streams[key] = s

func play_bgm(key: String = "town_bgm") -> void:
	if not _streams.has(key):
		return
	if _bgm_player.stream == _streams[key] and _bgm_player.playing:
		return
	_bgm_player.stream = _streams[key]
	_bgm_player.play()

func play_sfx(key: String) -> void:
	if not _streams.has(key):
		return
	_sfx_player.stream = _streams[key]
	_sfx_player.play()
