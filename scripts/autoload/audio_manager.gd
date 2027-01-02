extends Node

# Lyria 4 background music approved by player on 2026-12-28.
# Kenney/Freesound CC0 effects plus project-original synthesized cues (tools/generate_r70_audio.mjs).
const SFX_DIR := "res://assets/audio/foley/"
const SFX_KEYS := [
	"click", "page", "door_open", "door_close", "loot", "item", "blade", "draw",
	"hit", "hit_alt", "heavy",
	"step_dirt_1", "step_dirt_2", "step_dirt_3",
	"step_wood_1", "step_wood_2", "step_wood_3",
	"step_grass_1", "step_grass_2", "step_grass_3",
	"hero_voice_1", "hero_voice_2", "hero_voice_3",
	"heavy_voice_1", "heavy_voice_2", "heavy_voice_3",
	"bow_release", "arrow_impact", "sword_swish", "spear_thrust", "saber_impact",
	"hammer_swing", "staff_swing", "sword_cut", "spear_pierce", "staff_knock",
	"shield_contact", "ward_chime", "body_hurt_1", "body_hurt_2", "ko_fall"
]
const AMB_KEYS := ["amb_field", "amb_street", "amb_room"]

const SOUNDSCAPE_CONFIG := {
	"menu": {"bgm_db": -12.0, "amb": "", "amb_db": -60.0},
	"opening": {"bgm_db": -12.0, "amb": "", "amb_db": -60.0},
	"street": {"bgm_db": -12.0, "amb": "amb_street", "amb_db": -16.0},
	"interior": {"bgm_db": -19.0, "amb": "amb_room", "amb_db": -16.0},
	"field": {"bgm_db": -17.0, "amb": "amb_field", "amb_db": -13.0},
	"tavern": {"bgm_db": -12.0, "amb": "amb_room", "amb_db": -19.0},
	"battle": {"bgm_db": -10.0, "amb": "", "amb_db": -60.0},
}
const CROSSFADE_SEC := 0.8
const SILENT_DB := -60.0

signal effect_started(key: String, bus: String)
signal soundscape_changed(ctx: String, bgm_key: String, amb_key: String)

var _bgm_player: AudioStreamPlayer
var _bgm_player_alt: AudioStreamPlayer
var _amb_player: AudioStreamPlayer
var _amb_player_alt: AudioStreamPlayer
var _bgm_tween: Tween
var _amb_tween: Tween
var _sfx_pool: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _last_ui_ms := -1000
var _step_distance := 0.0
var _last_step_motion_ms := -1000
var _last_surface := ""
var _last_step_variant := 0
var _last_voice := {}  # actor -> previous take
var _last_hurt_ms: Array[int] = []
var _last_ko_ms := -1000
var _last_hurt_variant := 0
var current_bgm_key: String = ""
var current_soundscape: String = ""
var current_amb_key: String = ""

func _ready() -> void:
	_bgm_player = _make_score_player(-12.0)
	_bgm_player_alt = _make_score_player(SILENT_DB)
	_amb_player = _make_score_player(SILENT_DB, "Ambience")
	_amb_player_alt = _make_score_player(SILENT_DB, "Ambience")
	# 12 voices: 0..3 for steps/UI, 4..11 dedicated to combat releases, impacts, outcomes and voices.
	for i in range(12):
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_sfx_pool.append(voice)
	_load_stream("town_bgm", "res://assets/audio/huaiyin_street.ogg", true)
	_load_stream("tavern_bgm", "res://assets/audio/huaiyin_tavern.ogg", true)
	_load_stream("battle_bgm", "res://assets/audio/huaiyin_battle.ogg", true)
	for key in SFX_KEYS:
		_load_foley(key, false)
	for key in AMB_KEYS:
		_load_foley(key, true)

	_streams.bowl_tap = _bowl_contact(0.105)
	_streams.bowl_ring = _bowl_contact(0.405)

func _make_score_player(vol_db: float, bus: String = "Score") -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.volume_db = vol_db
	add_child(p)
	return p

func _load_foley(key: String, loop: bool) -> void:
	var ogg := SFX_DIR + key + ".ogg"
	if ResourceLoader.exists(ogg):
		_load_stream(key, ogg, loop)
		return
	var wav := SFX_DIR + key + ".wav"
	if ResourceLoader.exists(wav):
		_load_stream(key, wav, loop)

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
	if _bgm_tween and _bgm_tween.is_valid():
		_bgm_tween.kill()
	if _amb_tween and _amb_tween.is_valid():
		_amb_tween.kill()
	# Let the audio server release the last Ogg playback before the tree exits.
	_bgm_player.stop()
	_bgm_player_alt.stop()
	_amb_player.stop()
	_amb_player_alt.stop()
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

func bgm_target_db(ctx: String = "") -> float:
	var c := ctx if not ctx.is_empty() else current_soundscape
	if SOUNDSCAPE_CONFIG.has(c):
		return float(SOUNDSCAPE_CONFIG[c]["bgm_db"])
	return -12.0

func amb_target_db(ctx: String = "") -> float:
	var c := ctx if not ctx.is_empty() else current_soundscape
	if SOUNDSCAPE_CONFIG.has(c):
		return float(SOUNDSCAPE_CONFIG[c]["amb_db"])
	return SILENT_DB

func play_bgm(key: String = "town_bgm", target_db: float = -999.0, fade_sec: float = CROSSFADE_SEC) -> void:
	current_bgm_key = key
	var dest_db := target_db if target_db > -100.0 else bgm_target_db()
	if not _streams.has(key):
		if _bgm_tween and _bgm_tween.is_valid():
			_bgm_tween.kill()
		if _bgm_player.playing:
			_bgm_player.stop()
		if _bgm_player_alt.playing:
			_bgm_player_alt.stop()
		return
	var next_stream: AudioStream = _streams[key]
	if _bgm_player.stream == next_stream and _bgm_player.playing:
		# Same track across doorway/overworld: smoothly adjust volume without restarting.
		if _bgm_tween and _bgm_tween.is_valid():
			_bgm_tween.kill()
		if fade_sec <= 0.01:
			_bgm_player.volume_db = dest_db
			_bgm_player_alt.stop()
		else:
			_bgm_tween = create_tween().set_parallel(true)
			_bgm_tween.tween_property(_bgm_player, "volume_db", dest_db, fade_sec).set_trans(Tween.TRANS_SINE)
			# A second same-track request may interrupt the preceding crossfade. Complete its outgoing fade too.
			if _bgm_player_alt.playing:
				var out := _bgm_player_alt
				_bgm_tween.tween_property(out, "volume_db", SILENT_DB, fade_sec).set_trans(Tween.TRANS_SINE)
				_bgm_tween.chain().tween_callback(func():
					if is_instance_valid(out) and out != _bgm_player:
						out.stop()
				)
		return
	if _bgm_tween and _bgm_tween.is_valid():
		_bgm_tween.kill()
	if not _bgm_player.playing or fade_sec <= 0.01:
		_bgm_player_alt.stop()
		_bgm_player.stream = next_stream
		_bgm_player.volume_db = dest_db
		_bgm_player.play()
		return
	# Swap players and crossfade smoothly.
	var fading_out := _bgm_player
	var fading_in := _bgm_player_alt
	_bgm_player = fading_in
	_bgm_player_alt = fading_out
	fading_in.stream = next_stream
	fading_in.volume_db = SILENT_DB
	fading_in.play()
	_bgm_tween = create_tween().set_parallel(true)
	_bgm_tween.tween_property(fading_in, "volume_db", dest_db, fade_sec).set_trans(Tween.TRANS_SINE)
	_bgm_tween.tween_property(fading_out, "volume_db", SILENT_DB, fade_sec).set_trans(Tween.TRANS_SINE)
	_bgm_tween.chain().tween_callback(func():
		if is_instance_valid(fading_out) and fading_out != _bgm_player:
			fading_out.stop()
	)

func _set_ambience(amb_key: String, target_db: float, fade_sec: float = CROSSFADE_SEC) -> void:
	current_amb_key = amb_key
	if _amb_tween and _amb_tween.is_valid():
		_amb_tween.kill()
	if amb_key.is_empty() or not _streams.has(amb_key):
		if _amb_player.playing:
			if fade_sec <= 0.01:
				_amb_player.stop()
			else:
				var out := _amb_player
				_amb_tween = create_tween()
				_amb_tween.tween_property(out, "volume_db", SILENT_DB, fade_sec).set_trans(Tween.TRANS_SINE)
				_amb_tween.tween_callback(func():
					if is_instance_valid(out) and current_amb_key.is_empty():
						out.stop()
				)
		_amb_player_alt.stop()
		return
	var next_stream: AudioStream = _streams[amb_key]
	if _amb_player.stream == next_stream and _amb_player.playing:
		if fade_sec <= 0.01:
			_amb_player.volume_db = target_db
			_amb_player_alt.stop()
		else:
			_amb_tween = create_tween().set_parallel(true)
			_amb_tween.tween_property(_amb_player, "volume_db", target_db, fade_sec).set_trans(Tween.TRANS_SINE)
			if _amb_player_alt.playing:
				var out := _amb_player_alt
				_amb_tween.tween_property(out, "volume_db", SILENT_DB, fade_sec).set_trans(Tween.TRANS_SINE)
				_amb_tween.chain().tween_callback(func():
					if is_instance_valid(out) and out != _amb_player:
						out.stop()
				)
		return
	if not _amb_player.playing or fade_sec <= 0.01:
		_amb_player_alt.stop()
		_amb_player.stream = next_stream
		_amb_player.volume_db = target_db
		_amb_player.play()
		return
	var fading_out := _amb_player
	var fading_in := _amb_player_alt
	_amb_player = fading_in
	_amb_player_alt = fading_out
	fading_in.stream = next_stream
	fading_in.volume_db = SILENT_DB
	fading_in.play()
	_amb_tween = create_tween().set_parallel(true)
	_amb_tween.tween_property(fading_in, "volume_db", target_db, fade_sec).set_trans(Tween.TRANS_SINE)
	_amb_tween.tween_property(fading_out, "volume_db", SILENT_DB, fade_sec).set_trans(Tween.TRANS_SINE)
	_amb_tween.chain().tween_callback(func():
		if is_instance_valid(fading_out) and fading_out != _amb_player:
			fading_out.stop()
	)

func set_soundscape(ctx: String, bgm_key: String = "", fade_sec: float = CROSSFADE_SEC) -> void:
	var c := ctx if SOUNDSCAPE_CONFIG.has(ctx) else "street"
	var cfg: Dictionary = SOUNDSCAPE_CONFIG[c]
	current_soundscape = c
	var resolved_bgm := bgm_key
	if resolved_bgm.is_empty():
		match c:
			"tavern": resolved_bgm = "tavern_bgm"
			"battle": resolved_bgm = "battle_bgm"
			_: resolved_bgm = "town_bgm"
	play_bgm(resolved_bgm, float(cfg["bgm_db"]), fade_sec)
	var amb_key := String(cfg["amb"])
	_set_ambience(amb_key, float(cfg["amb_db"]), fade_sec)
	soundscape_changed.emit(c, resolved_bgm, amb_key)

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
	# Reserve indices 4..11 for material cues, strikes, outcomes and voices.
	# Rapid footsteps and page turns stay inside 0..3 and never swallow combat cues.
	var ambient := key.begins_with("step_") or key in ["click", "page"]
	var start_idx := 0 if ambient else 4
	var end_idx := 4 if ambient else _sfx_pool.size()
	for i in range(start_idx, end_idx):
		var candidate := _sfx_pool[i]
		if not candidate.playing:
			voice = candidate
			break
	if voice == null and not ambient:
		# Fallback to lower channels only if all 8 dedicated combat channels are busy.
		for i in range(0, 4):
			if not _sfx_pool[i].playing:
				voice = _sfx_pool[i]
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
	elif key in ["sword_swish", "spear_thrust", "bow_release", "blade", "hammer_swing", "staff_swing"]:
		gain = -12.5
	elif key in ["saber_impact", "arrow_impact", "sword_cut", "spear_pierce", "staff_knock"]:
		gain = -9.5
	elif key == "shield_contact":
		gain = -11.5
	elif key == "ward_chime":
		gain = -11.0
	elif key.begins_with("body_hurt_"):
		gain = -15.0
	elif key == "ko_fall":
		gain = -10.5
	elif key == "loot":
		gain = -13.0
	voice.bus = "Voices" if key.contains("_voice_") else "Effects"
	voice.stream = _streams[key]
	voice.volume_db = gain
	voice.pitch_scale = randf_range(0.95, 1.05) if key != "ward_chime" else randf_range(0.98, 1.02)
	voice.play()
	effect_started.emit(key, voice.bus)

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
func weapon_family_for_unit(unit: Dictionary) -> String:
	var cid := String(unit.get("char_id", unit.get("id", unit.get("character_id", ""))))
	if GameState.party.has(cid):
		var configured := SkillTree.weapon_family(GameState.party.get(cid, {}))
		if not configured.is_empty():
			return configured
	var tid := String(unit.get("template_id", cid))
	var etpl: Dictionary = DataRegistry.get_enemy_template(tid)
	if not etpl.is_empty():
		var wf := String(etpl.get("weapon_family", etpl.get("weapon", "")))
		if wf in ["sword", "saber", "spear", "hammer", "staff", "bow"]:
			return wf
		var skills: Array = Array(etpl.get("skills", []))
		for sk_id in skills:
			var s := String(sk_id)
			if s.contains("bow"): return "bow"
			if s.contains("spear") or s.contains("halberd"): return "spear"
			if s.contains("axe") or s.contains("shackle"): return "hammer"
	return weapon_family(tid if not tid.is_empty() else cid)

func weapon_family(actor_id: String) -> String:
	var configured := SkillTree.weapon_family(GameState.party.get(actor_id, {}))
	if not configured.is_empty():
		return configured
	var etpl: Dictionary = DataRegistry.get_enemy_template(actor_id)
	if not etpl.is_empty():
		var wf := String(etpl.get("weapon_family", etpl.get("weapon", "")))
		if wf in ["sword", "saber", "spear", "hammer", "staff", "bow"]:
			return wf
	var probe := actor_id.to_lower()
	if probe.contains("bow") or probe.contains("archer") or probe.contains("crossbow") or probe.contains("oil_thrower"):
		return "bow"
	if probe.contains("spear") or probe.contains("halberd") or probe.contains("oarsman"):
		return "spear"
	if probe.contains("hammer") or probe == "xu_chu" or probe.contains("tiezhua") or probe.contains("retainer_cap"):
		return "hammer"
	if probe.contains("staff") or probe in ["guojia", "xunyu", "lusu"]:
		return "staff"
	if probe.contains("saber") or probe.contains("blade") or probe.contains("scout") or probe.contains("hook_sailor") or probe.contains("shield"):
		return "saber"
	return "sword"

func is_shielded_unit(unit: Dictionary) -> bool:
	if bool(unit.get("shielded", false)):
		return true
	var tid := String(unit.get("char_id", unit.get("template_id", unit.get("id", ""))))
	var etpl: Dictionary = DataRegistry.get_enemy_template(tid)
	return bool(etpl.get("shielded", false))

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
		"hammer": play_sfx("hammer_swing")
		"staff": play_sfx("staff_swing")
		_: play_sfx("sword_swish")

# Call only at actual contact. No impact audio on missed/invalid targeting.
func play_weapon_impact(family: String) -> void:
	match family:
		"bow": play_sfx("arrow_impact")
		"hammer": play_sfx("heavy")
		"staff": play_sfx("staff_knock")
		"saber": play_sfx("saber_impact")
		"spear": play_sfx("spear_pierce")
		_: play_sfx("sword_cut")

# Real post-resolution outcome layer (called once per strike beat after settlement).
func play_strike_outcome(family: String, outcome: Dictionary) -> void:
	var hit_count := int(outcome.get("hit_count", 0))
	var barrel_hit := bool(outcome.get("barrel_hit", false))
	if hit_count <= 0 and not barrel_hit:
		return
	var physical := bool(outcome.get("physical", true))
	var strategy := bool(outcome.get("strategy", false))
	var casting := bool(outcome.get("casting", false))
	if physical and not casting and not strategy:
		play_weapon_impact(family)
		# Shield-armor surface contact: layered honestly with real damage/hurt (not a fake parry/block).
		if bool(outcome.get("shield_contact", false)):
			play_sfx("shield_contact")
	else:
		play_sfx("item")
	# Real body hurt feedback follows contact in strict event order (capped at max 2 per beat).
	var hurt_n := mini(2, int(outcome.get("hurt_count", hit_count)))
	for _i in range(hurt_n):
		play_body_hurt()
	# Play ward chime ONLY when a real debuff was genuinely warded (e.g. 清议明辨).
	if int(outcome.get("warded_count", 0)) > 0:
		play_sfx("ward_chime")
	if int(outcome.get("ko_count", 0)) > 0:
		play_ko_fall()

func play_body_hurt() -> void:
	var now := Time.get_ticks_msec()
	var recent: Array[int] = []
	for t in _last_hurt_ms:
		if now - t < 90:
			recent.append(t)
	_last_hurt_ms = recent
	if _last_hurt_ms.size() >= 2:
		return
	_last_hurt_ms.append(now)
	_last_hurt_variant = 2 if _last_hurt_variant == 1 else 1
	play_sfx("body_hurt_%d" % _last_hurt_variant)

func play_ko_fall() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_ko_ms < 120:
		return
	_last_ko_ms = now
	play_sfx("ko_fall")
