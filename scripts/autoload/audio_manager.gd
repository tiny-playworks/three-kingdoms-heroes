extends Node

# Lyria 4 background music approved by player on 2026-12-28.
# Kenney CC0 effects plus two locally synthesized ceramic contacts.
const SFX_DIR := "res://assets/audio/foley/"
const SFX_KEYS := ["click", "page", "door_open", "door_close", "loot", "item", "blade", "draw", "hit", "hit_alt", "heavy", "step_dirt_1", "step_dirt_2", "step_dirt_3", "step_wood_1", "step_wood_2", "step_wood_3", "step_grass_1", "step_grass_2", "step_grass_3", "hero_voice_1", "hero_voice_2", "hero_voice_3", "heavy_voice_1", "heavy_voice_2", "heavy_voice_3", "bow_release", "arrow_impact", "sword_swish", "spear_thrust", "saber_impact"]
signal effect_started(key: String, bus: String)
var _bgm_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _last_ui_ms := -1000
var _step_distance := 0.0
var _last_step_motion_ms := -1000
var _last_surface := ""
var _last_step_variant := 0
var _last_voice := {}  # actor -> previous take
var current_bgm_key: String = ""

func _ready() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = "Score"
	_bgm_player.volume_db = -12.0
	add_child(_bgm_player)
	for i in range(8):
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_sfx_pool.append(voice)
	_load_stream("town_bgm", "res://assets/audio/huaiyin_street.ogg", true)
	_load_stream("tavern_bgm", "res://assets/audio/huaiyin_tavern.ogg", true)
	_load_stream("battle_bgm", "res://assets/audio/huaiyin_battle.ogg", true)
	for key in SFX_KEYS:
		_load_stream(key, SFX_DIR + key + ".ogg", false)

	_streams.bowl_tap = _bowl_contact(0.105)
	_streams.bowl_ring = _bowl_contact(0.405)

# One dry stick contact and the inharmonic decay of a ceramic rim.
# Generated once, outside the gameplay RNG. Replace with recorded Foley when available.
func _bowl_contact(duration: float) -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.mix_rate = 24000
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	var samples := PackedByteArray()
	samples.resize(roundi(duration * sound.mix_rate) * 2)
	var noise := RandomNumberGenerator.new()
	noise.seed = 62
	for i in samples.size() / 2:
		var t := i / float(sound.mix_rate)
		var click := noise.randf_range(-0.28,0.28) * exp(-t*460.0)
		var rim := sin(TAU*1031.0*t)*0.34 + sin(TAU*2463.0*t)*0.22 + sin(TAU*3810.0*t)*0.11
		var env := minf(t*1600.0,1.0)*exp(-6.0*t/duration)
		samples.encode_s16(i*2,roundi(32767.0*(click + rim*env)))
	sound.data = samples
	return sound

func quit_game() -> void:
	await stop_playback()
	get_tree().quit()

func stop_playback() -> void:
	# Let the audio server release the last Ogg playback before the tree exits.
	_bgm_player.stop()
	for channel in _sfx_pool:
		channel.stop()
	var end := Time.get_ticks_msec()+120
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame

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
	# Keep old reward callers working, but avoid the previous repetitive jingle.
	if key == "fanfare":
		key = "loot"
	if key == "hit":
		key = "hit_alt" if randi() % 2 == 1 else "hit"
	if key in ["click", "page"]:
		var now := Time.get_ticks_msec()
		if now - _last_ui_ms < 105:
			return
		_last_ui_ms = now
	if not _streams.has(key):
		return
	var voice: AudioStreamPlayer = null
	# Reserve four channels for material cues, strikes and voices. Rapid
	# footsteps and page turns must not swallow the next door or contact.
	var ambient := key.begins_with("step_") or key in ["click","page"]
	for i in (4 if ambient else _sfx_pool.size()):
		var candidate := _sfx_pool[i]
		if not candidate.playing:
			voice = candidate
			break
	if voice == null:
		return
	var gain := -11.0
	if key.begins_with("step_"):
		gain = -22.0
	elif key in ["click", "page"]:
		gain = -19.0
	elif key in ["hit", "hit_alt", "heavy"]:
		gain = -9.0
	elif key in ["door_open", "door_close"]:
		gain = -15.0
	elif key.contains("_voice_"):
		gain = -10.0
	elif key in ["sword_swish", "spear_thrust", "bow_release", "blade"]:
		gain = -13.0
	elif key in ["saber_impact", "arrow_impact"]:
		gain = -10.0
	elif key == "loot":
		gain = -13.0
	voice.bus = "Voices" if key.contains("_voice_") else "Effects"
	voice.stream = _streams[key]
	voice.volume_db = gain
	voice.pitch_scale = randf_range(0.94, 1.06)
	voice.play()
	effect_started.emit(key,voice.bus)

# Drive footsteps from real travelled distance, not animation alone.
# No movement = no sound; after a pause do not carry an old step into a new scene.
func player_step(distance: float, stride: float, surface: String = "dirt") -> void:
	if distance <= 0.25:
		return
	if surface not in ["dirt", "grass", "wood"]:
		surface = "dirt"
	var now := Time.get_ticks_msec()
	if now - _last_step_motion_ms > 450 or surface != _last_surface:
		_step_distance = 0.0
	_last_step_motion_ms = now
	_last_surface = surface
	_step_distance += distance
	var spacing := maxf(stride, 12.0)
	if _step_distance < spacing:
		return
	_step_distance = fmod(_step_distance, spacing)
	_last_step_variant = (_last_step_variant + 1 + randi_range(0, 1)) % 3
	play_sfx("step_%s_%d" % [surface, _last_step_variant + 1])
# Weapon audio category is independent of character voice and tactical stats.
# Equipped weapons share their family with the chart and the actor.
func weapon_family(actor_id: String) -> String:
	var configured := SkillTree.weapon_family(GameState.party.get(actor_id, {}))
	if not configured.is_empty():
		return configured
	var probe := actor_id.to_lower()
	if probe.contains("bow") or probe.contains("archer"):
		return "bow"
	if probe.contains("spear") or probe.contains("halberd"):
		return "spear"
	if probe.contains("hammer") or probe == "xu_chu":
		return "hammer"
	if probe.contains("saber") or probe.contains("blade"):
		return "saber"
	return "sword"

# Call at initial windup, never during skill preview/selection.
func play_attack_voice(actor_id: String) -> void:
	var prefix := ""
	if actor_id == "lin_qingyun":
		prefix = "hero_voice"
	elif actor_id == "xu_chu":
		prefix = "heavy_voice"
	else:
		return
	var last := int(_last_voice.get(actor_id, 0))
	var take := 1 + ((last + randi_range(0, 1)) % 3)
	if take == last:
		take = (take % 3) + 1
	_last_voice[actor_id] = take
	play_sfx("%s_%d" % [prefix, take])

# Call as the strike leaves the character or arrow releases.
func play_weapon_release(family: String) -> void:
	match family:
		"bow": play_sfx("bow_release")
		"spear": play_sfx("spear_thrust")
		"saber": play_sfx("blade")
		"hammer": play_sfx("spear_thrust")
		"staff": play_sfx("spear_thrust")
		_: play_sfx("sword_swish")

# Call only at actual contact. No impact audio on missed/invalid targeting.
func play_weapon_impact(family: String) -> void:
	match family:
		"bow": play_sfx("arrow_impact")
		"hammer", "staff": play_sfx("heavy")
		"saber": play_sfx("saber_impact")
		_: play_sfx("hit")