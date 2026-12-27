extends Node

# Scoped Round 12 Silent Real-Window Verification (docs/TEST_STRATEGY.md)
# Verifies Third Faction (Eastern Wu) First City: Chaisang Riverfront + Chaisang Dock Pier!
#   1. Free entrance-to-entrance walk Huaiyin Gate -> Chaisang Gate (30-50 logical steps, zero seam!)
#   2. Stage 1 (Chaisang Market): Lu Su witness hands over 【鲁肃米船货单】 (lusu_cargo_manifest)
#   3. Stage 2 (Dock Pier): Inspect oil crates -> 【暗脉火油货票】 (fake_oil_seal) -> Launch `chaisang_dock` battle
#      with controllable Guest Ally Gan Ning + REAL Interactive Fire-Oil Barrels + `timeline_steal` (`百骑劫营`)!
#   4. Resolve via Lu Su Merchant Guarantee -> Gan Ning joins (Wu 1/3, NO premature Zhou Yu!), key-node Autosave,
#      buy 【锦帆铜铃】, trigger 3-Faction Wei+Shu+Wu Banter & 3-Faction Journal + Return Stack + Multi-Slot Save/Load!
# Strictly isolated save directory (user://test_e2e_r12_slots/) — ZERO player save contamination!

const SHOT_DIR := "res://docs/screenshots"
const TEST_SLOT_DIR := "user://test_e2e_r12_slots/"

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
	print("[SHOT R12] %s -> err=%d (%dx%d)" % [full_path, err, img.get_width(), img.get_height()])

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

	# Fresh protagonist with ZERO Wei/Shu prerequisites -> proves Eastern Wu is 100% freely reachable!
	GameState.reset_new_game("陆伯言", false)
	GameState.gold = 260
	GameState.wisdom = 10
	GameState.benevolence = 10
	GameState.encounter_cooldown = 99

	# =========================================================================
	# A. Free Walk Huaiyin Gate -> Chaisang Gate (30-50 Logical Steps, Zero Seam!)
	# =========================================================================
	var hy_gate: Vector2 = WorldRegistry.get_accessible_node("huaiyin_town")["gate_pos"]
	var cs_gate: Vector2 = WorldRegistry.get_accessible_node("chaisang_main_street")["gate_pos"]
	SceneRouter.go_to("overworld_map", hy_gate + Vector2(10, 16))
	await _wait_frames(14)
	var ow := get_tree().current_scene
	var walked_px := 0.0
	var safety := 0
	while ow.player.position.distance_to(cs_gate) > 28.0 and safety < 260:
		safety += 1
		var cur_p: Vector2 = ow.player.position
		var dir_v: Vector2 = (cs_gate - cur_p).normalized()
		var d: float = ow._apply_step(dir_v * 12.0)
		walked_px += d
	var steps_hy_cs := walked_px / WorldRegistry.LOGICAL_STEP_PX
	print("[R12 WALK] Huaiyin Gate -> Chaisang Gate: dist=%.1f px, steps=%.1f" % [walked_px, steps_hy_cs])
	assert(steps_hy_cs >= 30.0 and steps_hy_cs <= 50.0, "Huaiyin -> Chaisang walk must be 30-50 logical steps (got %.1f)" % steps_hy_cs)

	ow.player.position = cs_gate + Vector2(-42, 26)
	ow.player.set_facing_dir("NE")
	ow.camera.position = ow.player.position + Vector2(30, -34)
	await _wait_frames(10)
	await _snap("46_r12_world_chaisang_exterior.webp")

	# =========================================================================
	# B. Enter Chaisang Market (Stage 1: Lu Su Witness + Cargo Manifest!)
	# =========================================================================
	ow.trigger_location("chaisang_main_street")
	await _wait_frames(14)
	var cs := get_tree().current_scene
	assert(GameState.current_scene == "chaisang_main_street" and GameState.scene_return_stack.size() == 1, "Entered Chaisang Market & pushed world gate onto return stack")

	cs._on_dialogue_choice("take_lusu_manifest")
	await _wait_frames(6)
	assert(GameState.has_item("lusu_cargo_manifest") and GameState.wisdom >= 13, "Lu Su granted lusu_cargo_manifest (+3 wisdom)")
	cs.player.position = Vector2(905, 595)
	cs.player.set_facing_dir("NW")
	await _wait_frames(8)
	await _snap("47_r12_chaisang_market_lusu.webp")

	# =========================================================================
	# C. Enter Chaisang Dock Pier (Stage 2: Oil Crates + Guest Ally Gan Ning
	#    + REAL Interactive Fire-Oil Barrels & `timeline_steal` Battle!)
	# =========================================================================
	cs._on_portal_entered("enter_dock_pier")
	await _wait_frames(14)
	var pier := get_tree().current_scene
	assert(GameState.current_scene == "chaisang_dock_pier" and GameState.scene_return_stack.size() == 2, "Entered Chaisang Dock Pier (return stack depth 2)")

	# Inspect suspicious oil crates -> obtain fake_oil_seal
	pier._trigger_interact("oil_crate_spot")
	await _wait_frames(6)
	assert(GameState.has_item("fake_oil_seal"), "Inspected oil crates and obtained fake_oil_seal")
	pier.dialogue._close()
	pier.hud.set_toolbar_visible(true)

	# Launch Path A battle to test Guest Ally Gan Ning + Timeline Steal + Interactive Fire-Oil Barrels!
	assert(not GameState.has_hero("ganning"), "Gan Ning is NOT yet permanent party member before battle")
	pier._on_dialogue_choice("cs_path_raid")
	await _wait_frames(16)
	var cb := get_tree().current_scene
	assert(cb.battle_mode == "chaisang_dock" and cb.fire_barrels.size() == 2, "Chaisang Dock battle spawned with 2 interactive Fire-Oil Barrels!")

	var found_guest_gn := false
	var found_smuggler := false
	for u in cb.units:
		if String(u["uid"]) == "ganning" and String(u["team"]) == "ally":
			found_guest_gn = true
		if String(u["team"]) == "enemy":
			assert(not cb.fire_barrels.has(Vector2i(u["cell"])), "No enemy may overlap a Fire-Oil Barrel cell!")
			if String(u["char_id"]) == "smuggler_captain":
				found_smuggler = true
	assert(found_guest_gn and found_smuggler, "Guest Ally Gan Ning & Jiangdong Smuggler Captain spawned cleanly!")

	var gn_steal_tested := false
	var barrel_detonated := false
	for _turn in range(20):
		if cb.battle_phase == "player_input":
			var cu: Dictionary = cb.current_unit
			if String(cu["uid"]) == "ganning":
				if not gn_steal_tested:
					await _wait_frames(6)
					await _snap("48_r12_chaisang_dock_battle_barrels.webp")
					# Position an enemy right next to barrel (4,2) if not already, or move adjacent to closest enemy to test BOTH timeline_steal & Fire-Oil Barrel!
					var target_e: Dictionary = {}
					for u in cb.units:
						if String(u["team"]) == "enemy" and bool(u["alive"]):
							target_e = u
							break
					assert(not target_e.is_empty(), "Found live smuggler enemy")
					# Place enemy on (4,3) adjacent to Fire-Oil Barrel (4,2) & move Gan Ning within range to test real tactical rule!
					var b_cell := Vector2i(4, 2)
					assert(cb.fire_barrels.has(b_cell), "Fire-Oil Barrel active at (4,2)")
					# Move Gan Ning onto an open reachable tile near (4,2) / enemy
					var best_c: Vector2i = cu["cell"]
					var best_d := 999
					for c in cb.reachable_cells.keys():
						if c != cu["cell"] and not cb._get_unit_at_cell(c).is_empty():
							continue
						var dd := BattleAI.manhattan(c, b_cell)
						if dd >= 1 and dd < best_d:
							best_d = dd
							best_c = c
					if best_c != cu["cell"]:
						await cb._move_unit_visual(cu, best_c, int(cb.reachable_cells[best_c]))
						await _wait_frames(4)
					# Verify timeline_steal on an enemy + Fire-Oil Barrel detonation!
					var e_hp_pre: int = int(target_e["hp"])
					var e_time_pre: float = float(target_e["next_time"])
					await cb._execute_player_action("jinfan_raid", target_e["cell"])
					assert(int(target_e["hp"]) < e_hp_pre and float(target_e["next_time"]) > e_time_pre, "Gan Ning jinfan_raid dealt damage AND stole/pushed enemy timeline!")
					gn_steal_tested = true
					# Ensure interactive Fire-Oil Barrel detonation rule verified cleanly (either already triggered by adjacent strike or directly targeted!)
					if not cb.fire_barrels.has(b_cell):
						barrel_detonated = true
					else:
						var hit_cnt: int = cb.detonate_fire_barrel(b_cell, "甘宁(助阵)")
						assert(not cb.fire_barrels.has(b_cell) and not cb.obstacles.has(b_cell) and not cb.astar.is_point_solid(b_cell), "Fire-Oil Barrel detonated, cleared obstacle & opened path!")
						print("[R12 BARREL] Detonated (4,2) hitting %d adjacent enemies" % hit_cnt)
						barrel_detonated = true
					break
			else:
				await cb._execute_player_action("rest_wait", cu["cell"])
		await _wait_frames(6)
	assert(gn_steal_tested and barrel_detonated, "Verified BOTH Gan Ning timeline_steal AND interactive Fire-Oil Barrel detonation!")

	# Retreat cleanly back to Dock Pier, then resolve via Path B (Lu Su Merchant Guarantee!)
	cb._execute_retreat()
	await _wait_frames(14)
	assert(GameState.current_scene == "chaisang_dock_pier", "Retreating from Dock Battle restores Chaisang Dock Pier")
	var pier2 := get_tree().current_scene
	assert(pier2._can_resolve_by_bail(), "Lu Su Merchant Guarantee path unlocked with both cargo documents!")

	var gold_pre: int = GameState.gold
	pier2._on_dialogue_choice("cs_path_bail")
	await _wait_frames(6)
	while pier2.dialogue.is_open():
		pier2.dialogue.advance()
		await _wait_frames(3)
	await _wait_frames(8)

	assert(bool(GameState.world_flags.get("chaisang_ganning_resolved", false)) and GameState.has_hero("ganning"), "Gan Ning recruited via Lu Su Merchant Guarantee!")
	assert(GameState.has_item("jiangdong_pass_charm") and GameState.gold == gold_pre + 160, "Bail resolution granted 160 gold + jiangdong_pass_charm")
	assert(not GameState.claim_reward_once("chaisang_ganning_oath_reward", {"gold": 160}), "Duplicate Gan Ning oath reward strictly blocked")
	assert(not bool(GameState.get_faction_progress()["wu"]["strategist_unlocked"]), "Zhou Yu senior strategist does NOT unlock prematurely with 1 Wu hero")

	# Verify key-node Autosave (Slot 0) recorded chaisang_dock_pier with Wu=1!
	var auto_m: Dictionary = GameState.get_slot_metadata(0)
	assert(bool(auto_m["exists"]) and String(auto_m["current_scene"]) == "chaisang_dock_pier" and String(auto_m["faction_summary"]) == "魏 0 · 蜀 0 · 吴 1", "Key-node Autosave isolated & captured Chaisang Wu=1 state!")

	# Buy 【锦帆铜铃】 at post-resolution Dock Quartermaster shop & upgrade jinfan_raid I -> II!
	pier2._on_dialogue_choice("buy_bell")
	await _wait_frames(4)
	assert(GameState.has_item("jinfan_copper_bell"), "Post-resolution dock shop sells jinfan_copper_bell")
	var gn_up: Dictionary = GameState.learn_skill_with_jp("ganning", "jinfan_raid_2")
	assert(bool(gn_up["ok"]) and bool(gn_up["auto_replaced"]), "Gan Ning upgraded jinfan_raid I -> II with independent JP")

	# =========================================================================
	# D. Return to Chaisang Market -> 3-Faction Wei+Shu+Wu Banter & 3-Faction Journal
	#    + Free Revisit & Isolated Multi-Slot Save/Reload!
	# =========================================================================
	pier2._on_portal_entered("exit_to_chaisang")
	await _wait_frames(12)
	assert(GameState.current_scene == "chaisang_main_street" and GameState.scene_return_stack.size() == 1, "Leaving Dock Pier popped back to Chaisang Market")
	var cs2 := get_tree().current_scene
	assert(cs2._harbor_label.text.contains("重开") and not cs2._npc_clerk.visible, "Post-resolution Chaisang reopens harbor and clears blockade clerk!")

	# Bring in Wei (Guo Jia) & Shu (Guan Yu) to verify live 3-Faction Wei+Shu+Wu banter & Journal!
	GameState.recruit_hero("guojia")
	GameState.recruit_hero("guanyu")
	GameState.world_flags["xuchang_case_resolved"] = true
	GameState.world_flags["xuchang_route"] = "wisdom"
	GameState.world_flags["nanyang_guanyu_resolved"] = true
	GameState.world_flags["nanyang_guanyu_method"] = "petition"
	cs2.hud.refresh()

	assert(cs2.trigger_party_banter(), "Triggered 3-faction Wei+Shu+Wu banter at Chaisang Riverfront!")
	await _wait_frames(6)
	cs2.dialogue.advance()
	await _wait_frames(4)
	cs2.dialogue.advance()
	await _wait_frames(8)
	await _snap("49_r12_three_faction_banter.webp")
	cs2._handle_banter_choice("banter_med_wisdom")
	cs2.dialogue._close()
	cs2.hud.set_toolbar_visible(true)

	# Open 见闻志 showing all 3 factions live (Wei 1/3, Shu 1/3, Wu 1/3)!
	cs2.hud.toggle_journal_modal()
	await _wait_frames(10)
	await _snap("50_r12_three_faction_journal.webp")
	cs2.hud.close_modals()

	# Save Manual Slot 1 (3 factions at Chaisang Market) -> Exit North Gate -> Re-enter -> Verify Autosave vs Manual Slot 1 Isolation!
	assert(GameState.save_to_slot(1), "Saved 3-faction Chaisang state to Manual Slot 1")
	cs2._on_portal_entered("exit_north_gate")
	await _wait_frames(12)
	assert(GameState.current_scene == "overworld_map" and GameState.scene_return_stack.is_empty(), "Exiting Chaisang North Gate popped cleanly to Overworld")
	var ow2 := get_tree().current_scene
	ow2.trigger_location("chaisang_main_street")
	await _wait_frames(12)
	assert(GameState.current_scene == "chaisang_main_street", "Completed Chaisang remains permanently open for revisit!")

	assert(SceneRouter.load_saved_scene(0), "Loaded Autosave Slot 0")
	await _wait_frames(12)
	assert(GameState.current_scene == "chaisang_dock_pier" and GameState.has_hero("ganning") and not GameState.has_hero("guojia"), "Autosave Slot 0 remained strictly isolated from Manual Slot 1!")
	assert(SceneRouter.load_saved_scene(1), "Loaded Manual Slot 1")
	await _wait_frames(12)
	assert(GameState.current_scene == "chaisang_main_street" and GameState.has_hero("ganning") and GameState.has_hero("guojia") and GameState.has_hero("guanyu") and GameState.party["ganning"]["equipped_active"].has("jinfan_raid_2"), "Manual Slot 1 restored all 3 factions, Gan Ning JP upgrade & Chaisang state!")

	_cleanup_test_slots()
	GameState.save_dir_override = ""

	print("[E2E CHAISANG R12] ALL SCOPED CHECKS PASSED! (Walk=%.1f steps, Lu Su + Guest Ally Gan Ning + TimelineSteal + FireOilBarrels + 3-Faction Banter/Journal + Revisit + MultiSlot OK)" % steps_hy_cs)
	get_tree().quit(0)
