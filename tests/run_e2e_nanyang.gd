extends Node

# Scoped Round 10 Silent Real-Window Verification (docs/TEST_STRATEGY.md)
# 1. Verifies BOTH Round 9 ground visual fixes:
#    - 35_fix_xuchang_dry_avenue.webp (NO misplaced canal cutting flagstones)
#    - 36_fix_granary_ungridded_battle.webp (NO double floor-grid clash under 8x6 tactical board)
# 2. Tests NEW Shu-line city Nanyang / Wan City + Wan West Post (NO prerequisite lock!),
#    real entrance-to-entrance walk (30-50 logical steps, zero overworld seams),
#    distinct Xieliang fugitive predicament (Guest Ally Guan Yu tactical battle + Petition resolution),
#    post-resolution revisit state (bounty removed, shop unlocked), upgraded 3-Faction Journal (见闻志),
#    anti-duplicate reward lock, Return Stack, and isolated save/reload!

const SHOT_DIR := "res://docs/screenshots"
const TEST_SAVE := "user://test_e2e_nanyang.json"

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
	print("[SHOT R10] %s -> err=%d (%dx%d)" % [full_path, err, img.get_width(), img.get_height()])

func _wait_frames(n: int = 8) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _run_e2e() -> void:
	GameState.active_save_path = TEST_SAVE
	# Fresh protagonist with NO Xu Chu, NO Guo Jia, quest_stage == 0 -> ZERO prerequisite lock!
	GameState.reset_new_game("周子敬", false)
	GameState.gold = 260
	GameState.benevolence = 10
	GameState.encounter_cooldown = 99

	# =========================================================================
	# A. Verify Round 9 Ground Visual Fixes (Dry Xuchang Avenue + Un-gridded Granary Battle)
	# =========================================================================
	SceneRouter.go_to("xuchang_main_street", Vector2(895, 655))
	await _wait_frames(14)
	var xc_fix := get_tree().current_scene
	xc_fix.player.set_facing_dir("NW")
	await _wait_frames(8)
	await _snap("35_fix_xuchang_dry_avenue.webp")

	SceneRouter.start_battle({
		"mode": "xuchang_granary",
		"is_story_battle": false,
		"enemies": ["masked_halberdier", "masked_crossbowman"],
		"return_scene": "overworld_map",
		"return_pos": WorldRegistry.get_accessible_node("huaiyin_town")["gate_pos"],
		"title": "许昌城西官仓 · 无双层网格地表验证"
	})
	await _wait_frames(16)
	var gb_fix := get_tree().current_scene
	await _wait_frames(8)
	await _snap("36_fix_granary_ungridded_battle.webp")
	gb_fix._execute_retreat()
	await _wait_frames(14)

	# =========================================================================
	# B. Free Walk Huaiyin Gate -> Nanyang South Gate (30-50 Steps, Zero Seam!)
	# =========================================================================
	var hy_gate: Vector2 = WorldRegistry.get_accessible_node("huaiyin_town")["gate_pos"]
	var ny_gate: Vector2 = WorldRegistry.get_accessible_node("nanyang_main_street")["gate_pos"]
	SceneRouter.go_to("overworld_map", hy_gate + Vector2(-10, 12))
	await _wait_frames(14)
	var ow := get_tree().current_scene
	var walked_px := 0.0
	var safety := 0
	while ow.player.position.distance_to(ny_gate) > 28.0 and safety < 260:
		safety += 1
		var cur_p: Vector2 = ow.player.position
		var dir_v: Vector2 = (ny_gate - cur_p).normalized()
		var d: float = ow._apply_step(dir_v * 12.0)
		walked_px += d
	var steps_hy_ny := walked_px / WorldRegistry.LOGICAL_STEP_PX
	print("[R10 WALK] Huaiyin Gate -> Nanyang South Gate: dist=%.1f px, steps=%.1f" % [walked_px, steps_hy_ny])
	assert(steps_hy_ny >= 30.0 and steps_hy_ny <= 50.0, "Huaiyin -> Nanyang walk must be 30-50 logical steps (got %.1f)" % steps_hy_ny)

	ow.player.position = ny_gate + Vector2(36, 26)
	ow.player.set_facing_dir("NW")
	ow.camera.position = ow.player.position + Vector2(-30, -32)
	await _wait_frames(10)
	await _snap("37_world_nanyang_exterior.webp")

	# =========================================================================
	# C. Enter Nanyang Main Street (Stage 1: Bounty Poster + Xieliang Victim Petition)
	# =========================================================================
	ow.trigger_location("nanyang_main_street")
	await _wait_frames(14)
	var ny := get_tree().current_scene
	assert(GameState.current_scene == "nanyang_main_street" and GameState.scene_return_stack.size() == 1, "Entered Nanyang Main Street & pushed world gate onto return stack")

	# Inspect Hedong bounty notice & receive blood-stained petition (+4 benevolence -> 14!)
	ny._trigger_interact("bounty_poster")
	await _wait_frames(4)
	assert(bool(GameState.world_flags.get("nanyang_saw_bounty", false)), "Inspected Hedong bounty poster")
	ny.dialogue._close()
	ny.hud.set_toolbar_visible(true)

	ny._on_dialogue_choice("take_xieliang_petition")
	await _wait_frames(6)
	assert(GameState.has_item("xieliang_petition") and GameState.benevolence >= 14, "Obtained xieliang_petition & benevolence reached >= 14")
	ny.player.position = Vector2(855, 625)
	ny.player.set_facing_dir("NW")
	await _wait_frames(8)
	await _snap("38_nanyang_main_street.webp")

	# =========================================================================
	# D. Enter Wan West Post (Stage 2: Guest Ally Guan Yu Tactical Battle + Petition Resolution)
	# =========================================================================
	ny._on_portal_entered("enter_west_post")
	await _wait_frames(14)
	var post := get_tree().current_scene
	assert(GameState.current_scene == "nanyang_west_post" and GameState.scene_return_stack.size() == 2, "Entered Wan West Post & pushed Nanyang west gate onto return stack")

	# 1) Launch Path A pursuit battle to test controllable Guest Ally Guan Yu BEFORE formal recruitment!
	assert(not GameState.has_hero("guanyu"), "Guan Yu is NOT yet in permanent party before battle")
	post._on_dialogue_choice("gy_path_fight")
	await _wait_frames(16)
	var nb := get_tree().current_scene
	assert(nb.battle_mode == "nanyang_pursuit" and not nb.is_story_battle, "Nanyang Pursuit battle launched cleanly")

	# Verify Guest Ally Guan Yu spawned on ally team!
	var found_guest_gy := false
	for u in nb.units:
		if String(u["uid"]) == "guanyu" and String(u["team"]) == "ally":
			found_guest_gy = true
			break
	assert(found_guest_gy, "Guest Ally Guan Yu spawned as controllable ally in nanyang_pursuit battle!")

	# Wait until Guan Yu or protagonist acts, snap live tactical battle with Guest Ally Guan Yu, & test Qinglong Sweep!
	var gy_acted := false
	for _step in range(18):
		if nb.battle_phase == "player_input":
			var cu: Dictionary = nb.current_unit
			if String(cu["uid"]) == "guanyu":
				await _wait_frames(6)
				await _snap("39_nanyang_guest_guanyu_battle.webp")
				# Find closest enemy and move/attack or cast qinglong_sweep
				var best_e: Dictionary = {}
				var best_d := 999
				for u in nb.units:
					if String(u["team"]) == "enemy" and bool(u["alive"]):
						var dd := BattleAI.manhattan(cu["cell"], u["cell"])
						if dd < best_d:
							best_d = dd
							best_e = u
				if not best_e.is_empty():
					# Move adjacent if needed using precomputed nb.reachable_cells
					var move_cell: Vector2i = cu["cell"]
					var m_best := best_d
					for c in nb.reachable_cells.keys():
						if c != cu["cell"] and not nb._get_unit_at_cell(c).is_empty():
							continue
						var md := BattleAI.manhattan(c, best_e["cell"])
						if md < m_best and md >= 1:
							m_best = md
							move_cell = c
					if move_cell != cu["cell"]:
						await nb._move_unit_visual(cu, move_cell, int(nb.reachable_cells[move_cell]))
						await _wait_frames(6)
					if BattleAI.manhattan(cu["cell"], best_e["cell"]) <= 1:
						var hp_before: int = int(best_e["hp"])
						await nb._execute_player_action("qinglong_sweep", best_e["cell"])
						assert(int(best_e["hp"]) < hp_before, "Guest Ally Guan Yu qinglong_sweep damaged Hedong pursuer!")
						gy_acted = true
						break
					else:
						await nb._execute_player_action("rest_wait", cu["cell"])
						gy_acted = true
						break
			else:
				await nb._execute_player_action("rest_wait", cu["cell"])
		await _wait_frames(6)
	assert(gy_acted, "Guest Ally Guan Yu acted cleanly in tactical battle!")

	# Retreat cleanly back to Wan West Post, then resolve via Path B (冤状昭雪 — peaceful petition!)
	nb._execute_retreat()
	await _wait_frames(14)
	assert(GameState.current_scene == "nanyang_west_post", "Retreating from Nanyang Pursuit restores Wan West Post")
	var post2 := get_tree().current_scene
	assert(post2._can_resolve_by_petition(), "Petition path available with xieliang_petition + benevolence >= 14")

	var gold_pre: int = GameState.gold
	post2._on_dialogue_choice("gy_path_petition")
	await _wait_frames(6)
	while post2.dialogue.is_open():
		post2.dialogue.advance()
		await _wait_frames(4)
	await _wait_frames(8)

	assert(bool(GameState.world_flags.get("nanyang_guanyu_resolved", false)) and GameState.has_hero("guanyu"), "Guan Yu recruited via Xieliang Petition resolution!")
	assert(GameState.has_item("yidan_jade_pendant") and GameState.gold == gold_pre + 150, "Petition rewards (150 gold + yidan_jade_pendant) granted")
	assert(not GameState.claim_reward_once("nanyang_guanyu_oath_reward", {"gold": 150}), "Duplicate Guan Yu oath reward strictly blocked")
	assert(not bool(GameState.get_faction_progress()["shu"]["strategist_unlocked"]), "Zhuge Liang senior strategist does NOT unlock prematurely with 1 Shu hero")

	# Buy 春秋竹简 at post-resolution West Post Innkeeper shop!
	post2._on_dialogue_choice("buy_chunqiu")
	await _wait_frames(4)
	assert(GameState.has_item("chunqiu_scroll_charm"), "Post-resolution West Post shop sells chunqiu_scroll_charm")

	# Spend Guan Yu's independent JP (110 + 90 petition JP -> upgrade qinglong_sweep I -> II!)
	var gy_up: Dictionary = GameState.learn_skill_with_jp("guanyu", "qinglong_sweep_2")
	assert(bool(gy_up["ok"]) and bool(gy_up["auto_replaced"]), "Guan Yu upgraded qinglong_sweep I -> II with independent JP")

	# =========================================================================
	# E. Return to Nanyang Main Street (Verify Revisit Changes) + Upgraded 3-Faction Journal!
	# =========================================================================
	post2._on_portal_entered("exit_to_nanyang")
	await _wait_frames(12)
	assert(GameState.current_scene == "nanyang_main_street" and GameState.scene_return_stack.size() == 1, "Leaving Wan West Post popped cleanly back to Nanyang Main Street")
	var ny2 := get_tree().current_scene
	assert(ny2._bounty_label.text.contains("已揭除") and not ny2._npc_bailiff.visible, "Post-event Nanyang removes bounty notice and dismisses pursuit bailiff!")

	# Open Upgraded 3-Faction Journal (见闻志) and capture screenshot!
	ny2.hud.toggle_journal_modal()
	await _wait_frames(10)
	await _snap("40_journal_faction_progress.webp")
	ny2.hud.close_modals()

	# Exit Nanyang South Gate -> Overworld -> Re-enter Nanyang -> Isolated Save & Reload!
	ny2._on_portal_entered("exit_south_gate")
	await _wait_frames(12)
	assert(GameState.current_scene == "overworld_map" and GameState.scene_return_stack.is_empty(), "Exiting Nanyang South Gate popped cleanly to Overworld")
	var ow2 := get_tree().current_scene
	ow2.trigger_location("nanyang_main_street")
	await _wait_frames(12)
	assert(GameState.current_scene == "nanyang_main_street", "Completed Nanyang remains permanently open for revisit!")

	assert(GameState.save_game(), "Isolated Nanyang save succeeds")
	GameState.reset_new_game()
	assert(GameState.load_game(), "Isolated Nanyang reload succeeds")
	assert(GameState.has_hero("guanyu") and GameState.party["guanyu"]["equipped_active"].has("qinglong_sweep_2") and bool(GameState.world_flags.get("nanyang_guanyu_resolved", false)), "Reloaded save preserves Guan Yu, JP upgrade & Nanyang state")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

	print("[E2E NANYANG R10] ALL SCOPED CHECKS PASSED! (Walk=%.1f steps, Fixed Grounds + Guest Ally Guan Yu + Petition Recruit + 3-Faction Journal + Revisit + Save OK)" % steps_hy_ny)
	get_tree().quit(0)
