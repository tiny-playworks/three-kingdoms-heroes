extends Node

# Diplomacy-route real-window E2E walkthrough + WebP capture.
# Uses an ISOLATED save file (user://test_e2e_diplomacy.json) so player saves are NEVER touched!

const SHOT_DIR := "res://docs/screenshots"
const TEST_SAVE := "user://test_e2e_diplomacy.json"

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
	print("[SHOT] %s -> err=%d (%dx%d)" % [full_path, err, img.get_width(), img.get_height()])

func _wait_frames(n: int = 8) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _run_e2e() -> void:
	GameState.active_save_path = TEST_SAVE
	GameState.reset_new_game()

	# 1. Title Screen + New Game Custom Chinese Naming Flow
	SceneRouter.go_to("main_menu")
	await _wait_frames(14)
	await _snap("01_title.webp")
	var menu := get_tree().current_scene
	menu.open_naming_modal()
	# Verify empty name validation blocks start
	menu._name_input.text = "   "
	assert(not menu.confirm_start_new_game(), "Empty name should be rejected!")
	# Enter custom Chinese name "沈清河" & capture Naming Screen WebP (with cleared error!)
	menu.set_name_text("沈清河")
	assert(menu._name_err_lbl.text == "", "Validation error must clear when valid name entered!")
	await _wait_frames(8)
	await _snap("01b_new_game_naming.webp")
	assert(menu.confirm_start_new_game(true), "Custom Chinese name should succeed!")
	await _wait_frames(16)

	# 2. Isometric Huaiyin Town Exploration (showing custom name "沈清河" + 8-dir S/SW/E idle!)
	var town := get_tree().current_scene
	town.player.position = Vector2(935, 625)
	town.player.set_facing_dir("S")
	await _wait_frames(8)
	await _snap("02a_town_isometric_overview.webp")

	# Inspect hidden shrine scroll + Elder Zhou dialogue
	town._trigger_interact("shrine_scroll")
	await _wait_frames(6)
	town.dialogue.advance()
	await _wait_frames(4)
	town.player.position = Vector2(615, 725)
	town.player.set_facing_dir("NW")
	town._trigger_interact("elder_zhou")
	await _wait_frames(12)
	await _snap("02_town_dialogue.webp")

	town.dialogue.advance()
	await _wait_frames(4)
	town.dialogue.advance()
	await _wait_frames(4)
	town.dialogue.advance()
	await _wait_frames(4)
	town._on_dialogue_choice("zhou_accept_benevolent")
	town.dialogue._close()
	town.hud.set_toolbar_visible(true)
	town._on_dialogue_choice("chen_ask_intel")
	town.dialogue._close()
	town.hud.set_toolbar_visible(true)
	await _wait_frames(6)

	# 3. Enter Zuiyue Tavern Interior + Dual-Route Choice with Real @han_25d_town Xu Chu
	SceneRouter.go_to("zuiyue_tavern", Vector2(545, 455))
	await _wait_frames(14)
	var tavern := get_tree().current_scene
	tavern.player.set_facing_dir("NW")
	tavern._on_dialogue_choice("take_herbal_wine")
	tavern._trigger_interact("xu_chu")
	await _wait_frames(6)
	tavern.dialogue.advance()
	await _wait_frames(4)
	tavern.dialogue.advance()
	await _wait_frames(10)
	await _snap("03_tavern_dual_route.webp")

	# Choose Diplomacy Route -> Xu Chu joins party!
	tavern._on_dialogue_choice("route_diplomacy")
	await _wait_frames(6)
	tavern.dialogue._close()
	tavern.hud.set_toolbar_visible(true)
	GameState.toggle_equip_skill("lin_qingyun", "jifeng_combo")
	GameState.toggle_equip_skill("lin_qingyun", "passive_jifeng")
	tavern.hud._selected_char_id = "xu_chu"
	tavern.hud.toggle_party_modal()
	await _wait_frames(10)
	await _snap("04_party_skill_slots.webp")
	tavern.hud.close_modals()

	# 4. Enter Gudu Battlefield (In-Scene Vertical Command Menu + Skill Submenu + Top Timeline Preview!)
	SceneRouter.go_to("gudu_battle")
	await _wait_frames(15)
	var battle := get_tree().current_scene
	while battle._dialogue.is_open():
		battle._dialogue.advance()
		await _wait_frames(4)
	await _wait_frames(12)
	# Verify story battle disables Retreat button
	assert(battle._cmd_buttons.size() == 6 and battle._cmd_buttons[5].disabled, "Story battle Retreat must be disabled!")
	# Open Skill Submenu in non-occluding safe margin & verify ZERO unit overlap!
	battle._open_skill_submenu()
	battle._update_timeline_ui(0, 124, true, "疾风连刺")
	battle._redraw_grid()
	await _wait_frames(10)
	var sub_overlaps: int = battle.get_rect_unit_overlap_count(Rect2(battle._submenu_panel.position, battle._submenu_panel.size))
	assert(sub_overlaps == 0, "Secondary submenu must NOT occlude any chessboard character (overlaps=%d)!" % sub_overlaps)
	await _snap("05_battle_timeline_preview.webp")
	battle._open_main_menu()

	# Play out full battle to genuine Victory
	var safety := 0
	var captured_mid := false
	while battle.battle_phase != "victory" and battle.battle_phase != "defeat" and safety < 240:
		safety += 1
		if battle.battle_phase == "player_input":
			var cu: Dictionary = battle.current_unit
			if int(cu["hp"]) < int(cu["max_hp"]) * 0.45 and GameState.get_item_count("jinchuang_balm") > 0:
				await battle._use_balm_on_self()
				await _wait_frames(6)
				continue
			var target_e: Dictionary = {}
			var best_d := 999
			for u in battle.units:
				if bool(u["alive"]) and String(u["team"]) == "enemy":
					var d := BattleAI.manhattan(cu["cell"], u["cell"])
					if d < best_d:
						best_d = d
						target_e = u
			if not target_e.is_empty():
				var best_c: Vector2i = cu["cell"]
				var best_cd := BattleAI.manhattan(best_c, target_e["cell"])
				for c in battle.reachable_cells.keys():
					var cd := BattleAI.manhattan(c, target_e["cell"])
					if cd < best_cd and (c == cu["cell"] or battle._get_unit_at_cell(c).is_empty()):
						best_cd = cd
						best_c = c
				if best_c != cu["cell"]:
					await battle._move_unit_visual(cu, best_c, int(battle.reachable_cells[best_c]))
				var chosen_sid := "rest_wait"
				var dist_now := BattleAI.manhattan(cu["cell"], target_e["cell"])
				for sid in cu.get("equipped_active", []):
					var sk := DataRegistry.get_skill(String(sid))
					if int(cu["mp"]) >= int(sk.get("mp_cost", 0)) and String(sk.get("target_type", "")) == "enemy" and dist_now <= int(sk.get("range", 1)):
						chosen_sid = String(sid)
						break
				if chosen_sid == "rest_wait" and dist_now <= 1:
					chosen_sid = "basic_attack"
				battle.selected_skill_id = chosen_sid
				if not captured_mid and cu["uid"] == "xu_chu" and dist_now <= 1:
					battle._update_timeline_ui(battle.moved_steps_this_turn, 142, true, "虎痴裂地")
					battle._redraw_grid()
					await _wait_frames(6)
					await _snap("06_battle_xuchu_smash.webp")
					captured_mid = true
				await battle._execute_player_action(chosen_sid, target_e["cell"])
		await _wait_frames(8)

	var battle_won: bool = (String(battle.battle_phase) == "victory")
	print("[E2E DIPLOMACY] Battle ended with phase=", battle.battle_phase, " in loops=", safety)
	await _wait_frames(12)
	await _snap("06b_battle_victory.webp")

	# 5. Return to Huaiyin Town -> Post-Victory Grain Cart + Elder Zhou Reward + Isolated Save!
	SceneRouter.go_to("huaiyin_town", Vector2(885, 660))
	await _wait_frames(15)
	var town2 := get_tree().current_scene
	town2._trigger_interact("elder_zhou")
	await _wait_frames(6)
	town2.dialogue.advance()
	await _wait_frames(4)
	town2.dialogue.advance()
	await _wait_frames(4)
	town2.dialogue.advance()
	await _wait_frames(6)
	GameState.equip_accessory("lin_qingyun", "qingyu_pendant")
	GameState.player_pos = Vector2(870, 670)
	town2.player.position = GameState.player_pos
	town2.player.set_facing_dir("SE")
	var saved_ok := GameState.save_game()
	print("[E2E DIPLOMACY] Saved isolated ok=", saved_ok, " stage=", GameState.quest_stage, " gold=", GameState.gold, " virtues=", [GameState.wisdom, GameState.benevolence, GameState.courage])
	await _wait_frames(14)
	await _snap("07_town_post_victory_saved.webp")

	get_tree().quit(0 if battle_won and saved_ok else 1)
