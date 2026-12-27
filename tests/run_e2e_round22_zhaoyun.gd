extends Node

# Round 22 Dedicated Shu #2 Zhao Yun Verification (Nanyang West Post -> Bowang Slope Dilemma)
# - Isolated save slot dir `user://test_e2e_r22_slots/` (NEVER touches player saves!)
# - Tests BOTH routes of the Refugee / Sealed-Dispatch dilemma:
#     Path A (智·仁声东击西): Gather dry mugwort smoke bundle -> bloodless full rescue -> Changshan Longdan Jade + Zhao Yun recruited
#     Path B (勇·单骑直捣战棋): Independent run WITHOUT Guan Yu prereq -> Real Bowang tactical battle with Guest Ally Zhao Yun -> Victory -> Longdan Silver Ring!
# - Verifies: R20 7-tab menu (Journal Shu 2/3, Wei 3/3, Wu 2/3, Zhuge Liang locked), JP skill upgrade, squad rotation, mentorship, Save/Reload, and R21 Battle UI!

const SHOT_DIR := "res://docs/screenshots"
const TEST_SLOT_DIR := "user://test_e2e_r22_slots/"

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
	print("[SHOT R22] %s -> err=%d (%dx%d)" % [full_path, err, img.get_width(), img.get_height()])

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
	# PART A: PATH A (智·仁声东击西) WITH EXISTING 3 WEI + 1 SHU + 2 WU ROSTER
	# =========================================================================
	GameState.reset_new_game("玄策游侠", false)
	GameState.gold = 560
	GameState.quest_stage = 4
	GameState.wisdom = 18
	GameState.benevolence = 16
	GameState.courage = 14
	GameState.world_flags["nanyang_guanyu_resolved"] = true
	GameState.world_flags["nanyang_guanyu_method"] = "petition"
	GameState.world_flags["xuchang_case_resolved"] = true
	GameState.world_flags["xunyu_tuntian_resolved"] = true
	GameState.world_flags["chaisang_ganning_resolved"] = true
	GameState.world_flags["chaisang_lusu_resolved"] = true
	for hid in ["xu_chu", "guojia", "xunyu", "guanyu", "ganning", "lusu"]:
		GameState.recruit_hero(hid)

	SceneRouter.go_to("nanyang_west_post", Vector2(465, 565))
	await _wait_frames(14)
	var post_sc := get_tree().current_scene
	assert(post_sc != null and post_sc._npc_zhaoyun != null and post_sc._npc_zhaoyun.visible, "Zhao Yun stands visibly at Bowang slope in Nanyang West Post")

	# Prepare dry mugwort smoke bundle from West Post Innkeeper
	post_sc._on_dialogue_choice("take_bowang_smoke")
	await _wait_frames(4)
	assert(GameState.has_item("bowang_smoke_bundle") and GameState.wisdom == 20, "Acquired bowang_smoke_bundle (+2 wisdom)")

	# Trigger Zhao Yun Bowang Refugee/Dispatch Dilemma Dialogue & advance to choice panel
	post_sc._talk_zhaoyun()
	await _wait_frames(6)
	post_sc.dialogue.advance()
	await _wait_frames(4)
	post_sc.dialogue.advance()
	await _wait_frames(6)
	await _snap("95_r22_bowang_dilemma_dialogue.webp")

	# Execute Path A: Decoy Full Rescue (智·仁声东击西全救)
	var pre_wis := GameState.wisdom
	var pre_ben := GameState.benevolence
	post_sc.dialogue._close()
	post_sc._on_dialogue_choice("zy_path_decoy")
	await _wait_frames(8)
	post_sc.dialogue._close()
	await _wait_frames(4)

	assert(GameState.has_hero("zhaoyun"), "Zhao Yun formally recruited via Decoy path")
	assert(String(GameState.world_flags.get("nanyang_zhaoyun_method", "")) == "decoy", "Decoy method persisted")
	assert(GameState.wisdom == pre_wis + 6 and GameState.benevolence == pre_ben + 8, "Decoy path granted +6 Wisdom & +8 Benevolence")
	assert(GameState.has_item("changshan_longdan_jade") and GameState.has_item("bowang_dispatch_letter"), "Decoy path granted Changshan Longdan Jade + Bowang Dispatch Letter")
	assert(not GameState.has_item("bowang_smoke_bundle"), "Dry mugwort smoke bundle consumed cleanly during decoy")
	assert(not GameState.claim_reward_once("nanyang_zhaoyun_oath_reward", {"gold": 999}), "Anti-duplicate reward lock protects Zhao Yun oath reward")

	# Verify strictly independent 3-faction counts: Wei 3/3 (unlocked), Shu 2/3 (LOCKED!), Wu 2/3 (LOCKED!)
	var fp: Dictionary = GameState.get_faction_progress()
	assert(int(fp["wei"]["count"]) == 3 and bool(fp["wei"]["strategist_unlocked"]), "Wei remains 3/3 unlocked")
	assert(int(fp["shu"]["count"]) == 2 and not bool(fp["shu"]["strategist_unlocked"]), "Shu reaches 2/3 (Guan Yu + Zhao Yun) & Zhuge Liang stays STRICTLY LOCKED")
	assert(int(fp["wu"]["count"]) == 2 and not bool(fp["wu"]["strategist_unlocked"]), "Wu remains 2/3 & Zhou Yu stays STRICTLY LOCKED")

	# Open R20 Unified Menu -> Journal (Factions) to inspect Shu 2/3!
	post_sc.hud.open_menu_tab("journal")
	post_sc.hud.menu_modal._journal_subtab = "factions"
	post_sc.hud.menu_modal.rebuild()
	await _wait_frames(8)
	await _snap("96_r22_menu_shu_2of3_journal.webp")

	# Switch to Zhao Yun in R20 Skills tab -> Learn Qitan Spear II (Delay 66!) + Rotate into 4-hero squad!
	var up_res: Dictionary = GameState.learn_skill_with_jp("zhaoyun", "qitan_spear_2")
	assert(bool(up_res["ok"]) and bool(up_res["auto_replaced"]), "Zhao Yun learned Qitan Spear II with JP & auto-replaced Rank I")
	assert(bool(GameState.toggle_squad_member("xu_chu")["ok"]) and bool(GameState.toggle_squad_member("zhaoyun")["ok"]), "Rotated Zhao Yun into 4-hero active squad")
	post_sc.hud.menu_modal.select_character("zhaoyun")
	post_sc.hud.menu_modal.switch_tab("skills")
	post_sc.hud.menu_modal._skill_mode = "equip"
	post_sc.hud.menu_modal._selected_skill_id = "qitan_spear_2"
	post_sc.hud.menu_modal.rebuild()
	await _wait_frames(8)
	await _snap("97_r22_zhaoyun_skills_squad.webp")
	post_sc.hud.close_modals()

	# Save to isolated Slot 2 & Cold-Reload Verification!
	assert(GameState.save_to_slot(2), "Saved Round 22 Path A state to isolated Slot 2")
	GameState.reset_new_game("临时", false)
	assert(GameState.load_from_slot(2), "Reloaded Round 22 Slot 2 cleanly")
	assert(GameState.has_hero("zhaoyun") and GameState.is_in_battle_squad("zhaoyun"), "Cold reload restored Zhao Yun & active 4-hero squad")
	assert(GameState.party["zhaoyun"]["equipped_active"].has("qitan_spear_2"), "Cold reload restored Qitan Spear II")
	assert(GameState.get_faction_hero_count("shu") == 2 and not bool(GameState.world_flags.get("zhuge_liang_lead_unlocked", false)), "Cold reload kept Shu 2/3 & Zhuge Liang locked")

	# =========================================================================
	# PART B: PATH B (勇·单骑直捣战棋) — INDEPENDENT OF GUAN YU + REAL BATTLE!
	# =========================================================================
	GameState.reset_new_game("玄策游侠", false)
	GameState.gold = 300
	GameState.courage = 12
	GameState.benevolence = 12
	GameState.recruit_hero("xu_chu")
	GameState.recruit_hero("guojia")
	# Notice: Guan Yu is NOT recruited — proves Zhao Yun is 100% open & independent!
	assert(not GameState.has_hero("guanyu"), "Path B starts strictly without Guan Yu")

	SceneRouter.go_to("nanyang_west_post", Vector2(455, 560))
	await _wait_frames(12)
	var post_b := get_tree().current_scene
	post_b._on_dialogue_choice("zy_path_assault_cou")
	await _wait_frames(18)

	var bt := get_tree().current_scene
	assert(bt != null and bt.battle_mode == "bowang_rescue" and bt.battle_phase == "player_input", "Entered real Bowang Rescue tactical battle cleanly")
	# Advance until Guest Ally Zhao Yun's turn (he is super fast Spd 140+!)
	var wait_guard := 0
	while wait_guard < 12 and String(bt.current_unit.get("char_id", "")) != "zhaoyun":
		if bt.battle_phase == "player_input":
			await bt._execute_player_action("rest_wait", Vector2i(bt.current_unit["cell"]))
		await _wait_frames(6)
		wait_guard += 1
	assert(String(bt.current_unit.get("char_id", "")) == "zhaoyun", "Guest Ally Zhao Yun took turn cleanly on Bowang battlefield")

	# Inspect Zhao Yun's low-delay 2-range spear skill on our R21 Battle UI!
	bt._open_skill_submenu()
	await _wait_frames(6)
	bt.selected_skill_id = "qitan_spear"
	bt._update_timeline_ui(0, 72, true, "七探盘蛇枪 I")
	bt._redraw_grid()
	await _wait_frames(6)
	await _snap("98_r22_bowang_battle_zhaoyun_spear.webp")

	# Play out the real Bowang Rescue battle to victory!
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

	assert(bt.battle_phase == "victory" and bool(GameState.world_flags.get("bowang_rescue_cleared", false)), "Real Bowang Rescue battle won cleanly (turns=%d)" % turns)

	# Return to Nanyang West Post -> Verify Path B Courage Assault completes Oath with DISTINCT Longdan Silver Ring!
	SceneRouter.go_to("nanyang_west_post", Vector2(455, 560))
	await _wait_frames(14)
	assert(GameState.has_hero("zhaoyun"), "Zhao Yun recruited after real Bowang battle victory")
	assert(String(GameState.world_flags.get("nanyang_zhaoyun_method", "")) == "assault_courage", "Path B Courage Assault method recorded")
	assert(GameState.has_item("longdan_silver_ring") and not GameState.has_item("changshan_longdan_jade"), "Path B granted distinct Courage reward (Longdan Silver Ring, NOT Decoy Jade!)")
	assert(GameState.courage >= 22, "Path B granted +10 Courage")
	assert(GameState.get_faction_hero_count("shu") == 1 and not bool(GameState.world_flags.get("zhuge_liang_lead_unlocked", false)), "Standalone Zhao Yun without Guan Yu accurately counts Shu 1/3")

	_cleanup_test_slots()
	print("[E2E ROUND 22 ZHAO YUN] BOTH DILEMMA PATHS, LOW-DELAY SPEAR BATTLE, SHU 2/3 & SAVE/LOAD PASSED! (battle_turns=%d)" % turns)
	get_tree().quit(0)
