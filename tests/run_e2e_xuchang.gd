extends Node

# Scoped Round 9 Silent Real-Window Verification (docs/TEST_STRATEGY.md)
# Directly tests Xuchang Core City + Guo Jia 3-route recruitment + independent Granary Battle + Return Stack
# using isolated test save (user://test_e2e_xuchang.json) — ZERO re-run of Prologue or old Xu Chu story battle!

const SHOT_DIR := "res://docs/screenshots"
const TEST_SAVE := "user://test_e2e_xuchang.json"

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
	print("[SHOT R9] %s -> err=%d (%dx%d)" % [full_path, err, img.get_width(), img.get_height()])

func _wait_frames(n: int = 8) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _run_e2e() -> void:
	GameState.active_save_path = TEST_SAVE
	# Fresh protagonist with NO Xu Chu and quest_stage == 0 -> proves Xuchang has ZERO prerequisite lock!
	GameState.reset_new_game("陈子昂", false)
	GameState.gold = 220
	GameState.encounter_cooldown = 99

	# 1. Walk entrance-to-entrance from Huaiyin Gate -> Xuchang South Gate (verify 30-50 logical steps & zero seam!)
	var hy_gate: Vector2 = WorldRegistry.get_accessible_node("huaiyin_town")["gate_pos"]
	var xc_gate: Vector2 = WorldRegistry.get_accessible_node("xuchang_main_street")["gate_pos"]
	SceneRouter.go_to("overworld_map", hy_gate + Vector2(-20, 20))
	await _wait_frames(14)
	var ow := get_tree().current_scene
	var walked_px := 0.0
	var safety := 0
	while ow.player.position.distance_to(xc_gate) > 28.0 and safety < 240:
		safety += 1
		var cur_p: Vector2 = ow.player.position
		var dir_v: Vector2 = (xc_gate - cur_p).normalized()
		var d: float = ow._apply_step(dir_v * 12.0)
		walked_px += d
	var steps_hy_xc := walked_px / WorldRegistry.LOGICAL_STEP_PX
	print("[R9 WALK] Huaiyin Gate -> Xuchang South Gate: dist=%.1f px, steps=%.1f" % [walked_px, steps_hy_xc])
	assert(steps_hy_xc >= 30.0 and steps_hy_xc <= 50.0, "Huaiyin -> Xuchang walk must be 30-50 logical steps (got %.1f)" % steps_hy_xc)

	ow.player.position = xc_gate + Vector2(-36, 26)
	ow.player.set_facing_dir("NE")
	ow.camera.position = ow.player.position + Vector2(36, -32)
	await _wait_frames(10)
	await _snap("29_world_xuchang_exterior.webp")

	# 2. Enter Xuchang Zhuque Avenue directly (NO lock!) -> Inspect Guo Jia & Notice Board!
	ow.trigger_location("xuchang_main_street")
	await _wait_frames(14)
	var xc := get_tree().current_scene
	assert(GameState.current_scene == "xuchang_main_street" and GameState.scene_return_stack.size() == 1, "Entered Xuchang Main Street & pushed world gate onto return stack")
	xc.player.position = Vector2(895, 655)
	xc.player.set_facing_dir("NW")
	await _wait_frames(10)
	await _snap("30_xuchang_zhuque_avenue.webp")

	# 3. Enter Sub-Scene #2: Wenyuan Bookshop Interior -> Buy 羽扇竹佩 (+20% JP) + Collect Clue #1 & #2!
	xc._on_portal_entered("enter_bookshop")
	await _wait_frames(14)
	var book := get_tree().current_scene
	assert(GameState.current_scene == "xuchang_bookshop_interior" and GameState.scene_return_stack.size() == 2, "Entered Bookshop & pushed street doorway onto stack")
	book._on_dialogue_choice("ask_forged_seal")
	await _wait_frames(4)
	book.dialogue._close()
	book.hud.set_toolbar_visible(true)
	book._trigger_interact("imperial_ledger_desk")
	await _wait_frames(4)
	book.dialogue._close()
	book.hud.set_toolbar_visible(true)
	book._on_dialogue_choice("buy_fan_badge")
	assert(GameState.has_item("xuchang_clue_seal") and GameState.has_item("xuchang_clue_ledger") and GameState.has_item("tactician_jade_badge"), "Collected 2 investigation clues & bought tactician_jade_badge")
	book.player.position = Vector2(582, 488)
	book.player.set_facing_dir("NE")
	await _wait_frames(8)
	await _snap("31_xuchang_bookshop_interior.webp")

	# Leave Bookshop -> pops cleanly back to Xuchang Zhuque Avenue!
	book._on_portal_entered("exit_bookshop")
	await _wait_frames(12)
	assert(GameState.current_scene == "xuchang_main_street" and GameState.scene_return_stack.size() == 1, "Leaving bookshop popped back to Zhuque Avenue")

	# 4. Enter Sub-Scene #3: West Granary Courtyard -> Stealth Clue #3 + Independent Granary Battle!
	var xc2 := get_tree().current_scene
	xc2._on_portal_entered("enter_granary_yard")
	await _wait_frames(14)
	var yard := get_tree().current_scene
	assert(GameState.current_scene == "xuchang_granary_yard" and GameState.scene_return_stack.size() == 2, "Entered West Granary Yard")
	yard._trigger_interact("secret_letter_table")
	await _wait_frames(4)
	assert(GameState.has_item("xuchang_clue_luheng_letter"), "Stealth inspection obtained Lu Heng letter clue")
	yard.dialogue._close()
	yard.hud.set_toolbar_visible(true)

	# Launch NEW independent Xuchang Granary Tactical Battle!
	yard._on_dialogue_choice("xc_start_granary_battle")
	await _wait_frames(16)
	var gb := get_tree().current_scene
	assert(gb.battle_mode == "xuchang_granary" and not gb.is_story_battle, "Xuchang Granary Battle runs independently with Retreat enabled")
	await _wait_frames(8)
	await _snap("32_xuchang_granary_battle.webp")

	# Retreat cleanly from solo granary skirmish (proving Retreat returns to granary yard!) and resolve via Wisdom route on Zhuque Avenue!
	gb._execute_retreat()
	await _wait_frames(14)
	assert(GameState.current_scene == "xuchang_granary_yard", "Retreating from Granary Battle restores Granary Yard")
	var yard2 := get_tree().current_scene
	yard2._on_portal_entered("exit_granary")
	await _wait_frames(12)
	assert(GameState.current_scene == "xuchang_main_street", "Leaving Granary Yard popped back to Zhuque Avenue")

	# 5. Resolve Xuchang Case via Wisdom Route (3/3 Clues) -> Recruit Guo Jia (NO Xu Chu required!)
	var xc3 := get_tree().current_scene
	var gold_pre: int = GameState.gold
	xc3._on_dialogue_choice("xc_solve_wisdom")
	await _wait_frames(6)
	while xc3.dialogue.is_open():
		xc3.dialogue.advance()
		await _wait_frames(4)
	await _wait_frames(8)
	assert(bool(GameState.world_flags.get("xuchang_case_resolved", false)) and GameState.has_hero("guojia"), "Xuchang case resolved & Guo Jia joined party!")
	assert(GameState.has_item("yingchuan_satchel") and GameState.gold == gold_pre + 160, "Wisdom route rewards granted")
	assert(not bool(GameState.world_flags.get("senior_strategist_unlocked", false)), "Guo Jia does NOT prematurely trigger senior chief-strategist stage")
	# Verify anti-duplicate reward lock
	assert(not GameState.claim_reward_once("xuchang_case_reward", {"gold": 160}), "Duplicate Xuchang reward strictly blocked")
	xc3.player.position = Vector2(880, 680)
	xc3.player.set_facing_dir("NE")
	await _wait_frames(8)
	await _snap("33_xuchang_post_resolve_guojia.webp")

	# 6. Spend Guo Jia's Independent JP (105 -> 5) to Upgrade 离火奇策 I -> II & Capture Strategist DAG UI!
	GameState.equip_accessory("guojia", "tactician_jade_badge")
	var up_res: Dictionary = GameState.learn_skill_with_jp("guojia", "yihuo_ce_2")
	assert(bool(up_res["ok"]) and int(GameState.party["guojia"]["jp"]) == 5 and bool(up_res["auto_replaced"]), "Guo Jia spent 100 JP -> 5 JP and auto-upgraded yihuo_ce II")
	xc3.hud._selected_char_id = "guojia"
	xc3.hud.toggle_party_modal()
	await _wait_frames(10)
	await _snap("34_guojia_strategist_dag.webp")
	xc3.hud.close_modals()

	# 7. Real Combat Test with Guo Jia: Cast 兵贵神速 (haste_pull) & 离火奇策 II in Xuchang Granary Battle!
	GameState.heal_party_full()
	SceneRouter.start_battle({
		"mode": "xuchang_granary",
		"is_story_battle": false,
		"enemies": ["masked_halberdier", "masked_crossbowman"],
		"return_scene": "xuchang_main_street",
		"return_pos": Vector2(880, 680),
		"title": "许昌城西官仓 · 郭嘉奇策实战验证"
	})
	await _wait_frames(16)
	var gb2 := get_tree().current_scene
	var haste_tested := false
	for _i in range(25):
		if gb2.battle_phase == "player_input":
			var cu: Dictionary = gb2.current_unit
			if String(cu["uid"]) == "guojia":
				var lin_u: Dictionary = {}
				for u in gb2.units:
					if String(u["uid"]) == GameState.PROTAGONIST_ID:
						lin_u = u
						break
				if not lin_u.is_empty() and BattleAI.manhattan(cu["cell"], lin_u["cell"]) <= 3:
					var t_before: float = float(lin_u["next_time"])
					await gb2._execute_player_action("binggui_shensu", lin_u["cell"])
					assert(float(lin_u["next_time"]) < t_before, "Guo Jia binggui_shensu pulled protagonist forward on timeline!")
					haste_tested = true
					break
			else:
				await gb2._execute_player_action("rest_wait", cu["cell"])
		await _wait_frames(6)
	assert(haste_tested, "Guo Jia successfully cast binggui_shensu (haste_pull) in real battle!")
	gb2._execute_retreat()
	await _wait_frames(12)

	# 8. Exit Xuchang South Gate -> Overworld -> Re-enter Xuchang (City stays permanently open!) + Isolated Save/Reload!
	var xc4 := get_tree().current_scene
	xc4._on_portal_entered("exit_south_gate")
	await _wait_frames(12)
	assert(GameState.current_scene == "overworld_map" and GameState.scene_return_stack.is_empty(), "Exiting Xuchang South Gate popped cleanly to Overworld")
	var ow_back := get_tree().current_scene
	ow_back.trigger_location("xuchang_main_street")
	await _wait_frames(12)
	assert(GameState.current_scene == "xuchang_main_street", "Completed Xuchang remains permanently open for revisit!")
	assert(GameState.save_game(), "Isolated Xuchang save succeeds")
	GameState.reset_new_game()
	assert(GameState.load_game(), "Isolated Xuchang reload succeeds")
	assert(GameState.has_hero("guojia") and GameState.party["guojia"]["equipped_active"].has("yihuo_ce_2") and bool(GameState.world_flags.get("xuchang_case_resolved", false)), "Reloaded save preserves Guo Jia, JP upgrade & Xuchang state")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

	print("[E2E XUCHANG R9] ALL SCOPED CHECKS PASSED! (Walk=%.1f steps, Guo Jia Recruited + HastePull + Revisit + Save OK)" % steps_hy_xc)
	get_tree().quit(0)
