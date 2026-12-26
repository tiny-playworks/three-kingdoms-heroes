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

	# 5. Save & Load Disk Round-Trip
	var test_save := "user://test_unit_save.json"
	gs.quest_stage = 4
	gs.player_pos = Vector2(512, 624)
	_check(gs.save_game(test_save), "Save game to JSON succeeds")
	gs.reset_new_game()
	_check(not gs.has_hero("xu_chu") and gs.quest_stage == 0, "Reset clears runtime state")
	_check(gs.load_game(test_save), "Load game from JSON succeeds")
	_check(gs.has_hero("xu_chu"), "Loaded state restored Xu Chu in party")
	_check(gs.quest_stage == 4 and gs.route_choice == "diplomacy", "Loaded state restored quest_stage=4 & diplomacy route")
	_check(gs.claimed_rewards.has("zhou_victory_reward"), "Loaded state restored anti-duplicate reward lock")
	_check(gs.party["lin_qingyun"]["equipped_passive"] == "passive_jifeng", "Loaded state restored equipped passive skill")
	_check(gs.player_pos.distance_to(Vector2(512, 624)) < 1.0, "Loaded state restored exact player_pos")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_save))

	print("========================================")
	print("UNIT TESTS SUMMARY: %d PASSED, %d FAILED" % [passed, failed])
	print("========================================")
	quit(0 if failed == 0 else 1)
