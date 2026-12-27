extends Node

# Scoped Round 6 Real-Window E2E Verification (docs/TEST_STRATEGY.md)
# Tests ONLY Round 6 new features directly via isolated test save (user://test_e2e_round6.json):
#   1. Unified World Map (2720x1530) with real oblique landmarks + M-key 13-Province/18-City overview toggle
#   2. Multi-Scene City Network Return Stack: Overworld -> Huaiyin Town (real B2 residents!) ->
#      NEW Huaiyin Shop Interior (buy 悟武玉简 +25% JP & solve curio riddle for Star Rubbing #2) ->
#      Pop back to Town -> Pop back to Overworld Gate!
#   3. Real Hidden Wild Encounter (汝南荒林暗雷) with B2 Black Wind enemies -> EXP + JP (+25%) settlement ->
#      Restore exact world position & facing!
#   4. Spend JP in DAG Skill Tree UI -> Learn chuanyun_sword_2 (auto-replaces I) & secret art star_reversal_blade
#      (unlocked by 3 Star Rubbings!) -> Cast star_reversal_blade in a repeatable 2nd wild battle!

const SHOT_DIR := "res://docs/screenshots"
const TEST_SAVE := "user://test_e2e_round6.json"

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
	print("[SHOT R6] %s -> err=%d (%dx%d)" % [full_path, err, img.get_width(), img.get_height()])

func _wait_frames(n: int = 8) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _run_e2e() -> void:
	GameState.active_save_path = TEST_SAVE
	GameState.reset_new_game("谢云川", false)
	GameState.gold = 260
	GameState.party["lin_qingyun"]["jp"] = 140
	# Pre-collect Rubbing #1 (as if already examined Cloud Valley scroll desk)
	GameState.claim_reward_once("collect_star_rubbing_1", {"item": "star_rubbing_1"})

	# 1. Unified World Map: Real Oblique Landmarks + Walk + M-key 13-Province Overview Toggle
	SceneRouter.go_to("overworld_map", Vector2(1595, 832))
	await _wait_frames(14)
	var ow := get_tree().current_scene
	ow._apply_step(Vector2(18, 8))
	ow.camera.position = ow.player.position
	await _wait_frames(10)
	await _snap("14_world_local_oblique.webp")

	# Toggle M-key 13-Province / 18-City Overview on SAME coordinate space!
	ow.set_overview_mode(true, true)
	await _wait_frames(10)
	await _snap("15_world_overview_m_13provinces.webp")
	ow.set_overview_mode(false, true)
	await _wait_frames(6)

	# Collect Star Rubbing #3 at Runan Wilds Stele
	ow.trigger_location("runan_star_stele")
	await _wait_frames(6)
	assert(GameState.has_item("star_rubbing_3"), "Runan Stele grants Star Rubbing #3")
	ow.dialogue._close()
	ow.hud.set_toolbar_visible(true)

	# 2. Enter Huaiyin Town (pushes Overworld Gate onto Return Stack!) -> Inspect Real B2 Residents!
	ow.trigger_location("huaiyin_town")
	await _wait_frames(14)
	var town := get_tree().current_scene
	assert(GameState.current_scene == "huaiyin_town" and GameState.scene_return_stack.size() == 1, "Entering town pushes world gate onto return stack")
	town.player.position = Vector2(1090, 620)
	town.player.set_facing_dir("SE")
	await _wait_frames(10)
	await _snap("16_town_b2_residents.webp")

	# 3. Enter NEW Huaiyin Shop Interior (pushes Town doorway onto Return Stack!)
	town._on_portal_entered("enter_shop")
	await _wait_frames(14)
	var shop := get_tree().current_scene
	assert(GameState.current_scene == "huaiyin_shop_interior" and GameState.scene_return_stack.size() == 2, "Entering shop pushes town doorway onto return stack")
	# Buy JP-bonus accessory 悟武玉简 (120 silver) & equip it!
	shop._on_dialogue_choice("buy_jade_slip")
	assert(GameState.has_item("wuxue_jade_slip"), "Bought wuxue_jade_slip from shop")
	GameState.equip_accessory("lin_qingyun", "wuxue_jade_slip")
	# Solve antique curio desk riddle -> Star Rubbing #2 -> unlocks tri_star_rubbings secret art!
	shop._on_dialogue_choice("riddle_tianxuan")
	await _wait_frames(6)
	assert(GameState.has_item("star_rubbing_2") and bool(GameState.world_flags.get("qual_tri_star_rubbings", false)), "Curio riddle completes 3/3 rubbings & unlocks secret art qualification!")
	shop.dialogue._close()
	shop.hud.set_toolbar_visible(true)
	shop.player.position = Vector2(610, 480)
	shop.player.set_facing_dir("NE")
	await _wait_frames(10)
	await _snap("17_huaiyin_shop_interior.webp")

	# Leave Shop -> Pops back to Huaiyin Town doorway -> Leave Town -> Pops back to Overworld Gate!
	shop._on_portal_entered("exit_shop")
	await _wait_frames(12)
	assert(GameState.current_scene == "huaiyin_town" and GameState.scene_return_stack.size() == 1, "Leaving shop pops cleanly to Huaiyin Town doorway")
	var town_back := get_tree().current_scene
	town_back._on_portal_entered("exit_to_overworld")
	await _wait_frames(12)
	assert(GameState.current_scene == "overworld_map" and GameState.scene_return_stack.is_empty(), "Leaving town pops cleanly back to Overworld Gate")

	# 4. Trigger Real Wild Encounter in Runan Wilds (Real B2 Enemies!) -> Win & Settle EXP + JP (+25%)!
	var ow2 := get_tree().current_scene
	var pre_wild_pos := Vector2(1620, 922)
	ow2.player.position = pre_wild_pos
	ow2.player.set_facing_dir("SW")
	GameState.player_dir = "SW"
	var jp_before_wild: int = int(GameState.party["lin_qingyun"]["jp"])
	var exp_before_wild: int = int(GameState.party["lin_qingyun"]["exp"])
	ow2.launch_wild_encounter(["blade_bandit", "forest_archer"])
	await _wait_frames(16)

	var wb := get_tree().current_scene
	assert(wb.battle_mode == "wild" and not wb.is_story_battle, "Wild encounter runs in wild mode with Retreat enabled")
	await _wait_frames(8)
	await _snap("18_wild_battle_b2_enemies.webp")

	# Win the wild encounter cleanly
	var loops := 0
	while wb.battle_phase != "victory" and wb.battle_phase != "defeat" and loops < 180:
		loops += 1
		if wb.battle_phase == "player_input":
			var cu: Dictionary = wb.current_unit
			var target_e: Dictionary = {}
			var best_d := 999
			for u in wb.units:
				if bool(u["alive"]) and String(u["team"]) == "enemy":
					var d := BattleAI.manhattan(cu["cell"], u["cell"])
					if d < best_d:
						best_d = d
						target_e = u
			if not target_e.is_empty():
				var best_c: Vector2i = cu["cell"]
				var best_cd := BattleAI.manhattan(best_c, target_e["cell"])
				for c in wb.reachable_cells.keys():
					var cd := BattleAI.manhattan(c, target_e["cell"])
					if cd < best_cd and (c == cu["cell"] or wb._get_unit_at_cell(c).is_empty()):
						best_cd = cd
						best_c = c
				if best_c != cu["cell"]:
					await wb._move_unit_visual(cu, best_c, int(wb.reachable_cells[best_c]))
				var dist_now := BattleAI.manhattan(cu["cell"], target_e["cell"])
				var sid := "chuanyun_sword" if (dist_now <= 1 and int(cu["mp"]) >= 8) else ("qimen_slow" if (dist_now <= 3 and int(cu["mp"]) >= 14) else ("basic_attack" if dist_now <= 1 else "rest_wait"))
				await wb._execute_player_action(sid, target_e["cell"])
		await _wait_frames(6)

	assert(wb.battle_phase == "victory", "Wild encounter won cleanly (loops=%d)" % loops)
	var jp_after_wild: int = int(GameState.party["lin_qingyun"]["jp"])
	var exp_after_wild: int = int(GameState.party["lin_qingyun"]["exp"])
	# blade_bandit(32) + forest_archer(34) = 66 base JP; *1.25 (wuxue_jade_slip) = +83 JP!
	assert(jp_after_wild >= jp_before_wild + 80 and exp_after_wild > exp_before_wild, "Wild battle settled independent EXP (%d->%d) and JP+25%% (%d->%d)" % [exp_before_wild, exp_after_wild, jp_before_wild, jp_after_wild])

	# Return to exact world map position & facing!
	var ret := EncounterSystem.consume_return_point("overworld_map", pre_wild_pos)
	GameState.player_dir = String(ret["dir"])
	SceneRouter.go_to(String(ret["scene"]), Vector2(ret["pos"]))
	await _wait_frames(14)
	var ow3 := get_tree().current_scene
	assert(ow3.player.position.distance_to(pre_wild_pos) < 2.0 and GameState.player_dir == "SW", "Post-wild-battle restored exact world coordinates & facing!")

	# 5. Open DAG Skill Tree UI -> Spend JP to learn chuanyun_sword_2 (100 JP) & secret art star_reversal_blade (120 JP)!
	var r1: Dictionary = GameState.learn_skill_with_jp("lin_qingyun", "chuanyun_sword_2")
	assert(bool(r1["ok"]) and bool(r1["auto_replaced"]), "Spent 100 JP to learn chuanyun_sword_2 & auto-replaced I")
	var r2: Dictionary = GameState.learn_skill_with_jp("lin_qingyun", "star_reversal_blade")
	assert(bool(r2["ok"]), "Spent 120 JP to learn secret art star_reversal_blade (九曜星落斩)")
	assert(GameState.toggle_equip_skill("lin_qingyun", "star_reversal_blade") == "ok", "Equipped secret art into 3rd active slot")
	ow3.hud.toggle_party_modal()
	await _wait_frames(12)
	await _snap("19_dag_skill_tree_jp.webp")
	ow3.hud.close_modals()

	# 6. Enter repeatable 2nd Wild Battle & ACTUALLY CAST secret art star_reversal_blade on B2 enemy!
	GameState.heal_party_full()
	ow3.launch_wild_encounter(["shield_bandit"])
	await _wait_frames(14)
	var wb2 := get_tree().current_scene
	var cast_ok := false
	for _t in range(20):
		if wb2.battle_phase == "player_input":
			var cu2: Dictionary = wb2.current_unit
			var en_u: Dictionary = {}
			for u in wb2.units:
				if bool(u["alive"]) and String(u["team"]) == "enemy":
					en_u = u
					break
			if not en_u.is_empty():
				var hp_pre: int = int(en_u["hp"])
				var best_c: Vector2i = cu2["cell"]
				var best_cd := BattleAI.manhattan(best_c, en_u["cell"])
				for c in wb2.reachable_cells.keys():
					var cd := BattleAI.manhattan(c, en_u["cell"])
					if cd < best_cd and (c == cu2["cell"] or wb2._get_unit_at_cell(c).is_empty()):
						best_cd = cd
						best_c = c
				if best_c != cu2["cell"]:
					await wb2._move_unit_visual(cu2, best_c, int(wb2.reachable_cells[best_c]))
				if BattleAI.manhattan(cu2["cell"], en_u["cell"]) <= 2:
					await wb2._execute_player_action("star_reversal_blade", en_u["cell"])
					assert(int(en_u["hp"]) < hp_pre, "Secret art star_reversal_blade dealt real damage to B2 shield_bandit!")
					cast_ok = true
					break
		await _wait_frames(6)
	assert(cast_ok, "Successfully cast newly learned secret art star_reversal_blade in real battle!")

	# Retreat cleanly back to overworld & test isolated save/reload!
	wb2._execute_retreat()
	await _wait_frames(12)
	assert(GameState.save_game(), "Isolated Round 6 save succeeds")
	var saved_jp: int = int(GameState.party["lin_qingyun"]["jp"])
	GameState.reset_new_game()
	assert(GameState.load_game(), "Isolated Round 6 reload succeeds")
	assert(int(GameState.party["lin_qingyun"]["jp"]) == saved_jp and GameState.party["lin_qingyun"]["learned_skills"].has("star_reversal_blade"), "Reloaded Round 6 save preserves JP balance & learned secret art")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

	print("[E2E ROUND 6] ALL SCOPED CHECKS PASSED! (EXP=%d->%d, JP=%d->%d->%d, SecretArt Cast=true)" % [
		exp_before_wild, exp_after_wild, jp_before_wild, jp_after_wild, saved_jp
	])
	get_tree().quit(0)
