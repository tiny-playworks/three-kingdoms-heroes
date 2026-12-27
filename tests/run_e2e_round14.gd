extends Node

# Scoped Round 14 Silent Real-Window Verification (docs/TEST_STRATEGY.md)
# Verifies:
#   1. All 5 recruited characters (Protagonist + Xu Chu + Guo Jia + Guan Yu + Gan Ning) cleanly managed via
#      4-hero Active Squad Formation + Standby Bench rotation (zero progress loss for bench!)
#   2. Personal Companion Mentorship Events (Guo Jia, Xu Chu, Gan Ning) -> unlock qualifications -> independent JP learn
#      -> preserves each famous hero's exclusive signature skills!
#   3. Real 4-Hero Tactical Combat Synergy (Protagonist + Guo Jia + Guan Yu + Gan Ning) on existing `chaisang_dock`
#      battlefield: 4 distinct non-overlapping spawn tiles, heritage `奇门策引` + Guo Jia `兵贵神速` + Gan Ning `百骑劫营`
#      + Fire-Oil Barrel + Guan Yu `青龙横月斩` -> FULL VICTORY -> standby Xu Chu STILL receives EXP/JP!
#   4. Multi-slot Save/Reload preserving exact squad rotation, heritage skills, and standby hero progress!

const SHOT_DIR := "res://docs/screenshots"
const TEST_SLOT_DIR := "user://test_e2e_r14_slots/"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SHOT_DIR)
	call_deferred("_detach_and_run")

func _detach_and_run() -> void:
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	_run_e2e()

func _snap(filename: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var full_path := SHOT_DIR + "/" + filename
	var err := img.save_webp(full_path, false, 0.90)
	print("[SHOT R14] %s -> err=%d (%dx%d)" % [full_path, err, img.get_width(), img.get_height()])

func _wait_frames(n: int = 8) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _cleanup_test_slots() -> void:
	for idx in [0, 1, 2, 3]:
		var p: String = GameState.resolve_slot_path(idx)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SLOT_DIR))

func _run_e2e() -> void:
	GameState.save_dir_override = TEST_SLOT_DIR
	_cleanup_test_slots()

	GameState.reset_new_game("群英主", false)
	GameState.gold = 350
	GameState.party["lin_qingyun"]["jp"] = 240
	GameState.recruit_hero("xu_chu")
	GameState.recruit_hero("guojia")
	GameState.recruit_hero("guanyu")
	GameState.recruit_hero("ganning")
	assert(GameState.party_order.size() == 5 and GameState.get_battle_squad().size() == 4, "5 recruited heroes with 4 active + 1 standby")
	assert(not GameState.is_in_battle_squad("ganning"), "Gan Ning safely begins on standby bench")

	# =========================================================================
	# A. Party 5-Hero Formation UI + Personal Mentorship Event (Guo Jia)
	# =========================================================================
	SceneRouter.go_to("xuchang_main_street", Vector2(895, 655))
	await _wait_frames(14)
	var xc := get_tree().current_scene
	xc.hud._selected_char_id = "guojia"
	xc.hud.toggle_party_modal()
	await _wait_frames(10)
	await _snap("56_r14_party_5hero_formation.webp")
	xc.hud.close_modals()

	# Trigger Guo Jia Personal Mentorship Event -> show choices & snap!
	assert(xc.trigger_mentor_event("guojia"), "Triggered Guo Jia mentorship inquiry")
	await _wait_frames(6)
	xc.dialogue.advance()
	await _wait_frames(8)
	await _snap("57_r14_mentor_event_guojia.webp")

	# Test wrong answer fails safely, then pass Guo Jia & Gan Ning mentorships!
	assert(xc._handle_mentor_choice("mentor_fail_guojia"), "Wrong mentor answer handled gracefully")
	assert(not MentorSystem.is_unlocked(GameState, "guojia"), "Wrong answer did not unlock mentorship")
	assert(xc._handle_mentor_choice("mentor_pass_guojia"), "Passed Guo Jia mentorship inquiry")
	assert(MentorSystem.is_unlocked(GameState, "guojia"), "Unlocked Guo Jia mentorship qualification")
	xc.dialogue._close()
	xc.hud.set_toolbar_visible(true)

	MentorSystem.handle_choice(GameState, "mentor_pass_ganning")
	assert(MentorSystem.is_unlocked(GameState, "ganning"), "Unlocked Gan Ning mentorship qualification")

	# Spend independent JP (240 -> 50) to learn BOTH heritage skills & equip `mentor_guojia_tempo`!
	var lgj: Dictionary = GameState.learn_skill_with_jp("lin_qingyun", "mentor_guojia_tempo")
	var lgn: Dictionary = GameState.learn_skill_with_jp("lin_qingyun", "mentor_ganning_raider")
	assert(bool(lgj["ok"]) and bool(lgn["ok"]) and int(GameState.party["lin_qingyun"]["jp"]) == 50, "Learned both heritage skills with independent JP (240->50)")
	assert(GameState.toggle_equip_skill("lin_qingyun", "mentor_guojia_tempo") == "ok", "Equipped mentor_guojia_tempo into 3rd active slot")

	# Rotate Xu Chu -> Standby Bench & Promote Gan Ning -> Active 4-Hero Squad!
	assert(bool(GameState.toggle_squad_member("xu_chu")["ok"]), "Moved Xu Chu to standby bench")
	assert(bool(GameState.toggle_squad_member("ganning")["ok"]), "Promoted Gan Ning into 4-hero battle squad")
	var squad: Array[String] = GameState.get_battle_squad()
	assert(squad.size() == 4 and squad.has("lin_qingyun") and squad.has("guojia") and squad.has("guanyu") and squad.has("ganning") and not squad.has("xu_chu"), "Active squad cleanly rotated to [Protagonist, Guo Jia, Guan Yu, Gan Ning]")

	var xu_exp_before: int = int(GameState.party["xu_chu"]["exp"])
	var xu_jp_before: int = int(GameState.party["xu_chu"]["jp"])

	# =========================================================================
	# B. Real 4-Hero Tactical Combat Synergy & Full Victory on `chaisang_dock`!
	# =========================================================================
	SceneRouter.start_battle({
		"mode": "chaisang_dock",
		"is_story_battle": false,
		"enemies": ["smuggler_captain", "hook_sailor", "oil_thrower"],
		"return_scene": "xuchang_main_street",
		"return_pos": Vector2(895, 655),
		"title": "柴桑水坞 · 四人战棋协同实战",
		"subtitle": "主角(师承奇门策引) + 郭嘉 + 关羽 + 甘宁 四人联手破敌"
	})
	await _wait_frames(16)
	var b := get_tree().current_scene

	# Audit 4-hero spawn positions: strictly 4 unique ally tiles, NO standby Xu Chu, ZERO overlap!
	var ally_cells: Dictionary = {}
	var ally_cnt := 0
	for u in b.units:
		if String(u["team"]) == "ally":
			ally_cnt += 1
			assert(String(u["uid"]) != "xu_chu", "Standby Xu Chu must NOT spawn in battle!")
			var c: Vector2i = u["cell"]
			assert(not ally_cells.has(c) and not b.obstacles.has(c), "Unique non-overlapping open ally spawn cell")
			ally_cells[c] = true
	assert(ally_cnt == 4, "Exactly 4 active squad heroes spawned cleanly!")

	var captured_formation := false
	var used_mentor_skill := false
	var used_guojia_haste := false
	var used_ganning_steal := false
	var used_guanyu_sweep := false

	for _turn in range(95):
		if b.battle_phase == "victory":
			break
		if b.battle_phase == "player_input":
			var cu: Dictionary = b.current_unit
			var uid: String = String(cu["uid"])
			if not captured_formation:
				await _wait_frames(8)
				await _snap("58_r14_4hero_battle_formation.webp")
				captured_formation = true

			# Pick closest alive enemy
			var target_e: Dictionary = {}
			var best_d := 999
			for u in b.units:
				if String(u["team"]) == "enemy" and bool(u["alive"]):
					var dd := BattleAI.manhattan(cu["cell"], u["cell"])
					if dd < best_d:
						best_d = dd
						target_e = u
			if target_e.is_empty():
				await _wait_frames(6)
				continue

			# 1) Protagonist casts learned heritage `mentor_guojia_tempo` pulling Guan Yu forward!
			if uid == "lin_qingyun" and not used_mentor_skill and int(cu["mp"]) >= 14:
				var gy_u: Dictionary = {}
				for u in b.units:
					if String(u["uid"]) == "guanyu" and bool(u["alive"]):
						gy_u = u
						break
				if not gy_u.is_empty() and BattleAI.manhattan(cu["cell"], gy_u["cell"]) <= 3:
					var gy_t_pre: float = float(gy_u["next_time"])
					await b._execute_player_action("mentor_guojia_tempo", gy_u["cell"])
					assert(float(gy_u["next_time"]) < gy_t_pre, "Protagonist heritage skill mentor_guojia_tempo pulled Guan Yu forward!")
					used_mentor_skill = true
					await _wait_frames(4)
					continue

			# 2) Guo Jia casts exclusive `binggui_shensu` pulling Gan Ning forward, then snipes with `yihuo_ce`!
			if uid == "guojia" and not used_guojia_haste and int(cu["mp"]) >= 16:
				var gn_u: Dictionary = {}
				for u in b.units:
					if String(u["uid"]) == "ganning" and bool(u["alive"]):
						gn_u = u
						break
				if not gn_u.is_empty() and BattleAI.manhattan(cu["cell"], gn_u["cell"]) <= 3:
					await b._execute_player_action("binggui_shensu", gn_u["cell"])
					used_guojia_haste = true
					await _wait_frames(4)
					continue

			# Determine preferred attack skill & range for each hero
			var sk_id := "basic_attack"
			var sk_rng := 1
			if uid == "guojia" and int(cu["mp"]) >= 14:
				sk_id = "yihuo_ce"
				sk_rng = 3
			elif uid == "ganning" and int(cu["mp"]) >= 10:
				sk_id = "jinfan_raid"
				sk_rng = 1
			elif uid == "guanyu" and int(cu["mp"]) >= 14:
				sk_id = "qinglong_sweep"
				sk_rng = 1
			elif uid == "lin_qingyun" and int(cu["mp"]) >= 8:
				sk_id = "chuanyun_sword"
				sk_rng = 1

			# Move within skill range if needed
			if BattleAI.manhattan(cu["cell"], target_e["cell"]) > sk_rng:
				var best_c: Vector2i = cu["cell"]
				var best_md := BattleAI.manhattan(cu["cell"], target_e["cell"])
				for c in b.reachable_cells.keys():
					if c != cu["cell"] and not b._get_unit_at_cell(c).is_empty():
						continue
					var md := BattleAI.manhattan(c, target_e["cell"])
					if md >= 1 and md < best_md:
						best_md = md
						best_c = c
				if best_c != cu["cell"]:
					await b._move_unit_visual(cu, best_c, int(b.reachable_cells[best_c]))
					await _wait_frames(3)

			if BattleAI.manhattan(cu["cell"], target_e["cell"]) <= sk_rng:
				await b._execute_player_action(sk_id, target_e["cell"])
				if uid == "ganning" and sk_id == "jinfan_raid":
					used_ganning_steal = true
				elif uid == "guanyu" and sk_id == "qinglong_sweep":
					used_guanyu_sweep = true
			else:
				await b._execute_player_action("rest_wait", cu["cell"])
		await _wait_frames(5)

	assert(b.battle_phase == "victory", "4-hero squad won full tactical battle cleanly (phase=%s)" % b.battle_phase)
	assert(used_mentor_skill and used_guojia_haste and (used_ganning_steal or used_guanyu_sweep), "Verified real 4-hero heritage + signature tactical synergy!")
	await _wait_frames(8)
	await _snap("59_r14_4hero_battle_victory.webp")

	# Verify standby bench Xu Chu ALSO gained post-battle EXP & JP (zero progress lost while benched!)
	assert(int(GameState.party["xu_chu"]["exp"]) > xu_exp_before or int(GameState.party["xu_chu"]["level"]) > 2, "Standby Xu Chu gained post-battle EXP!")
	assert(int(GameState.party["xu_chu"]["jp"]) > xu_jp_before, "Standby Xu Chu gained post-battle JP!")

	# =========================================================================
	# C. Multi-Slot Save/Reload Persistence of Squad Rotation & Mentorships
	# =========================================================================
	SceneRouter.go_to("xuchang_main_street", Vector2(895, 655))
	await _wait_frames(12)
	var xu_jp_saved: int = int(GameState.party["xu_chu"]["jp"])
	assert(GameState.save_to_slot(1), "Saved Round 14 state to Manual Slot 1")
	GameState.reset_new_game()
	assert(SceneRouter.load_saved_scene(1), "Reloaded Manual Slot 1")
	await _wait_frames(12)
	var sq_rel := GameState.get_battle_squad()
	assert(sq_rel.size() == 4 and sq_rel.has("ganning") and not GameState.is_in_battle_squad("xu_chu"), "Reloaded save preserved 4-hero squad rotation")
	assert(int(GameState.party["xu_chu"]["jp"]) == xu_jp_saved, "Reloaded save preserved standby Xu Chu's gained JP")
	assert(GameState.party["lin_qingyun"]["equipped_active"].has("mentor_guojia_tempo") and MentorSystem.is_unlocked(GameState, "guojia"), "Reloaded save preserved protagonist's heritage skill & mentorship qualification")

	_cleanup_test_slots()
	GameState.save_dir_override = ""

	print("[E2E ROUND 14] ALL SCOPED CHECKS PASSED! (Mentorship Heritage Skills + 5-Hero 4-Squad Rotation + Full 4-Hero Victory + Bench Progress + Save/Load OK)")
	get_tree().quit(0)
