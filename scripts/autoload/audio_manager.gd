extends Node

# AudioManager — Per producer decision, BOTH candidate tracks (town_huaiyin_morning_market.mp3 with vocals,
# town_moon_over_pavilion.mp3 & old town_bgm.wav judged eerie) are held as unassigned candidates.
# Replaced with new original Lyria 4 candidates for street, tavern and battle; audition pending.

var _bgm_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _streams: Dictionary = {}
var current_bgm_key: String = ""

func _ready() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -12.0
	add_child(_bgm_player)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.volume_db = -6.0
	add_child(_sfx_player)

	# Original Lyria 4 instrumentals. Loop seam crossfaded; player listening approval pending.
	_load_stream("town_bgm", "res://assets/audio/huaiyin_street.ogg", true)
	_load_stream("tavern_bgm", "res://assets/audio/huaiyin_tavern.ogg", true)
	_load_stream("battle_bgm", "res://assets/audio/huaiyin_battle.ogg", true)
	_load_stream("click", "res://assets/audio/ui_click.wav", false)
	_load_stream("hit", "res://assets/audio/combat_hit.wav", false)
	_load_stream("fanfare", "res://assets/audio/fanfare.wav", false)

func _load_stream(key: String, path: String, loop: bool) -> void:
	if ResourceLoader.exists(path):
		var s = load(path)
		if s is AudioStreamOggVorbis and loop:
			s.loop = true
		elif s is AudioStreamMP3 and loop:
			s.loop = true
		elif s is AudioStreamWAV and loop:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_end = int(s.get_length() * s.mix_rate)
		_streams[key] = s

func play_bgm(key: String = "town_bgm") -> void:
	current_bgm_key = key
	if not _streams.has(key):
		if _bgm_player.playing:
			_bgm_player.stop()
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
