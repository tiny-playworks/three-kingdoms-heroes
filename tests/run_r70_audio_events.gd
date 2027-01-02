extends Node

# Automated event-alignment & soundscape verification for #44.
# Covers A1–A5 by observing AudioManager.effect_started & soundscape_changed on real scenes.
const TEST_SAVE := "user://test_r70_audio_events.json"

var _passed := 0
var _failed := 0
var _events: Array[Dictionary] = []
var _soundscapes: Array[Dictionary] = []

func _ready() -> void:
	AudioManager.effect_started.connect(func(key: String, bus: String):
		_events.append({"key": key, "bus": bus, "ms": Time.get_ticks_msec()})
	)
	AudioManager.soundscape_changed.connect(func(ctx: String, bgm_key: String, amb_key: String):
		_soundscapes.append({"ctx": ctx, "bgm": bgm_key, "amb": amb_key})
	)
	call_deferred("_run")

func _check(cond: bool, label: String) -> bool:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
		return true
	_failed += 1
	printerr("[FAIL] %s" % label)
	return false

func _wait_frames(n: int = 8) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _event_keys() -> Array[String]:
	var out: Array[String] = []
	for e in _events:
		out.append(String(e["key"]))
	return out

func _idx_of(keys: Array[String], target: String) -> int:
	for i in range(keys.size()):
		if keys[i] == target:
			return i
	return -1

func _idx_prefix(keys: Array[String], prefix: String) -> int:
	for i in range(keys.size()):
		if keys[i].begins_with(prefix):
			return i
	return -1

func _find_unit(bs: Node, cid: String, team: String = "") -> Dictionary:
	for u in bs.units:
		if String(u.get("char_id", "")) == cid and (team.is_empty() or String(u["team"]) == team):
			return u
	return {}

func _run() -> void:
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	GameState.active_save_path = TEST_SAVE
	GameState.reset_new_game("听音校尉", false)

	# --- A1 & A2: Verify all 6 weapon families & enemy template mapping in live BattleScene ---
	# Give protagonist weapons of each family in inventory for weapon-swap audit (test-only battle setup)
	GameState.recruit_hero("xu_chu")
	GameState.recruit_hero("xunyu")
	GameState.recruit_hero("zhaoyun")

	SceneRouter.start_battle({
		"mode": "wild",
		"biome": "plains_grassland",
		"region_id": "huaixu_ridge",
		"is_story_battle": false,
		"enemies": ["blade_bandit", "shield_bandit", "hedong_spearman", "masked_crossbowman"],
		"return_scene": "overworld_map",
		"return_pos": Vector2(6730, 3045),
		"title": "R70 音效校验战",
		"subtitle": "全兵器与受击结果校验"
	})
	await _wait_frames(15)
	var bs := get_tree().current_scene
	if bs._dialogue and bs._dialogue.is_open():
		bs._dialogue._close()
	await _wait_frames(4)

	var lin := _find_unit(bs, "lin_qingyun", "ally")
	var xu := _find_unit(bs, "xu_chu", "ally")
	var xun := _find_unit(bs, "xunyu", "ally")
	var zhao := _find_unit(bs, "zhaoyun", "ally")
	var blade_e := _find_unit(bs, "blade_bandit", "enemy")
	var shield_e := _find_unit(bs, "shield_bandit", "enemy")
	var spear_e := _find_unit(bs, "hedong_spearman", "enemy")
	var bow_e := _find_unit(bs, "masked_crossbowman", "enemy")

	# Position attacker & targets adjacent cleanly
	lin["cell"] = Vector2i(3, 2)
	blade_e["cell"] = Vector2i(4, 2)
	shield_e["cell"] = Vector2i(3, 3)
	spear_e["cell"] = Vector2i(5, 2)
	bow_e["cell"] = Vector2i(6, 2)
	xu["cell"] = Vector2i(4, 1)
	xun["cell"] = Vector2i(2, 2)
	zhao["cell"] = Vector2i(4, 3)
	for u in bs.units:
		if bs.unit_nodes.has(u["uid"]):
			bs.unit_nodes[u["uid"]].position = bs.cell_to_screen(u["cell"])
	blade_e["hp"] = 500; blade_e["max_hp"] = 500
	shield_e["hp"] = 500; shield_e["max_hp"] = 500
	lin["hp"] = 500; lin["max_hp"] = 500

	var basic_sk := DataRegistry.get_skill("basic_attack")

	# 1) Saber (Lin with forge_saber)
	GameState.party["lin_qingyun"]["weapon"] = "forge_saber"
	_events.clear()
	await bs._apply_skill_effect(lin, basic_sk, blade_e["cell"])
	var k_saber := _event_keys()
	_check(_idx_of(k_saber, "blade") >= 0 and _idx_of(k_saber, "saber_impact") > _idx_of(k_saber, "blade") and _idx_prefix(k_saber, "body_hurt_") > _idx_of(k_saber, "saber_impact"),
		"A1 Saber order: blade -> saber_impact -> body_hurt (%s)" % str(k_saber))

	# 2) Sword (Lin with qingfeng_blade)
	GameState.party["lin_qingyun"]["weapon"] = "qingfeng_blade"
	_events.clear()
	await bs._apply_skill_effect(lin, basic_sk, blade_e["cell"])
	var k_sword := _event_keys()
	_check(_idx_of(k_sword, "sword_swish") >= 0 and _idx_of(k_sword, "sword_cut") > _idx_of(k_sword, "sword_swish") and _idx_prefix(k_sword, "body_hurt_") > _idx_of(k_sword, "sword_cut"),
		"A1 Sword order: sword_swish -> sword_cut -> body_hurt (%s)" % str(k_sword))

	# 3) Spear (Zhao Yun)
	_events.clear()
	await bs._apply_skill_effect(zhao, basic_sk, blade_e["cell"])
	var k_spear := _event_keys()
	_check(_idx_of(k_spear, "spear_thrust") >= 0 and _idx_of(k_spear, "spear_pierce") > _idx_of(k_spear, "spear_thrust") and _idx_prefix(k_spear, "body_hurt_") > _idx_of(k_spear, "spear_pierce"),
		"A1 Spear order: spear_thrust -> spear_pierce -> body_hurt (%s)" % str(k_spear))

	# 4) Hammer (Xu Chu)
	_events.clear()
	await bs._apply_skill_effect(xu, basic_sk, blade_e["cell"])
	var k_hammer := _event_keys()
	_check(_idx_of(k_hammer, "hammer_swing") >= 0 and _idx_of(k_hammer, "heavy") > _idx_of(k_hammer, "hammer_swing") and _idx_prefix(k_hammer, "body_hurt_") > _idx_of(k_hammer, "heavy"),
		"A1 Hammer order: hammer_swing -> heavy -> body_hurt (%s)" % str(k_hammer))

	# 5) Staff (Xun Yu basic attack)
	xun["cell"] = Vector2i(4, 3)
	zhao["cell"] = Vector2i(1, 1)
	_events.clear()
	await bs._apply_skill_effect(xun, basic_sk, blade_e["cell"])
	var k_staff := _event_keys()
	_check(_idx_of(k_staff, "staff_swing") >= 0 and _idx_of(k_staff, "staff_knock") > _idx_of(k_staff, "staff_swing") and _idx_prefix(k_staff, "body_hurt_") > _idx_of(k_staff, "staff_knock"),
		"A1 Staff order: staff_swing -> staff_knock -> body_hurt (%s)" % str(k_staff))

	# 6) Bow (Lin with forge_bow)
	GameState.party["lin_qingyun"]["weapon"] = "forge_bow"
	_events.clear()
	await bs._apply_skill_effect(lin, basic_sk, blade_e["cell"])
	var k_bow := _event_keys()
	_check(_idx_of(k_bow, "bow_release") >= 0 and _idx_of(k_bow, "arrow_impact") > _idx_of(k_bow, "bow_release") and _idx_prefix(k_bow, "body_hurt_") > _idx_of(k_bow, "arrow_impact"),
		"A1 Bow order: bow_release -> arrow_impact -> body_hurt (%s)" % str(k_bow))

	# Explicit separation checks
	_check(k_hammer.has("hammer_swing") and not k_hammer.has("spear_thrust"), "A1 Hammer release distinct from spear")
	_check(k_staff.has("staff_swing") and not k_staff.has("spear_thrust"), "A1 Staff release distinct from spear")
	_check(k_sword.has("sword_cut") and k_spear.has("spear_pierce") and k_staff.has("staff_knock"), "A1 Sword/Spear/Staff impacts all distinct")

	# --- A2: Enemy weapon templates & real shield-armor contact (NOT fake block!) ---
	_check(AudioManager.weapon_family_for_unit(shield_e) == "saber", "A2 shield_bandit weapon family = saber")
	_check(AudioManager.weapon_family_for_unit(spear_e) == "spear", "A2 hedong_spearman weapon family = spear")
	_check(AudioManager.weapon_family_for_unit(bow_e) == "bow", "A2 masked_crossbowman weapon family = bow")
	_check(AudioManager.is_shielded_unit(shield_e) and not AudioManager.is_shielded_unit(blade_e), "A2 shielded unit flag accurate")

	GameState.party["lin_qingyun"]["weapon"] = "qingfeng_blade"
	var shield_hp_before := int(shield_e["hp"])
	_events.clear()
	await bs._apply_skill_effect(lin, basic_sk, shield_e["cell"])
	var k_sh := _event_keys()
	_check(int(shield_e["hp"]) < shield_hp_before, "A2 Shielded target still takes real damage (no fake block)")
	_check(k_sh.has("sword_cut") and k_sh.has("shield_contact") and _idx_prefix(k_sh, "body_hurt_") >= 0,
		"A2 Shielded target plays weapon impact + shield_contact + body_hurt (%s)" % str(k_sh))

	# --- A3: Ward chime ONLY on genuine debuff ward (Xun Yu 清议明辨), plus KO fall ---
	xun["equipped_passive"] = "qingyi_mingbian"
	# 3a) Plain attack against ally with Xun Yu passive -> NO ward_chime!
	_events.clear()
	await bs._apply_skill_effect(blade_e, basic_sk, lin["cell"])
	var k_plain_ally := _event_keys()
	_check(not k_plain_ally.has("ward_chime"), "A3 Plain attack against Qingyi Mingbian team emits NO ward_chime (%s)" % str(k_plain_ally))

	# 3b) Debuff skill (weaken_atk) against ally with Xun Yu passive -> MUST emit ward_chime!
	var debuff_sk := {"id": "test_weaken", "name": "威吓斩", "target_type": "enemy", "range": 1, "power_mult": 1.0, "effect": "weaken_atk", "effect_value": 6, "delay": 100}
	_events.clear()
	await bs._apply_skill_effect(blade_e, debuff_sk, lin["cell"])
	var k_ward := _event_keys()
	_check(k_ward.has("ward_chime"), "A3 Debuff genuinely warded by Qingyi Mingbian emits ward_chime (%s)" % str(k_ward))

	# 3c) Lethal strike emits ko_fall (max 1)
	blade_e["hp"] = 1
	_events.clear()
	await bs._apply_skill_effect(lin, basic_sk, blade_e["cell"])
	var k_ko := _event_keys()
	var ko_n := 0
	for k in k_ko:
		if k == "ko_fall": ko_n += 1
	_check(ko_n == 1, "A3 Lethal strike emits ko_fall exactly once (%s)" % str(k_ko))

	# --- A4: Empty / no-target strike emits NO impact/hurt/ward/ko ---
	_events.clear()
	await bs._apply_skill_effect(lin, basic_sk, Vector2i(0, 0))
	var k_miss := _event_keys()
	var bad_miss := k_miss.has("sword_cut") or k_miss.has("shield_contact") or k_miss.has("ward_chime") or k_miss.has("ko_fall") or _idx_prefix(k_miss, "body_hurt_") >= 0
	_check(not bad_miss, "A4 Empty-cell strike emits zero impact/hurt/ward/ko (%s)" % str(k_miss))

	# --- A5: Soundscape transitions across street / interior / tavern / field / battle ---
	_soundscapes.clear()
	SceneRouter.go_to("huaiyin_town", Vector2(930, 650))
	await _wait_frames(10)
	_check(AudioManager.current_soundscape == "street" and AudioManager.current_bgm_key == "town_bgm" and AudioManager.current_amb_key == "amb_street",
		"A5 Huaiyin street -> street / town_bgm / amb_street")
	var bgm_stream_before := AudioManager._bgm_player.stream
	var bgm_player_before := AudioManager._bgm_player

	SceneRouter.go_to("huaiyin_shop_interior", Vector2(540, 520))
	await _wait_frames(10)
	_check(AudioManager.current_soundscape == "interior" and AudioManager.current_bgm_key == "town_bgm" and AudioManager.current_amb_key == "amb_room",
		"A5 Huaiyin shop interior -> interior / town_bgm / amb_room")
	_check(AudioManager._bgm_player == bgm_player_before and AudioManager._bgm_player.stream == bgm_stream_before,
		"A5 Same-BGM doorway transition ducks volume without restarting track")
	_check(AudioManager.bgm_target_db("interior") < AudioManager.bgm_target_db("street"),
		"A5 Interior BGM target dB quieter than street")

	SceneRouter.go_to("zuiyue_tavern", Vector2(560, 500))
	await _wait_frames(10)
	_check(AudioManager.current_soundscape == "tavern" and AudioManager.current_bgm_key == "tavern_bgm",
		"A5 Zuiyue tavern -> tavern / tavern_bgm")

	SceneRouter.go_to("overworld_map", Vector2(6855, 3575))
	await _wait_frames(10)
	_check(AudioManager.current_soundscape == "field" and AudioManager.current_bgm_key == "town_bgm" and AudioManager.current_amb_key == "amb_field",
		"A5 Overworld -> field / town_bgm / amb_field")

	SceneRouter.go_to("xuchang_main_street", WorldRegistry.get_accessible_node("xuchang_main_street")["spawn"])
	await _wait_frames(10)
	_check(AudioManager.current_soundscape == "street" and AudioManager.current_amb_key == "amb_street",
		"A5 Xuchang main street -> street / amb_street")

	SceneRouter.go_to("xuchang_bookshop_interior", Vector2(585, 522))
	await _wait_frames(10)
	_check(AudioManager.current_soundscape == "interior" and AudioManager.current_amb_key == "amb_room",
		"A5 Xuchang bookshop interior -> interior / amb_room")

	# Rapid transitions must finish the outgoing crossfade even if the next scene keeps the same track.
	AudioManager.set_soundscape("battle", "battle_bgm", 0.0)
	AudioManager.set_soundscape("street", "town_bgm", 0.8)
	await get_tree().create_timer(0.1).timeout
	AudioManager.set_soundscape("interior", "town_bgm", 0.3)
	await get_tree().create_timer(0.5).timeout
	_check(AudioManager._bgm_player.playing and not AudioManager._bgm_player_alt.playing,
		"A6 Interrupted same-score doorway crossfade stops outgoing battle BGM")
	AudioManager.set_soundscape("field", "town_bgm", 0.0)
	AudioManager.set_soundscape("interior", "town_bgm", 0.8)
	await get_tree().create_timer(0.1).timeout
	AudioManager.set_soundscape("tavern", "tavern_bgm", 0.3)
	await get_tree().create_timer(0.5).timeout
	_check(AudioManager._amb_player.playing and not AudioManager._amb_player_alt.playing,
		"A6 Interrupted same-ambience transition stops outgoing field loop")

	# --- A7: legacy device preferences migrate without changing audible level. ---
	var previous_options: Dictionary = Preferences.options.duplicate()
	var previous_path: String = Preferences.path
	var legacy := ConfigFile.new()
	legacy.set_value("game", "music", 37)
	legacy.set_value("game", "effects", 82)
	var migrated: Dictionary = Preferences._read_options(legacy)
	_check(migrated["ambience"] == 37 and migrated["music"] == 37 and migrated["effects"] == 82,
		"A7 Legacy config inherits environment from music only, preserving other options")
	legacy.set_value("game", "music", 0)
	_check(Preferences._read_options(legacy)["ambience"] == 0, "A7 Legacy music mute remains environment mute after migration")
	legacy.set_value("game", "ambience", 66)
	_check(Preferences._read_options(legacy)["ambience"] == 66, "A7 Explicit ambience setting overrides legacy inheritance")

	# Exercise the actual panel sliders; writes go to dedicated test config.
	Preferences.path = "user://test_r70_audio_preferences.cfg"
	Preferences.options = Preferences.DEFAULTS.duplicate()
	Preferences._apply(false)
	var score_idx := AudioServer.get_bus_index("Score")
	var amb_idx := AudioServer.get_bus_index("Ambience")
	var master_idx := AudioServer.get_bus_index("Master")
	_check(score_idx >= 0 and amb_idx >= 0 and score_idx != amb_idx
		and AudioManager._bgm_player.bus == "Score" and AudioManager._bgm_player_alt.bus == "Score"
		and AudioManager._amb_player.bus == "Ambience" and AudioManager._amb_player_alt.bus == "Ambience",
		"A7 Both crossfade players use dedicated score and ambience buses")
	Preferences.open_panel("settings_panel")
	var settings: Control = Preferences.overlay
	settings.call("_show", 1)
	await _wait_frames(4)
	var sliders := settings.find_children("*", "HSlider", true, false)
	_check(sliders.size() == 5, "A7 Real settings panel has five audio sliders")
	var all_visible := true
	for slider in sliders:
		all_visible = all_visible and settings.get_viewport_rect().encloses(slider.get_global_rect())
	_check(all_visible, "A7 All five volume sliders fit in the visible game viewport")
	var music_slider := settings.find_child("Volume_music", true, false) as HSlider
	var ambience_slider := settings.find_child("Volume_ambience", true, false) as HSlider
	var master_slider := settings.find_child("Volume_master", true, false) as HSlider
	music_slider.value = 0
	_check(AudioServer.is_bus_mute(score_idx) and not AudioServer.is_bus_mute(amb_idx),
		"A7 Music slider mutes only score")
	ambience_slider.value = 0
	music_slider.value = 63
	_check(AudioServer.is_bus_mute(amb_idx) and not AudioServer.is_bus_mute(score_idx),
		"A7 Ambience slider mutes only ambience")
	ambience_slider.value = 27
	_check(is_equal_approx(AudioServer.get_bus_volume_db(amb_idx), linear_to_db(0.27))
		and is_equal_approx(AudioServer.get_bus_volume_db(score_idx), linear_to_db(0.63)),
		"A7 Distinct levels reach real audio buses")
	master_slider.value = 0
	_check(AudioServer.is_bus_mute(master_idx), "A7 Master mute still controls all buses")
	master_slider.value = 100
	var persisted := ConfigFile.new()
	_check(persisted.load(Preferences.path) == OK
		and Preferences._read_options(persisted)["music"] == 63
		and Preferences._read_options(persisted)["ambience"] == 27,
		"A7 Independent audio preferences persist to device config")
	Preferences.close_panel()
	AudioManager.set_soundscape("field", "town_bgm", 0.0)
	AudioManager.set_soundscape("interior", "town_bgm", 0.2)
	await get_tree().create_timer(0.3).timeout
	_check(AudioManager._amb_player.bus == "Ambience" and AudioManager._bgm_player.bus == "Score"
		and is_equal_approx(AudioServer.get_bus_volume_db(amb_idx), linear_to_db(0.27))
		and is_equal_approx(AudioServer.get_bus_volume_db(score_idx), linear_to_db(0.63)),
		"A7 Scene transitions preserve independent user volume levels")
	Preferences.options = previous_options
	Preferences.path = previous_path
	Preferences._apply(false)

	# --- A8: real-recording upgrades are active, looped, and correctly sized;
	# existing procedural WAVs and all approved score/SFX remain available.
	for key in ["amb_field", "amb_street"]:
		var stream: AudioStream = AudioManager._streams[key]
		_check(stream is AudioStreamOggVorbis and stream.loop
			and stream.resource_path == AudioManager.SFX_DIR + key + ".ogg"
			and absf(stream.get_length() - 18.0) < 0.05,
			"A8 Recorded 18s seamless loop selected: " + key)
	_check(AudioManager._streams["amb_room"] is AudioStreamWAV
		and AudioManager._streams["amb_room"].loop_mode == AudioStreamWAV.LOOP_FORWARD,
		"A8 Existing quiet room tone remains unchanged and looping")

	print("R70 AUDIO SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	await AudioManager.stop_playback()
	get_tree().quit(0 if _failed == 0 else 1)
