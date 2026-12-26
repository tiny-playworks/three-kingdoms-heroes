extends Node

# Full live-window E2E regression for ROUTE B (侠勇突阵 · 正面强攻).
# Verifies: full 4-enemy battle (including Forest Archer, Boss NOT shaken), real victory,
# Huben Bracer reward, post-victory town feedback, anti-duplicate reward lock, and
# isolated save/reload round-trip without touching user://save_slot_1.json.

const SHOT_DIR := "res://docs/screenshots"
const TEST_SAVE := "user://test_e2e_assault.json"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SHOT_DIR)
	call_deferred("_detach_and_run")

func _detach_and_run() -> void:
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	_run_assault_e2e()

func _wait_frames(n: int = 8) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _snap(filename: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := img.save_webp(SHOT_DIR + "/" + filename, false, 0.90)
	print("[SHOT ASSAULT] %s -> err=%d" % [filename, err])

func _run_assault_e2e() -> void:
	var ok := true
	GameState.active_save_path = TEST_SAVE
	GameState.reset_new_game()

	# 1. Town: Accept courage quest + grab shrine scroll + equip skills
	SceneRouter.go_to("huaiyin_town", Vector2(620, 725))
	await _wait_frames(12)
	var town := get_tree().current_scene
	town._trigger_interact("shrine_scroll")
	await _wait_frames(4)
	town.dialogue.advance()
	town._on_dialogue_choice("zhou_accept_courage")
	town.dialogue._close()

	# 2. Tavern: Choose Assault Route -> Xu Chu joins with Courage +14
	SceneRouter.go_to("zuiyue_tavern", Vector2(540, 450))
	await _wait_frames(12)
	var tavern := get_tree().current_scene
	tavern._on_dialogue_choice("route_assault")
	tavern.dialogue._close()
	GameState.toggle_equip_skill("lin_qingyun", "jifeng_combo")
	GameState.toggle_equip_skill("lin_qingyun", "passive_jifeng")
	# Give 1 extra balm (player could buy from Merchant Chen with 50 silver) to ensure clean assault clear
	GameState.gold -= 50
	GameState.add_item("jinchuang_balm", 1)

	if GameState.route_choice != "assault" or GameState.courage < 28 or not GameState.has_hero("xu_chu"):
		printerr("[ASSAULT FAIL] Pre-battle state invalid: route=%s courage=%d xuchu=%s" % [GameState.route_choice, GameState.courage, str(GameState.has_hero("xu_chu"))])
		ok = false

	# 3. Battle: Verify ALL 4 enemies spawned (including forest_archer) and boss NOT shaken!
	SceneRouter.go_to("gudu_battle")
	await _wait_frames(14)
	var battle := get_tree().current_scene
	while battle._dialogue.is_open():
		battle._dialogue.advance()
		await _wait_frames(4)
	await _wait_frames(10)

	var enemy_count := 0
	var has_archer := false
	var boss_shaken := false
	for u in battle.units:
		if String(u["team"]) == "enemy":
			enemy_count += 1
			if String(u["uid"]) == "enemy_archer": has_archer = true
			if String(u["uid"]) == "enemy_boss": boss_shaken = bool(u["shaken"])

	if enemy_count != 4 or not has_archer or boss_shaken:
		printerr("[ASSAULT FAIL] Expected 4 unshaken enemies incl archer, got count=%d archer=%s shaken=%s" % [enemy_count, str(has_archer), str(boss_shaken)])
		ok = false

	await _snap("09_assault_route_4enemies.webp")

	# Play out full 4-enemy battle to genuine victory
	var safety := 0
	while battle.battle_phase != "victory" and battle.battle_phase != "defeat" and safety < 320:
		safety += 1
		if battle.battle_phase == "player_input":
			var cu: Dictionary = battle.current_unit
			if int(cu["hp"]) < int(cu["max_hp"]) * 0.50 and GameState.get_item_count("jinchuang_balm") > 0:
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
				await battle._execute_player_action(chosen_sid, target_e["cell"])
		await _wait_frames(6)

	if battle.battle_phase != "victory":
		printerr("[ASSAULT FAIL] Did not reach victory, phase=", battle.battle_phase)
		ok = false
	if not GameState.has_item("huben_bracer"):
		printerr("[ASSAULT FAIL] Route B reward huben_bracer missing!")
		ok = false

	# 4. Return to Town -> Claim Elder Zhou Reward -> Save & Reload Isolated
	SceneRouter.go_to("huaiyin_town", Vector2(880, 665))
	await _wait_frames(12)
	var town2 := get_tree().current_scene
	town2._trigger_interact("elder_zhou")
	town2.dialogue._close()
	GameState.equip_accessory("xu_chu", "huben_bracer")
	var saved := GameState.save_game()
	if not saved or GameState.quest_stage != 4:
		printerr("[ASSAULT FAIL] Failed post-victory save or stage != 4")
		ok = false

	# Reset & Reload from isolated test file
	GameState.reset_new_game()
	var reloaded := GameState.load_game()
	if not reloaded or GameState.route_choice != "assault" or GameState.party["xu_chu"]["accessory"] != "huben_bracer":
		printerr("[ASSAULT FAIL] Isolated reload failed to restore assault route + huben_bracer")
		ok = false

	var dup := GameState.claim_reward_once("zhou_victory_reward", {"gold": 220})
	if dup:
		printerr("[ASSAULT FAIL] Duplicate reward allowed!")
		ok = false

	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	print("[ASSAULT E2E] ok=%s enemies=%d loops=%d courage=%d gold=%d" % [str(ok), enemy_count, safety, GameState.courage, GameState.gold])
	get_tree().quit(0 if ok else 1)
