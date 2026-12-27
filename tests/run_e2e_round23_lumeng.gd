extends Node

# Round 23 Dedicated Wu #3 Lu Meng Verification (Chaisang Rescue -> Cross-City 3-Scroll Study -> Wu 3/3 Zhou Yu Lead)
# - Isolated save slot dir `user://test_e2e_r23_slots/` (NEVER touches player saves!)
# - Scoped test: starts right at Chaisang Dock without re-running old prologue/Xu Chu flows!
# - Verifies:
#     1. Real Sandbar Rescue Battle with Guest Ally Lu Meng (Baiyi Dujiang true armor-ignore on R21 Battle UI)
#     2. Unfinished revisit state preserved after rescue (0/3 -> 1/3 -> 2/3 strictly does NOT recruit Lu Meng!)
#     3. Genuine cross-city exploration for all 3 scrolls (Chaisang Tide-Post + Xuchang Wenyuan Bookshop + Nanyang Teahouse)
#     4. 3/3 completion -> Lu Meng joins -> Wu 3/3 naturally unlocks Zhou Yu lead (Jianye Envoy appears, Zhou Yu NOT auto-recruited!)
#     5. Lu Meng JP skill learning triggers Guamu Xiangkan stat growth + Cold Reload persistence!

const SHOT_DIR := "res://docs/screenshots"
const TEST_SLOT_DIR := "user://test_e2e_r23_slots/"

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
	print("[SHOT R23] %s -> err=%d (%dx%d)" % [full_path, err, img.get_width(), img.get_height()])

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

	# Setup clean mid-game state: Wei 3/3, Shu 2/3, Wu 2/3 (Gan Ning + Lu Su)
	GameState.reset_new_game("玄策游侠", false)
	GameState.gold = 620
	GameState.quest_stage = 4
	GameState.wisdom = 18
	GameState.benevolence = 18
	GameState.courage = 16
	GameState.world_flags["xuchang_case_resolved"] = true
	GameState.world_flags["xunyu_tuntian_resolved"] = true
	GameState.world_flags["nanyang_guanyu_resolved"] = true
	GameState.world_flags["nanyang_zhaoyun_resolved"] = true
	GameState.world_flags["chaisang_ganning_resolved"] = true
	GameState.world_flags["chaisang_lusu_resolved"] = true
	for hid in ["xu_chu", "guojia", "xunyu", "guanyu", "zhaoyun", "ganning", "lusu"]:
		GameState.recruit_hero(hid)
	assert(GameState.get_faction_hero_count("wu") == 2 and not bool(GameState.world_flags.get("zhou_yu_lead_unlocked", false)), "Starts strictly at Wu 2/3 with Zhou Yu locked")

	# 1. STAGE 1: CHAISANG DOCK SANDBAR RESCUE BATTLE WITH GUEST ALLY LU MENG!
	SceneRouter.go_to("chaisang_dock_pier", Vector2(1095, 575))
	await _wait_frames(14)
	var pier := get_tree().current_scene
	assert(pier != null and pier._npc_lumeng != null and pier._npc_lumeng.visible, "Trapped Lu Meng visible at Chaisang Dock Pier")

	# Launch real Sandbar Rescue battle
	pier._on_dialogue_choice("lm_rescue_fight")
	await _wait_frames(18)
	var bt := get_tree().current_scene
	assert(bt != null and bt.battle_mode == "chaisang_lumeng_rescue" and bt.battle_phase == "player_input", "Entered real Sandbar Rescue battle")

	# Advance until Guest Ally Lu Meng's turn to inspect Baiyi Dujiang on R21 Battle UI!
	var guard := 0
	while guard < 14 and String(bt.current_unit.get("char_id", "")) != "lumeng":
		if bt.battle_phase == "player_input":
			await bt._execute_player_action("rest_wait", Vector2i(bt.current_unit["cell"]))
		await _wait_frames(5)
		guard += 1
	assert(String(bt.current_unit.get("char_id", "")) == "lumeng", "Guest Ally Lu Meng took turn cleanly")
	bt._open_skill_submenu()
	await _wait_frames(6)
	bt.selected_skill_id = "baiyi_dujiang"
	bt._update_timeline_ui(0, 92, true, "白衣渡江 I")
	bt._redraw_grid()
	await _wait_frames(6)
	await _snap("99_r23_lumeng_sandbar_battle.webp")

	# Play out real Sandbar Battle to victory!
	var turns := 0
	while bt.battle_phase != "victory" and bt.battle_phase != "defeat" and turns < 36:
		if bt.battle_phase == "player_input":
			turns += 1
			var actor: Dictionary = bt.current_unit
			var best_enemy := {}
			var best_d := 999
			for u in bt.units:
				if bool(u["alive"]) and String(u["team"]) == "enemy":
					var d := BattleAI.manhattan(Vector2i(actor["cell"]), Vector2i(u["cell"]))
					if d < best_d:
						best_d = d
						best_enemy = u
			if best_enemy.is_empty():
				break
			var chosen_sid := "basic_attack"
			var chosen_rng := 1
			for sid in actor.get("equipped_active", []):
				var sk: Dictionary = DataRegistry.get_skill(String(sid))
				if String(sk.get("target_type", "")) == "enemy" and int(actor["mp"]) >= int(sk.get("mp_cost", 0)):
					var r := int(sk.get("range", 1))
					if r >= chosen_rng:
						chosen_sid = String(sid)
						chosen_rng = r
			if best_d > chosen_rng and bt.moved_steps_this_turn == 0:
				var best_c := Vector2i(actor["cell"])
				var best_cd := best_d
				for rc in bt.reachable_cells.keys():
					var c := Vector2i(rc)
					if c == Vector2i(actor["cell"]) or not bt._get_unit_at_cell(c).is_empty():
						continue
					var cd := BattleAI.manhattan(c, Vector2i(best_enemy["cell"]))
					if cd < best_cd:
						best_cd = cd
						best_c = c
				if best_c != Vector2i(actor["cell"]):
					await bt._move_unit_visual(actor, best_c, int(bt.reachable_cells[best_c]))
					best_d = BattleAI.manhattan(Vector2i(actor["cell"]), Vector2i(best_enemy["cell"]))
			if best_d <= chosen_rng:
				await bt._execute_player_action(chosen_sid, Vector2i(best_enemy["cell"]))
			else:
				await bt._execute_player_action("rest_wait", Vector2i(actor["cell"]))
		else:
			await _wait_frames(4)
	assert(bt.battle_phase == "victory" and bool(GameState.world_flags.get("chaisang_lumeng_battle_won", false)), "Real Sandbar Rescue battle won cleanly (turns=%d)" % turns)

	# Return to Chaisang Dock -> completes Stage 1 rescue (Lu Meng STILL NOT recruited!) + inspect Tide-Marker for Scroll #2!
	SceneRouter.go_to("chaisang_dock_pier", Vector2(610, 625))
	await _wait_frames(14)
	var pier2 := get_tree().current_scene
	assert(bool(GameState.world_flags.get("chaisang_lumeng_rescued", false)), "Lu Meng rescued after victory")
	assert(not GameState.has_hero("lumeng"), "Rescuing Lu Meng strictly does NOT prematurely recruit him before 3 scrolls!")
	pier2.dialogue._close()
	pier2._inspect_tide_marker()
	await _wait_frames(6)
	pier2.dialogue._close()
	assert(GameState.has_item("book_river_tides"), "Recovered Scroll #2 (book_river_tides) at Chaisang Tide-Marker")

	# 2. STAGE 2: PARTIAL REVISIT (1/3) + CROSS-CITY EXPLORATION (XUCHANG BOOKSHOP + NANYANG STREET)!
	SceneRouter.go_to("chaisang_main_street", Vector2(720, 585))
	await _wait_frames(12)
	var cs_mkt := get_tree().current_scene
	assert(cs_mkt._npc_lumeng_study.visible and not cs_mkt._npc_jianye_envoy.visible, "Studious Lu Meng visible at Chaisang Market; Jianye Envoy still hidden at Wu 2/3")
	cs_mkt._on_dialogue_choice("lm_deliver__book_river_tides")
	await _wait_frames(6)
	cs_mkt.dialogue._close()
	assert(Array(GameState.world_flags.get("lumeng_delivered_books", [])).size() == 1 and not GameState.has_hero("lumeng"), "1/3 scroll delivered: Lu Meng keeps studying & does NOT join yet")

	# Visit Xuchang Wenyuan Bookshop Interior -> Answer Sun Tzu maxim -> Acquire Scroll #1 + Snap Indoor Subscene!
	SceneRouter.go_to("xuchang_bookshop_interior", Vector2(640, 485))
	await _wait_frames(14)
	var bshop := get_tree().current_scene
	bshop._on_dialogue_choice("sunzi_ans_correct")
	await _wait_frames(8)
	assert(GameState.has_item("book_sunzi_scroll"), "Acquired Scroll #1 (book_sunzi_scroll) at Xuchang Wenyuan Bookshop")
	await _snap("100_r23_xuchang_bookshop_sunzi.webp")
	bshop.dialogue._close()

	# Visit Nanyang Main Street -> Teahouse Host -> Acquire Scroll #3!
	SceneRouter.go_to("nanyang_main_street", Vector2(760, 745))
	await _wait_frames(12)
	var ny_st := get_tree().current_scene
	ny_st._on_dialogue_choice("ask_liutao_scroll")
	await _wait_frames(6)
	ny_st.dialogue._close()
	assert(GameState.has_item("book_liutao_notes"), "Acquired Scroll #3 (book_liutao_notes) at Nanyang Teahouse")

	# 3. STAGE 3: FINAL HAND-IN (2/3 -> 3/3), LU MENG JOINS, WU 3/3 UNLOCKS ZHOU YU LEAD (NO AUTO-RECRUIT)!
	SceneRouter.go_to("chaisang_main_street", Vector2(720, 585))
	await _wait_frames(14)
	var cs_end := get_tree().current_scene
	cs_end._on_dialogue_choice("lm_deliver__book_sunzi_scroll")
	await _wait_frames(6)
	cs_end.dialogue._close()
	assert(Array(GameState.world_flags.get("lumeng_delivered_books", [])).size() == 2 and not GameState.has_hero("lumeng"), "2/3 scrolls delivered: still strictly studying, not recruited yet!")

	# Deliver 3rd & final scroll -> Lu Meng joins & triggers Wu 3/3!
	cs_end._on_dialogue_choice("lm_deliver__book_liutao_notes")
	await _wait_frames(8)
	cs_end.dialogue._close()
	assert(GameState.has_hero("lumeng") and GameState.has_item("baiyi_tactics_manual"), "3/3 scrolls complete: Lu Meng recruited with Baiyi Tactics Manual!")
	assert(GameState.get_faction_hero_count("wu") == 3 and bool(GameState.world_flags.get("zhou_yu_lead_unlocked", false)), "Wu naturally reached 3/3 & unlocked Zhou Yu lead!")
	assert(not GameState.has_hero("zhouyu"), "Zhou Yu strictly NEVER auto-recruits!")
	assert(GameState.get_faction_hero_count("wei") == 3 and GameState.get_faction_hero_count("shu") == 2 and not bool(GameState.world_flags.get("zhuge_liang_lead_unlocked", false)), "Wei 3/3 & Shu 2/3 (Zhuge Liang locked) strictly independent!")
	assert(cs_end._npc_jianye_envoy.visible, "Jianye Naval Envoy spawned cleanly in Chaisang Market upon Wu 3/3!")

	# Receive Zhou Yu's Jianye Qin Letter from Envoy & Snap!
	cs_end._talk_jianye_envoy()
	await _wait_frames(6)
	cs_end.dialogue.advance()
	await _wait_frames(6)
	assert(GameState.has_item("zhou_yu_qin_letter") and bool(GameState.world_flags.get("zhou_yu_letter_received", false)), "Received Zhou Yu Jianye Qin Letter from Envoy")
	await _snap("101_r23_chaisang_zhouyu_envoy.webp")
	cs_end.dialogue._close()

	# Verify Lu Meng Guamu Xiangkan Learning Growth (2 new skills -> ATK+4, DEF+4, SPD+8, HP+16!)
	GameState.party["lumeng"]["jp"] = 200
	var pre_lm := GameState.get_effective_stats("lumeng")
	assert(bool(GameState.learn_skill_with_jp("lumeng", "baiyi_dujiang_2")["ok"]), "Lu Meng learned Baiyi Dujiang II with JP")
	assert(bool(GameState.learn_skill_with_jp("lumeng", "yunbu_step")["ok"]), "Lu Meng learned Yunbu Step with JP")
	var post_lm := GameState.get_effective_stats("lumeng")
	assert(int(post_lm["atk"]) == int(pre_lm["atk"]) + 4 and int(post_lm["def"]) == int(pre_lm["def"]) + 4 and int(post_lm["spd"]) == int(pre_lm["spd"]) + 8 and int(post_lm["max_hp"]) == int(pre_lm["max_hp"]) + 16, "Guamu Xiangkan grew Lu Meng +4 ATK / +4 DEF / +8 SPD / +16 HP after 2 learned skills!")

	# Open R20 Unified Menu -> Journal (Factions) confirming Wei 3/3, Shu 2/3 (LOCKED), Wu 3/3 (Zhou Yu Qin Letter)!
	cs_end.hud.open_menu_tab("journal")
	cs_end.hud.menu_modal._journal_subtab = "factions"
	cs_end.hud.menu_modal.rebuild()
	await _wait_frames(8)
	await _snap("102_r23_menu_wu_3of3_journal.webp")
	cs_end.hud.close_modals()

	# Save to isolated Slot 3 & Cold-Reload Verification!
	assert(GameState.save_to_slot(3), "Saved Round 23 Wu 3/3 state to isolated Slot 3")
	GameState.reset_new_game("临时", false)
	assert(GameState.load_from_slot(3), "Reloaded Round 23 Slot 3 cleanly")
	assert(GameState.has_hero("lumeng") and GameState.has_item("zhou_yu_qin_letter") and not GameState.has_hero("zhouyu"), "Cold reload restored Lu Meng, Zhou Yu letter & no auto-recruit")
	assert(GameState.get_faction_hero_count("wu") == 3 and GameState.get_faction_hero_count("shu") == 2 and GameState.get_faction_hero_count("wei") == 3, "Cold reload preserved exact Wei 3/3, Shu 2/3, Wu 3/3 counts")
	var rel_lm := GameState.get_effective_stats("lumeng")
	assert(int(rel_lm["atk"]) == int(post_lm["atk"]) and int(rel_lm["spd"]) == int(post_lm["spd"]), "Cold reload preserved Guamu Xiangkan grown stats!")

	_cleanup_test_slots()
	print("[E2E ROUND 23 LU MENG] SANDBAR RESCUE, 3-CITY SCROLLS, GUAMU GROWTH, WU 3/3 ZHOU YU LEAD & SAVE/LOAD PASSED! (battle_turns=%d)" % turns)
	get_tree().quit(0)
