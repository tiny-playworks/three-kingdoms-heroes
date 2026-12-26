extends SceneTree

var passed: int = 0
var failed: int = 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("[PASS] ", msg)
	else:
		failed += 1
		printerr("[FAIL] ", msg)

func _init() -> void:
	call_deferred("_run_all")

func _run_all() -> void:
	# Wait 1 frame so autoloads initialize
	await process_frame

	var dr = root.get_node("DataRegistry")
	var gs = root.get_node("GameState")

	# 1. Data Registry
	_check(dr.skills.size() >= 12, "DataRegistry loaded >= 12 skills (%d)" % dr.skills.size())
	_check(dr.items.size() >= 8, "DataRegistry loaded >= 8 items (%d)" % dr.items.size())
	_check(dr.party_templates.has("lin_qingyun") and dr.party_templates.has("xu_chu"), "DataRegistry loaded Lin Qingyun & Xu Chu")
	_check(dr.enemies.has("tiezhua_xiong") and dr.enemies.has("forest_archer"), "DataRegistry loaded Black Wind enemies")

	# 2. Timeline Engine Tests
	var fast_u := {"uid": "fast", "name": "Fast", "team": "ally", "portrait": "", "spd": 140, "alive": true, "next_time": 0.0}
	var slow_u := {"uid": "slow", "name": "Slow", "team": "enemy", "portrait": "", "spd": 80, "alive": true, "next_time": 0.0}
	fast_u["next_time"] = TimelineEngine.init_unit_clock(fast_u)
	slow_u["next_time"] = TimelineEngine.init_unit_clock(slow_u)
	var units := [fast_u, slow_u]
	var first := TimelineEngine.pick_next_actor(units)
	_check(first["uid"] == "fast", "Faster unit acts first")

	var q := TimelineEngine.build_upcoming_queue(units, 8)
	var fast_cnt := 0
	var slow_cnt := 0
	for item in q:
		if item["uid"] == "fast": fast_cnt += 1
		else: slow_cnt += 1
	_check(fast_cnt > slow_cnt, "Faster unit gets more timeline slots (%d vs %d)" % [fast_cnt, slow_cnt])

	# Preview delay ordering: rest_wait(58) < chuanyun(74) < huchi_smash(142) + 3 steps
	var p_wait := TimelineEngine.preview_after_action(units, "fast", 0, 58)
	var p_heavy := TimelineEngine.preview_after_action(units, "fast", 3, 142)
	_check(p_wait["total_cost"] < p_heavy["total_cost"], "Move+Heavy skill costs more delay than Rest (%d vs %d)" % [p_heavy["total_cost"], p_wait["total_cost"]])
	_check(p_wait["delta_time"] > 20.0, "Anti-infinite-turn: Rest at high speed still strictly positive delta (%.2f)" % p_wait["delta_time"])

	# Anti-infinite-turn even at max speed clamp
	var max_u := {"uid": "max", "spd": 999, "alive": true, "next_time": 0.0}
	_check(TimelineEngine.get_effective_speed(max_u) <= 170.0, "Speed clamped safely <= 170")
	_check(TimelineEngine.compute_time_delta(max_u, 0, 0) >= 25.0, "Minimum action cost floor prevents 0-cost loops")

	# Stagger push delays target
	var p_push := TimelineEngine.preview_after_action(units, "fast", 0, 100, {"slow": 68})
	var p_nopush := TimelineEngine.preview_after_action(units, "fast", 0, 100, {})
	_check(p_push["queue"].size() == 8 and p_nopush["queue"].size() == 8, "Timeline preview produces 8 slots")

	# 3. Skill Learning vs Skill Equip Slots & Passive Stat Impact
	gs.reset_new_game()
	var base_eff: Dictionary = gs.get_effective_stats("lin_qingyun")
	_check(gs.learn_skill("lin_qingyun", "jifeng_combo"), "Lin learns jifeng_combo")
	_check(not gs.party["lin_qingyun"]["equipped_active"].has("jifeng_combo"), "Learning skill does NOT auto-equip it")
	_check(gs.toggle_equip_skill("lin_qingyun", "jifeng_combo") == "ok", "Equipping 3rd active skill succeeds")
	_check(gs.party["lin_qingyun"]["equipped_active"].size() == 3, "Equipped active count is now 3")
	gs.learn_skill("lin_qingyun", "huichun_heal")
	var over_msg: String = gs.toggle_equip_skill("lin_qingyun", "huichun_heal")
	_check(over_msg != "ok", "4th active skill rejected by 3-slot cap (%s)" % over_msg)
	gs.learn_skill("lin_qingyun", "passive_jifeng")
	gs.toggle_equip_skill("lin_qingyun", "passive_jifeng")
	var new_eff: Dictionary = gs.get_effective_stats("lin_qingyun")
	_check(new_eff["move"] == base_eff["move"] + 1 and new_eff["spd"] == base_eff["spd"] + 14, "Passive skill passive_jifeng updates move(+1) & spd(+14)")

	# 4. Recruitment, Dual Route, & Anti-Duplicate Rewards
	_check(gs.recruit_hero("xu_chu"), "Recruit Xu Chu succeeds")
	_check(not gs.recruit_hero("xu_chu"), "Duplicate recruit Xu Chu rejected")
	gs.route_choice = "diplomacy"
	gs.add_virtues(12, 8, 0)
	var gold_before: int = gs.gold
	_check(gs.claim_reward_once("zhou_victory_reward", {"gold": 220, "item": "qingshen_talisman"}), "First victory reward claim succeeds")
	_check(not gs.claim_reward_once("zhou_victory_reward", {"gold": 220, "item": "qingshen_talisman"}), "Duplicate victory reward strictly blocked")
	_check(gs.gold == gold_before + 220, "Gold granted exactly once")

	# 5. DirectionalSprite2D 8-Direction Idle & No-Mirror Contract Tests
	DirectionalSprite2D.clear_manifest_cache()
	var manifest := DirectionalSprite2D.load_manifest()
	_check(manifest.get("buildings", {}).size() == 4, "Manifest loaded all 4 real @han_25d_town buildings")
	var lin_walk_nw: Array = manifest.get("characters", {}).get("lin_qingyun", {}).get("walk", {}).get("NW", [])
	var lin_walk_ne: Array = manifest.get("characters", {}).get("lin_qingyun", {}).get("walk", {}).get("NE", [])
	var has_bad_frame := false
	for f in lin_walk_nw:
		if String(f.get("source_cell", "")) == "r3c4": has_bad_frame = true
	for f in lin_walk_ne:
		if String(f.get("source_cell", "")) == "r4c1": has_bad_frame = true
	_check(not has_bad_frame, "Rejected bad orientation frames (r3c4, r4c1) strictly excluded from manifest")

	var ds := DirectionalSprite2D.new()
	root.add_child(ds)
	ds.setup_character("lin_qingyun", "", 0.48)
	var all_8_lin_ok := true
	for d8 in DirectionalSprite2D.DIRS_8:
		ds.set_anim_state("idle")
		ds.set_direction(d8)
		var aud := ds.get_direction_audit()
		if aud["rendered_dir"] != d8 or aud["is_fallback_direction"] or aud["flip_h"]:
			all_8_lin_ok = false
	_check(all_8_lin_ok and ds.get_direction_audit()["native_idle_count"] == 8, "Lin Qingyun renders all 8 native idle directions without mirroring")

	ds.set_anim_state("walk")
	ds.set_direction("E")
	var a_walk_e := ds.get_direction_audit()
	_check(a_walk_e["is_fallback_direction"] and not a_walk_e["flip_h"], "Lin walk missing cardinal E maps transparently to nearest diagonal walk without mirroring")

	ds.setup_character("xu_chu", "", 0.50)
	var all_8_xu_ok := true
	for d8 in DirectionalSprite2D.DIRS_8:
		ds.set_anim_state("idle")
		ds.set_direction(d8)
		var aud := ds.get_direction_audit()
		if aud["rendered_dir"] != d8 or aud["is_fallback_direction"] or aud["flip_h"]:
			all_8_xu_ok = false
	_check(all_8_xu_ok and ds.get_direction_audit()["native_idle_count"] == 8, "Xu Chu renders all 8 native idle directions without mirroring")
	_check(not ds.get_direction_audit()["has_any_walk_frames"] and String(ds.get_direction_audit()["known_art_notes"]).contains("shoulder"), "Xu Chu explicitly reports missing walk frames & shoulder-switch note")
	ds.queue_free()

	# 6. Custom Player Naming, {player_name} Replacement, Combat Wait vs Rest, & Legacy Save Compatibility
	_check(not bool(gs.validate_player_name("   ")["ok"]), "Empty/whitespace player name rejected")
	_check(not bool(gs.validate_player_name("一二三四五六七八九")["ok"]), "Overlong (>8 chars) player name rejected")
	var name_res: Dictionary = gs.set_player_name("沈清河")
	_check(bool(name_res["ok"]) and gs.player_name == "沈清河" and gs.party["lin_qingyun"]["name"] == "沈清河", "Custom Chinese player name applied while preserving stable ID lin_qingyun")
	_check(gs.format_text("在下{player_name}见过诸位") == "在下沈清河见过诸位", "{player_name} template replacement works")
	var wait_sk: Dictionary = dr.get_skill("rest_wait")
	var rest_sk: Dictionary = dr.get_skill("combat_rest")
	_check(int(wait_sk.get("delay", 0)) < int(rest_sk.get("delay", 0)) and String(rest_sk.get("effect", "")) == "rest_recover", "Wait (58) vs Rest (118 + recover) distinctly separated")

	# Legacy v1 save compatibility (missing player_name & player_dir keys)
	var legacy_dict: Dictionary = gs.to_save_dict()
	legacy_dict.erase("player_name")
	legacy_dict.erase("player_dir")
	legacy_dict["schema_version"] = 1
	legacy_dict["party"]["lin_qingyun"]["name"] = "旧档侠客"
	_check(gs.from_save_dict(legacy_dict) and gs.player_name == "旧档侠客" and gs.player_dir == "SE", "Legacy v1 save loads cleanly and preserves protagonist name")

	# 7. Isolated Save & Load Disk Round-Trip (never touches player user://save_slot_1.json!)
	var test_save := "user://test_unit_isolated_save.json"
	gs.active_save_path = test_save
	gs.set_player_name("沈清河")
	gs.quest_stage = 4
	gs.player_pos = Vector2(512, 624)
	gs.player_dir = "NW"
	_check(gs.save_game(), "Isolated save game to JSON succeeds")
	gs.reset_new_game()
	_check(not gs.has_hero("xu_chu") and gs.quest_stage == 0 and gs.player_name == "林青云", "Reset clears runtime state and restores default dev name")
	_check(gs.load_game(), "Isolated load game from JSON succeeds")
	_check(gs.player_name == "沈清河" and gs.party["lin_qingyun"]["name"] == "沈清河" and gs.player_dir == "NW", "Loaded state restored custom Chinese name & facing direction")
	_check(gs.has_hero("xu_chu"), "Loaded state restored Xu Chu in party")
	_check(gs.quest_stage == 4 and gs.route_choice == "diplomacy", "Loaded state restored quest_stage=4 & diplomacy route")
	_check(gs.claimed_rewards.has("zhou_victory_reward"), "Loaded state restored anti-duplicate reward lock")
	_check(gs.party["lin_qingyun"]["equipped_passive"] == "passive_jifeng", "Loaded state restored equipped passive skill")
	_check(gs.player_pos.distance_to(Vector2(512, 624)) < 1.0, "Loaded state restored exact player_pos")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_save))
	gs.active_save_path = gs.SAVE_PATH

	print("========================================")
	print("UNIT TESTS SUMMARY: %d PASSED, %d FAILED" % [passed, failed])
	print("========================================")
	quit(0 if failed == 0 else 1)
