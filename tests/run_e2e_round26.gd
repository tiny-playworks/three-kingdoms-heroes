extends "res://tests/run_e2e_round25.gd"

var completed := 0

func _run() -> void:
	get_tree().current_scene = null
	AudioManager._streams.clear()
	GameState.save_dir_override = "user://tests/r26_%d/" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(GameState.save_dir_override)
	GameState.active_save_path = GameState.resolve_slot_path(1)
	await _route("knock", "diplomacy")
	await _route("pot", "assault")
	await _legacy()
	_check(completed == 3, "Both journeys and legacy revisit finished")
	print("R26 COMPLETE failures=", failures)
	get_tree().quit(1 if failures else 0)

func _read(d: DialogueBox) -> void:
	for i in 24:
		if not d.is_open() or d._waiting_choice:
			return
		await _key(KEY_ENTER)
	_check(false, "Dialogue stalled")

func _choose_index(d: DialogueBox, idx: int) -> void:
	await _read(d)
	_check(d._waiting_choice and d._choices_box.get_child_count() > idx, "Reached choice %d" % idx)
	for i in idx:
		await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	await _read(d)

func _visit(scene, id: String) -> void:
	for it in scene.interactables:
		if it.id == id:
			scene.player.position = Vector2(it.pos) + Vector2(0, 45)
			await _key(KEY_E)
			_check(scene.dialogue.is_open(), "E interacts with " + id)
			return
	_check(false, "Missing " + id)

func _route(plan: String, route: String) -> void:
	print("BEGIN ", plan, " ", route)
	GameState.reset_new_game("沈砚", true)
	SceneRouter.go_to("cloud_valley_observatory")
	var cv = await _wait()
	await _read(cv.dialogue)
	_check("半个" in cv.dialogue._text_label.text, "Museum memory precedes choice")
	if plan == "knock":
		await _shot("113_r26_cloud")
	await _choose_index(cv.dialogue, 1)
	cv._trigger_interact("zuoci")
	await _choose_index(cv.dialogue, 1)
	_check(GameState.tutorial_completed and GameState.has_item("armillary_shard"), "Starter kit and optional training")
	cv._on_portal_entered("exit_to_overworld")
	var world = await _wait()
	world.trigger_location("huaiyin_town")
	var town = await _wait()
	await _visit(town, "elder_zhou")
	await _choose_index(town.dialogue, 0 if plan == "knock" else 1)
	await _visit(town, "refugee_woman")
	if plan == "pot":
		await _shot("114_r26_cart")
	await _choose_index(town.dialogue, 1 if plan == "knock" else 0)
	_check(GameState.gold == (150 if plan == "pot" else 180) and GameState.get_item_count("cloud_valley_herbs") == (4 if plan == "pot" else 2), "Plan cost and supplies")
	if plan == "knock":
		await _visit(town, "merchant_chen")
		await _choose_index(town.dialogue, 0)
		_check(GameState.has_item("salt_ledger"), "Ledger collected")
	town._on_portal_entered("enter_tavern")
	var inn = await _wait()
	await _visit(inn, "xu_chu")
	await _key(KEY_ENTER)
	_check("沈砚" in inn.dialogue._text_label.text and ("两短一长" if plan == "knock" else "粥") in inn.dialogue._text_label.text, "Plan heard at table")
	await _read(inn.dialogue)
	if plan == "knock":
		await _shot("115_r26_xuchu")
	await _choose_index(inn.dialogue, 0 if route == "diplomacy" else 1)
	_check(GameState.quest_stage == 2 and GameState.has_hero("xu_chu") and GameState.route_choice == route, "Xu Chu recruited on " + route)
	inn._on_portal_entered("exit_to_town")
	town = await _wait()
	_check(GameState.save_to_slot(1), "Save before ford")
	GameState.reset_new_game()
	_check(SceneRouter.load_saved_scene(1), "Reload before ford")
	town = await _wait()
	_check(GameState.world_flags.get("huaiyin_cart") == plan and GameState.has_hero("xu_chu"), "Plan and squad restored")
	town._on_portal_entered("go_gudu_battle")
	var battle = await _wait()
	var shield: Dictionary = battle.units.filter(func(u): return u.uid == "enemy_shield")[0]
	_check(shield.shaken == (plan == "knock") and battle.units.size() == (5 if route == "diplomacy" else 6), "Guard status and original enemy count")
	_check(("密账" if plan == "knock" else "盾手") in battle._dialogue._text_label.text, "Opening reflects evidence")
	await _key(KEY_ENTER)
	if plan == "knock":
		await _key(KEY_ENTER)
		await _shot("116_r26_signal")
	_check(("敲车帮" if plan == "knock" else "粥") in battle._dialogue._text_label.text, "Cart feedback at ford")
	await _read(battle._dialogue)
	await _fight(battle)
	_check(battle.battle_phase == "victory" and GameState.has_item("qingyu_pendant" if route == "diplomacy" else "huben_bracer"), "Real victory and route loot " + route)
	if battle.battle_phase != "victory":
		return
	await _click(battle._result_btn_box.get_child(0))
	town = get_tree().current_scene
	await _visit(town, "elder_zhou")
	await _read(town.dialogue)
	var gold := GameState.gold
	_check(GameState.quest_stage == 4 and GameState.get_item_count("qingshen_talisman") == 1, "Turn in once")
	GameState.reset_new_game()
	_check(SceneRouter.load_saved_scene(0), "Resume from isolated reward autosave")
	town = await _wait()
	await _visit(town, "refugee_woman")
	_check(("门闩" if plan == "knock" else "三碗") in town.dialogue._text_label.text, "Mother recalls " + plan)
	await _shot("117_r26_door" if plan == "knock" else "118_r26_porridge")
	await _read(town.dialogue)
	await _visit(town, "elder_zhou")
	await _read(town.dialogue)
	_check(GameState.gold == gold and GameState.get_item_count("qingshen_talisman") == 1, "Return cannot repay")
	town._on_portal_entered("exit_to_overworld")
	world = await _wait()
	world.trigger_location("cloud_valley_observatory")
	cv = await _wait()
	_check("天枢" in cv.dialogue._text_label.text, "Cloud valley debrief")
	await _read(cv.dialogue)
	completed += 1

func _legacy() -> void:
	GameState.reset_new_game()
	GameState.gold = 0
	SceneRouter.go_to("huaiyin_town")
	var town = await _wait()
	await _visit(town, "refugee_woman")
	await _choose_index(town.dialogue, 0)
	_check(not GameState.claimed_rewards.has("comfort_refugee") and not GameState.world_flags.has("huaiyin_cart"), "Short silver does not lock investigation")
	town._on_portal_entered("enter_tavern")
	var first = await _wait()
	await _visit(first, "xu_chu")
	await _key(KEY_ENTER)
	_check("筷子" in first.dialogue._text_label.text, "Uninvestigated meeting uses original table plan")
	await _choose_index(first.dialogue, 2)
	_check(not GameState.has_hero("xu_chu"), "May postpone recruitment")
	GameState.reset_new_game()
	GameState.quest_stage = 4
	GameState.claimed_rewards["comfort_refugee"] = true
	GameState.claimed_rewards["zhou_victory_reward"] = true
	SceneRouter.go_to("huaiyin_town")
	town = await _wait()
	await _visit(town, "refugee_woman")
	_check("车绳" in town.dialogue._text_label.text, "Legacy comfort flag has neutral homecoming")
	await _read(town.dialogue)
	town._on_portal_entered("enter_tavern")
	var inn = await _wait()
	await _visit(inn, "xu_chu")
	await _choose_index(inn.dialogue, 0)
	_check(GameState.quest_stage == 4 and GameState.has_hero("xu_chu") and GameState.gold == 180 and not GameState.world_flags.has("huaiyin_cart"), "Solo clear can recruit late without replaying rewards")
	completed += 1

# Same nearest-target strategy as the original assault scenario, no stat overrides.
func _fight(battle) -> void:
	var safety := 0
	while battle.battle_phase != "victory" and battle.battle_phase != "defeat" and safety < 180:
		safety += 1
		if battle.battle_phase == "player_input":
			var cu: Dictionary = battle.current_unit
			if int(cu["hp"]) < int(cu["max_hp"]) * 0.50 and GameState.get_item_count("jinchuang_balm") > 0:
				await battle._use_balm_on_self()
				await _wait(6)
				continue
			if cu.hp < cu.max_hp * 0.45 and GameState.has_item("cloud_valley_herbs"):
				await battle._use_healing_item("cloud_valley_herbs", "云谷草药散", 45)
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
				var best_cd: int = battle.astar.get_id_path(best_c, target_e.cell).size()
				for c in battle.reachable_cells.keys():
					var cd: int = battle.astar.get_id_path(c, target_e.cell).size()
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
				print("Turn ", cu.uid, " ", cu.cell, " ", chosen_sid, " -> ", target_e.cell)
				battle.selected_skill_id = chosen_sid
				await battle._execute_player_action(chosen_sid, target_e["cell"])
		await _wait(6)
