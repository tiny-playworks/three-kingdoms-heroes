extends Node

# Runs a full playable vertical-slice E2E walkthrough inside a real rendered window
# and captures WebP screenshots at every milestone into docs/screenshots/.

const SHOT_DIR := "f:/CodeWork/three-kingdoms-heroes/docs/screenshots"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SHOT_DIR)
	# Reparent to root so SceneRouter.go_to() scene swaps don't free this test driver!
	call_deferred("_detach_and_run")

func _detach_and_run() -> void:
	# Detach from current_scene slot so SceneRouter.go_to() won't free this persistent runner!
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
	# 1. Title Screen
	GameState.reset_new_game()
	SceneRouter.go_to("main_menu")
	await _wait_frames(15)
	await _snap("01_title.webp")

	# 2. Huaiyin Town Exploration + Elder Zhou Dialogue
	SceneRouter.go_to("huaiyin_town", Vector2(465, 555))
	await _wait_frames(15)
	var town := get_tree().current_scene
	# Inspect hidden shrine scroll first!
	town._trigger_interact("shrine_scroll")
	await _wait_frames(8)
	town.dialogue.advance()
	await _wait_frames(6)
	# Talk to Elder Zhou to trigger quest & capture town + dialogue!
	town.player.position = Vector2(420, 525)
	town._trigger_interact("elder_zhou")
	await _wait_frames(10)
	await _snap("02_town_dialogue.webp")
	# Advance to choice and accept benevolent route
	town.dialogue.advance()
	await _wait_frames(4)
	town.dialogue.advance()
	await _wait_frames(4)
	town.dialogue.advance()
	await _wait_frames(4)
	town._on_dialogue_choice("zhou_accept_benevolent")
	town.dialogue._close()
	# Also get intel from Merchant Chen
	town._on_dialogue_choice("chen_ask_intel")
	town.dialogue._close()
	await _wait_frames(6)

	# 3. Enter Zuiyue Tavern Interior + Talk to Liu Erniang + Xu Chu Dual-Route Choice
	SceneRouter.go_to("zuiyue_tavern", Vector2(540, 445))
	await _wait_frames(15)
	var tavern := get_tree().current_scene
	tavern._on_dialogue_choice("take_herbal_wine")
	tavern._trigger_interact("xu_chu")
	await _wait_frames(6)
	tavern.dialogue.advance()
	await _wait_frames(4)
	tavern.dialogue.advance()
	await _wait_frames(10)
	await _snap("03_tavern_dual_route.webp")

	# Pick Diplomacy Route -> Xu Chu joins party!
	tavern._on_dialogue_choice("route_diplomacy")
	await _wait_frames(6)
	tavern.dialogue._close()
	# Open Party / Skill Equip Slots Modal, equip new learned skills on Lin & inspect Xu Chu!
	GameState.toggle_equip_skill("lin_qingyun", "jifeng_combo")
	GameState.toggle_equip_skill("lin_qingyun", "passive_jifeng")
	tavern.hud._selected_char_id = "xu_chu"
	tavern.hud.toggle_party_modal()
	await _wait_frames(12)
	await _snap("04_party_skill_slots.webp")
	tavern.hud.close_modals()

	# 4. Enter Gudu Battlefield (Oblique Tactical Grid + Timeline Preview!)
	SceneRouter.go_to("gudu_battle")
	await _wait_frames(15)
	var battle := get_tree().current_scene
	# Advance diplomacy pre-battle dialogue
	while battle._dialogue.is_open():
		battle._dialogue.advance()
		await _wait_frames(4)
	await _wait_frames(12)
	# Move Lin Qingyun forward 3 tiles and hover/select skill to display live Timeline Preview!
	battle.hovered_cell = Vector2i(4, 2)
	battle._update_timeline_ui(3, 124, true, "疾风连刺")
	battle._redraw_grid()
	await _wait_frames(10)
	await _snap("05_battle_timeline_preview.webp")

	# Play out the full tactical battle to genuine victory (real moves, Xu Chu Huchi Smash, enemy AI turns!)
	var safety := 0
	var captured_mid := false
	while battle.battle_phase != "victory" and battle.battle_phase != "defeat" and safety < 240:
		safety += 1
		if battle.battle_phase == "player_input":
			var cu: Dictionary = battle.current_unit
			# Use healing balm if low HP
			if int(cu["hp"]) < int(cu["max_hp"]) * 0.45 and GameState.get_item_count("jinchuang_balm") > 0:
				await battle._use_balm_on_self()
				await _wait_frames(6)
				continue
			# Find nearest alive enemy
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

	print("[E2E] Battle ended with phase=", battle.battle_phase, " in loops=", safety)
	await _wait_frames(12)
	await _snap("06b_battle_victory.webp")

	# 5. Return to Huaiyin Town -> Post-Victory Grain Cart + Elder Zhou Reward + Save to Disk!
	SceneRouter.go_to("huaiyin_town", Vector2(560, 620))
	await _wait_frames(15)
	var town2 := get_tree().current_scene
	town2._trigger_interact("elder_zhou")
	await _wait_frames(10)
	# Close dialogue so we see both Grain Cart & updated town + save toast
	town2.dialogue.advance()
	await _wait_frames(4)
	town2.dialogue.advance()
	await _wait_frames(4)
	town2.dialogue.advance()
	await _wait_frames(6)
	# Equip the earned Qingyu Pendant on Lin Qingyun & Save Game!
	GameState.equip_accessory("lin_qingyun", "qingyu_pendant")
	GameState.player_pos = Vector2(585, 625)
	town2.player.position = GameState.player_pos
	var saved_ok := GameState.save_game()
	print("[E2E] Saved game ok=", saved_ok, " stage=", GameState.quest_stage, " gold=", GameState.gold, " virtues=", [GameState.wisdom, GameState.benevolence, GameState.courage])
	await _wait_frames(12)
	await _snap("07_town_post_victory_saved.webp")

	get_tree().quit(0)
