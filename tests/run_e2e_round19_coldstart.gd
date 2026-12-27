extends Node

# Round 19 True Cold-Start Player Walkthrough & Battle AoE Floating-Text Anti-Overlap Verification
# ZERO preset quest flags! Walks the exact new-player journey:
#   Main Menu -> Custom Chinese Naming ("云游子") -> Opening Storyboard -> Cloud Valley Observatory
#   -> Prologue Awakening Choice (Wisdom) -> Starter Kit Grant -> Natural Walk SE to Exit Stairs
#   -> Overworld Map First-Step Guide & Real Walk to Huaiyin Gate -> Huaiyin Town -> Zuiyue Tavern
#   -> Recruit Xu Chu -> Manual Save Slot 1 -> Main Menu Cold Reset -> Continue Reload Verification
#   -> Battle AoE Floating-Text Non-Overlap & Legibility Audit!

const SHOT_DIR := "res://docs/screenshots"
const TEST_SLOT_DIR := "user://test_e2e_r19_slots/"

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
	print("[SHOT R19] %s -> err=%d (%dx%d)" % [full_path, err, img.get_width(), img.get_height()])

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

	# =========================================================================
	# 1. TRUE COLD START: Main Menu -> Custom Chinese Name -> Opening -> Cloud Valley
	# =========================================================================
	SceneRouter.go_to("main_menu")
	await _wait_frames(12)
	var mm := get_tree().current_scene
	mm.open_naming_modal()
	await _wait_frames(4)
	mm.set_name_text("云游子")
	assert(mm.confirm_start_new_game(false), "True cold-start naming succeeded for 云游子")
	await _wait_frames(12)

	var op := get_tree().current_scene
	assert(op.current_index == 0, "Entered Opening Storyboard at S01")
	op.advance_beat()
	await _wait_frames(4)
	op.skip_opening()
	await _wait_frames(16)

	# =========================================================================
	# 2. Cloud Valley Observatory: Awakening Choice + Starter Kit + First-Step Guide
	# =========================================================================
	var cv := get_tree().current_scene
	assert(GameState.current_scene == "cloud_valley_observatory", "Arrived cleanly in Cloud Valley Observatory")
	assert(not GameState.prologue_completed, "Prologue starts genuinely incomplete (no preset flags)")
	assert(GameState.get_quest_objective().contains("云谷"), "HUD objective accurately reflects Cloud Valley awakening")
	assert(cv.dialogue.is_open(), "Awakening intro dialogue opened automatically")
	assert(not cv._guide_panel.visible, "First-step guide auto-hides while awakening dialogue is open")

	# Advance awakening lines to first virtue choice & pick Wisdom ("cv_q_wisdom")
	for _i in range(6):
		if cv.dialogue._waiting_choice:
			break
		cv.dialogue.advance()
		await _wait_frames(2)
	assert(cv.dialogue._waiting_choice, "Reached first prologue Virtue choice")
	cv.dialogue._close()
	cv.hud.set_toolbar_visible(true)
	cv._on_dialogue_choice("cv_q_wisdom")
	await _wait_frames(4)
	for _i in range(8):
		if not cv.dialogue.is_open():
			break
		cv.dialogue.advance()
		await _wait_frames(2)
	await _wait_frames(6)

	assert(GameState.claimed_rewards.has("cv_starter_kit") and GameState.gold == 180, "Starter kit granted cleanly after first prologue choice")
	assert(GameState.wisdom == 13, "Wisdom choice cleanly applied (+3 -> 13)")
	assert(cv._guide_panel.visible, "First-step controls guide visible once player regains control")
	await _snap("76_r19_coldstart_cloud_valley_guide.webp")

	# =========================================================================
	# 3. Natural Walk Out of Cloud Valley Spawn -> Overworld Map -> Walk to Huaiyin Town
	# =========================================================================
	# Walk step-by-step from spawn (780, 585) SE to stairs portal (1140, 730) using real collision checks!
	var exited_cv := false
	for _step in range(80):
		if get_tree().current_scene != cv:
			exited_cv = true
			break
		var target_pt := Vector2(1140, 730)
		var dv: Vector2 = (target_pt - cv.player.position).normalized()
		var nxt: Vector2 = cv.player.position + dv * 12.0
		if not cv._is_blocked(nxt):
			cv.player.position = nxt
			cv.player.set_facing_vec(dv)
		else:
			# Step slightly south around any prop edge naturally
			cv.player.position += Vector2(0, 12.0)
		for po in cv.portals:
			if Rect2(po["rect"]).has_point(cv.player.position):
				cv._on_portal_entered(String(po["id"]))
				exited_cv = true
				break
		if exited_cv:
			break
	await _wait_frames(16)
	assert(exited_cv and GameState.current_scene == "overworld_map" and GameState.prologue_completed, "Naturally walked out of Cloud Valley into Overworld Map")
	assert(bool(GameState.world_flags.get("ow_first_guide_seen", false)), "First-visit overworld onboarding toast triggered")

	# Walk naturally across Overworld from Cloud Valley gate SE to Huaiyin Town gate
	var ow := get_tree().current_scene
	var hy_gate: Vector2 = WorldRegistry.get_accessible_node("huaiyin_town")["gate_pos"]
	var walked_px := 0.0
	for _w in range(200):
		if ow.player.position.distance_to(hy_gate) <= 28.0:
			break
		var dv2: Vector2 = (hy_gate - ow.player.position).normalized()
		walked_px += ow._apply_step(dv2 * 14.0)
	assert(walked_px >= 600.0 and ow.player.position.distance_to(hy_gate) <= 36.0, "Naturally walked across overworld to Huaiyin Town gate")
	ow._interact_nearest_gate()
	await _wait_frames(14)

	# =========================================================================
	# 4. Real Huaiyin Town Quest Start & Genuine Xu Chu Recruitment (Zero Preset Flags!)
	# =========================================================================
	var hy := get_tree().current_scene
	assert(GameState.current_scene == "huaiyin_town", "Entered Huaiyin Town through real overworld gate")
	hy._trigger_interact("elder_zhou")
	await _wait_frames(4)
	hy._on_dialogue_choice("zhou_accept_benevolent")
	hy.dialogue._close()
	hy.hud.set_toolbar_visible(true)
	assert(GameState.quest_stage == 1, "Accepted Elder Zhou quest genuinely")

	# Enter Zuiyue Tavern & recruit Xu Chu via real dialogue choice
	hy._on_portal_entered("enter_tavern")
	await _wait_frames(14)
	var tav := get_tree().current_scene
	assert(GameState.current_scene == "zuiyue_tavern", "Entered Zuiyue Tavern cleanly without doorway bounce-back!")
	tav._trigger_interact("xu_chu")
	await _wait_frames(4)
	tav._on_dialogue_choice("route_diplomacy")
	await _wait_frames(8)
	assert(GameState.has_hero("xu_chu") and GameState.quest_stage == 2 and GameState.route_choice == "diplomacy", "Genuinely recruited Xu Chu in Zuiyue Tavern from true cold start!")
	await _snap("77_r19_coldstart_huaiyin_recruit.webp")
	tav.dialogue._close()
	tav.hud.set_toolbar_visible(true)

	# =========================================================================
	# 5. Manual Save -> True Cold Reset -> Main Menu Continue Restore Verification
	# =========================================================================
	assert(GameState.save_to_slot(1), "Saved cold-start progress to Manual Slot 1")
	SceneRouter.go_to("main_menu")
	await _wait_frames(12)
	mm = get_tree().current_scene
	# Simulate fresh process restart: clear runtime GameState before clicking Continue!
	GameState.reset_new_game("空白初始", true)
	assert(GameState.player_name == "空白初始" and not GameState.has_hero("xu_chu"), "Simulated cold process restart")
	mm.refresh_save_buttons()
	await _wait_frames(6)
	assert(mm._btn_cont.text.contains("云游子"), "Title Continue button shows custom cold-start player name")
	await _snap("78_r19_coldstart_title_continue.webp")

	assert(SceneRouter.load_saved_scene(-1), "Loaded saved cold-start journey via Main Menu Continue")
	await _wait_frames(14)
	assert(GameState.player_name == "云游子" and GameState.prologue_completed and GameState.has_hero("xu_chu") and GameState.wisdom == 27, "Cold restart restored custom name, prologue state, Xu Chu & exact virtues (10+3+2+12=27)!")

	# =========================================================================
	# 6. Battle AoE Floating-Text Anti-Overlap & Legibility Verification!
	# =========================================================================
	GameState.recruit_hero("xunyu")
	GameState.recruit_hero("lusu")
	GameState.recruit_hero("guojia")
	if not GameState.is_in_battle_squad("lusu"):
		GameState.toggle_squad_member("xu_chu")
		GameState.toggle_squad_member("lusu")
	SceneRouter.start_battle({
		"mode": "wild",
		"biome": "yangtze_riverbank",
		"region_id": "yangtze_riverbank",
		"is_story_battle": false,
		"enemies": ["hook_sailor", "oil_thrower", "blade_bandit"],
		"return_scene": "huaiyin_town",
		"return_pos": Vector2(930, 650),
		"title": "柴桑江岸 · 群体策术浮字错层验收",
		"subtitle": "验证「清议明心」群体护阵与火油引爆浮字零重叠、深底高辨识"
	})
	await _wait_frames(18)
	var bt := get_tree().current_scene
	var xy_u: Dictionary = {}
	var ls_u: Dictionary = {}
	var en_u: Dictionary = {}
	for u in bt.units:
		if String(u["uid"]) == "xunyu": xy_u = u
		elif String(u["uid"]) == "lusu": ls_u = u
		elif String(u["team"]) == "enemy" and en_u.is_empty(): en_u = u
	xy_u["cell"] = Vector2i(1, 2)
	bt.unit_nodes[String(xy_u["uid"])].position = bt.cell_to_screen(Vector2i(1, 2))
	en_u["cell"] = Vector2i(3, 2)
	bt.unit_nodes[String(en_u["uid"])].position = bt.cell_to_screen(Vector2i(3, 2))

	# Trigger 4-ally AoE skill + ranged diplomatic strike next to live Fire-Oil Barrel simultaneously!
	await bt._apply_skill_effect(xy_u, DataRegistry.get_skill("qingyi_cleanse"), Vector2i(xy_u["cell"]))
	await bt._apply_skill_effect(ls_u, DataRegistry.get_skill("hezhong_mediate"), Vector2i(en_u["cell"]))
	await _wait_frames(6)

	# Assert ZERO bounding-box intersections across all active floating pills!
	var overlap_pairs := 0
	var rects: Array = bt._active_float_rects
	for i in range(rects.size()):
		for j in range(i + 1, rects.size()):
			if Rect2(rects[i]["rect"]).intersects(Rect2(rects[j]["rect"])):
				overlap_pairs += 1
	assert(rects.size() >= 5 and overlap_pairs == 0, "All %d simultaneous AoE/barrel floating pills have ZERO overlaps (overlaps=%d)" % [rects.size(), overlap_pairs])
	await _snap("79_r19_battle_floating_text_clean.webp")

	_cleanup_test_slots()
	print("[E2E ROUND 19 COLD-START] ALL CHECKS PASSED! (floats=%d, overlaps=%d)" % [rects.size(), overlap_pairs])
	get_tree().quit(0)
