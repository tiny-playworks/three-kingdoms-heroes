extends Node

var passed: int = 0
var failed: int = 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("[PASS] ", msg)
	else:
		failed += 1
		printerr("[FAIL] ", msg)

func _ready() -> void:
	call_deferred("_run_all")

func _run_all() -> void:
	# Wait 1 frame so autoloads initialize
	await get_tree().process_frame
	var root := get_tree().root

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

	for distance in [1, 2]:
		var victim := {"cell":Vector2i(distance,0), "hp":100, "next_time":10.0, "spd":80}
		var push := TimelineEngine.apply_hit({"cell":Vector2i.ZERO}, victim, dr.get_skill("point_spear"), 25, false)
		_check(push == 18 * distance and is_equal_approx(victim.next_time, 10.0 + 22.5 * distance), "Spear spacing scales push at distance %d" % distance)
		TimelineEngine.apply_hit({}, victim, dr.get_skill("qimen_slow"), 20, true)
		_check(not victim.has("slow_turns") and victim.hp == 55 and is_equal_approx(victim.next_time, 57.5 + 22.5 * distance), "Immunity blocks slow but not push")
	# 3. Skill Learning vs Skill Equip Slots & Passive Stat Impact
	gs.reset_new_game()
	var base_eff: Dictionary = gs.get_effective_stats("lin_qingyun")
	var lin: Dictionary = gs.party.lin_qingyun
	_check(lin.jp == 60 and not gs.learn_skill(lin.id, "yunbu_step") and lin.jp == 60, "Starting JP cannot buy movement, balance intact")
	gs.grant_party_jp(225) # Unit budget 285 = movement 80 + combo 70 + heal 80 + passive 55.
	_check(gs.claim_huaiyin_scroll() and not gs.claim_huaiyin_scroll(), "Shrine grants a single discount scroll")
	for sid in ["jifeng_combo", "passive_jifeng"]:
		var gate: Dictionary = gs.learn_skill_with_jp(lin.id, sid)
		_check(not gate.ok and gate.missing_prereqs == ["yunbu_step"] and gate.discount == 40 and lin.jp == 285, "Scroll does not bypass movement for " + sid)
	_check(gs.learn_skill(lin.id, "yunbu_step") and lin.jp == 205 and lin.equipped_movement == "", "Learned, unequipped prerequisite is sufficient")
	_check(gs.learn_skill("lin_qingyun", "jifeng_combo"), "Lin learns jifeng_combo")
	_check(not gs.party["lin_qingyun"]["equipped_active"].has("jifeng_combo"), "Learning skill does NOT auto-equip it")
	_check(gs.toggle_equip_skill("lin_qingyun", "jifeng_combo") == "ok", "Equipping 3rd active skill succeeds")
	_check(gs.party["lin_qingyun"]["equipped_active"].size() == 3, "Equipped active count is now 3")
	_check(lin.jp == 135 and not gs.learn_skill(lin.id, "jifeng_combo") and lin.jp == 135, "Combo costs 70 once")
	_check(gs.learn_skill(lin.id, "huichun_heal") and lin.jp == 55, "Fourth active actually learned before slot-cap check")
	var over_msg: String = gs.toggle_equip_skill("lin_qingyun", "huichun_heal")
	_check("装备格已满" in over_msg and lin.equipped_active.size() == 3, "4th active skill rejected by 3-slot cap (%s)" % over_msg)
	_check(gs.learn_skill(lin.id, "passive_jifeng") and lin.jp == 0 and gs.toggle_equip_skill(lin.id, "passive_jifeng") == "ok", "Discounted passive costs 55 and equips")
	var new_eff: Dictionary = gs.get_effective_stats("lin_qingyun")
	_check(new_eff["move"] == base_eff["move"] + 1 and new_eff["spd"] == base_eff["spd"] + 14, "Passive skill passive_jifeng updates move(+1) & spd(+14)")

	_check(new_eff.def == base_eff.def - 6 and gs.toggle_equip_skill(lin.id, "yunbu_step") == "ok" and gs.get_effective_stats(lin.id).move == base_eff.move + 2, "Movement stacks with passive after replacing guard")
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
	_check(manifest.get("buildings", {}).size() >= 4, "Manifest loaded >= 4 real @han_25d_town buildings (%d)" % manifest.get("buildings", {}).size())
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

	var all_8_walk_ok := true
	for d8 in DirectionalSprite2D.DIRS_8:
		ds.set_anim_state("walk")
		ds.set_direction(d8)
		var aud_w := ds.get_direction_audit()
		if aud_w["rendered_dir"] != d8 or aud_w["is_fallback_direction"] or aud_w["flip_h"] or not aud_w["uses_walk_frames"]:
			all_8_walk_ok = false
	_check(all_8_walk_ok, "Lin Qingyun renders all 8 walk directions (4 diagonal + 4 curated cardinal) without mirroring")

	ds.setup_character("xu_chu", "", 0.50)
	var all_8_xu_ok := true
	for d8 in DirectionalSprite2D.DIRS_8:
		ds.set_anim_state("idle")
		ds.set_direction(d8)
		var aud := ds.get_direction_audit()
		if aud["rendered_dir"] != d8 or aud["is_fallback_direction"] or aud["flip_h"]:
			all_8_xu_ok = false
	_check(all_8_xu_ok and ds.get_direction_audit()["native_idle_count"] == 8, "Xu Chu renders all 8 native idle directions without mirroring")
	# R68 now has a native four-beat stride in every direction; R56 SW is retained verbatim.
	for d8 in DirectionalSprite2D.DIRS_8:
		var exact := true
		var paths := {}
		for i in 4:
			ds.set_audit_manual_frame(true, "walk", d8, i)
			var audit := ds.get_direction_audit()
			var authored: Dictionary = manifest.characters.xu_chu.walk[d8][i]
			paths[authored.path] = true
			exact = exact and audit.has_any_walk_frames and audit.uses_walk_frames \
				and audit.rendered_dir == d8 and not audit.flip_h and not audit.is_fallback_direction \
				and ds._sprite.texture.resource_path == authored.path \
				and ds._sprite.offset == -Vector2(authored.foot_x, authored.foot_y)
		_check(exact and paths.size() == 4 and ds.get_walk_frame_count(d8) == 4,
			"R68 Xu Chu four distinct native stride frames, exact anchor, no mirror: " + d8)
	ds.set_audit_manual_frame(false)
	ds.set_anim_state("idle")
	ds.set_anim_state("walk")
	ds.set_direction("SW")
	for i in 4:
		_check(ds._sprite.texture.resource_path.ends_with("xu_chu/walk_SW_%d.webp" % i)
			and ds._sprite.offset == Vector2(-112,-265) and not ds._sprite.flip_h, "Xu SW stride and anchor %d" % i)
		ds._process(DirectionalSprite2D.WALK_STEP_INTERVAL)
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
	var restored: Dictionary = gs.get_effective_stats("lin_qingyun")
	_check(restored.move == base_eff.move + 2 and restored.spd == base_eff.spd + 22 and gs.party.lin_qingyun.jp == 0 and gs.party.lin_qingyun.equipped_active.has("jifeng_combo"), "Disk restores both slots, effective stats, combo and remaining JP")
	_check(gs.player_pos.distance_to(Vector2(512, 624)) < 1.0, "Loaded state restored exact player_pos")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_save))
	gs.active_save_path = gs.SAVE_PATH

	# 8. B1 Prologue Assets Manifest, Starter Kit Anti-Dup, EncounterSystem & Multi-Slot/Autosave Isolation
	var chars_m: Dictionary = manifest.get("characters", {})
	_check(chars_m.has("nanhua") and chars_m.has("yuji") and chars_m.has("zuoci"), "Manifest includes B1 keyed Three Hermits (nanhua/yuji/zuoci)")
	var props_m: Dictionary = manifest.get("props", {})
	_check(props_m.size() >= 6 and props_m.has("armillary_sphere") and props_m.has("stone_stairs"), "Manifest includes all 6 B1 magenta-keyed Cloud Valley props (%d total)" % props_m.size())
	_check(manifest.get("opening", {}).has("s01_museum_hall"), "Manifest includes B1 real S01 museum opening still")

	# Prologue starter kit anti-duplicate
	gs.reset_new_game("顾长风", true)
	_check(gs.gold == 0 and gs.get_item_count("armillary_shard") == 0, "Prologue start begins empty-handed prior to hermit grant")
	_check(gs.claim_reward_once("cv_starter_kit", {"gold": 180, "items": {"jinchuang_balm": 2, "cloud_valley_herbs": 2, "armillary_shard": 1}}), "First starter kit grant succeeds")
	_check(not gs.claim_reward_once("cv_starter_kit", {"gold": 180, "items": {"jinchuang_balm": 2, "cloud_valley_herbs": 2, "armillary_shard": 1}}), "Duplicate starter kit strictly blocked")
	_check(gs.gold == 180 and gs.get_item_count("jinchuang_balm") == 2 and gs.get_item_count("armillary_shard") == 1, "Starter kit totals exact after duplicate attempt")

	# EncounterSystem safe zone, wild trigger, cooldown & return snapshot restore
	var enc := EncounterSystem.new(42)
	var safe_res := enc.tick_movement("cloud_valley_road", 400.0)
	_check(not bool(safe_res["triggered"]) and String(safe_res["reason"]) == "safe_zone", "Safe prologue road never triggers random encounters")
	gs.encounter_cooldown = 0
	var wild_triggered := false
	for _step in range(30):
		var wr := enc.tick_movement("runan_wilds", 60.0)
		if bool(wr["triggered"]):
			wild_triggered = true
			break
	_check(wild_triggered and gs.encounter_cooldown > 0, "Wild region triggers hidden encounter and sets positive cooldown (%d)" % gs.encounter_cooldown)
	EncounterSystem.snapshot_return_point("overworld_map", Vector2(444, 333), "SW")
	var ret_pt := EncounterSystem.consume_return_point("huaiyin_town", Vector2.ZERO)
	_check(String(ret_pt["scene"]) == "overworld_map" and Vector2(ret_pt["pos"]).distance_to(Vector2(444, 333)) < 0.5 and String(ret_pt["dir"]) == "SW", "EncounterSystem restores exact pre-battle scene, position & facing")

	# Multi-slot + Autosave isolation (never overwrites manual slot!)
	var slot_a := "user://test_unit_slot_a.json"
	var auto_a := "user://test_unit_auto_a.json"
	gs.set_player_name("手动侠客")
	gs.overworld_pos = Vector2(310, 260)
	gs.prologue_completed = true
	_check(gs.save_to_slot(1, slot_a), "Manual slot save succeeds")
	gs.set_player_name("自动侠客")
	gs.overworld_pos = Vector2(620, 410)
	_check(gs.save_autosave(auto_a), "Autosave writes to separate file")
	var meta_manual: Dictionary = gs.get_slot_metadata(1, slot_a)
	var meta_auto: Dictionary = gs.get_slot_metadata(0, auto_a)
	_check(String(meta_manual.get("player_name", "")) == "手动侠客" and String(meta_auto.get("player_name", "")) == "自动侠客", "Autosave does NOT overwrite manual save slot")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot_a))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(auto_a))
	gs.active_save_path = gs.SAVE_PATH

	# 9. Round 6: B2 NPCs & Enemies Manifest + EXP/JP DAG Skill Tree + Secret Art + Unified World & Return Stack
	for npc_id in ["elder_zhou", "liu_erniang", "merchant_chen", "refugee_woman", "courier_ashun"]:
		_check(chars_m.has(npc_id) and String(chars_m[npc_id].get("asset_tier", "")) == "real_han25d", "B2 resident %s registered as real_han25d" % npc_id)
	var ashun_dirs: Array = Array(chars_m["courier_ashun"].get("native_idle_directions", []))
	_check(ashun_dirs.size() == 1 and String(ashun_dirs[0]) == "SE", "B2 courier_ashun strictly fixed to top-row SE only")
	for en_id in ["tiezhua_xiong", "shield_bandit", "blade_bandit", "forest_archer"]:
		var edirs: Array = Array(chars_m.get(en_id, {}).get("native_idle_directions", []))
		_check(edirs.has("SW") and edirs.has("NE"), "B2 enemy %s has SW front & NE back oblique frames" % en_id)

	# EXP vs Independent JP + 120 -> 100 -> 20 math + prereq/qualification guards + auto-replace rank
	gs.reset_new_game("沈清河", false)
	gs.party["lin_qingyun"]["jp"] = 120
	var jp_before_bad: int = int(gs.party["lin_qingyun"]["jp"])
	# Missing prereq (jifeng_combo requires yunbu_step) must fail WITHOUT deducting JP
	var fail_prereq: Dictionary = gs.learn_skill_with_jp("lin_qingyun", "jifeng_combo")
	_check(not bool(fail_prereq["ok"]) and int(gs.party["lin_qingyun"]["jp"]) == jp_before_bad, "Missing DAG prereq blocks learning without deducting JP")
	# Missing secret-art qualification (star_reversal_blade requires tri_star_rubbings) must fail WITHOUT deducting JP
	var fail_qual: Dictionary = gs.learn_skill_with_jp("lin_qingyun", "star_reversal_blade")
	_check(not bool(fail_qual["ok"]) and int(gs.party["lin_qingyun"]["jp"]) == jp_before_bad, "Missing secret-art qualification blocks learning without deducting JP")
	# Valid 100 JP learn (chuanyun_sword_2): 120 - 100 = 20 JP & auto-replaces chuanyun_sword in equipped_active!
	var ok_up: Dictionary = gs.learn_skill_with_jp("lin_qingyun", "chuanyun_sword_2")
	_check(bool(ok_up["ok"]) and int(gs.party["lin_qingyun"]["jp"]) == 20 and bool(ok_up["auto_replaced"]), "120 JP - 100 JP = 20 JP & auto-replaces chuanyun_sword I with II")
	_check(gs.party["lin_qingyun"]["equipped_active"].has("chuanyun_sword_2") and not gs.party["lin_qingyun"]["equipped_active"].has("chuanyun_sword"), "Same skill family cannot double-equip I and II simultaneously")
	# Insufficient JP (20 < 80) must fail without deducting JP
	var fail_jp: Dictionary = gs.learn_skill_with_jp("lin_qingyun", "yunbu_step")
	_check(not bool(fail_jp["ok"]) and int(gs.party["lin_qingyun"]["jp"]) == 20, "Insufficient JP rejected without deducting balance")

	# JP bonus accessory (+25%) & 3-piece Star Stone Rubbing secret art unlock
	gs.add_item("wuxue_jade_slip", 1)
	gs.equip_accessory("lin_qingyun", "wuxue_jade_slip")
	var jp_gain: Dictionary = gs.grant_party_jp(80)
	_check(int(jp_gain["lin_qingyun"]) == 100 and int(gs.party["lin_qingyun"]["jp"]) == 120, "wuxue_jade_slip +25% JP bonus turns 80 -> 100 JP (balance 120)")
	gs.add_item("star_rubbing_1", 1)
	gs.add_item("star_rubbing_2", 1)
	_check(not bool(gs.world_flags.get("qual_tri_star_rubbings", false)), "2/3 star rubbings does NOT prematurely unlock secret art")
	gs.add_item("star_rubbing_3", 1)
	_check(bool(gs.world_flags.get("qual_tri_star_rubbings", false)), "3/3 star rubbings automatically unlocks tri_star_rubbings qualification")
	var ok_sec: Dictionary = gs.learn_skill_with_jp("lin_qingyun", "star_reversal_blade")
	_check(bool(ok_sec["ok"]) and int(gs.party["lin_qingyun"]["jp"]) == 0, "Protagonist spends 120 JP to learn secret art star_reversal_blade")

	# Unified 13-Province World Registry geographic relations & 01:52 30-50 logical-step scale
	_check(WorldRegistry.PROVINCES.size() == 13 and WorldRegistry.PLANNED_CITIES.size() == 15, "WorldRegistry defines all 13 Han provinces & 15 remaining planned + 3 open cities (Xuchang/Nanyang/Chaisang) = 18 cities")
	var cv_node: Dictionary = WorldRegistry.get_accessible_node("cloud_valley_observatory")
	var hy_node: Dictionary = WorldRegistry.get_accessible_node("huaiyin_town")
	var gd_node: Dictionary = WorldRegistry.get_accessible_node("gudu_battle")
	var xc_node: Dictionary = WorldRegistry.get_accessible_node("xuchang_main_street")
	var ny_node: Dictionary = WorldRegistry.get_accessible_node("nanyang_main_street")
	var cs_node: Dictionary = WorldRegistry.get_accessible_node("chaisang_main_street")
	_check(not hy_node.is_empty() and WorldRegistry.ACTIVE_FRONTIER_RECT.has_point(Vector2(hy_node["gate_pos"])), "Huaiyin Town gate lies inside unified active frontier")
	_check(not xc_node.is_empty() and WorldRegistry.ACTIVE_FRONTIER_RECT.has_point(Vector2(xc_node["gate_pos"])), "Xuchang South Gate lies inside unified active frontier (no lock)")
	_check(not ny_node.is_empty() and WorldRegistry.ACTIVE_FRONTIER_RECT.has_point(Vector2(ny_node["gate_pos"])), "Nanyang South Gate lies inside unified active frontier (no lock)")
	_check(not cs_node.is_empty() and WorldRegistry.ACTIVE_FRONTIER_RECT.has_point(Vector2(cs_node["gate_pos"])), "Chaisang Gate lies inside unified active frontier (no lock)")
	var steps_cv_hy: float = WorldRegistry.measure_logical_steps(Vector2(cv_node["gate_pos"]), Vector2(hy_node["gate_pos"]))
	var steps_hy_gd: float = WorldRegistry.measure_logical_steps(Vector2(hy_node["gate_pos"]), Vector2(gd_node["gate_pos"]))
	var steps_hy_xc: float = WorldRegistry.measure_logical_steps(Vector2(hy_node["gate_pos"]), Vector2(xc_node["gate_pos"]))
	var steps_hy_ny: float = WorldRegistry.measure_logical_steps(Vector2(hy_node["gate_pos"]), Vector2(ny_node["gate_pos"]))
	var steps_xc_ny: float = WorldRegistry.measure_logical_steps(Vector2(xc_node["gate_pos"]), Vector2(ny_node["gate_pos"]))
	var steps_hy_cs: float = WorldRegistry.measure_logical_steps(Vector2(hy_node["gate_pos"]), Vector2(cs_node["gate_pos"]))
	_check(steps_cv_hy >= 30.0 and steps_cv_hy <= 50.0, "Cloud Valley Gate <-> Huaiyin Gate calibrated to 30-50 logical steps (actual=%.1f)" % steps_cv_hy)
	_check(steps_hy_xc >= 30.0 and steps_hy_xc <= 50.0, "Huaiyin Gate <-> Xuchang South Gate calibrated to 30-50 logical steps (actual=%.1f)" % steps_hy_xc)
	_check(steps_hy_ny >= 30.0 and steps_hy_ny <= 50.0, "Huaiyin Gate <-> Nanyang South Gate calibrated to 30-50 logical steps (actual=%.1f)" % steps_hy_ny)
	_check(steps_xc_ny >= 30.0 and steps_xc_ny <= 50.0, "Xuchang South Gate <-> Nanyang South Gate calibrated to 30-50 logical steps (actual=%.1f)" % steps_xc_ny)
	_check(steps_hy_cs >= 30.0 and steps_hy_cs <= 50.0, "Huaiyin Gate <-> Chaisang Gate calibrated to 30-50 logical steps (actual=%.1f)" % steps_hy_cs)
	_check(steps_hy_gd >= 18.0 and steps_hy_gd < steps_cv_hy, "Near-outskirts Huaiyin <-> Gudu Ford reasonably shorter (actual=%.1f)" % steps_hy_gd)

	# Round 9: Guo Jia tactical strategist recruitment, independent JP & DAG upgrade (distinct from Xu Chu!)
	gs.reset_new_game("曹魏客", false)
	_check(gs.recruit_hero("guojia") and gs.has_hero("guojia"), "Guo Jia recruits cleanly without requiring Xu Chu or senior strategist lock")
	var gj_eff: Dictionary = gs.get_effective_stats("guojia")
	_check(int(gj_eff["spd"]) > 130 and int(gj_eff["max_mp"]) > 110, "Guo Jia is a fast high-MP strategist (spd=%d, max_mp=%d)" % [int(gj_eff["spd"]), int(gj_eff["max_mp"])])
	var gj_up: Dictionary = gs.learn_skill_with_jp("guojia", "yihuo_ce_2")
	_check(bool(gj_up["ok"]) and int(gs.party["guojia"]["jp"]) == 5 and bool(gj_up["auto_replaced"]), "Guo Jia spends 100/105 JP -> 5 JP to upgrade yihuo_ce I -> II")
	_check(gs.party["guojia"]["equipped_active"].has("yihuo_ce_2") and not gs.party["guojia"]["equipped_active"].has("yihuo_ce"), "Guo Jia rank II auto-replaces rank I in equipped_active")

	# Round 10: Guan Yu (Shu vanguard) recruitment, independent 110->10 JP upgrade & 3-faction independent tracker!
	gs.reset_new_game("荆襄客", false)
	_check(gs.recruit_hero("guanyu") and gs.has_hero("guanyu"), "Guan Yu recruits independently on Shu line without Wei prerequisite")
	var gy_eff: Dictionary = gs.get_effective_stats("guanyu")
	_check(int(gy_eff["atk"]) >= 45 and int(gy_eff["max_hp"]) >= 150, "Guan Yu is a high-ATK sweeping vanguard (atk=%d, max_hp=%d)" % [int(gy_eff["atk"]), int(gy_eff["max_hp"])])
	var gy_up: Dictionary = gs.learn_skill_with_jp("guanyu", "qinglong_sweep_2")
	_check(bool(gy_up["ok"]) and int(gs.party["guanyu"]["jp"]) == 10 and bool(gy_up["auto_replaced"]), "Guan Yu spends 100/110 JP -> 10 JP to upgrade qinglong_sweep I -> II")
	_check(gs.party["guanyu"]["equipped_active"].has("qinglong_sweep_2") and not gs.party["guanyu"]["equipped_active"].has("qinglong_sweep"), "Guan Yu rank II auto-replaces rank I in equipped_active")
	gs.recruit_hero("guojia")
	var fp: Dictionary = gs.get_faction_progress()
	_check(int(fp["wei"]["count"]) == 1 and int(fp["shu"]["count"]) == 1 and int(fp["wu"]["count"]) == 0, "Faction progress tracks Wei(1), Shu(1), Wu(0) independently")
	_check(not bool(fp["wei"]["strategist_unlocked"]) and not bool(fp["shu"]["strategist_unlocked"]), "Neither Sima Yi nor Zhuge Liang senior strategist triggers prematurely (< 3 heroes)")

	# Round 7 B3 exteriors, Huaiyin props & warm MP3 audio registration
	var exts_m: Dictionary = manifest.get("exteriors", {})
	_check(exts_m.has("cloud_valley_exterior") and exts_m.has("huaiyin_town_exterior") and exts_m.has("gudu_ford_exterior"), "Manifest includes all 3 B3 world location exteriors")
	for b3p in ["ancient_locust_tree", "ancient_locust_tree_upper", "shrine_niche", "village_well", "courier_signpost", "grain_cart"]:
		_check(props_m.has(b3p), "Manifest includes B3 Huaiyin prop %s" % b3p)
	var am = root.get_node("AudioManager")
	# The two rejected MP3s and legacy WAV must never replace approved OGGs.
	var scores := {"town_bgm":"huaiyin_street","battle_bgm":"huaiyin_battle","tavern_bgm":"huaiyin_tavern"}
	_check(am._streams.has("click") and am._bgm_player.bus == "Score", "Effects active with separate score bus")
	for key in scores:
		var stream = am._streams.get(key)
		_check(stream is AudioStreamOggVorbis and stream.loop and stream.resource_path == "res://assets/audio/%s.ogg" % scores[key], "Approved loop only: " + key)
	var rejected: Array[String] = []
	for key in am._streams:
		var path: String = am._streams[key].resource_path
		if scores.has(key):
			continue
		if key in ["bowl_tap", "bowl_ring"]:
			if not (am._streams[key] is AudioStreamWAV and path.is_empty()):
				rejected.append(key)
		elif key in am.AMB_KEYS:
			var amb_stream = am._streams[key]
			var amb_ok: bool = (amb_stream is AudioStreamWAV and path == am.SFX_DIR + key + ".wav" and amb_stream.loop_mode == AudioStreamWAV.LOOP_FORWARD) or (amb_stream is AudioStreamOggVorbis and path == am.SFX_DIR + key + ".ogg" and amb_stream.loop)
			if not amb_ok:
				rejected.append(key)
		elif key in am.SFX_KEYS:
			var sfx_stream = am._streams[key]
			var sfx_ok: bool = (sfx_stream is AudioStreamOggVorbis and path == am.SFX_DIR + key + ".ogg" and not sfx_stream.loop) or (sfx_stream is AudioStreamWAV and path == am.SFX_DIR + key + ".wav" and sfx_stream.loop_mode == AudioStreamWAV.LOOP_DISABLED)
			if not sfx_ok:
				rejected.append(key)
		else:
			rejected.append(key)
	_check(rejected.is_empty(), "Only approved effects outside the three scores. Unexpected keys %s" % [rejected])
	_check(am._streams.bowl_tap.get_length() < 0.15 and am._streams.bowl_ring.get_length() > 0.39, "Distinct short and sustained bowl contacts")

	var terr_m: Dictionary = manifest.get("terrain", {})
	_check(terr_m.size() == 6 and terr_m.has("grass") and terr_m.has("loess_dirt") and terr_m.has("river_mud"), "Manifest includes all 6 seamless HD world terrain tiles (%d)" % terr_m.size())

	# 11. Round 11: Dynamic Cross-Faction Party Banter & Multi-Slot Save/Autosave Isolation
	gs.reset_new_game("周子敬", false)
	_check(PartyBanter.get_available_banters(gs, "xuchang_main_street").is_empty(), "Solo protagonist has no companion banter available")
	gs.recruit_hero("xu_chu")
	gs.recruit_hero("guojia")
	gs.recruit_hero("guanyu")
	gs.world_flags["nanyang_guanyu_resolved"] = true
	gs.world_flags["nanyang_guanyu_method"] = "petition"
	var xc_b: Dictionary = PartyBanter.pick_next_banter(gs, "xuchang_main_street")
	_check(String(xc_b.get("id", "")) == "trio_xuchang_order_vs_righteousness", "Cross-faction trio in Xuchang picks order-vs-righteousness debate")
	PartyBanter.mark_banter_seen(gs, String(xc_b["id"]))
	var xc_b2: Dictionary = PartyBanter.pick_next_banter(gs, "xuchang_main_street")
	_check(String(xc_b2.get("id", "")) != String(xc_b["id"]), "Marking banter seen advances to next unseen contextual banter")
	var ny_b: Dictionary = PartyBanter.pick_next_banter(gs, "nanyang_main_street")
	var ny_lines: Array = PartyBanter.build_banter_lines(gs, ny_b)
	var ny_joined := ""
	for l in ny_lines: ny_joined += String(l.get("text", ""))
	_check(String(ny_b.get("id", "")) == "pair_guojia_guanyu_nanyang" and ny_joined.contains("血书服众退兵"), "Nanyang Guo Jia/Guan Yu banter dynamically reflects petition resolution memory")

	# Multi-slot & Autosave isolation under isolated directory (never touches player saves!)
	var iso_dir := "user://test_unit_r11_slots/"
	gs.save_dir_override = iso_dir
	gs.current_scene = "nanyang_main_street"
	gs.gold = 333
	_check(gs.save_autosave(), "Isolated autosave succeeds")
	_check(not gs.save_to_slot(0), "Manual save_to_slot(0) strictly blocked from overwriting autosave")
	gs.current_scene = "xuchang_main_street"
	gs.gold = 555
	_check(gs.save_to_slot(1), "Manual slot 1 save succeeds")
	var auto_m: Dictionary = gs.get_slot_metadata(0)
	var m1: Dictionary = gs.get_slot_metadata(1)
	var m2: Dictionary = gs.get_slot_metadata(2)
	_check(bool(auto_m["exists"]) and String(auto_m["scene_title"]).contains("南阳") and int(auto_m["gold"]) == 333, "Autosave slot 0 isolated and untouched by Manual slot 1 write")
	_check(bool(m1["exists"]) and String(m1["scene_title"]).contains("许昌") and String(m1["faction_summary"]) == "魏 2 · 蜀 1 · 吴 0", "Manual slot 1 metadata includes localized scene title & faction progress")
	_check(not bool(m2["exists"]), "Unwritten Manual slot 2 cleanly reported as empty")
	var recent_m: Dictionary = gs.get_most_recent_slot()
	_check(bool(recent_m.get("exists", false)) and gs.has_any_save(), "get_most_recent_slot locates valid save for Title Continue")
	for idx in [0, 1, 2, 3]:
		var p: String = gs.resolve_slot_path(idx)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(iso_dir))
	gs.save_dir_override = ""

	# 12. Round 12: Eastern Wu First City (Chaisang) + Gan Ning Independent Recruitment, JP Upgrade & 3-Faction Live Tracking
	gs.reset_new_game("江东客", false)
	_check(gs.recruit_hero("ganning") and gs.has_hero("ganning"), "Gan Ning recruits independently on Wu line without Wei/Shu prerequisite")
	var gn_eff: Dictionary = gs.get_effective_stats("ganning")
	_check(int(gn_eff["spd"]) >= 150 and int(gn_eff["move"]) >= 5, "Gan Ning is an ultra-fast high-mobility Jiangdong raider (spd=%d, move=%d)" % [int(gn_eff["spd"]), int(gn_eff["move"])])
	var gn_up: Dictionary = gs.learn_skill_with_jp("ganning", "jinfan_raid_2")
	_check(bool(gn_up["ok"]) and int(gs.party["ganning"]["jp"]) == 5 and bool(gn_up["auto_replaced"]), "Gan Ning spends 100/105 JP -> 5 JP to upgrade jinfan_raid I -> II")
	_check(gs.party["ganning"]["equipped_active"].has("jinfan_raid_2") and not gs.party["ganning"]["equipped_active"].has("jinfan_raid"), "Gan Ning rank II auto-replaces rank I in equipped_active")
	gs.recruit_hero("guojia")
	gs.recruit_hero("guanyu")
	var fp3: Dictionary = gs.get_faction_progress()
	_check(int(fp3["wei"]["count"]) == 1 and int(fp3["shu"]["count"]) == 1 and int(fp3["wu"]["count"]) == 1, "All 3 factions (Wei=1, Shu=1, Wu=1) tracked live independently")
	_check(not bool(fp3["wei"]["strategist_unlocked"]) and not bool(fp3["shu"]["strategist_unlocked"]) and not bool(fp3["wu"]["strategist_unlocked"]), "None of Sima Yi / Zhuge Liang / Zhou Yu triggers prematurely (< 3 heroes)")
	var cs_b: Dictionary = PartyBanter.pick_next_banter(gs, "chaisang_main_street")
	_check(String(cs_b.get("id", "")) == "trio_three_factions_chaisang", "Three-faction Wei+Shu+Wu party triggers Chaisang Yangtze banter")

	# 13. Round 13: Weapon/Armor/Accessory Equip Slots, Owner Guard & Star Reversal Blade Secret Art
	gs.reset_new_game("星枢客", false)
	var base_lin: Dictionary = gs.get_effective_stats("lin_qingyun")
	gs.add_item("qingshuang_sword", 1)
	gs.add_item("xuantie_chainmail", 1)
	gs.add_item("bronze_hammer", 1)
	_check(not gs.equip_weapon("lin_qingyun", "bronze_hammer"), "Protagonist cannot equip Xu Chu's exclusive bronze_hammer")
	_check(gs.equip_weapon("lin_qingyun", "qingshuang_sword") and gs.has_item("qingfeng_blade"), "Protagonist swaps to qingshuang_sword and old qingfeng_blade returns to inventory")
	_check(gs.equip_armor("lin_qingyun", "xuantie_chainmail"), "Protagonist equips xuantie_chainmail into real armor slot")
	var geared_lin: Dictionary = gs.get_effective_stats("lin_qingyun")
	_check(int(geared_lin["atk"]) == int(base_lin["atk"]) + 7 and int(geared_lin["def"]) == int(base_lin["def"]) + 10 and int(geared_lin["max_hp"]) == int(base_lin["max_hp"]) + 28, "Weapon & Armor bonuses apply cleanly to effective stats (ATK+7, DEF+10, HP+28)")
	_check(gs.equip_armor("lin_qingyun", "") and gs.has_item("xuantie_chainmail"), "Unequipping armor cleanly returns it to inventory")
	var sr_sk: Dictionary = dr.get_skill("star_reversal_blade")
	_check(String(sr_sk.get("effect", "")) == "star_reversal" and int(sr_sk.get("armor_pierce", 0)) == 8, "Secret art star_reversal_blade carries star_reversal pierce+timeline effect")

	# 14. Round 14: Master-Disciple Mentorship Heritage Skills & 4-Hero Squad Rotation (5 Recruited Total)
	gs.reset_new_game("群英主", false)
	gs.party["lin_qingyun"]["jp"] = 250
	# Heritage skill blocked before mentorship inquiry without deducting JP
	var fail_m: Dictionary = gs.learn_skill_with_jp("lin_qingyun", "mentor_guojia_tempo")
	_check(not bool(fail_m["ok"]) and int(gs.party["lin_qingyun"]["jp"]) == 250, "Mentorship heritage skill blocked prior to companion inquiry (JP untouched)")
	# Recruit all 4 famous heroes (5 total in party_order, 4 max in active_squad!)
	gs.recruit_hero("xu_chu")
	gs.recruit_hero("guojia")
	gs.recruit_hero("guanyu")
	gs.recruit_hero("ganning")
	_check(gs.party_order.size() == 5 and gs.get_battle_squad().size() == 4, "5 recruited heroes safely cap active battle squad at 4")
	_check(not gs.is_in_battle_squad("ganning"), "5th recruited hero starts safely on standby bench")
	_check(not bool(gs.toggle_squad_member("lin_qingyun")["ok"]), "Protagonist cannot be benched from active squad")
	_check(not bool(gs.toggle_squad_member("ganning")["ok"]), "Cannot add 5th fighter while active squad is full (4/4)")
	_check(bool(gs.toggle_squad_member("xu_chu")["ok"]) and bool(gs.toggle_squad_member("ganning")["ok"]), "Rotating Xu Chu to bench & Gan Ning to active squad succeeds")
	var xu_jp_pre: int = int(gs.party["xu_chu"]["jp"])
	gs.grant_party_jp(60)
	_check(int(gs.party["xu_chu"]["jp"]) == xu_jp_pre + 60, "Standby bench hero Xu Chu receives full JP without losing progress")
	# Pass Guo Jia & Gan Ning mentorship events -> learn with independent JP while preserving heroes' exclusives!
	var mp_gj: Dictionary = MentorSystem.handle_choice(gs, "mentor_pass_guojia")
	var mp_gn: Dictionary = MentorSystem.handle_choice(gs, "mentor_pass_ganning")
	_check(bool(mp_gj["handled"]) and MentorSystem.is_unlocked(gs, "guojia") and MentorSystem.is_unlocked(gs, "ganning"), "Guo Jia & Gan Ning personal mentorship events unlock heritage qualifications")
	var ally_jp: int = gs.party.ganning.jp
	var wrong_arm: Dictionary = gs.learn_skill_with_jp("lin_qingyun", "mentor_ganning_raider")
	_check(not wrong_arm.ok and wrong_arm.weapon == "需持刀" and gs.party.lin_qingyun.jp == 310, "Mentorship cannot bypass saber requirement")
	gs.add_item("forge_saber")
	_check(gs.equip_weapon("lin_qingyun", "forge_saber"), "Equip Huaiyin saber for Gan Ning heritage")
	var lr_gj: Dictionary = gs.learn_skill_with_jp("lin_qingyun", "mentor_guojia_tempo")
	var lr_gn: Dictionary = gs.learn_skill_with_jp("lin_qingyun", "mentor_ganning_raider")
	_check(bool(lr_gj["ok"]) and bool(lr_gn["ok"]) and int(gs.party["lin_qingyun"]["jp"]) == 120, "Protagonist spends independent JP (250+60-95-95=120) to learn 2 heritage skills")
	_check(gs.party.ganning.jp == ally_jp and not gs.learn_skill("ganning", "huchi_smash") and gs.party.ganning.jp == ally_jp, "Mentor balance independent and other general signature restricted")
	_check(not gs.party["lin_qingyun"]["learnable_skills"].has("binggui_shensu") and not gs.party["lin_qingyun"]["learnable_skills"].has("huchi_smash"), "Famous heroes' exclusive signature skills remain strictly preserved to their owners")
	var sd14: Dictionary = gs.to_save_dict()
	gs.reset_new_game()
	_check(gs.from_save_dict(sd14) and gs.get_battle_squad().has("ganning") and not gs.is_in_battle_squad("xu_chu") and MentorSystem.is_unlocked(gs, "guojia"), "Save/Load preserves 4-hero squad rotation & mentorship qualifications")

	# 15. Round 15: Regional Fixed-Tier Encounters, Strong-Foe Warnings, Qingxin Pendant & Sustainable Rewards
	gs.reset_new_game("游历客", false)
	var t_grass := WorldRegistry.get_terrain_at(Vector2(6500, 3300))
	var t_mtn := WorldRegistry.get_terrain_at(Vector2(6400, 3850))
	var t_riv := WorldRegistry.get_terrain_at(Vector2(7450, 4150))
	_check(String(t_grass["encounter_region"]) == "plains_grassland" and int(t_grass["danger_tier"]) == 1, "Central plains classified as Tier 1 plains_grassland")
	_check(String(t_mtn["encounter_region"]) == "mountain_woodland" and int(t_mtn["danger_tier"]) == 2, "Runan southern woodland classified as Tier 2 mountain_woodland")
	_check(String(t_riv["encounter_region"]) == "yangtze_riverbank" and int(t_riv["danger_tier"]) == 3, "Yangtze riverbank classified as Tier 3 strong-foe zone")
	var th_lv1_riv := EncounterSystem.assess_threat(gs, "yangtze_riverbank")
	_check(bool(th_lv1_riv["is_danger"]) and String(th_lv1_riv["tag"]) == "strong_foe", "Lv.1 solo hero triggers strong-foe warning on Tier 3 riverbank")
	gs.party["lin_qingyun"]["level"] = 5
	var th_lv5_grass := EncounterSystem.assess_threat(gs, "plains_grassland")
	_check(String(th_lv5_grass["tag"]) == "weak_zone" and EncounterSystem.compute_evade_chance(gs, "plains_grassland") == 100, "Lv.5 hero sees weak Tier 1 plains without rubber-band scaling & 100% free evade")
	var rw_weak := EncounterSystem.compute_wild_rewards(gs, "plains_grassland", ["blade_bandit"], 0.1)
	var rw_riv := EncounterSystem.compute_wild_rewards(gs, "yangtze_riverbank", ["smuggler_captain", "hook_sailor", "oil_thrower"], 0.1)
	_check(bool(rw_weak["is_weak_zone"]) and int(rw_riv["silver"]) > int(rw_weak["silver"]) and int(rw_riv["jp"]) > int(rw_weak["jp"]), "Stronger biome yields sustainably higher silver & JP than overleveled weak zone")
	gs.add_item("qingxin_pendant", 1)
	gs.equip_accessory("lin_qingyun", "qingxin_pendant")
	_check(absf(EncounterSystem.get_encounter_rate_multiplier(gs) - 0.50) < 0.01, "qingxin_pendant halves random encounter rate (0.50x)")

	# 16. Round 16: Gentle Encounter Ramp & Cross-City Trade Loop (Strict Anti-Arbitrage, Finite Stock, Restock & Save)
	gs.reset_new_game("商旅侠", false)
	gs.gold = 300
	gs.quest_stage = 4
	gs.world_flags["xuchang_case_resolved"] = true
	gs.world_flags["nanyang_guanyu_resolved"] = true
	gs.world_flags["chaisang_ganning_resolved"] = true
	# Anti-arbitrage invariant across all 4 cities even when prosperous!
	var no_local_arb := true
	for cid in ["huaiyin", "xuchang", "nanyang", "chaisang"]:
		var gid: String = TradeSystem.get_city_export_id(cid)
		if TradeSystem.get_sell_price(gs, cid, gid) >= TradeSystem.get_buy_price(cid):
			no_local_arb = false
	_check(no_local_arb, "Strict anti-arbitrage: local sell price < buy price across all 4 prosperous cities")
	# Finite stock depletion + block 4th buy + natural 25-step travel restock
	_check(bool(TradeSystem.buy_local_good(gs, "huaiyin")["ok"]) and bool(TradeSystem.buy_local_good(gs, "huaiyin")["ok"]) and bool(TradeSystem.buy_local_good(gs, "huaiyin")["ok"]), "Buying 3 crates of Runan herbs depletes Huaiyin initial stock")
	var gold_empty: int = gs.gold
	_check(not bool(TradeSystem.buy_local_good(gs, "huaiyin")["ok"]) and gs.gold == gold_empty, "Empty stock blocks 4th buy without deducting silver")
	_check(TradeSystem.on_world_travel_steps(gs, 25.0) and TradeSystem.get_city_stock(gs, "huaiyin") == 1, "Walking 25 logical steps naturally replenishes city stock (+1)")
	# Cross-city sell profit (Huaiyin herbs sold in prosperous Chaisang: 42 -> 82 = +40 net!)
	var sell_res: Dictionary = TradeSystem.sell_good(gs, "chaisang", "trade_runan_herbs")
	_check(bool(sell_res["ok"]) and int(sell_res["price"]) == 82 and int(sell_res["profit"]) == 40, "Selling Huaiyin herbs in prosperous Chaisang yields 82 silver (+40 net profit)")
	var sd16: Dictionary = gs.to_save_dict()
	gs.reset_new_game()
	_check(gs.from_save_dict(sd16) and TradeSystem.get_city_stock(gs, "huaiyin") == 1 and int(gs.world_flags["trade_state"]["total_profit"]) == 40, "Save/Load preserves exact trade stock & cumulative profit")

	# 17. Round 17: Xun Yu (Wei #3), Independent 3-Faction Thresholds & Natural Sima Yi Lead Trigger
	gs.reset_new_game("王佐考官", false)
	gs.recruit_hero("xu_chu")
	gs.recruit_hero("guojia")
	gs.recruit_hero("guanyu")
	gs.recruit_hero("ganning")
	var fp_before: Dictionary = gs.get_faction_progress()
	_check(int(fp_before["wei"]["count"]) == 2 and not bool(fp_before["wei"]["strategist_unlocked"]) and not bool(gs.world_flags.get("sima_yi_lead_unlocked", false)), "With 2 Wei + 1 Shu + 1 Wu (4 total companions), Wei is 2/3 and Sima Yi lead stays locked")
	_check(int(fp_before["shu"]["count"]) == 1 and not bool(fp_before["shu"]["strategist_unlocked"]) and int(fp_before["wu"]["count"]) == 1 and not bool(fp_before["wu"]["strategist_unlocked"]), "Shu (1/3) and Wu (1/3) thresholds stay strictly independent")
	# Recruiting 3rd genuine Wei hero (Xun Yu) naturally triggers Sima Yi's lead without auto-recruiting Sima Yi!
	_check(gs.recruit_hero("xunyu"), "Xun Yu recruits cleanly as 3rd Cao Wei hero")
	var fp_after: Dictionary = gs.get_faction_progress()
	_check(int(fp_after["wei"]["count"]) == 3 and bool(fp_after["wei"]["strategist_unlocked"]) and bool(gs.world_flags.get("sima_yi_lead_unlocked", false)), "Recruiting 3rd Wei hero naturally unlocks Sima Yi lead (3/3)")
	_check(not gs.has_hero("simayi") and not gs.has_hero("sima_yi"), "Sima Yi lead never auto-recruits Sima Yi into party")
	_check(int(fp_after["shu"]["count"]) == 1 and not bool(fp_after["shu"]["strategist_unlocked"]) and int(fp_after["wu"]["count"]) == 1 and not bool(fp_after["wu"]["strategist_unlocked"]), "Unlocking Wei strategist lead does not leak into Shu or Wu counts")
	# Xun Yu unique support skill tree & JP upgrade + mentorship
	var xy_eff: Dictionary = gs.get_effective_stats("xunyu")
	_check(int(xy_eff["max_mp"]) >= 130 and int(xy_eff["def"]) >= 26, "Xun Yu effective stats include Ivory Tablet + Qingyi Mingbian bonuses")
	var xy_up: Dictionary = gs.learn_skill_with_jp("xunyu", "wangzuo_ce_2")
	_check(bool(xy_up["ok"]) and bool(xy_up["auto_replaced"]) and gs.party["xunyu"]["equipped_active"].has("wangzuo_ce_2"), "Xun Yu learns Wangzuo Ce II with JP and auto-replaces Rank I")
	var xy_mentor: Dictionary = MentorSystem.handle_choice(gs, "mentor_pass_xunyu")
	_check(bool(xy_mentor["handled"]) and MentorSystem.is_unlocked(gs, "xunyu"), "Xun Yu mentorship unlocks Wangzuo Qingxin Ce qualification for protagonist")
	var wei_banter: Dictionary = PartyBanter.pick_next_banter(gs, "xuchang_main_street")
	_check(String(wei_banter.get("id", "")) == "wei_trio_sima_yi_letter", "Wei trio triggers Sima Yi letter banter in Xuchang")

	# 18. Round 18: Lu Su (Wu #2), Independent 3-Faction Thresholds, Economic Passive & Clear Unit/Total Trade Copy
	var pre_herbs_price: int = TradeSystem.get_sell_price(gs, "chaisang", "trade_runan_herbs")
	_check(gs.recruit_hero("lusu"), "Lu Su recruits cleanly as 2nd Wu hero")
	var fp18: Dictionary = gs.get_faction_progress()
	_check(int(fp18["wu"]["count"]) == 2 and not bool(fp18["wu"]["strategist_unlocked"]), "Wu reaches 2/3 (Gan Ning + Lu Su) and Zhou Yu stays strictly locked (< 3)")
	_check(int(fp18["wei"]["count"]) == 3 and int(fp18["shu"]["count"]) == 1, "Recruiting Lu Su preserves independent Wei (3/3) and Shu (1/3) counts")
	_check(gs.get_party_silver_bonus_pct() == 25, "Lu Su passive Dunhou Zhangzhe grants +25% post-battle silver bonus")
	var post_herbs_price: int = TradeSystem.get_sell_price(gs, "chaisang", "trade_runan_herbs")
	_check(post_herbs_price == pre_herbs_price + 4, "Lu Su passive adds +4 silver per imported trade crate (%d -> %d)" % [pre_herbs_price, post_herbs_price])
	var no_arb_lusu := true
	for cid18 in ["huaiyin", "xuchang", "nanyang", "chaisang"]:
		var gid18: String = TradeSystem.get_city_export_id(cid18)
		if TradeSystem.get_sell_price(gs, cid18, gid18) >= TradeSystem.get_buy_price(cid18):
			no_arb_lusu = false
	_check(no_arb_lusu, "Anti-arbitrage still strictly holds across all 4 cities even with Lu Su passive active")
	# Multi-item trade choice copy clearly shows unit price AND bulk total price
	gs.add_item("trade_runan_herbs", 2)
	var tc18: Array = TradeSystem.build_trade_choices(gs, "chaisang")
	var has_unit_lbl := false
	var has_total_lbl := false
	for ch in tc18:
		var lbl := String(ch.get("label", ""))
		if lbl.contains("【售1份】") and lbl.contains("单价 %d两" % post_herbs_price):
			has_unit_lbl = true
		if lbl.contains("【全售×2】") and lbl.contains("单价 %d两" % post_herbs_price) and lbl.contains("总计 %d两" % (post_herbs_price * 2)):
			has_total_lbl = true
	_check(has_unit_lbl and has_total_lbl, "Trade choices clearly display BOTH single unit price and xN total price")
	var bulk_res: Dictionary = TradeSystem.sell_all_good(gs, "chaisang", "trade_runan_herbs")
	_check(bool(bulk_res["ok"]) and int(bulk_res["qty"]) == 2 and int(bulk_res["total_price"]) == post_herbs_price * 2 and gs.get_item_count("trade_runan_herbs") == 0, "sell_all_good sells x2 crates at exact unit*2 total price")
	# Lu Su JP upgrade, mentorship & Shu-Wu mediation banter
	var ls_up: Dictionary = gs.learn_skill_with_jp("lusu", "zhiqun_supply_2")
	_check(bool(ls_up["ok"]) and bool(ls_up["auto_replaced"]) and gs.party["lusu"]["equipped_active"].has("zhiqun_supply_2"), "Lu Su upgrades Zhiqun Supply I -> II with JP and auto-replaces slot")
	var ls_m: Dictionary = MentorSystem.handle_choice(gs, "mentor_pass_lusu")
	_check(bool(ls_m["handled"]) and MentorSystem.is_unlocked(gs, "lusu"), "Lu Su mentorship unlocks Zhiqun Huiqi Ce qualification for protagonist")
	var wu_shu_banter: Dictionary = PartyBanter.pick_next_banter(gs, "chaisang_main_street")
	_check(String(wu_shu_banter.get("id", "")) == "trio_lusu_mediates_shu_wu", "Lu Su + Gan Ning + Guan Yu triggers Shu-Wu mediator banter in Chaisang")

	# 19. Round 20: Out-of-Battle Consumable Use & Unified 7-Tab Menu Compatibility
	gs.party["lin_qingyun"]["hp"] = 50
	gs.add_item("jinchuang_balm", 2)
	var pre_balm: int = gs.get_item_count("jinchuang_balm")
	var use_ok: Dictionary = gs.use_consumable_on_hero("lin_qingyun", "jinchuang_balm")
	_check(bool(use_ok["ok"]) and int(gs.party["lin_qingyun"]["hp"]) == 115 and gs.get_item_count("jinchuang_balm") == pre_balm - 1, "Out-of-battle consumable heals wounded hero & decrements stock")
	gs.heal_party_full()
	var use_full: Dictionary = gs.use_consumable_on_hero("lin_qingyun", "jinchuang_balm")
	_check(not bool(use_full["ok"]) and gs.get_item_count("jinchuang_balm") == pre_balm - 1, "Consumable at full HP/MP rejected without wasting item")
	_check(GameMenuModal.TABS.size() == 7, "Unified GameMenuModal defines all 7 dedicated tabs (状态/技能/装备/物品/队伍/纪事/系统)")

	# 20. Round 22: Zhao Yun (Shu #2), High-Mobility Low-Delay Spear Kit, Independent Shu 2/3 & Save/Load
	_check(gs.recruit_hero("zhaoyun"), "Zhao Yun recruits cleanly as 2nd Shu hero")
	var fp22: Dictionary = gs.get_faction_progress()
	_check(int(fp22["shu"]["count"]) == 2 and not bool(fp22["shu"]["strategist_unlocked"]), "Shu reaches 2/3 (Guan Yu + Zhao Yun) and Zhuge Liang stays strictly locked (< 3)")
	_check(int(fp22["wei"]["count"]) == 3 and int(fp22["wu"]["count"]) == 2 and not bool(fp22["wu"]["strategist_unlocked"]), "Recruiting Zhao Yun preserves independent Wei (3/3) and Wu (2/3) counts")
	var zy_eff: Dictionary = gs.get_effective_stats("zhaoyun")
	var gy_eff22: Dictionary = gs.get_effective_stats("guanyu")
	_check(int(zy_eff["move"]) >= 6 and int(zy_eff["spd"]) > int(gy_eff22["spd"]), "Zhao Yun has distinct high-mobility spear stats (Move %d >= 6, Spd %d > Guan Yu %d)" % [int(zy_eff["move"]), int(zy_eff["spd"]), int(gy_eff22["spd"])])
	var sk_qitan: Dictionary = dr.get_skill("qitan_spear")
	var sk_qinglong: Dictionary = dr.get_skill("qinglong_sweep")
	_check(int(sk_qitan.get("delay", 999)) <= 75 and int(sk_qitan.get("range", 0)) == 2 and int(sk_qitan.get("delay", 999)) < int(sk_qinglong.get("delay", 0)), "Zhao Yun spear skill Qitan I has low delay (72) & 2-tile reach vs Guan Yu heavy cleave (116)")
	var zy_up: Dictionary = gs.learn_skill_with_jp("zhaoyun", "qitan_spear_2")
	_check(bool(zy_up["ok"]) and bool(zy_up["auto_replaced"]) and gs.party["zhaoyun"]["equipped_active"].has("qitan_spear_2"), "Zhao Yun upgrades Qitan Spear I -> II (Delay 66) with JP and auto-replaces slot")
	var zy_m: Dictionary = MentorSystem.handle_choice(gs, "mentor_pass_zhaoyun")
	_check(bool(zy_m["handled"]) and MentorSystem.is_unlocked(gs, "zhaoyun"), "Zhao Yun mentorship unlocks Youlong Dianxing Ci qualification for protagonist")
	var shu_duo_banter: Dictionary = PartyBanter.pick_next_banter(gs, "nanyang_west_post")
	_check(String(shu_duo_banter.get("id", "")) == "duo_shu_guanyu_zhaoyun", "Guan Yu + Zhao Yun triggers Shu duo blade-and-spear banter at Nanyang West Post")

	# 21. Round 23: Lu Meng (Wu #3), Guamu Xiangkan Learning-Growth Passive, Natural Wu 3/3 Zhou Yu Lead (NO auto-recruit!)
	_check(gs.recruit_hero("lumeng"), "Lu Meng recruits cleanly as 3rd Wu hero")
	var fp23: Dictionary = gs.get_faction_progress()
	_check(int(fp23["wu"]["count"]) == 3 and bool(fp23["wu"]["strategist_unlocked"]) and bool(gs.world_flags.get("zhou_yu_lead_unlocked", false)), "Wu reaches 3/3 (Gan Ning + Lu Su + Lu Meng) and naturally unlocks Zhou Yu lead")
	_check(not gs.has_hero("zhouyu"), "Zhou Yu lead strictly NEVER auto-recruits Zhou Yu into party")
	_check(int(fp23["wei"]["count"]) == 3 and int(fp23["shu"]["count"]) == 2 and not bool(fp23["shu"]["strategist_unlocked"]), "Unlocking Wu 3/3 preserves independent Wei (3/3) and Shu (2/3, Zhuge Liang locked)")
	var lm_pre: Dictionary = gs.get_effective_stats("lumeng")
	var lm_up: Dictionary = gs.learn_skill_with_jp("lumeng", "baiyi_dujiang_2")
	var lm_post: Dictionary = gs.get_effective_stats("lumeng")
	_check(bool(lm_up["ok"]) and bool(lm_up["auto_replaced"]) and gs.party["lumeng"]["equipped_active"].has("baiyi_dujiang_2"), "Lu Meng upgrades Baiyi Dujiang I -> II with JP and auto-replaces slot")
	_check(int(lm_post["atk"]) == int(lm_pre["atk"]) + 2 and int(lm_post["def"]) == int(lm_pre["def"]) + 2 and int(lm_post["spd"]) == int(lm_pre["spd"]) + 4 and int(lm_post["max_hp"]) == int(lm_pre["max_hp"]) + 8, "Lu Meng Guamu Xiangkan passive permanently grows ATK+2/DEF+2/SPD+4/HP+8 upon learning a skill")
	var lm_m: Dictionary = MentorSystem.handle_choice(gs, "mentor_pass_lumeng")
	_check(bool(lm_m["handled"]) and MentorSystem.is_unlocked(gs, "lumeng"), "Lu Meng mentorship unlocks Baiyi Qianfeng qualification for protagonist")
	var wu_trio_banter: Dictionary = PartyBanter.pick_next_banter(gs, "chaisang_main_street")
	_check(String(wu_trio_banter.get("id", "")) == "wu_trio_zhou_yu_letter", "Wu trio (Gan Ning + Lu Su + Lu Meng) triggers Zhou Yu qin-letter banter in Chaisang")

	# 22. Round 24: Protagonist 8-Dir Stride Continuity, Body-Centerline Footpoints & Honest Xu Chu Status
	DirectionalSprite2D.clear_manifest_cache()
	var m24: Dictionary = DirectionalSprite2D.load_manifest()
	var lin24: Dictionary = m24["characters"]["lin_qingyun"]
	_check(String(lin24["walk"]["E"][0]["path"]).contains("walk_E_0") and String(lin24["walk"]["W"][0]["path"]).contains("walk_W_0"), "Protagonist E/W walk starts immediately on stride frame (not idle)")
	var ds_lin := DirectionalSprite2D.new()
	ds_lin._ready()
	ds_lin.setup_character("lin_qingyun", "", 0.48)
	ds_lin.set_direction("SE")
	ds_lin.set_anim_state("walk")
	ds_lin._process(0.13)
	var pre_turn_idx: int = ds_lin._frame_idx
	ds_lin.set_direction("E")
	_check(pre_turn_idx == 1 and ds_lin._frame_idx == 1 and ds_lin.logical_dir == "E", "Mid-walk direction change preserves stride phase continuously without reset")
	ds_lin.free()
	var xc24: Dictionary = m24["characters"]["xu_chu"]
	var xu_complete: bool = xc24.walk.size() == 8 and xc24.missing_walk_directions.is_empty()
	for dir in DirectionalSprite2D.DIRS_8:
		xu_complete = xu_complete and xc24.native_walk_directions.has(dir) and xc24.walk.get(dir, []).size() == 4
	var sw_original := true
	for i in 4:
		var sw_frame: Dictionary = xc24.walk.SW[i]
		sw_original = sw_original and sw_frame.path == "res://assets/art_han25d/chars/xu_chu/walk_SW_%d.webp" % i
		sw_original = sw_original and sw_frame.foot_x == 112 and sw_frame.foot_y == 265 and sw_frame.source_cell == "GPT_r56_xuchu_sw:cell%d" % (i + 1)
	_check(xu_complete and sw_original, "R68 Xu manifest: all eight native walks, original R56 SW files/source anchors unchanged")


	_test_round25()
	_test_round28()
	_test_round29()
	_test_round59()
	await _test_round60_p2()
	await _test_round61()
	await _test_round63()
	await _test_round64()
	await _test_round65()
	await _test_round66()
	await _test_round67()
	_test_round68_motion()
	_test_xuchang_rations()
	await _test_cloud_valley_three_fixes()
	print("========================================")
	print("UNIT TESTS SUMMARY: %d PASSED, %d FAILED" % [passed, failed])
	print("========================================")
	await am.stop_playback()
	get_tree().quit(0 if failed == 0 else 1)

func _test_round59() -> void:
	var ledger := preload("res://scripts/systems/behavior_ledger.gd")
	var jlog := preload("res://scripts/systems/journey_log.gd")
	var enc := preload("res://scripts/systems/encyclopedia.gd")

	# 1. Old save without behavior_ledger returns empty without fabricating history
	GameState.reset_new_game("沈清河", false)
	_check(not GameState.world_flags.has("behavior_ledger") and ledger.all_entries().is_empty(), "R59 old/new save without behavior_ledger reads empty without fabrication")
	_check(not ledger.npc_knows("basket", "huaiyin.potter_stamp.shared_silver"), "R59 npc_knows returns false on empty ledger")

	# 2. Recording, dedup, negative actions, witness/spread anti-omniscience, and propagation
	var first_ok: bool = ledger.record({
		"event_id": "huaiyin.potter_stamp.shared_silver",
		"quest_id": "stamp",
		"actor": "potter",
		"place": "huaiyin_town",
		"outcome": "shared_silver",
		"polarity": "positive",
		"cost": "垫付银 12 两担柴钱",
		"witnesses": ["potter", "potter_daughter"],
		"spread": ["huaiyin_west_alley", "huaiyin_potter_yard", "huaiyin_shop_interior"],
		"summary": "垫付十二两柴钱，保住父女双月牙印。",
		"feedback_ref": "journal:stamp"
	})
	var dup_ok: bool = ledger.record({
		"event_id": "huaiyin.potter_stamp.shared_silver",
		"quest_id": "stamp",
		"outcome": "shared_silver",
		"polarity": "positive",
		"summary": "duplicate"
	})
	_check(first_ok and not dup_ok and ledger.all_entries().size() == 1, "R59 BehaviorLedger deduplicates by stable event_id")
	_check(ledger.npc_knows("potter", "huaiyin.potter_stamp.shared_silver") and ledger.npc_knows("basket", "huaiyin.potter_stamp.shared_silver") and ledger.npc_knows("herbalist", "huaiyin.potter_stamp.shared_silver"), "R59 witnesses and in-spread neighbors know event")
	_check(not ledger.npc_knows("watch_east", "huaiyin.potter_stamp.shared_silver") and not ledger.npc_knows("courier_ashun", "huaiyin.potter_stamp.shared_silver"), "R59 unrelated district NPCs are NOT omniscient")

	var neg_ok: bool = ledger.record({
		"event_id": "huaiyin.ford_snare.bell_rang",
		"quest_id": "snare",
		"actor": "tiezhua_xiong",
		"place": "gudu_ford",
		"outcome": "bell_rang",
		"polarity": "negative",
		"cost": "惊动弓手，失去议和机会",
		"witnesses": ["tiezhua_xiong"],
		"spread": ["gudu_ford"],
		"summary": "斩断长绳导致铜铃响起。",
		"feedback_ref": "journal:snare"
	})
	_check(neg_ok and ledger.has_negative("snare") and ledger.negative_entries().size() == 1, "R59 negative outcomes share the same BehaviorLedger")

	ledger.record({
		"event_id": "huaiyin.ford_resolution.peace",
		"quest_id": "snare",
		"actor": "tiezhua_xiong",
		"place": "gudu_ford",
		"outcome": "peace",
		"polarity": "mixed",
		"cost": "交出陈年药酒",
		"witnesses": ["heer", "liu_erniang"],
		"spread": ["gudu_ford", "huaiyin_tavern"],
		"summary": "药酒议和救回五人。",
		"feedback_ref": "journal:snare"
	})
	_check(ledger.npc_knows("liu_erniang", "huaiyin.ford_resolution.peace") and not ledger.npc_knows("watch_east", "huaiyin.ford_resolution.peace"), "R59 peace resolution known to tavern before report, not east gate")
	ledger.propagate("huaiyin.ford_resolution.peace", ["elder_zhou"], ["huaiyin_east_gate"])
	_check(ledger.npc_knows("elder_zhou", "huaiyin.ford_resolution.peace") and ledger.npc_knows("watch_east", "huaiyin.ford_resolution.peace"), "R59 propagate expands knowledge plausibly after report")

	# 3. BehaviorLedger persists across save/load round-trip
	var snap := GameState.to_save_dict()
	GameState.reset_new_game("临时", false)
	_check(ledger.all_entries().is_empty(), "R59 reset clears BehaviorLedger")
	_check(GameState.from_save_dict(JSON.parse_string(JSON.stringify(snap))), "R59 save dict reloads cleanly")
	_check(ledger.all_entries().size() == 3 and ledger.has_negative("snare") and ledger.npc_knows("watch_east", "huaiyin.ford_resolution.peace"), "R59 BehaviorLedger persists intact across save/load")

	# 4. JourneyLog main/side classification, truthful rewards, and zero spoilers on fresh save
	GameState.reset_new_game("沈清河", false)
	_check(jlog.entries().is_empty(), "R59 fresh Huaiyin start exposes zero unrevealed quests in JourneyLog")
	GameState.quest_stage = 1
	GameState.world_flags["potter_stamp"] = "heard"
	GameState.world_flags["bowl_tags"] = "asked"
	var entries: Dictionary = jlog.entries()
	_check(entries.grain.category == "main" and entries.grain.category_label == "主线" and not String(entries.grain.reward).is_empty(), "R59 main quest labeled 主线 with truthful reward")
	_check(entries.stamp.category == "side" and entries.stamp.category_label == "支线" and not String(entries.stamp.reward).is_empty(), "R59 side quest stamp labeled 支线 with truthful reward")
	_check(entries.tags.category == "side" and entries.tags.category_label == "支线" and not String(entries.tags.reward).is_empty(), "R59 side quest tags labeled 支线 with truthful reward")

	# 5. Encyclopedia 8-volume audit & updated #26/#1 control guides
	enc.library.clear()
	var cat: Dictionary = enc.load_catalog()
	_check(Array(cat.volumes).size() == 8 and Dictionary(cat.entries).size() == 169, "R59 encyclopedia retains 8 volumes and 169 verified entries (incl. R65 Xuchang)")
	_check("直接" in String(cat.entries.talk.body) and "自动绕障" in String(cat.entries.find.body), "R59 encyclopedia talk/find entries match new click-to-talk & auto-pickup behavior")

func _test_round29() -> void:
	DirectionalSprite2D.clear_manifest_cache()
	var m29: Dictionary = DirectionalSprite2D.load_manifest()
	var chars29: Dictionary = m29.get("characters", {})
	var r29_ids := [
		"granary_captain", "masked_halberdier", "masked_crossbowman",
		"hedong_pursuer_cap", "hedong_spearman", "hedong_scout",
		"smuggler_captain", "hook_sailor", "oil_thrower"
	]
	for eid in r29_ids:
		var has_native := chars29.has(eid) and Dictionary(chars29[eid].get("idle", {})).has("SW") and Dictionary(chars29[eid].get("idle", {})).has("NE")
		var no_alias := not DirectionalSprite2D.CANDIDATE_SPRITE_ALIAS.has(eid)
		var tpl: Dictionary = DataRegistry.get_enemy_template(eid)
		var has_port := String(tpl.get("portrait", "")).ends_with("/" + eid + ".webp") and ResourceLoader.exists(String(tpl.get("portrait", "")))
		_check(has_native and no_alias and has_port, "R29 enemy independent SW/NE + portrait + zero alias: " + eid)
	var sp_tpl: Dictionary = DataRegistry.get_enemy_template("hedong_spearman")
	var sp_bs: Dictionary = sp_tpl.get("base_stats", {})
	_check(String(sp_tpl.get("name", "")) == "河东长矛步卒" and int(sp_bs.get("max_hp", 0)) == 100 and int(sp_bs.get("move", 0)) == 3, "Nanyang foot spearman name aligned honestly (河东长矛步卒) with unchanged stats")

func _test_round28() -> void:
	var m28: Dictionary = DirectionalSprite2D.load_manifest()
	var props28: Dictionary = m28.get("props", {})
	var bld28: Dictionary = m28.get("buildings", {})
	for pid in ["chaisang_rice_boat", "chaisang_grain_shed", "chaisang_trade_sign"]:
		_check(props28.has(pid) and ResourceLoader.exists(String(props28[pid]["path"])), "R28 manifest registers real prop " + pid)
	_check(bld28.has("nanyang_west_post_station") and ResourceLoader.exists(String(bld28["nanyang_west_post_station"]["path"])), "R28 manifest registers nanyang_west_post_station building")
	for sc_path in [
		"res://assets/art_han25d/scenes/cloud_valley_ground.webp",
		"res://assets/art_han25d/scenes/xuchang_granary_battle_ground.webp",
		"res://assets/art_han25d/scenes/xuchang_granary_yard_ground.webp"
	]:
		_check(ResourceLoader.exists(sc_path), "R28 formal scene ground exists: " + sc_path.get_file())

func _test_round25() -> void:
	GameState.reset_new_game()
	GameState.recruit_hero("xu_chu")
	GameState.active_squad.erase("xu_chu")
	for i in range(1, 4):
		GameState.claim_reward_once("collect_star_rubbing_%d" % i, {"item": "star_rubbing_%d" % i})
	GameState.add_item("xuantie_chainmail")
	GameState.party["xu_chu"]["weapon"] = "qingshuang_sword"
	var legacy := GameState.to_save_dict()
	legacy["schema_version"] = 4
	legacy["world_flags"].erase("qual_tri_star_rubbings")
	_check(GameState.from_save_dict(JSON.parse_string(JSON.stringify(legacy))) and GameState.schema_version == 5, "Read legacy v4 save as v5")
	_check(GameState.has_star_trial(1) and GameState.has_star_trial(2) and not GameState.has_star_trial(3), "Legacy gear in bag or on reserve counts, rubbing alone does not")
	_check(GameState.world_flags.get("qual_tri_star_rubbings", false), "Restore missing legacy secret qualification")
	var jp := int(GameState.party[GameState.PROTAGONIST_ID]["jp"])
	_check(not GameState.complete_star_trial(1, {}) and not GameState.complete_star_trial(2, {}), "Migrated gear cannot pay JP twice")
	_check(GameState.complete_star_trial(3, {}) and GameState.get_item_count("star_rubbing_3") == 1 and GameState.get_item_count("jiangdong_scale_armor") == 1, "Legacy exploration still permits the missing reward")
	var saved := GameState.to_save_dict()
	GameState.from_save_dict(JSON.parse_string(JSON.stringify(saved)))
	_check(not GameState.complete_star_trial(3, {}) and GameState.party[GameState.PROTAGONIST_ID]["jp"] == jp + 30, "Reload v5 without double-paying city JP")
	GameState.reset_new_game()
	for i in range(1, 4):
		var rubbing := "star_rubbing_%d" % i
		var won := GameState.complete_star_trial(i, {})
		_check(won and not GameState.claim_reward_once("collect_" + rubbing, {"item": rubbing}) and GameState.get_item_count(rubbing) == 1, "City first blocks duplicate exploration rubbing %d" % i)
	_check(GameState.world_flags.get("qual_tri_star_rubbings", false), "City-only route also unlocks secret")
	var queue := TimelineEngine.build_upcoming_queue([{"uid": "a", "spd": 100, "slow_turns": 1}], 3)
	_check(queue[0].eff_spd == 78 and queue[1].eff_spd == 100 and is_equal_approx(queue[2].time - queue[1].time, 100.0), "Forecast expires slow after its last turn")

func _collect_control_texts(node: Node) -> String:
	var parts: Array[String] = []
	if node is Label:
		parts.append((node as Label).text)
	elif node is Button:
		parts.append((node as Button).text)
	for child in node.get_children():
		var sub := _collect_control_texts(child)
		if not sub.is_empty():
			parts.append(sub)
	return "\n".join(parts)

func _find_learn_button(node: Node) -> Button:
	if node is Button:
		var b := node as Button
		if "研习 ·" in b.text or "升级 ·" in b.text:
			return b
	for child in node.get_children():
		var found := _find_learn_button(child)
		if found != null:
			return found
	return null

func _test_round60_p2() -> void:
	# --- P2 #1: GameMenuModal._describe_node locked-skill disclosure & JP-only preview ---
	GameState.reset_new_game("沈清河", false)
	GameState.recruit_hero("xu_chu")
	var modal := GameMenuModal.new()
	get_tree().root.add_child(modal)
	await get_tree().process_frame
	modal.selected_char_id = "lin_qingyun"
	modal.open_menu("skills")

	var jifeng := DataRegistry.get_skill("jifeng_combo")
	var star := DataRegistry.get_skill("star_reversal_blade")
	var sword3 := DataRegistry.get_skill("chuanyun_sword_3")

	# 1A: Missing personal prereq (no yunbu_step) hides full description & MP/range/delay
	modal._choose_node("jifeng_combo")
	var txt_missing_pre := _collect_control_texts(modal._details)
	var btn_missing_pre := _find_learn_button(modal._details)
	_check(
		"疾风连刺" in txt_missing_pre and "需前置：流云身法" in txt_missing_pre
		and not ("内力 %d" % int(jifeng.mp_cost) in txt_missing_pre)
		and not ("射程 %d" % int(jifeng.range) in txt_missing_pre)
		and not ("耗时 %d" % TimelineEngine.skill_delay(jifeng) in txt_missing_pre)
		and not (String(jifeng.description) in txt_missing_pre)
		and btn_missing_pre != null and btn_missing_pre.disabled,
		"R60 P2#1 missing personal prereq hides jifeng_combo full effect/MP/range/delay"
	)

	# 1B: Satisfy real personal prereq (learn yunbu_step), keep JP short (only gate missing) -> preview allowed, learn still blocked
	var lin: Dictionary = GameState.party["lin_qingyun"]
	lin["jp"] = 130 # 80 for yunbu_step -> leaves 50 JP (< 110 for jifeng_combo)
	_check(GameState.learn_skill("lin_qingyun", "yunbu_step") and int(lin["jp"]) == 50, "R60 P2#1 hero learns real yunbu_step prereq leaving 50 JP")
	modal.rebuild()
	modal._choose_node("jifeng_combo")
	var ev_jp_only := SkillTree.evaluate_node(lin, "jifeng_combo", GameState.world_flags, GameState.inventory)
	var txt_jp_only := _collect_control_texts(modal._details)
	var btn_jp_only := _find_learn_button(modal._details)
	_check(
		SkillTree.is_only_jp_short(ev_jp_only)
		and ("内力 %d" % int(jifeng.mp_cost) in txt_jp_only)
		and ("射程 %d" % int(jifeng.range) in txt_jp_only)
		and ("耗时 %d" % TimelineEngine.skill_delay(jifeng) in txt_jp_only)
		and (String(jifeng.description) in txt_jp_only)
		and btn_jp_only != null and btn_jp_only.disabled
		and not GameState.learn_skill("lin_qingyun", "jifeng_combo") and int(lin["jp"]) == 50,
		"R60 P2#1 JP-only shortfall previews details for planning without relaxing SkillTree auth"
	)

	# 1C: Wrong weapon hides details even when prereqs & JP are satisfied
	lin["jp"] = 200
	var old_weapon := String(lin["weapon"])
	lin["weapon"] = "forge_spear"
	modal.rebuild()
	modal._choose_node("jifeng_combo")
	var txt_wrong_wpn := _collect_control_texts(modal._details)
	_check(
		"需持剑" in txt_wrong_wpn
		and not ("内力 %d" % int(jifeng.mp_cost) in txt_wrong_wpn)
		and not (String(jifeng.description) in txt_wrong_wpn),
		"R60 P2#1 wrong weapon hides jifeng_combo details"
	)
	lin["weapon"] = old_weapon

	# 1D: Missing level hides details even when prereqs, weapon & JP are satisfied
	lin["jp"] = 400
	_check(GameState.learn_skill("lin_qingyun", "chuanyun_sword_2"), "R60 P2#1 hero learns chuanyun_sword_2 at Lv.1")
	modal.rebuild()
	modal._choose_node("chuanyun_sword_3")
	var txt_low_lv := _collect_control_texts(modal._details)
	_check(
		"需等级 Lv.2" in txt_low_lv
		and not ("内力 %d" % int(sword3.mp_cost) in txt_low_lv)
		and not (String(sword3.description) in txt_low_lv),
		"R60 P2#1 unmet min_level hides chuanyun_sword_3 details"
	)

	# 1E: Special hidden qualification hides details and never leaks specific qualification_hint
	modal._choose_node("star_reversal_blade")
	var txt_secret := _collect_control_texts(modal._details)
	_check(
		"游历所得" in txt_secret and not ("天枢" in txt_secret)
		and not ("内力 %d" % int(star.mp_cost) in txt_secret)
		and not (String(star.description) in txt_secret),
		"R60 P2#1 locked special qualification keeps clue generic and hides details"
	)

	# 1F: Switching between Xu Chu and Protagonist does not bleed disclosure state
	modal.selected_char_id = "lin_qingyun"
	modal.rebuild()
	modal._choose_node("jifeng_combo")
	var txt_lin_ok := _collect_control_texts(modal._details)
	_check(String(jifeng.description) in txt_lin_ok and ("内力 %d" % int(jifeng.mp_cost) in txt_lin_ok), "R60 P2#1 learnable jifeng_combo displays full details for protagonist")

	modal.selected_char_id = "xu_chu"
	modal.rebuild()
	modal._choose_node("jifeng_combo")
	var txt_xu := _collect_control_texts(modal._details)
	_check(
		"本门超出此人的武器或传承范围" in txt_xu
		and not ("内力 %d" % int(jifeng.mp_cost) in txt_xu)
		and not (String(jifeng.description) in txt_xu),
		"R60 P2#1 switching to Xu Chu hides restricted jifeng_combo without state bleed"
	)

	modal.selected_char_id = "lin_qingyun"
	modal.rebuild()
	modal._choose_node("jifeng_combo")
	var txt_lin_back := _collect_control_texts(modal._details)
	_check(String(jifeng.description) in txt_lin_back and ("内力 %d" % int(jifeng.mp_cost) in txt_lin_back), "R60 P2#1 switching back to protagonist restores jifeng_combo details cleanly")
	modal.close_menu()
	modal.queue_free()

	# --- P2 #2: BattleScene hezhong_mediate shared settlement, MP net/cap, immunity & preview purity ---
	GameState.reset_new_game("沈清河", false)
	GameState.recruit_hero("lusu")
	var bt_scene: PackedScene = load("res://scenes/gudu_battle.tscn")
	var bt = bt_scene.instantiate()
	bt.battle_mode = "skirmish"
	bt.return_scene = "huaiyin_town"
	bt.return_pos = Vector2.ZERO
	get_tree().root.add_child(bt)
	await get_tree().process_frame
	await get_tree().process_frame

	var lusu_u: Dictionary = {}
	var enemy_u: Dictionary = {}
	for u in bt.units:
		if String(u.get("uid", "")) == "lusu":
			lusu_u = u
		elif String(u.get("team", "")) == "enemy" and enemy_u.is_empty():
			enemy_u = u
	_check(not lusu_u.is_empty() and not enemy_u.is_empty(), "R60 P2#2 BattleScene initialized with Lu Su and enemy unit")

	var hz_sk: Dictionary = DataRegistry.get_skill("hezhong_mediate")
	lusu_u["cell"] = Vector2i(1, 2)
	enemy_u["cell"] = Vector2i(3, 2) # distance 2 <= range 3
	bt.unit_nodes[String(lusu_u["uid"])].position = bt.cell_to_screen(Vector2i(1, 2))
	bt.unit_nodes[String(enemy_u["uid"])].position = bt.cell_to_screen(Vector2i(3, 2))
	bt.current_unit = lusu_u
	bt.battle_phase = "player_input"
	bt.input_mode = "target_select"
	bt.selected_skill_id = "hezhong_mediate"
	bt.moved_steps_this_turn = 0

	# 2A: Non-immune target (MP 30 -> 26, atk_debuff -8, push +40, preview pure)
	lusu_u["max_mp"] = 80
	lusu_u["mp"] = 30
	enemy_u["hp"] = int(enemy_u["max_hp"])
	enemy_u["alive"] = true
	enemy_u["atk_debuff"] = 0
	var en_hp0 := int(enemy_u["hp"])
	var en_t0 := float(enemy_u["next_time"])
	bt._update_target_prompt(Vector2i(enemy_u["cell"]), enemy_u)
	var fc_norm: Dictionary = bt._preview_skill(hz_sk, Vector2i(enemy_u["cell"]))
	var hit_norm: Dictionary = fc_norm.hits[enemy_u["uid"]]
	_check(
		int(lusu_u["mp"]) == 30 and int(enemy_u["hp"]) == en_hp0
		and is_equal_approx(float(enemy_u["next_time"]), en_t0) and int(enemy_u["atk_debuff"]) == 0,
		"R60 P2#2 hezhong_mediate preview does not mutate real unit state"
	)
	_check(
		int(fc_norm.actor_mp_before) == 30 and int(fc_norm.actor_mp_after) == 26
		and int(hit_norm.mp_gain) == 10 and not bool(hit_norm.immune) and int(hit_norm.atk_drop) == 8
		and "内力 30→26" in bt._mode_hint_lbl.text and not ("内力 30→16" in bt._mode_hint_lbl.text)
		and "降攻-8/推条+40/回蓝+10" in bt._mode_badge_lbl.text,
		"R60 P2#2 non-immune hezhong_mediate preview shows net MP 30->26 and debuff/push/gain"
	)
	var t_list: Array[Dictionary] = [enemy_u]
	bt._spend_skill_mp(lusu_u, hz_sk)
	bt._resolve_strike(lusu_u, hz_sk, Vector2i(enemy_u["cell"]), t_list, {})
	var log_norm := String(bt._history[-1]) if not bt._history.is_empty() else ""
	_check(
		int(lusu_u["mp"]) == int(fc_norm.actor_mp_after) and int(enemy_u["hp"]) == int(hit_norm.hp)
		and is_equal_approx(float(enemy_u["next_time"]), en_t0 + float(hit_norm.delta))
		and int(enemy_u["atk_debuff"]) == 8
		and "敌时序+40" in log_norm and "降攻-8" in log_norm and "自回+10内力" in log_norm,
		"R60 P2#2 non-immune hezhong_mediate settlement and log match preview exactly"
	)

	# 2B: Immune target (enemy team has qingyi_mingbian) -> no atk_debuff, still pushes & restores MP
	var imm_ally := {
		"uid": "enemy_xunyu_aura", "name": "清议军师", "team": "enemy", "alive": true,
		"hp": 100, "max_hp": 100, "mp": 40, "max_mp": 40, "atk": 10, "def": 10, "spd": 80,
		"cell": Vector2i(7, 5), "next_time": 999.0, "equipped_passive": "qingyi_mingbian"
	}
	bt.units.append(imm_ally)
	lusu_u["mp"] = 30
	enemy_u["hp"] = int(enemy_u["max_hp"])
	enemy_u["alive"] = true
	enemy_u["atk_debuff"] = 0
	var en_hp1 := int(enemy_u["hp"])
	var en_t1 := float(enemy_u["next_time"])
	bt._update_target_prompt(Vector2i(enemy_u["cell"]), enemy_u)
	var fc_imm: Dictionary = bt._preview_skill(hz_sk, Vector2i(enemy_u["cell"]))
	var hit_imm: Dictionary = fc_imm.hits[enemy_u["uid"]]
	_check(
		int(lusu_u["mp"]) == 30 and int(enemy_u["hp"]) == en_hp1
		and is_equal_approx(float(enemy_u["next_time"]), en_t1) and int(enemy_u["atk_debuff"]) == 0,
		"R60 P2#2 immune hezhong_mediate preview does not mutate real unit state"
	)
	_check(
		int(fc_imm.actor_mp_after) == 26 and bool(hit_imm.immune) and int(hit_imm.atk_drop) == 0 and int(hit_imm.push) == 40
		and "内力 30→26" in bt._mode_hint_lbl.text
		and "免降攻/推条+40/回蓝+10" in bt._mode_badge_lbl.text and not ("降攻-8" in bt._mode_badge_lbl.text),
		"R60 P2#2 immune hezhong_mediate preview shows 免降攻 while keeping push +40 and MP 30->26"
	)
	bt._spend_skill_mp(lusu_u, hz_sk)
	bt._resolve_strike(lusu_u, hz_sk, Vector2i(enemy_u["cell"]), t_list, {})
	var log_imm := String(bt._history[-1]) if not bt._history.is_empty() else ""
	_check(
		int(lusu_u["mp"]) == 26 and int(enemy_u["atk_debuff"]) == 0
		and is_equal_approx(float(enemy_u["next_time"]), en_t1 + float(hit_imm.delta))
		and "敌时序+40" in log_imm and "清议明辨" in log_imm and "自回+10内力" in log_imm and not ("降攻-8" in log_imm),
		"R60 P2#2 immune hezhong_mediate settlement and log skip debuff, keep push and +10 MP"
	)

	# 2C: MP cap clamping when self_mp_gain exceeds remaining headroom after mp_cost
	var hz_cap := hz_sk.duplicate(true)
	hz_cap["mp_cost"] = 4
	lusu_u["max_mp"] = 80
	lusu_u["mp"] = 80
	var fc_cap: Dictionary = bt._preview_skill(hz_cap, Vector2i(enemy_u["cell"]))
	var hit_cap: Dictionary = fc_cap.hits[enemy_u["uid"]]
	_check(int(lusu_u["mp"]) == 80 and int(fc_cap.actor_mp_after) == 80 and int(hit_cap.mp_gain) == 4, "R60 P2#2 MP cap clamps forecast gain to actual headroom (+4)")
	bt._spend_skill_mp(lusu_u, hz_cap)
	bt._resolve_strike(lusu_u, hz_cap, Vector2i(enemy_u["cell"]), t_list, {})
	var log_cap := String(bt._history[-1]) if not bt._history.is_empty() else ""
	_check(int(lusu_u["mp"]) == 80 and "自回+4内力" in log_cap, "R60 P2#2 MP cap clamps actual settlement and battle log to +4")

	# 2D: Standard spear/saber skill preview remains exact and pure
	var sp_sk: Dictionary = DataRegistry.get_skill("point_spear")
	lusu_u["mp"] = 30
	var fc_sp: Dictionary = bt._preview_skill(sp_sk, Vector2i(enemy_u["cell"]))
	_check(int(lusu_u["mp"]) == 30 and int(fc_sp.actor_mp_after) == 30 - int(sp_sk.mp_cost) and int(fc_sp.actor_mp_gain) == 0, "R60 P2#2 standard spear skill forecast preserves exact mp_cost deduction")

	bt.queue_free()
	await get_tree().process_frame

func _test_round61() -> void:
	var herb := preload("res://scripts/world/huaiyin_herb_market.gd")
	var audit := preload("res://scripts/world/huaiyin_ledger_audit.gd")
	var ledger := preload("res://scripts/systems/behavior_ledger.gd")
	var jlog := preload("res://scripts/systems/journey_log.gd")
	var enc := preload("res://scripts/systems/encyclopedia.gd")

	# 1. Fresh & simulated old save default empty without fabricating R61 state
	GameState.reset_new_game("沈清河", false)
	_check(not herb.is_active() and not audit.is_visible_in_journal() and jlog.entries().is_empty(),
		"R61 fresh save defaults empty for herb market, ledger audit, and journey log")
	var old_save := GameState.to_save_dict()
	old_save["world_flags"].erase("behavior_ledger")
	old_save["world_flags"].erase("huaiyin_herb_market")
	old_save["world_flags"].erase("huaiyin_ledger_audit")
	old_save["world_flags"]["reading"] = {"reads": "bad_legacy"}
	_check(GameState.from_save_dict(JSON.parse_string(JSON.stringify(old_save)))
		and ledger.all_entries().is_empty() and not herb.is_active() and not audit.is_visible_in_journal(),
		"R61 old save without new keys reads cleanly as empty")

	# 2. Herb market: reverse-order gather, damp rejection, no-money guard, free self-sort, honest delivery, anti-repeat, anti-omniscience
	var w0 := GameState.wisdom
	var b0 := GameState.benevolence
	var c0 := GameState.courage
	herb.choose("herb_pick_damp_herb_spot_well")
	herb.choose("herb_pick_clean_herb_spot_south")
	herb.choose("herb_pick_clean_herb_spot_east")
	_check(herb.is_active() and herb.counts().clean == 2 and herb.counts().damp == 1 and jlog.entries().has("herb_weigh"),
		"R61 reverse-order herb picking populates bundle and non-spoiler journal entry")
	var reverse_journal := str(jlog.entries().herb_weigh)
	_check("罗婆婆" not in reverse_journal and "陶青" not in reverse_journal and "36 两" not in reverse_journal,
		"R63 reverse harvest cannot reveal an unmet buyer, helper or price")
	var rej_lines: Array = herb.choose("herb_weigh_try")
	_check(not rej_lines.is_empty() and herb.status() == "" and bool(GameState.world_flags["huaiyin_herb_market"]["rejected"])
		and "暂缓重拣" in String(jlog.entries().herb_weigh.target),
		"R61 damp herbs rejected with understandable feedback and retry state")
	GameState.gold = 2
	herb.choose("herb_sort_pay")
	_check(GameState.gold == 2 and herb.counts().damp == 1, "R61 herb_sort_pay refuses and deducts 0 when silver < 4")
	var bad_sort: Array = herb.choose("herb_sort_self_bad")
	_check(not bad_sort.is_empty() and herb.counts().damp == 1, "R61 wrong self-drying answer retries without soft-lock")
	herb.choose("herb_sort_self_ok")
	_check(GameState.gold == 2 and herb.counts().clean == 3 and herb.counts().damp == 0,
		"R61 0-silver safe self-drying turns damp herbs clean without dead end")
	var herbs_before := GameState.get_item_count("cloud_valley_herbs")
	herb.choose("herb_deliver_honest")
	_check(herb.status() == "honest" and GameState.gold == 38
		and GameState.get_item_count("cloud_valley_herbs") == herbs_before + 1
		and GameState.wisdom == w0 and GameState.benevolence == b0 and GameState.courage == c0,
		"R61 honest 3-herb delivery pays 36 silver + cloud_valley_herbs with zero virtue inflation")
	herb.choose("herb_deliver_honest")
	_check(GameState.gold == 38 and GameState.get_item_count("cloud_valley_herbs") == herbs_before + 1,
		"R61 honest herb delivery cannot pay twice")
	_check(herb.seed_price() == 4 and herb.can_langu_brew()
		and ledger.npc_knows("weigher", "huaiyin.herb_weigh.honest")
		and ledger.npc_knows("seeds", "huaiyin.herb_weigh.honest")
		and ledger.npc_knows("herbalist", "huaiyin.herb_weigh.honest")
		and ledger.npc_knows("merchant_chen", "huaiyin.herb_weigh.honest")
		and not ledger.npc_knows("watch_east", "huaiyin.herb_weigh.honest")
		and not ledger.npc_knows("forge_master", "huaiyin.herb_weigh.honest")
		and not ledger.npc_knows("brewer", "huaiyin.herb_weigh.honest"),
		"R61 honest herb delivery propagates only to market/shop NPCs (anti-omniscience)")
	GameState.gold = 10
	herb.choose("herb_langu_brew")
	_check(GameState.gold == 10 and herb.can_langu_brew(), "R61 Langu brew refuses and deducts 0 when silver < 15")
	GameState.gold = 20
	herb.choose("herb_langu_brew")
	_check(GameState.gold == 5 and not herb.can_langu_brew()
		and GameState.get_item_count("cloud_valley_herbs") == herbs_before + 2,
		"R61 Langu 15-silver brew succeeds once and prevents repeat")

	# 2b. Herb market mixed-bag (2 clean + 1 damp): allow clean-only 24-silver delivery without dead end
	GameState.reset_new_game("沈清河", false)
	herb.choose("herb_pick_damp_herb_spot_well")
	herb.choose("herb_pick_clean_herb_spot_south")
	herb.choose("herb_pick_clean_herb_spot_east")
	var w_lines: Array = herb.talk_weigher()
	var w_cids: Array[String] = []
	for ch in w_lines[0].choices:
		w_cids.append(String(ch.get("id", "")))
	_check("herb_deliver_clean_only" in w_cids and "herb_weigh_try" in w_cids,
		"R61 mixed 2-clean + 1-damp sack offers both clean-only delivery and weigh_try")
	var g_mix := GameState.gold
	var h_mix := GameState.get_item_count("cloud_valley_herbs")
	herb.choose("herb_deliver_clean_only")
	_check(herb.status() == "honest" and GameState.gold == g_mix + 24
		and GameState.get_item_count("cloud_valley_herbs") == h_mix
		and int(GameState.world_flags["huaiyin_herb_market"]["delivered_clean"]) == 2
		and herb.seed_price() == 4 and herb.can_langu_brew(),
		"R61 clean-only delivery pays exact 24 silver without full-bundle bonus and unlocks market reputation")
	herb.choose("herb_deliver_clean_only")
	_check(GameState.gold == g_mix + 24, "R61 clean-only delivery cannot repeat")

	# 3. Herb market negative cheat & atonement without erasing negative ledger record
	GameState.reset_new_game("沈清河", false)
	herb.choose("herb_pick_damp_herb_spot_well")
	herb.choose("herb_pick_damp_herb_spot_south")
	herb.choose("herb_weigh_try")
	var g_pre := GameState.gold
	herb.choose("herb_cheat")
	_check(herb.status() == "cheated" and GameState.gold == g_pre + 18
		and ledger.has_event("huaiyin.herb_weigh.cheated") and ledger.has_negative("herb_weigh")
		and not herb.can_langu_brew() and herb.seed_price() == 6
		and jlog.entries().herb_weigh.state == "failed",
		"R61 cheated herbs pay 18, log negative ledger + failed journal, block brew & seed discount")
	GameState.gold = 10
	herb.choose("herb_atone")
	_check(GameState.gold == 10 and herb.status() == "cheated", "R61 atonement refuses and deducts 0 when silver < 18")
	GameState.gold = 30
	herb.choose("herb_atone")
	_check(GameState.gold == 12 and herb.status() == "atoned"
		and ledger.has_event("huaiyin.herb_weigh.atoned") and ledger.has_event("huaiyin.herb_weigh.cheated")
		and not herb.can_langu_brew(),
		"R61 atonement deducts 18 and records mixed entry while preserving original cheated record")

	# 4. Ledger audit: zero-clue & partial-clue refusal, no-spoiler choices, reverse-order testimony, wrong-guess retry, 4-city quotes, anti-repeat, anti-omniscience
	GameState.reset_new_game("沈清河", false)
	var g_aud0 := GameState.gold
	audit.choose("audit_open")
	var s1_lines: Array = audit.choose("audit_review")
	var s1_spoiler := false
	for ch in s1_lines[0].choices:
		if String(ch.get("id", "")) == "audit_step1_boat" and ("未装船" in String(ch.get("label", "")) or String(ch.get("style", "")) == "jade"):
			s1_spoiler = true
	_check(not s1_spoiler, "R61 ledger audit step 1 hides uncollected answer and removes jade answer highlight")
	audit.choose("audit_step1_boat")
	_check(int(GameState.world_flags["huaiyin_ledger_audit"].get("step", 0)) == 0 and audit.status() == ""
		and GameState.gold == g_aud0 and Dictionary(GameState.world_flags.get("quotes", {})).is_empty(),
		"R61 zero-clue guess cannot advance step 1 or claim audit reward")
	audit.choose("audit_ask_porter")
	audit.choose("audit_step1_boat")
	_check(int(GameState.world_flags["huaiyin_ledger_audit"].get("step", 0)) == 1 and audit.status() == "",
		"R61 porter testimony unlocks step 1 strike cleanly")
	audit.choose("audit_step2_axle")
	_check(audit.status() == "" and GameState.gold == g_aud0 and Dictionary(GameState.world_flags.get("quotes", {})).is_empty(),
		"R61 partial clue (porter only) cannot claim step 2 reward without axle and mill")
	audit.choose("audit_ask_axle")
	audit.choose("audit_step2_axle")
	_check(audit.status() == "" and GameState.gold == g_aud0 and Dictionary(GameState.world_flags.get("quotes", {})).is_empty(),
		"R61 partial clues (porter + axle, missing mill) cannot claim verified reward")

	# Reverse-order start still works cleanly once all 3 testimonies are collected
	GameState.reset_new_game("沈清河", false)
	audit.choose("audit_ask_porter")
	_check(audit.has_clue("porter") and not audit.is_visible_in_journal() and Dictionary(GameState.world_flags.get("quotes", {})).is_empty(),
		"R61 reverse-order porter testimony saved silently without premature journal spoiler or quote leak")
	audit.choose("audit_open")
	_check(audit.is_visible_in_journal() and audit.clue_count() == 1 and jlog.entries().ledger_audit.state == "current",
		"R61 opening ledger audit recognizes prior testimony cleanly")
	_check("停渡" in audit.journal().target and "四两" not in audit.journal().target and "四城" not in audit.journal().reward,
		"R63 audit shows only testimony heard and no future payout details")
	audit.choose("audit_step1_pins")
	_check(int(GameState.world_flags["huaiyin_ledger_audit"]["mistakes"]) == 1 and audit.status() == "",
		"R61 wrong audit guess increments mistakes and permits retry without failing")
	audit.choose("audit_ask_mill")
	audit.choose("audit_ask_axle")
	var g_aud := GameState.gold
	audit.choose("audit_step1_boat")
	audit.choose("audit_step2_axle")
	var q_all: Dictionary = GameState.world_flags.get("quotes", {})
	var has_four_cities := q_all.has("槐荫 · 汝南茯苓药材　买入") and q_all.has("柴桑 · 柴桑江干银鱼　买入") \
		and q_all.has("许昌 · 许昌精刻兵书　买入") and q_all.has("南阳 · 南阳毛尖新茶　买入") \
		and q_all.has("许昌 · 南阳毛尖新茶　卖出") and q_all.has("南阳 · 许昌精刻兵书　卖出")
	_check(audit.status() == "verified" and GameState.gold == g_aud + 20
		and q_all.size() == 8 and has_four_cities
		and ledger.npc_knows("writer", "huaiyin.ledger_audit.verified")
		and ledger.npc_knows("porter", "huaiyin.ledger_audit.verified")
		and ledger.npc_knows("mill", "huaiyin.ledger_audit.verified")
		and ledger.npc_knows("axle", "huaiyin.ledger_audit.verified")
		and not ledger.npc_knows("liu_erniang", "huaiyin.ledger_audit.verified")
		and not ledger.npc_knows("potter", "huaiyin.ledger_audit.verified")
		and not ledger.npc_knows("basket", "huaiyin.ledger_audit.verified")
		and not ledger.npc_knows("weigher", "huaiyin.ledger_audit.verified")
		and not ledger.npc_knows("herbalist", "huaiyin.ledger_audit.verified")
		and not ledger.npc_knows("watch_east", "huaiyin.ledger_audit.verified"),
		"R61 accurate ledger audit pays 20, logs complete 4-city (8) quotes, propagates strictly to freight circle")
	var w_post_choices: Array = [{"id": "price", "label": "问笔墨钱"}, {"id": "neighbor_leave", "label": "告辞"}]
	audit.append_writer_choices(w_post_choices)
	_check(String(w_post_choices[-1].get("id", "")) == "neighbor_leave" and String(w_post_choices[-2].get("id", "")) == "audit_revisit",
		"R61 verified audit revisit option is inserted before neighbor_leave")
	audit.choose("audit_step2_axle")
	_check(GameState.gold == g_aud + 20, "R61 ledger audit payout cannot repeat")

	# 5. Ledger audit negative sloppy path & 6-silver mending
	GameState.reset_new_game("沈清河", false)
	audit.choose("audit_open")
	var g_slop := GameState.gold
	audit.choose("audit_sloppy")
	_check(audit.status() == "sloppy" and GameState.gold == g_slop
		and ledger.has_event("huaiyin.ledger_audit.sloppy") and ledger.has_negative("ledger_audit")
		and jlog.entries().ledger_audit.state == "failed"
		and "六两" in audit.porter_feedback() and "不敢再托" in audit.mill_feedback(),
		"R61 sloppy audit pays 0, logs negative ledger + failed journal + porter/mill fallout")
	GameState.gold = 3
	audit.choose("audit_mend")
	_check(GameState.gold == 3 and audit.status() == "sloppy", "R61 audit_mend refuses and deducts 0 when silver < 6")
	GameState.gold = 10
	audit.choose("audit_mend")
	_check(GameState.gold == 4 and audit.status() == "mended"
		and ledger.has_event("huaiyin.ledger_audit.mended") and ledger.has_event("huaiyin.ledger_audit.sloppy"),
		"R61 audit_mend deducts 6 and records mixed entry while preserving original sloppy record")

	# 6. Encyclopedia 8-volume audit, base guides, anti-spoiler, Zhou Wen vs Chen Huolang isolation & CodexPanel robustness
	GameState.reset_new_game("沈清河", false)
	enc.library.clear()
	var cat: Dictionary = enc.load_catalog()
	_check(Array(cat.volumes).size() == 8 and Dictionary(cat.entries).size() == 169,
		"R61 encyclopedia keeps authoritative 8 volumes and 169 verified entries without bloat")
	var title_known: Dictionary = enc.known(false)
	var counts := [0,0,0,0,0,0,0,0]
	var links_ok := true
	for id in cat.entries:
		var page: Dictionary = cat.entries[id]
		counts[int(page.volume)] += 1
		var targets := {}
		for target in page.links:
			links_ok = links_ok and target != id and cat.entries.has(target) and not targets.has(target)
			targets[target] = true
		if id.begins_with("person."):
			links_ok = links_ok and page.discovery == id and page.volume == 1
	_check(counts == [12,51,16,4,10,3,41,32] and title_known.size() == 22, "R63/R65 all 169 pages by volume and exactly 22 public guides")
	_check(links_ok and cat.keywords.keys().all(func(id): return cat.entries.has(id)), "R63 stable person discovery, keyword keys and unique cross-references")
	_check(enc.search(title_known, "换装").front() == "equip" and enc.search(title_known, "怎么战斗") == ["turn","target"], "R63 guide synonyms rank before incidental mentions")
	_check(enc.search(title_known, " 武学　jp ").has("jp") and enc.search(title_known,"百工").is_empty(), "R63 multi-term case and full-width spaces, no hidden occupations")
	_check(enc.search(title_known, "装备武器").is_empty() and enc.search(title_known, "陈寿").is_empty(), "R63 locked volume and historical source reveal no results")
	GameState.met("xu_chu")
	_check(enc.search(enc.known(true), "陈寿 卷18") == ["person.xu_chu"], "R63 visible source searchable only after meeting")
	GameState.reset_new_game("沈清河", false)
	var base_guides := ["move", "talk", "find", "map", "menu", "settings", "friends", "quests", "equip", "shortcuts", "pack", "trade", "turn", "target", "states", "rest", "flee", "result", "order", "study", "chart", "jp"]
	var all_base_ok := true
	for bk in base_guides:
		if not title_known.has(bk):
			all_base_ok = false
	_check(all_base_ok, "R61 all base operation/combat/martial guides always readable from fresh state")
	var leak_ok := true
	for hidden_id in ["person.xu_chu", "person.guojia", "person.xunyu", "person.guanyu", "person.zhaoyun", "person.ganning", "person.lusu", "person.lumeng", "person.bookseller_zhou", "person.merchant_chen"]:
		if title_known.has(hidden_id):
			leak_ok = false
	_check(leak_ok, "R61 unvisited heroes and merchants never leak into encyclopedia")
	var classify_ok := true
	for eid in cat.entries:
		var e: Dictionary = cat.entries[eid]
		if e.has("item"):
			var it := DataRegistry.get_item(String(e.item))
			var want_vol := 6 if String(it.get("slot", "")) in ["weapon", "armor", "accessory"] else 7
			if int(e.volume) != want_vol:
				classify_ok = false
		if eid in ["guandu", "chibi", "ford_memory"] and int(e.volume) != 3:
			classify_ok = false
		if eid in ["turn", "target", "states", "rest", "flee", "result", "order"] and int(e.volume) != 4:
			classify_ok = false
	_check(classify_ok, "R61 weapons/armor/accessories, combat rules, history, and items stay strictly in their volumes")

	# Strict Zhou Wen vs Chen Huolang isolation + cold save/load round-trip
	GameState.reset_new_game("沈清河", false)
	GameState.met("bookseller_zhou")
	var k_zhou: Dictionary = enc.known(true)
	_check(k_zhou.has("person.bookseller_zhou") and not k_zhou.has("person.merchant_chen")
		and not String(k_zhou["person.bookseller_zhou"].get("portrait", "")).ends_with("merchant_chen.webp"),
		"R61 meeting Zhou Wen unlocks only bookseller_zhou and never borrows Chen identity/portrait")
	_check(enc.search(k_zhou,"书商 掌柜") == ["person.bookseller_zhou"] and enc.search(k_zhou,"药铺 掌柜").is_empty(), "R63 isolated bookseller by profession")
	var zhou_snap: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_save_dict()))
	GameState.reset_new_game("临时", false)
	GameState.met("merchant_chen")
	var k_chen: Dictionary = enc.known(true)
	_check(enc.search(k_chen,"百工 药店") == ["person.merchant_chen"] and enc.search(k_chen,"书商").is_empty(), "R63 isolated merchant by profession")
	_check(k_chen.has("person.merchant_chen") and not k_chen.has("person.bookseller_zhou"),
		"R61 meeting Chen Huolang unlocks only merchant_chen and never leaks bookseller_zhou")
	GameState.from_save_dict(zhou_snap)
	var k_zhou_reload: Dictionary = enc.known(true)
	_check(k_zhou_reload.has("person.bookseller_zhou") and not k_zhou_reload.has("person.merchant_chen"),
		"R61 save/load preserves strict Zhou Wen vs Chen Huolang isolation")

	# CodexPanel defensive old-save reading normalization + cross-link back-stack
	GameState.world_flags["reading"] = {"reads": "malformed"}
	GameState.discover("place.xuchang_bookshop_interior")
	var codex := preload("res://scripts/ui/codex_panel.gd").new()
	get_tree().root.add_child(codex)
	codex.build("lin_qingyun", "person.bookseller_zhou")
	await get_tree().process_frame
	_check(codex.current == "person.bookseller_zhou" and typeof(codex.history.reads) == TYPE_DICTIONARY
		and typeof(codex.history.recent) == TYPE_ARRAY and typeof(codex.history.stars) == TYPE_ARRAY,
		"R61 CodexPanel normalizes malformed legacy reading dict cleanly")
	codex._follow_link(2, "place.xuchang_bookshop_interior")
	_check(codex.current == "place.xuchang_bookshop_interior" and not codex._back_btn.disabled,
		"R61 CodexPanel cross-volume link navigates and enables back button")
	codex._go_back()
	_check(codex.current == "person.bookseller_zhou" and codex._back_btn.disabled,
		"R61 CodexPanel back button returns cleanly to previous cross-linked article")
	codex.queue_free()
	await get_tree().process_frame

func _test_round63() -> void:
	var cargo := preload("res://scripts/world/huaiyin_cargo.gd")
	var audit := preload("res://scripts/world/huaiyin_ledger_audit.gd")
	var ledger := preload("res://scripts/systems/behavior_ledger.gd")
	var enc := preload("res://scripts/systems/encyclopedia.gd")

	# 1. Old/fresh save defaults empty and pre-stage-4 blocks cargo mutations
	GameState.reset_new_game("沈清河", false)
	_check(not cargo.finished() and cargo.trusted() and cargo.journal().is_empty(),
		"R63 fresh save defaults clean for cargo state, trust and journal")
	for stg in [0, 1, 2, 3]:
		GameState.quest_stage = stg
		var lid_pre: Array = cargo.inspect(false)
		var coil_pre: Array = cargo.inspect(true)
		_check(not lid_pre[0].has("choices") and not coil_pre[0].has("choices")
			and cargo.choose("cargo_pull").is_empty() and cargo.choose("cargo_brace").is_empty()
			and cargo.choose("cargo_air").is_empty() and cargo.choose("cargo_ship").is_empty()
			and cargo.choose("cargo_buy").is_empty() and ledger.all_entries().is_empty(),
			"R63 stage %d blocks cargo work and writes zero ledger entries" % stg)

	# 2. Lesson with A Yu: rope-only witness, zero spread, no premature journal entry
	GameState.quest_stage = 4
	GameState.met("rope")
	_check(not cargo.choose("cargo_lesson").is_empty() and ledger.has_event(cargo.LESSON)
		and ledger.get_event(cargo.LESSON).witnesses == ["rope"]
		and ledger.get_event(cargo.LESSON).spread.is_empty()
		and not ledger.npc_knows("porter", cargo.LESSON) and not ledger.npc_knows("ferryman", cargo.LESSON)
		and cargo.journal().is_empty(),
		"R63 rope lesson records rope-only witness without creating premature cargo journal entry")

	# 3. Jam -> Lesson recovery via cargo_palm, then AIR branch + sloppy-before-AIR trust gate + mend restore + low-gold / sold-out guards
	GameState.reset_new_game("沈清河", false)
	GameState.quest_stage = 4
	cargo.choose("cargo_pull")
	_check(ledger.has_event(cargo.JAM) and ledger.has_negative("cargo") and not cargo.finished(),
		"R63 hard pull records negative JAM without locking quest")
	GameState.met("rope")
	cargo.choose("cargo_lesson")
	cargo.choose("cargo_palm")
	_check(ledger.has_event(cargo.BRACE) and "阿榆" in ledger.get_event(cargo.BRACE).summary,
		"R63 learning rope lesson after JAM allows cargo_palm recovery")
	audit.choose("audit_open")
	audit.choose("audit_sloppy")
	_check(not cargo.trusted() and "旧账" in String(cargo.inspect(true)[0].text),
		"R63 sloppy ledger before AIR warns player and suspends porter trust")
	cargo.choose("cargo_air")
	_check(cargo.finished() and ledger.has_event(cargo.AIR) and not ledger.has_event(cargo.SHIP)
		and cargo.choose("cargo_ship").is_empty() and cargo.choose("cargo_offer").is_empty()
		and cargo.choose("cargo_buy").is_empty()
		and ledger.get_event(cargo.AIR).witnesses == ["porter", "ferryman"]
		and ledger.get_event(cargo.AIR).spread.is_empty()
		and not ledger.npc_knows("rope", cargo.AIR) and not ledger.npc_knows("watch_east", cargo.AIR)
		and not ledger.npc_knows("xu_chu", cargo.AIR),
		"R63 AIR enforces mutual exclusion, blocks buy while sloppy, and restricts witnesses to porter/ferryman")
	GameState.met("porter")
	var p_untrusted: String = enc.known(true)["person.porter"].body
	_check("等旧账补清" in p_untrusted, "R63 porter biography notes trust gate when sloppy ledger active")
	GameState.gold = 20
	audit.choose("audit_mend")
	_check(cargo.trusted() and GameState.gold == 14, "R63 mending sloppy ledger restores porter trust for 6 silver")
	var p_trusted: String = enc.known(true)["person.porter"].body
	_check("可按药铺存货拆卖" in p_trusted and "旧账清楚时" not in p_trusted, "R63 porter biography uses non-spoiler phrasing once trusted")
	var low_buy: Array = cargo.choose("cargo_buy")
	_check(not low_buy.is_empty() and "银两不足" in String(low_buy[0].text)
		and GameState.gold == 14 and TradeSystem.get_city_stock(GameState, "huaiyin") == 3
		and GameState.get_item_count("trade_runan_herbs") == 0,
		"R63 cargo_buy refuses when silver < 42 without deducting silver or stock")
	GameState.gold = 200
	for expect_stock in [2, 1, 0]:
		cargo.choose("cargo_buy")
		_check(TradeSystem.get_city_stock(GameState, "huaiyin") == expect_stock,
			"R63 cargo_buy shares exact Huaiyin TradeSystem stock -> %d" % expect_stock)
	var soldout_buy: Array = cargo.choose("cargo_buy")
	_check("售罄" in String(soldout_buy[0].text) and GameState.gold == 200 - 126
		and GameState.get_item_count("trade_runan_herbs") == 3,
		"R63 cargo_buy at 0 stock refuses cleanly without charging")
	var air_snap: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_save_dict()))
	GameState.reset_new_game("临时", false)
	_check(GameState.from_save_dict(air_snap) and ledger.has_event(cargo.AIR)
		and not ledger.has_event(cargo.SHIP) and cargo.trusted()
		and GameState.get_item_count("trade_runan_herbs") == 3
		and TradeSystem.get_city_stock(GameState, "huaiyin") == 0,
		"R63 cold save/load preserves AIR state, trust, inventory and shared stock")

	# 4. SHIP branch: mutual exclusion, real TradeSystem sell prices & illegal-good rejection
	GameState.reset_new_game("沈清河", false)
	GameState.quest_stage = 4
	cargo.choose("cargo_brace")
	cargo.choose("cargo_ship")
	_check(cargo.finished() and ledger.has_event(cargo.SHIP) and not ledger.has_event(cargo.AIR)
		and cargo.choose("cargo_air").is_empty() and cargo.choose("cargo_buy").is_empty()
		and not ledger.npc_knows("rope", cargo.SHIP) and not ledger.npc_knows("watch_east", cargo.SHIP),
		"R63 SHIP enforces mutual exclusion and restricts witnesses to porter/ferryman")
	var g_ship0 := GameState.gold
	var bad_sell: Array = cargo.choose("cargo_sell_jinchuang_balm")
	_check(not bad_sell.is_empty() and "非可交易商货" in String(bad_sell[0].text)
		and GameState.gold == g_ship0 and GameState.get_item_count("jinchuang_balm") == 2,
		"R63 cargo_sell rejects non-trade goods via TradeSystem without mutating bag or gold")
	GameState.add_item("trade_runan_herbs", 1)
	GameState.add_item("trade_chaisang_saltfish", 1)
	cargo.choose("cargo_sell_trade_runan_herbs")
	_check(GameState.gold == g_ship0 + 30 and GameState.get_item_count("trade_runan_herbs") == 0,
		"R63 ferryman buys local herbs at exact anti-arbitrage local price 30")
	var fish_price := TradeSystem.get_sell_price(GameState, "huaiyin", "trade_chaisang_saltfish")
	cargo.choose("cargo_sell_trade_chaisang_saltfish")
	_check(GameState.gold == g_ship0 + 30 + fish_price and GameState.get_item_count("trade_chaisang_saltfish") == 0,
		"R63 ferryman buys imported saltfish at exact Huaiyin TradeSystem sell price (%d)" % fish_price)

	# 5. Encyclopedia search whitespace/full-width-space guard, CodexPanel focus & full-width-space behavior, and audit/badge anti-spoiler
	GameState.reset_new_game("沈清河", false)
	var k_base: Dictionary = enc.known(false)
	_check(enc.search(k_base, "").is_empty() and enc.search(k_base, "   ").is_empty()
		and enc.search(k_base, "　").is_empty() and enc.search(k_base, "　 \t ").is_empty(),
		"R63 encyclopedia search returns empty for blank or full-width-space queries")
	var w_open: Array = [{"id": "neighbor_leave", "label": "告辞"}]
	audit.append_writer_choices(w_open)
	_check("20 两" not in String(w_open[0].label) and "商情" not in String(w_open[0].label),
		"R63 audit_open choice label hides future payout and quote spoilers")
	var sloppy_reply: Array = audit.choose("audit_sloppy")
	_check("晾在东路" not in String(sloppy_reply[0].text) and "停渡" in String(sloppy_reply[0].text),
		"R63 audit_sloppy text stays consistent with post-rescue shipping state")
	var codex63 := preload("res://scripts/ui/codex_panel.gd").new()
	get_tree().root.add_child(codex63)
	codex63.build("lin_qingyun", "move")
	await get_tree().process_frame
	var vol0_count := codex63.results.size()
	codex63.search.grab_focus()
	codex63.search.text = "　"
	codex63._list()
	_check(codex63.results.size() == vol0_count and codex63.volume == 0,
		"R63 CodexPanel treats full-width space as empty query instead of dumping all volumes")
	codex63._volume(0, "talk")
	_check(not codex63.search.has_focus(),
		"R63 CodexPanel releases search focus after switching volume so arrow/page keys resume")
	codex63.queue_free()
	var herb63 := preload("res://scripts/world/huaiyin_herb_market.gd")
	var hs := preload("res://scripts/world/huaiyin_scene.gd").new()
	herb63.choose("herb_pick_damp_herb_spot_well")
	herb63.choose("herb_pick_clean_herb_spot_south")
	herb63.choose("herb_pick_clean_herb_spot_east")
	_check(hs.npc_quest_badge("weigher") == "" and hs.npc_quest_badge("apprentice") == "",
		"R63 reverse-order herb pick hides weigher/apprentice side badges until herb market is known")
	GameState.world_flags["huaiyin_herb_market"]["known"] = true
	_check(hs.npc_quest_badge("weigher") == "side" and hs.npc_quest_badge("apprentice") == "side",
		"R63 known herb market restores weigher/apprentice side badges cleanly")
	hs.free()
	await get_tree().process_frame

func _test_round64() -> void:
	# 1. Support resolution & bounds parity
	var actor := {"uid":"r64_u", "name":"甲", "team":"ally", "alive":true, "spd":100, "next_time":10.0,
		"hp":97, "max_hp":100, "mp":80, "max_mp":80, "slow_turns":0, "atk_debuff":0}
	var copy_u := actor.duplicate(true)
	var heal_sk := DataRegistry.get_skill("huichun_heal")
	var heal_res := TimelineEngine.resolve_support(copy_u, heal_sk)
	_check(heal_res.hp == 3 and copy_u.hp == 100 and actor.hp == 97 and TimelineEngine.resolve_support(copy_u, heal_sk).hp == 0,
		"R64 resolve_support caps healing to headroom and returns 0 at cap")
	copy_u = actor.duplicate(true)
	var pull_sk := DataRegistry.get_skill("binggui_shensu")
	var pull_res := TimelineEngine.resolve_support(copy_u, pull_sk)
	var pull_delay := TimelineEngine.skill_delay(pull_sk)
	var pull_prev := TimelineEngine.preview_after_action([copy_u], "r64_u", 2, pull_delay)
	TimelineEngine.advance_clock(copy_u, 2, pull_delay)
	_check(is_equal_approx(pull_res.pull, 10.0) and is_equal_approx(copy_u.next_time, pull_prev.queue[0].time)
		and is_equal_approx(copy_u.next_time - actor.next_time, float(pull_prev.delta_time) - 10.0),
		"R64 self-pull clamps at 0 and aligns net clock with preview")
	copy_u = actor.duplicate(true)
	var cl_sk := DataRegistry.get_skill("qingyi_cleanse")
	copy_u.mp -= int(cl_sk.mp_cost)
	copy_u.slow_turns = 2
	copy_u.atk_debuff = 6
	copy_u.def_buff = 9
	var cl_res := TimelineEngine.resolve_support(copy_u, cl_sk)
	_check(cl_res.hp == 3 and cl_res.mp == 14 and copy_u.mp == 78 and cl_res.cleared_slow and cl_res.cleared_weak
		and cl_res.defense == 9 and copy_u.def_buff_turns == 2,
		"R64 cleanse_ward pays MP before self-recovery and preserves stronger def_buff")
	copy_u = actor.duplicate(true)
	copy_u.slow_turns = 2
	copy_u.next_time = 100.0
	var copy_u2 := copy_u.duplicate(true)
	var wz_res := TimelineEngine.resolve_support(copy_u, DataRegistry.get_skill("wangzuo_ce"))
	var jd_res := TimelineEngine.resolve_support(copy_u2, DataRegistry.get_skill("juding_qiankun"))
	_check(is_equal_approx(wz_res.pull, 32.0 / 0.78) and is_equal_approx(jd_res.pull, 26.0),
		"R64 wangzuo_ce pulls before cleanse while juding_qiankun cleanses before pull")

	# 2. Live BattleScene: pure heal refusal, capped heal preview/settlement, ally_aoe net MP, learnable example guard
	GameState.reset_new_game("沈清河", false)
	GameState.recruit_hero("xu_chu")
	GameState.recruit_hero("guojia")
	GameState.recruit_hero("xunyu")
	GameState.learn_skill_with_jp("xu_chu", "huichun_heal")
	GameState.toggle_equip_skill("xu_chu", "huichun_heal")
	var bt_scn: PackedScene = load("res://scenes/gudu_battle.tscn")
	var bt = bt_scn.instantiate()
	bt.battle_mode = "skirmish"
	bt.return_scene = "huaiyin_town"
	bt.return_pos = Vector2.ZERO
	get_tree().root.add_child(bt)
	await get_tree().process_frame
	await get_tree().process_frame
	if bt._dialogue.is_open():
		bt._dialogue._close()
		await get_tree().process_frame
	var xu_u: Dictionary = {}
	var lin_u: Dictionary = {}
	var gj_u: Dictionary = {}
	var xy_u: Dictionary = {}
	for u in bt.units:
		match String(u.get("uid", "")):
			"xu_chu": xu_u = u
			"lin_qingyun": lin_u = u
			"guojia": gj_u = u
			"xunyu": xy_u = u
		if String(u.get("team", "")) == "enemy":
			u.next_time = maxf(float(u.next_time), 20.0)
	xu_u.cell = Vector2i(2, 2)
	lin_u.cell = Vector2i(3, 2)
	gj_u.cell = Vector2i(2, 3)
	xy_u.cell = Vector2i(3, 3)
	xu_u.next_time = 0.0
	lin_u.next_time = 1.0
	gj_u.next_time = 12.0
	xy_u.next_time = 14.0
	bt.current_unit = xu_u
	bt.battle_phase = "player_input"
	bt.input_mode = "target_select"
	bt.selected_skill_id = "huichun_heal"
	bt.moved_steps_this_turn = 0
	lin_u.hp = lin_u.max_hp
	xu_u.hp = xu_u.max_hp
	var xu_mp0 := int(xu_u.mp)
	var xu_t0 := float(xu_u.next_time)
	var full_prev: Dictionary = bt._preview_skill(heal_sk, lin_u.cell)
	bt._execute_player_action("huichun_heal", lin_u.cell)
	_check(not bt._can_target(lin_u.cell) and bool(full_prev.get("blocked", false))
		and int(xu_u.mp) == xu_mp0 and is_equal_approx(float(xu_u.next_time), xu_t0) and bt.battle_phase == "player_input",
		"R64 full-HP ally excluded from huichun_heal targets and execution spends 0 MP/turn")
	lin_u.hp = int(lin_u.max_hp) - 3
	var w_prev: Dictionary = bt._preview_skill(heal_sk, lin_u.cell)
	var expected_heal_dt := TimelineEngine.compute_time_delta(xu_u, 0, TimelineEngine.skill_delay(heal_sk))
	_check(bt._can_target(lin_u.cell) and not bool(w_prev.get("blocked", false))
		and int(w_prev.assists[lin_u.uid].hp) == 3
		and int(w_prev.actor_mp_before) == xu_mp0 and int(w_prev.actor_mp_after) == xu_mp0 - 14
		and float(w_prev.delta_time) > 0.0 and is_equal_approx(float(w_prev.net_time), expected_heal_dt)
		and "气血已满" not in bt._preview_lbl.text and "预估【回春散】" in bt._preview_lbl.text
		and int(lin_u.hp) == int(lin_u.max_hp) - 3 and int(xu_u.mp) == xu_mp0
		and is_equal_approx(float(xu_u.next_time), xu_t0),
		"R64 near-full wounded ally (missing 3 HP) preview stays unblocked with +3 HP, net -14 MP, non-zero net_time and pure board")
	# Real mouse hover & click on near-full wounded ally in target_select must match preview & settle cleanly
	bt.unit_nodes[String(xu_u.uid)].position = bt.cell_to_screen(xu_u.cell)
	bt.unit_nodes[String(lin_u.uid)].position = bt.cell_to_screen(lin_u.cell)
	var click_pt: Vector2 = bt.cell_to_screen(lin_u.cell) + Vector2(34, 0)
	var mm := InputEventMouseMotion.new()
	mm.position = click_pt
	mm.global_position = click_pt
	mm.relative = Vector2(2, 1)
	bt._unhandled_input(mm)
	_check(bt.hovered_cell == lin_u.cell and "气血已满" not in bt._preview_lbl.text
		and "血+3" in bt._mode_hint_lbl.text and ("内力 %d→%d" % [xu_mp0, xu_mp0 - 14]) in bt._mode_hint_lbl.text
		and int(lin_u.hp) == int(lin_u.max_hp) - 3 and int(xu_u.mp) == xu_mp0
		and is_equal_approx(float(xu_u.next_time), xu_t0),
		"R64 mouse hover on near-full wounded ally shows +3 heal & net MP without mutating live board")
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	mb.position = click_pt
	mb.global_position = click_pt
	bt._unhandled_input(mb)
	for _wait_f in 20:
		if bt.battle_phase != "animating":
			break
		await get_tree().create_timer(0.05).timeout
	_check(int(lin_u.hp) == int(lin_u.max_hp) and int(xu_u.mp) == xu_mp0 - 14
		and is_equal_approx(float(xu_u.next_time), xu_t0 + float(w_prev.net_time))
		and bt._history.size() >= 2 and "血+3" in String(bt._history[-2])
		and String(bt.current_unit.get("uid", "")) == String(w_prev.queue[0].uid),
		"R64 mouse click on near-full wounded ally settles +3 HP, -14 MP, exact net_time, log and predicted next actor")
	bt.battle_phase = "player_input"
	bt.input_mode = "target_select"
	bt.current_unit = gj_u
	bt.selected_skill_id = "binggui_shensu"
	gj_u.next_time = 10.0
	lin_u.hp = lin_u.max_hp
	var bg_prev: Dictionary = bt._preview_skill(pull_sk, gj_u.cell)
	_check(bt._can_target(lin_u.cell) and is_equal_approx(float(bg_prev.net_time), float(bg_prev.delta_time) - 10.0),
		"R64 non-pure support binggui_shensu stays legal on full HP and computes clamped net_time")
	bt.current_unit = xy_u
	bt.selected_skill_id = "qingyi_cleanse"
	xy_u.mp = int(xy_u.max_mp)
	xy_u.def_buff = 0
	xy_u.def_buff_turns = 0
	bt._update_target_prompt(xy_u.cell, xy_u)
	_check("含回补" in bt._mode_hint_lbl.text and ("%d→%d" % [int(xy_u.max_mp), int(xy_u.max_mp) - 2]) in bt._mode_hint_lbl.text
		and "护阵 6" in bt._mode_hint_lbl.text and "护阵+" not in bt._mode_hint_lbl.text and "（续）" not in bt._mode_hint_lbl.text,
		"R64 ally_aoe qingyi_cleanse prompt shows net MP with self-recovery and total state 护阵 6")
	xy_u.def_buff = 9
	xy_u.def_buff_turns = 1
	bt._update_target_prompt(xy_u.cell, xy_u)
	var strong_atk_u := lin_u.duplicate(true)
	strong_atk_u.atk_buff = 10
	strong_atk_u.atk_buff_turns = 1
	var strong_atk_res := TimelineEngine.resolve_support(strong_atk_u, DataRegistry.get_skill("wangzuo_ce"))
	var strong_atk_sum: String = bt._support_summary(strong_atk_res)
	_check("护阵 9（续）" in bt._mode_hint_lbl.text and "护阵+" not in bt._mode_hint_lbl.text
		and int(xy_u.def_buff) == 9 and int(xy_u.def_buff_turns) == 1
		and int(strong_atk_res.attack) == 10 and bool(strong_atk_res.attack_kept)
		and int(strong_atk_u.atk_buff) == 10 and int(strong_atk_u.atk_buff_turns) == 2
		and "攻势 10（续）" in strong_atk_sum and "攻势+" not in strong_atk_sum,
		"R64 stronger existing buff displays explicit total with refresh (护阵 9（续） / 攻势 10（续）) instead of misleading +N delta")
	bt.selected_skill_id = "juding_qiankun"
	bt._update_target_prompt(xy_u.cell, xy_u)
	_check("含回补" not in bt._mode_hint_lbl.text,
		"R64 ally_aoe juding_qiankun without mp_restore does not claim self-recovery")
	var lin_m: Dictionary = GameState.party["lin_qingyun"].duplicate(true)
	lin_m.jp = 100
	lin_m.level = 1
	lin_m.weapon = "qingfeng_blade"
	lin_m.learned_skills = ["chuanyun_sword", "chuanyun_sword_2", "qimen_slow", "yunbu_step", "jifeng_combo",
		"huichun_heal", "liejia_strike", "steady_breath", "strong_back", "passive_gangqi", "passive_jifeng", "passive_ironwall", "rooted", "read_forms"]
	var ex_str: String = bt._learnable_example(lin_m)
	_check("差 -" not in ex_str and "天枢" not in ex_str,
		"R64 _learnable_example never shows negative JP shortfall or leaks secret qualification (%s)" % ex_str)
	bt.queue_free()
	await get_tree().process_frame

	# 3. Banter 15/18 audit, truthful witnesses, cross-scene mediation & Uncle Zhou standby check
	PartyBanter._cached_data.clear()
	var bdata: Dictionary = PartyBanter.load_data()
	var all_b: Array = bdata.get("banters", [])
	var pres_cnt := 0
	for brow in all_b:
		if bool(brow.get("requires_presence", false)):
			pres_cnt += 1
	_check(all_b.size() == 33 and pres_cnt == 15, "R64 banter catalog maintains 33 entries with 15 field presence gates and 18 roster entries")
	GameState.reset_new_game("许褚", false)
	GameState.recruit_hero("xu_chu")
	GameState.toggle_squad_member("xu_chu")
	_check(PartyBanter.pick_next_banter(GameState, "huaiyin_town").is_empty(), "R64 benched Xu Chu cannot trigger road_xuchu_spirit")
	GameState.toggle_squad_member("xu_chu")
	_check(PartyBanter.pick_next_banter(GameState, "huaiyin_town").id == "road_xuchu_spirit", "R64 active Xu Chu triggers road_xuchu_spirit")
	for hid in ["guojia", "guanyu", "xunyu"]:
		GameState.recruit_hero(hid)
	var wei_id := "wei_trio_sima_yi_letter"
	_check(not GameState.is_in_battle_squad("xunyu")
		and PartyBanter.get_available_banters(GameState, "overworld_map").any(func(r): return r.id == wei_id),
		"R64 benched Xun Yu retains roster-level wei_trio_sima_yi_letter")
	_check(PartyBanter.resolve_mediation(GameState, "overworld_map", wei_id, "banter_med_wisdom").is_empty()
		and PartyBanter.resolve_mediation(GameState, "overworld_map", "", "banter_med_wisdom").is_empty(),
		"R64 mediation rejects unseen or empty banter IDs")
	PartyBanter.mark_banter_seen(GameState, wei_id)
	_check(PartyBanter.resolve_mediation(GameState, "overworld_map", wei_id, "banter_med_fake").is_empty()
		and PartyBanter.resolve_mediation(GameState, "nanyang_west_post", wei_id, "banter_med_wisdom").is_empty(),
		"R64 mediation rejects fabricated choice and wrong scene")
	GameState.wisdom = 98
	var med_msg := PartyBanter.resolve_mediation(GameState, "overworld_map", wei_id, "banter_med_wisdom")
	_check(med_msg == "同袍论道 · 智 +1" and GameState.wisdom == 99,
		"R64 mediation caps virtue gain at 99 and reports actual +1")
	var c_before := GameState.courage
	var med_dup := PartyBanter.resolve_mediation(GameState, "huaiyin_town", wei_id, "banter_med_courage")
	_check(med_dup == "旧话重提，彼此多懂了一分。" and GameState.courage == c_before,
		"R64 cross-scene re-mediation grants no second stat reward")

	# Witness fidelity: ford_rescue_pending, pair_xunyu_xuchu_register, trio_huaiyin_wine_oath
	GameState.quest_stage = 3
	GameState.world_flags["ford_peace"] = true
	GameState.world_flags["ford_xu_witness"] = false
	GameState.world_flags["ford_rescue_pending"] = true
	var b_wine: Dictionary = all_b.filter(func(r): return r.id == "trio_huaiyin_wine_oath")[0]
	var wine_lines := PartyBanter.build_banter_lines(GameState, b_wine)
	var wine_txt := String(wine_lines[0].text) + String(wine_lines[1].text)
	_check("并肩干架" not in wine_txt and "初见结伴" in wine_txt and "还得有人照应" in wine_txt,
		"R64 trio_huaiyin_wine_oath avoids false combat claim on peace/late Xu and reflects ford_rescue_pending")
	var b_reg: Dictionary = all_b.filter(func(r): return r.id == "pair_xunyu_xuchu_register")[0]
	var reg_peace_no := String(PartyBanter.build_banter_lines(GameState, b_reg)[1].text)
	GameState.world_flags["ford_xu_witness"] = true
	var reg_peace_yes := String(PartyBanter.build_banter_lines(GameState, b_reg)[1].text)
	GameState.world_flags["ford_east"] = "lift"
	var reg_lift := String(PartyBanter.build_banter_lines(GameState, b_reg)[1].text)
	_check("听说古渡那回" in reg_peace_no and "你在渡口也看见了" in reg_peace_yes and "托住车辕" in reg_lift,
		"R64 pair_xunyu_xuchu_register adapts strictly to real witnessed Gudu history")

	# 4. Same-name bag consumable popup, specific full-gauge & legacy save normalization
	GameState.reset_new_game("许褚", false)
	GameState.recruit_hero("xu_chu")
	GameState.party["lin_qingyun"]["hp"] = int(GameState.get_effective_stats("lin_qingyun").max_hp)
	GameState.party["lin_qingyun"]["mp"] = 10
	var balm_n := GameState.get_item_count("jinchuang_balm")
	var p_balm := GameState.consumable_preview("lin_qingyun", "jinchuang_balm")
	_check(not p_balm.ok and p_balm.full == "气血" and not GameState.use_consumable_on_hero("lin_qingyun", "jinchuang_balm").ok
		and GameState.get_item_count("jinchuang_balm") == balm_n,
		"R64 full-HP low-MP hero reports specific 气血已满 for balm and spends 0 items")
	GameState.party["lin_qingyun"]["hp"] = 50
	GameState.party["xu_chu"]["hp"] = 50
	GameState.party["lin_qingyun"]["mp"] = 20
	GameState.party["xu_chu"]["mp"] = 20
	var modal64 := GameMenuModal.new()
	get_tree().root.add_child(modal64)
	await get_tree().process_frame
	modal64.open_menu("skills")
	var bar_txt := _collect_control_texts(modal64)
	_check("许褚·领" in bar_txt and "许褚·出" in bar_txt,
		"R64 same-name protagonist and companion are disambiguated in character selector bar")
	modal64.switch_tab("items")
	modal64._goods_popup(Vector2(400, 300), "jinchuang_balm", "consumable", false)
	var pop_txt := _collect_control_texts(modal64._popup)
	_check("1 领队·许褚" in pop_txt and "2 出战·许褚" in pop_txt,
		"R64 bag consumable popup keeps both same-name heroes distinct with capped preview")
	modal64.close_menu()
	modal64.queue_free()
	await get_tree().process_frame

	# Legacy damaged save normalization & Uncle Zhou standby vs active presence
	for hid2 in ["guojia", "guanyu", "xunyu"]:
		GameState.recruit_hero(hid2)
	var dmg_save := GameState.to_save_dict()
	dmg_save["active_squad"] = ["xu_chu", "guojia", "guanyu", "xunyu"]
	dmg_save["party_order"] = ["xu_chu", "xu_chu", "ghost_hero", "guojia"]
	_check(GameState.from_save_dict(dmg_save) and GameState.active_squad.size() == 4
		and GameState.active_squad[0] == GameState.PROTAGONIST_ID and not GameState.is_in_battle_squad("xunyu")
		and GameState.party_order.count("xu_chu") == 1 and not GameState.party_order.has("ghost_hero")
		and GameState.party_order.has("xunyu") and GameState.party_order.has("lin_qingyun"),
		"R64 from_save_dict enforces leader-first 4-seat cap and cleans duplicate/missing/invalid party_order")
	var ht_scn: PackedScene = load("res://scenes/huaiyin_town.tscn")
	var ht = ht_scn.instantiate()
	GameState.quest_stage = 4
	GameState.world_flags["xunyu_route"] = "lawful_audit"
	GameState.active_squad = ["lin_qingyun", "xunyu", "guojia", "guanyu"]
	get_tree().root.add_child(ht)
	await get_tree().process_frame
	ht._talk_elder_zhou()
	var zhou_active := ""
	for zl in ht.dialogue._lines:
		zhou_active += String(zl.get("text", ""))
	_check("这位气度清雅" in zhou_active and "这位青衫摇扇" in zhou_active and "这位红面长须" in zhou_active,
		"R64 Uncle Zhou points out active Xun Yu, Guo Jia and Guan Yu in person")
	ht.dialogue._close()
	GameState.active_squad = ["lin_qingyun"]
	ht._talk_elder_zhou()
	var zhou_bench := ""
	for zl2 in ht.dialogue._lines:
		zhou_bench += String(zl2.get("text", ""))
	_check("这位" not in zhou_bench and "荀尚书" in zhou_bench and "郭奉孝" in zhou_bench and "关云长" in zhou_bench,
		"R64 Uncle Zhou avoids pointing at benched companions while preserving hearsay & roster recognition")
	ht.queue_free()
	await get_tree().process_frame

	# 5. Xuchang static art integration (Zhou Wen & Cui Steward) without touching Chen Huolang
	DirectionalSprite2D.clear_manifest_cache()
	var m64: Dictionary = DirectionalSprite2D.load_manifest()
	var chars64: Dictionary = m64.get("characters", {})
	for cid64 in ["bookseller_zhou", "cui_steward"]:
		var entry64: Dictionary = chars64.get(cid64, {})
		var ds64 := DirectionalSprite2D.new()
		ds64._ready()
		ds64.setup_character(cid64, "", 0.47)
		var aud64: Dictionary = ds64.get_direction_audit()
		ds64.free()
		_check(chars64.has(cid64) and not DirectionalSprite2D.CANDIDATE_SPRITE_ALIAS.has(cid64)
			and Array(entry64.get("native_idle_directions", [])) == ["SE", "SW"]
			and Array(entry64.get("missing_idle_directions", [])).size() == 6
			and Array(entry64.get("missing_walk_directions", [])) == ["all"]
			and Dictionary(entry64.get("walk", {})).is_empty()
			and int(aud64.native_idle_count) == 2 and not bool(aud64.flip_h) and not bool(aud64.has_any_walk_frames)
			and ResourceLoader.exists("res://assets/art_han25d/portraits/%s.webp" % cid64),
			"R64 %s independent SE/SW static art, honest gaps, zero alias and portrait verified" % cid64)
	var enc64 := preload("res://scripts/systems/encyclopedia.gd")
	GameState.reset_new_game("沈清河", false)
	GameState.discover("person.bookseller_zhou")
	GameState.discover("person.merchant_chen")
	var k64: Dictionary = enc64.known(true)
	_check(k64["person.bookseller_zhou"].portrait == "res://assets/art_han25d/portraits/bookseller_zhou.webp"
		and k64["person.merchant_chen"].portrait == "res://assets/art_han25d/portraits/merchant_chen.webp",
		"R64 Encyclopedia maps Zhou Wen and Chen Huolang to their separate portraits")
	var xc_dlg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/city_xuchang.json"))
	var ny_dlg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/city_nanyang.json"))
	var hy_dlg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/city_huaiyin.json"))
	var zhou_ok := 0
	var zhou_old := 0
	var ny_inn_chen := 0
	var hy_chen := 0
	for dlg_dict in [xc_dlg, ny_dlg]:
		for ev in Dictionary(dlg_dict.get("events", {})).values():
			for ln in Array(ev.get("lines", [])):
				var spk := String(ln.get("speaker", ""))
				var pt := String(ln.get("portrait", ""))
				if spk == "书肆掌柜周文":
					if pt == "res://assets/art_han25d/portraits/bookseller_zhou.webp": zhou_ok += 1
					elif pt == "res://assets/art_han25d/portraits/merchant_chen.webp": zhou_old += 1
				elif spk == "古驿老掌柜" and pt == "res://assets/art_han25d/portraits/merchant_chen.webp":
					ny_inn_chen += 1
	for evh in Dictionary(hy_dlg.get("events", {})).values():
		for lnh in Array(evh.get("lines", [])):
			if String(lnh.get("speaker", "")) == "陈货郎" and String(lnh.get("portrait", "")) == "res://assets/art_han25d/portraits/merchant_chen.webp":
				hy_chen += 1
	_check(zhou_ok == 21 and zhou_old == 0 and ny_inn_chen == 2 and hy_chen == 7,
		"R64 dialogue portraits updated precisely (21 Zhou Wen -> bookseller_zhou, 2 Nanyang innkeeper & 7 Chen Huolang untouched)")

class _DummyDialogue65 extends RefCounted:
	var last_lines: Array = []
	func start_dialogue(lines: Array) -> void:
		last_lines = lines

class _DummyHud65 extends RefCounted:
	var last_toast := ""
	func show_toast(msg: String) -> void:
		last_toast = msg

class _DummyScene65 extends RefCounted:
	var dialogue := _DummyDialogue65.new()
	var hud := _DummyHud65.new()

func _test_round65() -> void:
	var ForgeQ := preload("res://scripts/world/xuchang_forge_queue.gd")
	var Paving := preload("res://scripts/world/xuchang_paving.gd")
	var Ledger := preload("res://scripts/systems/behavior_ledger.gd")
	var JLog := preload("res://scripts/systems/journey_log.gd")
	var Enc := preload("res://scripts/systems/encyclopedia.gd")
	var sc_host := _DummyScene65.new()

	# 1. Neutral non-participation & legacy save compatibility
	GameState.reset_new_game("沈清河", false)
	_check(not ForgeQ.is_known() and not ForgeQ.is_finished() and ForgeQ.outcome() == ""
		and Ledger.for_quest("xuchang_forge").is_empty() and not JLog.entries().has("xuchang_forge"),
		"R65 fresh/legacy save starts neutral with zero forge ledger entries and no premature journal")
	_check(ForgeQ.schedule_board_badge().title.contains("撞期") and not ForgeQ.has_public_reprimand(),
		"R65 neutral schedule board shows conflict without reprimand")
	_check(Paving.migrate_legacy_pos(Vector2(930, 835)) == Paving.south_gate_spawn()
		and Paving.migrate_legacy_pos(Vector2(1240, 525)) == Paving.bookshop_return()
		and Paving.migrate_legacy_pos(Vector2(360, 415)) == Paving.granary_return()
		and Paving.migrate_legacy_pos(Paving.armory_return()) == Paving.armory_return(),
		"R65 legacy 1920x1080 Xuchang positions migrate cleanly while new R65 coordinates stay untouched")

	# 2. Party reactivity (Xu Chu gate exemption vs unescorted registration, Guo Jia / Xun Yu preserved)
	var guard_solo: String = String(ForgeQ.talk_gate_guard()[0].text)
	_check("过所" in guard_solo and "免去盘查" not in guard_solo, "R65 solo protagonist receives Xuchang South Gate registration check")
	GameState.recruit_hero("xu_chu")
	var guard_xu: String = String(ForgeQ.talk_gate_guard()[0].text)
	_check("免去盘查" in guard_xu and GameState.get_faction_hero_count("wei") == 1, "R65 Xu Chu companion triggers South Gate exemption without altering Wei 3/3 count")
	GameState.toggle_squad_member("xu_chu")
	var guard_bench: String = String(ForgeQ.talk_gate_guard()[0].text)
	_check(GameState.has_hero("xu_chu") and not GameState.is_in_battle_squad("xu_chu")
		and "今日却不见他同行" in guard_bench and "过所" in guard_bench and "免去盘查" not in guard_bench
		and GameState.get_faction_hero_count("wei") == 1,
		"R65 benched Xu Chu retains roster count and recognition but cannot waive South Gate registration")

	# 3. Route A: Charcoal inspection (60 -> 45) + Workbench sequence reorder (15 silver) + Priority slot (no universal discount)
	GameState.reset_new_game("沈清河", false)
	GameState.gold = 120
	var jp_before: int = int(GameState.party.lin_qingyun.jp)
	var wis_before: int = int(GameState.wisdom)
	ForgeQ.handle_choice(sc_host, "xfq_check_wrong")
	_check(not ForgeQ.charcoal_checked() and ForgeQ.charcoal_price() == 60, "R65 wrong charcoal check does not lower price or write ledger")
	ForgeQ.handle_choice(sc_host, "xfq_check_good")
	_check(ForgeQ.charcoal_checked() and ForgeQ.charcoal_price() == 45 and Ledger.has_event(ForgeQ.EV_CHARCOAL_VERIFIED),
		"R65 charcoal verification lowers price 60->45 and records witness hauler")
	ForgeQ.handle_choice(sc_host, "xfq_reorder_plan")
	_check(ForgeQ.plan_reordered() and Ledger.has_event(ForgeQ.EV_PLAN_REORDERED), "R65 workbench reordering unlocks residual-heat plan")
	ForgeQ.handle_choice(sc_host, "xfq_exec_reorder")
	_check(ForgeQ.outcome() == "reordered" and GameState.gold == 105
		and int(GameState.party.lin_qingyun.jp) == jp_before + 45 and int(GameState.wisdom) == wis_before + 5
		and ForgeQ.has_priority_slot() and not ForgeQ.has_public_reprimand(),
		"R65 reordered route spends 15 silver, grants one-time +45 JP / +5 wisdom and priority slot")
	# Anti-repeat & mutual exclusion after completion
	ForgeQ.handle_choice(sc_host, "xfq_pay_charcoal")
	ForgeQ.handle_choice(sc_host, "xfq_exec_army_first")
	ForgeQ.handle_choice(sc_host, "xfq_exec_tools_first")
	_check(ForgeQ.outcome() == "reordered" and GameState.gold == 105 and int(GameState.party.lin_qingyun.jp) == jp_before + 45,
		"R65 completed forge queue blocks alternative outcomes and duplicate rewards")
	# Non-omniscience: Zhou Wen and South Gate Guard do not know private workbench/charcoal affair
	_check(Ledger.npc_knows("xuchang_smith_xing", ForgeQ.EV_REORDERED)
		and Ledger.npc_knows("xuchang_clerk_cheng", ForgeQ.EV_REORDERED)
		and Ledger.npc_knows("xuchang_farmer_aman", ForgeQ.EV_REORDERED)
		and not Ledger.npc_knows("bookseller_zhou", ForgeQ.EV_REORDERED)
		and not Ledger.npc_knows("xuchang_gate_guard", ForgeQ.EV_REORDERED),
		"R65 non-omniscient channels isolate bookshop & south gate from private forge reordering")
	var reordered_entry: Dictionary = Ledger.get_event(ForgeQ.EV_REORDERED)
	_check(Array(reordered_entry.witnesses) == ["xuchang_smith_xing"]
		and String(reordered_entry.actor) == "xuchang_smith_xing"
		and Ledger.npc_knows("xuchang_charcoal_hauler", ForgeQ.EV_REORDERED)
		and Ledger.npc_knows("xuchang_farmer_aman", ForgeQ.EV_REORDERED)
		and Ledger.npc_knows("xuchang_clerk_cheng", ForgeQ.EV_REORDERED),
		"R65 reordered route records only present smith as witness; hauler, farmer and clerk learn through local channels")
	# Priority furnace slot charges full 25 silver (NOT discount) and refuses double charge when honed
	ForgeQ.handle_choice(sc_host, "xfq_priority_hone")
	_check(GameState.gold == 80 and int(GameState.world_flags.get("forge_honed_charges", 0)) == 1,
		"R65 priority furnace slot charges full 25 silver and grants honed charge")
	ForgeQ.handle_choice(sc_host, "xfq_priority_hone")
	_check(GameState.gold == 80, "R65 already-honed blade refuses second 25 silver charge")
	# Cold save/load persistence
	var saved65: Dictionary = GameState.to_save_dict()
	GameState.reset_new_game("临时", false)
	_check(GameState.from_save_dict(saved65) and ForgeQ.outcome() == "reordered" and ForgeQ.has_priority_slot()
		and Ledger.has_event(ForgeQ.EV_REORDERED) and GameState.claimed_rewards.has(ForgeQ.REWARD_ID),
		"R65 save/load preserves forge queue outcome, priority slot, ledger, and reward receipt")

	# 4. Route B: Advance charcoal silver (charcoal_paid) — insufficient funds blocked, then 60 unchecked
	GameState.reset_new_game("沈清河", false)
	GameState.gold = 40
	ForgeQ.handle_choice(sc_host, "xfq_pay_charcoal")
	_check(not ForgeQ.is_finished() and GameState.gold == 40, "R65 insufficient silver refuses charcoal advance cleanly")
	GameState.gold = 80
	ForgeQ.handle_choice(sc_host, "xfq_pay_charcoal")
	_check(ForgeQ.outcome() == "charcoal_paid" and GameState.gold == 20 and ForgeQ.has_priority_slot()
		and Ledger.npc_knows("xuchang_clerk_cheng", ForgeQ.EV_PAID)
		and not Ledger.npc_knows("bookseller_zhou", ForgeQ.EV_PAID)
		and "绕过" in String(ForgeQ.talk_cheng()[0].text),
		"R65 unchecked charcoal advance costs 60 silver, grants priority slot, and Cheng notes bypassing voucher")
	var paid_entry: Dictionary = Ledger.get_event(ForgeQ.EV_PAID)
	_check(Array(paid_entry.witnesses) == ["xuchang_smith_xing"]
		and String(paid_entry.actor) == "xuchang_smith_xing"
		and Ledger.npc_knows("xuchang_charcoal_hauler", ForgeQ.EV_PAID),
		"R65 prepaid charcoal route records smith, not the absent hauler, as direct witness")

	# 5. Route C: Official voucher -> Army first (0 cost, +30 silver fee, Aman delayed, no priority slot)
	GameState.reset_new_game("沈清河", false)
	GameState.gold = 50
	ForgeQ.handle_choice(sc_host, "xfq_exec_army_first")
	_check(not ForgeQ.is_finished(), "R65 army_first requires stamped voucher from Cheng Jian")
	ForgeQ.handle_choice(sc_host, "xfq_take_tally")
	ForgeQ.handle_choice(sc_host, "xfq_submit_tally")
	ForgeQ.handle_choice(sc_host, "xfq_exec_army_first")
	_check(ForgeQ.outcome() == "army_first" and GameState.gold == 80 and not ForgeQ.has_priority_slot()
		and "展了半个月" in String(ForgeQ.talk_aman()[0].text) and "展期" in String(ForgeQ.schedule_board_badge().title),
		"R65 army_first pays +30 fee with zero priority slot and delays Aman spring plowshares")
	var army_entry: Dictionary = Ledger.get_event(ForgeQ.EV_ARMY_FIRST)
	_check(Array(army_entry.witnesses) == ["xuchang_smith_xing"]
		and String(army_entry.actor) == "xuchang_smith_xing"
		and Ledger.npc_knows("xuchang_clerk_cheng", ForgeQ.EV_ARMY_FIRST)
		and Ledger.npc_knows("xuchang_farmer_aman", ForgeQ.EV_ARMY_FIRST),
		"R65 army-first records smith as actor and sole witness; absent clerk and farmer learn via channels")

	# 6. Route D: Tools first (negative ledger + public notice reprimand + avenue propagation + evidence-based half fine)
	GameState.reset_new_game("沈清河", false)
	GameState.gold = 50
	ForgeQ.handle_choice(sc_host, "xfq_exec_tools_first")
	_check(ForgeQ.outcome() == "tools_first" and ForgeQ.has_public_reprimand()
		and Ledger.has_negative("xuchang_forge")
		and "申饬通报" in ForgeQ.notice_board_extra_line()
		and Ledger.npc_knows("xuchang_gate_guard", ForgeQ.EV_TOOLS_FIRST)
		and not Ledger.npc_knows("bookseller_zhou", ForgeQ.EV_TOOLS_FIRST),
		"R65 tools_first logs negative ledger, posts notice-board reprimand visible to South Gate, keeps Bookshop isolated")
	var tools_entry: Dictionary = Ledger.get_event(ForgeQ.EV_TOOLS_FIRST)
	_check(Array(tools_entry.witnesses) == ["xuchang_smith_xing"]
		and String(tools_entry.actor) == "xuchang_smith_xing"
		and Ledger.npc_knows("xuchang_farmer_aman", ForgeQ.EV_TOOLS_FIRST)
		and Ledger.npc_knows("xuchang_clerk_cheng", ForgeQ.EV_TOOLS_FIRST),
		"R65 tools-first records only present smith as witness; farmer and clerk learn via channels")
	# Petition half-fine strictly requires real Xuchang civic case resolution (not raw benevolence!)
	GameState.benevolence = 95
	ForgeQ.handle_choice(sc_host, "xfq_petition_fine")
	_check(not ForgeQ.fine_settled() and GameState.gold == 50,
		"R65 raw benevolence cannot bypass real evidence for fine petition")
	GameState.world_flags["xuchang_case_resolved"] = true
	ForgeQ.handle_choice(sc_host, "xfq_petition_fine")
	_check(ForgeQ.fine_settled() and GameState.gold == 35
		and Ledger.has_event(ForgeQ.EV_FINE_BORNE) and Ledger.has_event(ForgeQ.EV_TOOLS_FIRST),
		"R65 real Xuchang resolution evidence halves fine to 15 silver and preserves original tools_first record")
	var guojia_note := String(ForgeQ.talk_cheng()[0].text)
	var guojia_petition := String(sc_host.dialogue.last_lines[0].text)
	_check("司仓假军令案既已了结" in guojia_note and "两桩大案" not in guojia_note
		and "司仓假军令案" in guojia_petition and "屯田田契纠纷" not in guojia_petition,
		"R65 Guo Jia-only evidence permits half fine without inventing a resolved Xun Yu case")
	for both_cases in [false, true]:
		GameState.reset_new_game("沈清河", false)
		GameState.gold = 50
		GameState.world_flags["xunyu_tuntian_resolved"] = true
		GameState.world_flags["xuchang_case_resolved"] = both_cases
		ForgeQ.handle_choice(sc_host, "xfq_exec_tools_first")
		var cheng_note := String(ForgeQ.talk_cheng()[0].text)
		ForgeQ.handle_choice(sc_host, "xfq_petition_fine")
		var petition_text := String(sc_host.dialogue.last_lines[0].text)
		_check(ForgeQ.fine_settled() and GameState.gold == 35 and Ledger.has_event(ForgeQ.EV_FINE_BORNE)
			and ("两桩大案" in cheng_note) == both_cases
			and ("屯田田契纠纷" in cheng_note or both_cases)
			and "屯田田契纠纷" in petition_text and ("司仓假军令案" in petition_text) == both_cases,
			"R65 half-fine petition and clerk report only resolved cases (both=%s)" % str(both_cases))

	# 7. Encyclopedia discovery-gated Xuchang entries, historical source, and dynamic ledger journey notes
	GameState.reset_new_game("沈清河", false)
	Enc.library.clear()
	var fresh_known: Dictionary = Enc.known(true)
	for hidden65 in ["place.xuchang_forge_interior", "person.xuchang_smith_xing", "person.xuchang_clerk_cheng", "person.xuchang_farmer_aman", "person.xuchang_gate_guard", "xuchang_capital"]:
		_check(not fresh_known.has(hidden65), "R65 encyclopedia keeps %s hidden before discovery" % hidden65)
	GameState.discover("place.xuchang_main_street")
	GameState.discover("place.xuchang_forge_interior")
	GameState.met("xuchang_smith_xing")
	GameState.met("xuchang_clerk_cheng")
	GameState.met("xuchang_farmer_aman")
	GameState.met("xuchang_gate_guard")
	_check(not Enc.known(true).has("xuchang_capital"), "R65 xuchang_capital stays hidden until chronicle conversation")
	ForgeQ.handle_choice(sc_host, "xfq_cheng_order")
	var k65: Dictionary = Enc.known(true)
	_check(k65.has("xuchang_capital") and "三国志" in String(k65["xuchang_capital"].source)
		and ResourceLoader.exists(String(k65["person.xuchang_smith_xing"].portrait))
		and ResourceLoader.exists(String(k65["person.xuchang_clerk_cheng"].portrait))
		and ResourceLoader.exists(String(k65["person.xuchang_farmer_aman"].portrait))
		and ResourceLoader.exists(String(k65["person.xuchang_gate_guard"].portrait)),
		"R65 Xuchang encyclopedia entries unlock on encounter/topic with verified source and valid portraits")

func _test_round66() -> void:
	var Art := preload("res://scripts/world/huaiyin_resident_art.gd")
	var Enc := preload("res://scripts/systems/encyclopedia.gd")
	var DB := preload("res://scripts/ui/dialogue_box.gd")
	var manifest := DirectionalSprite2D.load_manifest()
	GameState.reset_new_game("申叔", false)
	var used := {}
	for id: String in Art.RESIDENTS:
		var skin: String = Art.skin_id(id)
		var dir: String = Art.native_direction(id)
		var path: String = Art.portrait_for_actor(id)
		var speaker: String = Art.RESIDENTS[id].speaker
		var meta: Dictionary = manifest.characters[skin]
		var frame: Dictionary = meta.idle[dir]
		var pose := load(frame.path) as Texture2D
		var portrait := load(path) as Texture2D
		_check(not used.has(skin) and pose != null and portrait != null and pose.get_size() == Vector2(160,232) and portrait.get_size() == Vector2(200,200), "R66 independent sprite and portrait: " + id)
		used[skin] = true
		_check(meta.native_idle_directions == [dir] and meta.idle.size() == 1 and meta.missing_idle_directions.size() == 7 and not dir in meta.missing_idle_directions and meta.walk.is_empty() and "walk" in meta.missing_states and frame.foot_y == 226, "R66 honest single pose / footpoint: " + id)
		_check(DB.portrait_for_entry({"speaker":speaker}) == path and DB.portrait_for_entry({"speaker":"旁白","text":speaker}) == "", "R66 exact speaker not mentioned identity: " + id)
		_check(not Enc.known(true).has("person."+id), "R66 discovery gate stays closed: " + id)
		GameState.met(id)
		_check(Enc.known(true).get("person."+id, {}).get("portrait","") == path and not Enc.known(false).has("person."+id), "R66 discovered encyclopedia portrait matches: " + id)
	_check(DB.portrait_for_entry({"speaker":"{player_name}"}) == "" and DB.portrait_for_entry({"speaker":"老船户 · 申叔","portrait":"explicit"}) == "explicit", "R66 player named like resident and authored portraits remain independent")
	_check(Art.skin_id("elder_zhou") == "" and Art.skin_id("courier_ashun") == "" and Art.skin_id("liu_erniang") == "" and Art.skin_id("refugee_woman") == "", "R66 original borrowed source identities untouched")
	await get_tree().process_frame

func _test_round67() -> void:
	# GLSL smoothstep requires edge0 < edge1; reversed edges are undefined on some GPU drivers.
	# Lock ascending edges and the equivalent complement in GPU and CPU selection math.
	var gpu_occlusion_source := FileAccess.get_file_as_string("res://scripts/world/world_occlusion.gdshader")
	var cpu_occlusion_source := FileAccess.get_file_as_string("res://scripts/world/scene_occlusion.gd")
	var ordered_guard := true
	for feather_width in [18, 16]:
		ordered_guard = ordered_guard and (
			("1.0 - smoothstep(foot.y + foot_pad, foot.y + foot_pad + %d.0, world_pos.y)" % feather_width) in gpu_occlusion_source
			and ("1.0 - smoothstep(foot.y + foot_pad, foot.y + foot_pad + %d.0, world_pt.y)" % feather_width) in cpu_occlusion_source)
	_check(ordered_guard, "R67 building/prop foot guard has portable ascending smoothstep edges in GPU and matching CPU math")
	# 1. Huaiyin Town: Tao Qing eaves (far silhouette -> near cutaway -> recovery), Jing Sao tree canopy,
	# solid front wall & tree trunk preservation, click-through guard, R66 sprite material untouched.
	GameState.reset_new_game("沈清河", false)
	var ht_scn: PackedScene = load("res://scenes/huaiyin_town.tscn")
	var ht = ht_scn.instantiate()
	get_tree().root.add_child(ht)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(ht.occlusion != null and ht.occlusion.get_occluder_count() >= 25,
		"R67 Huaiyin Town initializes SceneOcclusion with buildings/trees/props (%d)" % (ht.occlusion.get_occluder_count() if ht.occlusion != null else 0))

	var tao_actor: CharacterActor = null
	var jing_actor: CharacterActor = null
	for it in ht.interactables:
		if String(it.get("id", "")) == "apprentice":
			tao_actor = it.get("node", null)
		elif String(it.get("id", "")) == "seeds":
			jing_actor = it.get("node", null)
	_check(tao_actor != null and jing_actor != null, "R67 Huaiyin Town locates Tao Qing and Jing Sao actors")
	_check(tao_actor.visual._sprite.material == null and jing_actor.visual._sprite.material == null,
		"R67 R66 resident sprites keep clean null material (silhouette runs on overlay)")

	# Far view of Tao Qing: building roof stays 100% solid, silhouette + grounding ring visible, body click blocked through roof
	ht.player.global_position = tao_actor.global_position + Vector2(-260, -140)
	ht.camera.reset_smoothing()
	await get_tree().process_frame
	ht.occlusion.force_refresh()
	var tao_far: Dictionary = ht.occlusion.get_actor_occlusion_state("apprentice")
	var far_body_hit: Dictionary = ht._pointer_entity(tao_actor.global_position + Vector2(0, -48))
	_check(bool(tao_far.get("occluded", false)) and int(tao_far.get("occluder_kind", -1)) == SceneOcclusion.KIND_BUILDING
		and float(tao_far.get("building_cutaway", 1.0)) <= 0.05 and bool(tao_far.get("silhouette_visible", false))
		and float(tao_far.get("effective_alpha_chest", 0.0)) >= 0.95 and float(tao_far.get("foreground_base_alpha", 0.0)) >= 0.95,
		"R67 Tao Qing far: solid roof (alpha>=0.95), front wall intact, pixel-exact silhouette visible")
	_check(String(far_body_hit.get("id", "")) != "apprentice",
		"R67 Tao Qing far: solid roof blocks click-through-wall on occluded body")

	# Near view of Tao Qing: localized roof cutaway reveals both actors & ground, front wall/signboard stay 100% solid
	ht.player.global_position = tao_actor.global_position + Vector2(-72, -10)
	ht.camera.reset_smoothing()
	await get_tree().process_frame
	ht.occlusion.force_refresh()
	var tao_near: Dictionary = ht.occlusion.get_actor_occlusion_state("apprentice")
	var near_body_hit: Dictionary = ht._pointer_entity(tao_actor.global_position + Vector2(0, -48))
	_check(bool(tao_near.get("occluded", false)) and float(tao_near.get("building_cutaway", 0.0)) >= 0.95
		and not bool(tao_near.get("silhouette_visible", true))
		and float(tao_near.get("effective_alpha_chest", 1.0)) <= 0.08
		and float(tao_near.get("effective_alpha_feet", 1.0)) <= 0.08
		and float(tao_near.get("foreground_base_alpha", 0.0)) >= 0.95,
		"R67 Tao Qing near: local cutaway clears chest/feet (<=0.08) while front wall stays solid (>=0.95)")
	_check(String(near_body_hit.get("id", "")) == "apprentice",
		"R67 Tao Qing near: opened cutaway restores direct body click selection")

	# Recovery after walking away from smithy eaves
	ht.player.global_position = tao_actor.global_position + Vector2(-280, -160)
	ht.camera.reset_smoothing()
	await get_tree().process_frame
	ht.occlusion.force_refresh()
	var tao_rec: Dictionary = ht.occlusion.get_actor_occlusion_state("apprentice")
	var lin_rec: Dictionary = ht.occlusion.get_actor_occlusion_state(ht.player.actor_id)
	_check(float(tao_rec.get("building_cutaway", 1.0)) <= 0.05 and float(tao_rec.get("effective_alpha_chest", 0.0)) >= 0.95
		and bool(tao_rec.get("silhouette_visible", false)) and not bool(lin_rec.get("occluded", true)),
		"R67 Tao Qing recovery: stepping away restores 100% solid roof and clears player occlusion")

	# Jing Sao under locust tree canopy: leaves cleanly part (no leaf mush), trunk/roots stay 100% solid
	ht.player.global_position = jing_actor.global_position + Vector2(-130, -120)
	ht.camera.reset_smoothing()
	await get_tree().process_frame
	ht.occlusion.force_refresh()
	var jing_far: Dictionary = ht.occlusion.get_actor_occlusion_state("seeds")
	_check(bool(jing_far.get("occluded", false)) and int(jing_far.get("occluder_kind", -1)) == SceneOcclusion.KIND_TREE
		and float(jing_far.get("tree_cutaway", 0.0)) >= 0.90
		and float(jing_far.get("effective_alpha_chest", 1.0)) <= 0.08
		and float(jing_far.get("effective_alpha_feet", 1.0)) <= 0.08
		and float(jing_far.get("foreground_base_alpha", 0.0)) >= 0.95,
		"R67 Jing Sao under tree: canopy cleanly parts (<=0.08) while trunk/roots stay solid (>=0.95)")

	# Player walks behind locust tree then recovers on open street
	ht.player.global_position = jing_actor.global_position + Vector2(8, -14)
	ht.camera.reset_smoothing()
	await get_tree().process_frame
	ht.occlusion.force_refresh()
	var lin_tree: Dictionary = ht.occlusion.get_actor_occlusion_state(ht.player.actor_id)
	ht.player.global_position = ht._get_default_spawn()
	ht.camera.reset_smoothing()
	await get_tree().process_frame
	ht.occlusion.force_refresh()
	var lin_tree_rec: Dictionary = ht.occlusion.get_actor_occlusion_state(ht.player.actor_id)
	_check(bool(lin_tree.get("occluded", false)) and float(lin_tree.get("tree_cutaway", 0.0)) >= 0.95
		and not bool(lin_tree_rec.get("occluded", true)) and float(lin_tree_rec.get("tree_cutaway", 1.0)) <= 0.05,
		"R67 player tree canopy occlusion opens behind foliage and recovers cleanly on open street")

	ht.queue_free()
	await get_tree().process_frame

	# 2. Xuchang Main Street & Armory Interior: shared occlusion & consistent interior foreground lighting
	var xc_scn: PackedScene = load("res://scenes/xuchang_main_street.tscn")
	var xc = xc_scn.instantiate()
	get_tree().root.add_child(xc)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(xc.occlusion != null and xc.occlusion.get_occluder_count() >= 15,
		"R67 Xuchang Street initializes shared SceneOcclusion (%d)" % (xc.occlusion.get_occluder_count() if xc.occlusion != null else 0))
	# Stand behind Xuchang Armory roof, then recover on Zhuque Avenue
	var armory_back: Vector2 = xc._p(1335, 960)
	xc.player.global_position = armory_back
	xc.camera.reset_smoothing()
	await get_tree().process_frame
	xc.occlusion.force_refresh()
	var xc_behind: Dictionary = xc.occlusion.get_actor_occlusion_state(xc.player.actor_id)
	xc.player.global_position = xc._get_default_spawn()
	xc.camera.reset_smoothing()
	await get_tree().process_frame
	xc.occlusion.force_refresh()
	var xc_open: Dictionary = xc.occlusion.get_actor_occlusion_state(xc.player.actor_id)
	_check(bool(xc_behind.get("occluded", false)) and float(xc_behind.get("building_cutaway", 0.0)) >= 0.95
		and float(xc_behind.get("effective_alpha_chest", 1.0)) <= 0.08
		and float(xc_behind.get("foreground_base_alpha", 0.0)) >= 0.95
		and not bool(xc_open.get("occluded", true)),
		"R67 Xuchang Armory roof cutaway opens cleanly behind eaves, preserves front wall, and recovers on avenue")
	xc.queue_free()
	await get_tree().process_frame

	# Xuchang Armory Interior: all bg-cloned foreground polygons receive unified imperial forge lighting
	var xf_scn: PackedScene = load("res://scenes/xuchang_forge_interior.tscn")
	var xf = xf_scn.instantiate()
	get_tree().root.add_child(xf)
	await get_tree().process_frame
	var bg_polys := 0
	var unlit_polys := 0
	for ch in xf.ysort_world.get_children():
		if ch is Polygon2D and ch.texture != null:
			bg_polys += 1
			if ch.material == null:
				unlit_polys += 1
	_check(bg_polys >= 4 and unlit_polys == 0,
		"R67 Xuchang Armory interior applies unified lighting to all %d bg foreground polygons (unlit=%d)" % [bg_polys, unlit_polys])
	xf.queue_free()
	await get_tree().process_frame

func _test_round68_motion() -> void:
	DirectionalSprite2D.clear_manifest_cache()
	var manifest: Dictionary = DirectionalSprite2D.load_manifest()
	var lin: Dictionary = manifest.characters.lin_qingyun
	var hammer: Dictionary = lin.weapon_atlases.hammer
	var prior_weapon: String = GameState.party[GameState.PROTAGONIST_ID].weapon
	GameState.party[GameState.PROTAGONIST_ID].weapon = "forge_hammer"
	var ds := DirectionalSprite2D.new()
	get_tree().root.add_child(ds)
	ds.setup_character(GameState.PROTAGONIST_ID, "", 0.48, true)
	_check(ds.weapon_art == "hammer" and ds.get_direction_audit().native_idle_count == 8
		and not hammer.missing_states.has("axial_idle") and not hammer.missing_states.has("axial_walk")
		and hammer.missing_states.has("attack") and hammer.missing_states.has("hit"),
		"R68 hammer equips its own eight native idle directions; attack/hit remain explicitly missing")
	var axial_slots := {"E":24, "W":29, "S":34, "N":39}
	for d8 in DirectionalSprite2D.DIRS_8:
		var cardinal: bool = axial_slots.has(d8)
		var expected_frames: int = 4 if cardinal else 2
		ds.set_audit_manual_frame(true, "idle", d8, 0)
		var art: AtlasTexture = ds._sprite.texture as AtlasTexture
		var base_index: int = int(hammer.idle[d8][0])
		var good: bool = art != null and art.atlas.resource_path == hammer.path \
			and art.region == Rect2(int(base_index % 8) * 384, floori(base_index / 8.0) * 384, 384, 384) \
			and ds._sprite.offset == Vector2(-192,-238)
		if cardinal:
			good = good and base_index == axial_slots[d8]
		for i in expected_frames:
			ds.set_audit_manual_frame(true, "walk", d8, i)
			var audit: Dictionary = ds.get_direction_audit()
			art = ds._sprite.texture as AtlasTexture
			var frame_index: int = int(hammer.walk[d8][i])
			good = good and art != null and art.atlas.resource_path == hammer.path \
				and art.region == Rect2(int(frame_index % 8) * 384, floori(frame_index / 8.0) * 384, 384, 384) \
				and ds._sprite.offset == Vector2(-192,-238) and audit.rendered_dir == d8 \
				and audit.uses_walk_frames and not audit.is_fallback_direction and not audit.flip_h
			if cardinal:
				good = good and frame_index == axial_slots[d8] + i + 1
		_check(good and ds.get_walk_frame_count(d8) == expected_frames,
			"R68 hammer native atlas exact idle/walk region and anchor %s (%d walk frames)" % [d8, expected_frames])
		ds.set_audit_manual_frame(true, "attack", d8, 0)
		_check(not ds.get_direction_audit().uses_combat_frames and ds.pose_count("attack") == 0
			and ds._sprite.texture is AtlasTexture and (ds._sprite.texture as AtlasTexture).atlas.resource_path == hammer.path,
			"R68 hammer missing attack stays on own atlas, never sword substitution: " + d8)
	ds.set_audit_manual_frame(false)
	ds.free()
	# Compare the entire old atlas after composition, including its transparent gutter,
	# instead of assuming equal file encodings. Existing 24 cells must render identically.
	var old_tex := load("res://assets/art_han25d/chars/lin_qingyun/hammer.webp") as Texture2D
	var new_tex := load(hammer.path) as Texture2D
	var old_img := old_tex.get_image()
	var new_img := new_tex.get_image()
	old_img.convert(Image.FORMAT_RGBA8)
	new_img.convert(Image.FORMAT_RGBA8)
	var dimensions_ok := old_img.get_size() == Vector2i(3072,1152) and new_img.get_size() == Vector2i(3072,2304)
	var previous_pixels_equal := dimensions_ok
	if dimensions_ok:
		var prior := Image.create(3072,1152,false,Image.FORMAT_RGBA8)
		var extended := Image.create(3072,1152,false,Image.FORMAT_RGBA8)
		prior.fill(Color("c1ad89"))
		extended.fill(Color("c1ad89"))
		prior.blend_rect(old_img,Rect2i(0,0,3072,1152),Vector2i.ZERO)
		extended.blend_rect(new_img,Rect2i(0,0,3072,1152),Vector2i.ZERO)
		previous_pixels_equal = prior.get_data() == extended.get_data()
	_check(previous_pixels_equal, "R68 hammer expanded atlas retains every existing visible pixel in all first 24 cells")
	GameState.party[GameState.PROTAGONIST_ID].weapon = "qingfeng_blade"
	for actor_id in ["lin_qingyun", "xu_chu"]:
		var sprite := DirectionalSprite2D.new()
		get_tree().root.add_child(sprite)
		sprite.setup_character(actor_id, "", 0.48, true)
		var filled: Array = ["E"] if actor_id == "lin_qingyun" else ["E","S"]
		var absent: Array = ["N","W","S"] if actor_id == "lin_qingyun" else ["N","W"]
		for d8 in filled:
			sprite.set_direction(d8)
			for state in ["attack","hit"]:
				var exact := sprite.has_combat_frames(state,d8) and sprite.pose_count(state) == 3
				for i in 3:
					sprite.show_combat_frame(state,i)
					var authored: Dictionary = manifest.characters[actor_id][state][d8][i]
					var audit := sprite.get_direction_audit()
					exact = exact and audit.uses_combat_frames and audit.rendered_dir == d8 and not audit.flip_h \
						and sprite._sprite.texture.resource_path == authored.path and sprite._sprite.offset == -Vector2(authored.foot_x,authored.foot_y)
				_check(exact, "R68 exact %s %s %s three combat beats" % [actor_id,d8,state])
		for d8 in absent:
			sprite.set_direction(d8)
			for state in ["attack","hit"]:
				sprite.show_combat_frame(state,0)
				_check(sprite.pose_count(state) == 0 and not sprite.get_direction_audit().uses_combat_frames
					and sprite._sprite.texture.resource_path == manifest.characters[actor_id].idle[d8].path,
					"R68 explicit missing %s %s %s remains own idle" % [actor_id,d8,state])
		sprite.free()
	GameState.party[GameState.PROTAGONIST_ID].weapon = prior_weapon

# State fixtures only. The viewport suite obtains real case outcomes and
# receipts through the choices in town.
func _test_xuchang_rations() -> void:
	const Rations := preload("res://scripts/world/xuchang_rations.gd")
	GameState.reset_new_game("青云", false)
	_check(not Rations.record("seed", false) and not Rations.record("relief", true)
		and BehaviorLedger.all_entries().is_empty(), "Unopened books cannot be signed or delivered")
	for book in ["seed", "relief"]:
		var other := "relief" if book == "seed" else "seed"
		var row: Dictionary = Rations.BOOKS[book]
		for route in row.notes:
			GameState.reset_new_game("青云", false)
			GameState.world_flags[row.route] = route
			_check(not Rations.available(book), "Route alone never reopens " + route)
			GameState.world_flags[row.flag] = true
			_check(Rations.note(book) == row.notes[route] and not Rations.available(other)
				and Rations.aunt_choices().is_empty() and not Rations.record(book, true), "One public register only " + route)
			_check(Rations.record(book, false) and not Rations.record(book, false)
				and Rations.aunt_choices().size() == 1 and not Rations.record(other, true), "One slip per book " + route)
			_check(Rations.record(book, true) and not Rations.record(book, true)
				and Rations.aunt_choices().is_empty() and BehaviorLedger.for_quest(Rations.QUEST).size() == 2, "Receipt once " + route)
			var receipt := Rations.event(book, "delivered")
			_check(BehaviorLedger.get_event(receipt).witnesses == [Rations.AUNT]
				and BehaviorLedger.npc_knows(Rations.CLERK, receipt)
				and not BehaviorLedger.npc_knows("bookseller_zhou", receipt)
				and not BehaviorLedger.npc_knows("xuchang_courier", receipt), "Only the stub reaches the bureau " + route)
	GameState.reset_new_game("青云", false)
	GameState.world_flags.xuchang_case_resolved = true
	GameState.world_flags.xunyu_tuntian_resolved = true
	_check(Rations.register_choices().size() == 3 and Rations.note("seed") == "已开册，照册配给。"
		and BehaviorLedger.all_entries().is_empty(), "Legacy resolved flags do not invent routes or witnesses")
	_check(Rations.record("seed", false) and Rations.record("relief", false)
		and Rations.aunt_choices().size() == 2 and Rations.record("relief", true)
		and not Rations.delivered("seed") and Rations.record("seed", true), "Interleaved slips delivered independently")

func _test_cloud_valley_three_fixes() -> void:
	const Layout := preload("res://scripts/world/valley_layout.gd")
	const ValleyEvents := preload("res://scripts/world/valley_events.gd")
	const JourneyLog := preload("res://scripts/systems/journey_log.gd")
	const SE := Vector2(1, 0.5)
	const SW := Vector2(-1, 0.5)

	var embed_shader := FileAccess.get_file_as_string("res://scripts/world/valley_stone_embed.gdshader")
	_check("1.0 - smoothstep(0.16, 0.42, luma)" in embed_shader and not "smoothstep(0.42, 0.16, luma)" in embed_shader, "Cloud Valley embedded stone shader uses portable ascending smoothstep edges")

	# 1. Terrain, flat embedded stone trails, parapet boundary & zero rock/pine intrusion
	GameState.reset_new_game("青云", true)
	GameState.world_flags["cv_awakened"] = true
	var ext_scn: PackedScene = load("res://scenes/cloud_valley_observatory.tscn")
	var ext = ext_scn.instantiate()
	get_tree().root.add_child(ext)
	await get_tree().process_frame
	await get_tree().process_frame
	var fake_step_count := 0
	var bend_count := 0
	var embedded_stones := 0
	for layer in [ext.ground_layer, ext.ysort_world]:
		for ch in layer.get_children():
			if ch is Sprite2D and ch.texture != null:
				var rp: String = ch.texture.resource_path
				if rp.ends_with("/valley/steps.webp"):
					fake_step_count += 1
				elif rp.ends_with("/valley/bend.webp"):
					bend_count += 1
				elif rp.ends_with("/valley/stones.webp"):
					if ch.material is ShaderMaterial:
						embedded_stones += 1
	_check(fake_step_count == 0 and bend_count == 0, "Cloud Valley removes all fake vertical steps & detached bend (steps=%d, bend=%d)" % [fake_step_count, bend_count])
	_check(embedded_stones == 15, "Cloud Valley paves 15 continuous ground-embedded flagstone segments (9 SE + 3 NW + 3 NE, got %d)" % embedded_stones)

	var ridge_intrusion := false
	for pair in ext.RIDGE_PAIRS:
		for iso_pt in pair:
			var wpt: Vector2 = ext._iso(iso_pt.x, iso_pt.y)
			for poly in ext.walkable_polygons:
				if Geometry2D.is_point_in_polygon(wpt, poly):
					ridge_intrusion = true
	_check(not ridge_intrusion, "All mountain rock outcrops and pines stay strictly outside every walkable corridor & courtyard")

	# Parapet wall stops player from walking off Nanhua's SW cliffside; all real paths stay connected
	var cliff_outside_wall: Vector2 = Layout.AWAKEN + SE * 1100.0 + SW * 225.0
	_check(ext._is_blocked(cliff_outside_wall), "Nanhua yard walkable area stops before SW stone parapet wall")
	var trail_pts := [
		Layout.AWAKEN, Layout.TRAINING, Layout.RETURN, Layout.GATE,
		Layout.AWAKEN - SE * 550.0, Layout.AWAKEN - SE * 720.0,
		Layout.AWAKEN - SW * 550.0, Layout.AWAKEN - SW * 720.0,
		Layout.AWAKEN + SE * 600.0, Layout.AWAKEN + SE * 1100.0,
		Vector2(4484, 2352), Vector2(4235, 1125)
	]
	var all_trails_walkable := true
	for tp in trail_pts:
		if ext._is_blocked(tp):
			all_trails_walkable = false
	_check(all_trails_walkable, "All SE/NW/NE embedded trail midpoints, anchors, and prop approaches remain walkable")
	ext.player.position = Layout.AWAKEN
	_check(not ext._plan_route_to(Layout.TRAINING).is_empty()
		and not ext._plan_route_to(Layout.ROOMS.yuji.return_at).is_empty()
		and not ext._plan_route_to(Layout.GATE).is_empty(),
		"AStar routing cleanly connects terrace A to Zuoci yard, Yuji yard, and Valley Gate")

	# 2. Single-authoritative NPC presence across exterior + all 3 interiors (zero clones)
	_check(ValleyEvents.hermit_location("nanhua", true) == "terrace"
		and ValleyEvents.hermit_location("yuji", true) == "terrace"
		and ValleyEvents.hermit_location("zuoci", true) == "terrace",
		"During active opening ritual all three sages share terrace authority")
	_check(ValleyEvents.hermit_location("nanhua", false) == "room"
		and ValleyEvents.hermit_location("yuji", false) == "yard"
		and ValleyEvents.hermit_location("zuoci", false) == "yard",
		"Post-ritual authority places Nanhua in study and Yuji/Zuoci in their yards")

	var has_npc := func(sc, nid: String) -> bool:
		for it in sc.interactables:
			if it.id == nid and it.node != null and is_instance_valid(it.node):
				return true
		return false
	var has_spot := func(sc, sid: String) -> bool:
		for it in sc.interactables:
			if it.id == sid and it.node == null:
				return true
		return false

	_check(not has_npc.call(ext, "nanhua") and has_npc.call(ext, "yuji") and has_npc.call(ext, "zuoci"),
		"Exterior spawns ONLY Yuji & Zuoci post-ritual (no Nanhua clone outdoors)")
	ext.queue_free()
	await get_tree().process_frame

	var study_scn: PackedScene = load("res://scenes/cloud_valley_study.tscn")
	var pharm_scn: PackedScene = load("res://scenes/cloud_valley_pharmacy.tscn")
	var train_scn: PackedScene = load("res://scenes/cloud_valley_training.tscn")
	var study = study_scn.instantiate()
	var pharm = pharm_scn.instantiate()
	var train = train_scn.instantiate()
	get_tree().root.add_child(study)
	get_tree().root.add_child(pharm)
	get_tree().root.add_child(train)
	await get_tree().process_frame
	_check(has_npc.call(study, "nanhua") and has_spot.call(study, "star_notes") and has_spot.call(study, "shelf"),
		"Nanhua study spawns Nanhua + star chart & half-scroll post-ritual")
	_check(not has_npc.call(pharm, "yuji") and has_spot.call(pharm, "sort") and has_spot.call(pharm, "yuji_cabinet") and has_spot.call(pharm, "yuji_stove"),
		"Yuji pharmacy has NO Yuji clone while Yuji is outdoors, yet keeps sort/cabinet/stove explorable")
	_check(not has_npc.call(train, "zuoci") and has_spot.call(train, "steps") and has_spot.call(train, "zuoci_rack"),
		"Zuoci room has NO Zuoci clone while Zuoci is outdoors, yet keeps steps & weapon rack explorable")
	study.queue_free()
	pharm.queue_free()
	train.queue_free()
	await get_tree().process_frame

	# 3. Optional events: skip-all leaves journal clean & stats untouched
	_check(ValleyEvents.journal_entries().is_empty() and GameState.wisdom == 10 and GameState.benevolence == 10 and GameState.courage == 10,
		"Skipping all three sages' optional events leaves journal clean and virtues unmodified")

	# 4. Nanhua fallible branch ("hasty") + negative ledger + scoped witness + Huaiyin revisit
	GameState.current_scene = "cloud_valley_study"
	var r_off: Dictionary = ValleyEvents.handle_choice("cv_nh_pin_office", "nanhua")
	_check(r_off.handled and bool(GameState.world_flags.cv_nanhua.get("misread", false)) and not ValleyEvents.nanhua_done(),
		"Nanhua office pick warns and allows re-checking clues before committing")
	var r_hasty: Dictionary = ValleyEvents.handle_choice("cv_nh_hasty_confirm", "nanhua")
	_check(r_hasty.handled and r_hasty.sync_presence and ValleyEvents.nanhua_outcome() == "hasty"
		and ValleyEvents.hermit_location("nanhua", false) == "yard"
		and BehaviorLedger.has_negative("cv_nanhua")
		and BehaviorLedger.npc_knows("nanhua", "cloud_valley.nanhua_chart.hasty")
		and not BehaviorLedger.npc_knows("yuji", "cloud_valley.nanhua_chart.hasty")
		and not BehaviorLedger.npc_knows("elder_zhou", "cloud_valley.nanhua_chart.hasty")
		and JourneyLog.entries().get("cv_nanhua", {}).get("state", "") == "failed",
		"Nanhua hasty pin records negative ledger scoped to Nanhua, marks failed, and moves Nanhua outdoors")
	# Duplicate choice cannot overwrite outcome
	ValleyEvents.handle_choice("cv_nh_people", "nanhua")
	_check(ValleyEvents.nanhua_outcome() == "hasty", "Nanhua outcome cannot be overwritten after resolution")
	GameState.quest_stage = 4
	var nh_revisit: Array = ValleyEvents.talk_nanhua("")
	_check(nh_revisit.size() > 0 and "槐荫渡口" in String(nh_revisit[0].text),
		"Post-Huaiyin Nanhua revisit reflects the hasty prefectural pin honestly")

	# 5. Yuji wrong retry, split failure, and travelers tradeoff + strictly one-time non-infinite dressing
	GameState.reset_new_game("青云", true)
	GameState.world_flags["cv_awakened"] = true
	var r_wrong: Dictionary = ValleyEvents.handle_choice("cv_leaf_round", "yuji")
	_check(r_wrong.handled and int(GameState.world_flags.cv_yuji.get("wrong_tries", 0)) == 1 and not ValleyEvents.yuji_done(),
		"Yuji wrong leaf increments retries without locking")
	ValleyEvents.handle_choice("cv_leaf_point", "yuji")
	var r_split: Dictionary = ValleyEvents.handle_choice("cv_yj_split", "")
	_check(r_split.handled and r_split.sync_presence and ValleyEvents.yuji_outcome() == "split"
		and ValleyEvents.hermit_location("yuji", false) == "room"
		and BehaviorLedger.has_negative("cv_yuji")
		and JourneyLog.entries().get("cv_yuji", {}).get("state", "") == "failed",
		"Yuji split dilution records negative ledger, marks failed, and moves Yuji indoors")

	# Fresh run: travelers tradeoff + one-time non-infinite dressing check
	GameState.reset_new_game("青云", true)
	GameState.world_flags["cv_awakened"] = true
	ValleyEvents.handle_choice("cv_leaf_point", "")
	var r_trav: Dictionary = ValleyEvents.handle_choice("cv_yj_travelers", "")
	_check(r_trav.handled and ValleyEvents.yuji_outcome() == "travelers"
		and ValleyEvents.hermit_location("yuji", false) == "room",
		"Yuji travelers choice moves Yuji indoors and records tradeoff")
	# Full HP refuses to waste the single dressing
	var d_full: Dictionary = ValleyEvents.handle_choice("cv_yj_use_dressing", "yuji")
	_check(d_full.handled and not GameState.claimed_rewards.has(ValleyEvents.DRESSING_REWARD),
		"Yuji emergency dressing refuses to waste charge when party is at full HP")
	# Wounded party heals once and locks reward permanently
	var lin_m: Dictionary = GameState.party[GameState.PROTAGONIST_ID]
	var max_hp: int = GameState.get_effective_stats(GameState.PROTAGONIST_ID).max_hp
	lin_m["hp"] = 18
	lin_m["mp"] = 0
	var d_once: Dictionary = ValleyEvents.handle_choice("cv_yj_use_dressing", "yuji")
	_check(d_once.handled and GameState.claimed_rewards.has(ValleyEvents.DRESSING_REWARD) and int(lin_m["hp"]) == max_hp,
		"Yuji emergency dressing heals wounded party once and locks one-time flag")
	_check(int(lin_m["mp"]) == 0, "Yuji external dressing treats wounds without magically restoring inner energy")
	lin_m["hp"] = 18
	ValleyEvents.handle_choice("cv_yj_use_dressing", "yuji")
	_check(int(lin_m["hp"]) == 18, "Yuji emergency dressing strictly cannot be reused (non-infinite)")

	# 6. Zuoci martial insight (rigid failure + tempo positive + outdoor dummy non-softlock)
	GameState.reset_new_game("青云", true)
	GameState.world_flags["cv_awakened"] = true
	ValleyEvents.handle_choice("cv_zuoci_insight", "")
	var r_rigid: Dictionary = ValleyEvents.handle_choice("cv_zc_rigid", "")
	_check(r_rigid.handled and r_rigid.sync_presence and ValleyEvents.zuoci_outcome() == "rigid"
		and ValleyEvents.hermit_location("zuoci", false) == "room"
		and BehaviorLedger.has_negative("cv_zuoci")
		and JourneyLog.entries().get("cv_zuoci", {}).get("state", "") == "failed",
		"Zuoci rigid stance records negative ledger, marks failed, and moves Zuoci indoors")
	var dummy_lines: Array = ValleyEvents.talk_zuoci("", true)
	_check(dummy_lines.size() == 1 and dummy_lines[0].choices.any(func(c): return c.id == "cv_start_tutorial"),
		"Outdoor training dummy still launches sparring after Zuoci moves indoors (no softlock)")

	# 7. Post-transition scene verification + isolated save/reload persistence of single-location state
	ValleyEvents.handle_choice("cv_nh_pin_ford", "nanhua")
	ValleyEvents.handle_choice("cv_nh_people", "nanhua")
	ValleyEvents.handle_choice("cv_leaf_point", "")
	ValleyEvents.handle_choice("cv_yj_refugees", "")
	_check(GameState.wisdom == 10 and GameState.benevolence == 10 and GameState.courage == 10,
		"All three optional sage events grant zero free virtue inflation")
	var cv_save := "user://test_unit_cv_locations.json"
	var prev_save := GameState.active_save_path
	GameState.active_save_path = cv_save
	_check(GameState.save_game(), "Isolated Cloud Valley state save succeeds")
	GameState.reset_new_game("青云", true)
	_check(GameState.load_game(), "Isolated Cloud Valley state cold reload succeeds")
	_check(ValleyEvents.hermit_location("nanhua", false) == "yard"
		and ValleyEvents.hermit_location("yuji", false) == "room"
		and ValleyEvents.hermit_location("zuoci", false) == "room"
		and ValleyEvents.nanhua_outcome() == "people"
		and ValleyEvents.yuji_outcome() == "refugees"
		and ValleyEvents.zuoci_outcome() == "rigid",
		"Reloaded save preserves exact single-authoritative locations and all three outcomes")
	var ext2 = ext_scn.instantiate()
	var study2 = study_scn.instantiate()
	var pharm2 = pharm_scn.instantiate()
	var train2 = train_scn.instantiate()
	for node in [ext2, study2, pharm2, train2]:
		get_tree().root.add_child(node)
	await get_tree().process_frame
	_check(has_npc.call(ext2, "nanhua") and not has_npc.call(ext2, "yuji") and not has_npc.call(ext2, "zuoci")
		and not has_npc.call(study2, "nanhua") and has_npc.call(pharm2, "yuji") and has_npc.call(train2, "zuoci"),
		"After transitions + reload, every sage appears in EXACTLY ONE scene across all 4 valley scenes")
	for node in [ext2, study2, pharm2, train2]:
		node.queue_free()
	await get_tree().process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(cv_save))
	GameState.active_save_path = prev_save
