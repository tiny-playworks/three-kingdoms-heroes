extends "res://tests/run_e2e_round26.gd"

func _run() -> void:
	get_tree().current_scene = null
	AudioManager._streams.clear()
	GameState.save_dir_override = "user://tests/r31_%d/" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(GameState.save_dir_override)
	GameState.active_save_path = GameState.resolve_slot_path(1)
	GameState.reset_new_game("方闻", true)
	GameState.world_flags.cv_awakened = true
	SceneRouter.go_to("cloud_valley_observatory", Vector2(1175, 698))
	await _wait(40)
	_check(GameState.current_scene == "overworld_map" and GameState.get_slot_metadata(0).get("current_scene") == "overworld_map", "Stair exit checkpoints outside valley")
	await _approach()
	if not failures:
		await _invite()
	if not failures:
		await _ford()
	print("R31 COMPLETE failures=", failures)
	get_tree().quit(1 if failures else 0)

func _point(scene: Node2D, pos: Vector2) -> void:
	var pt := scene.get_global_transform_with_canvas() * pos
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = pt
		ev.global_position = pt
		ev.pressed = pressed
		get_viewport().push_input(ev, true)

func _approach() -> void:
	GameState.encounter_cooldown = 50
	var start := Vector2(6932, 3290)
	var gate := Vector2(6855, 3555)
	SceneRouter.go_to("overworld_map", start)
	var world = await _wait()
	for node in WorldRegistry.ACCESSIBLE_NODES:
		var path: PackedVector2Array = world._path_to(node.gate_pos)
		var prev := start
		var clear: bool = not path.is_empty() and path[-1] == node.gate_pos
		for pt in path:
			clear = clear and world._clear_segment(prev, pt) and not world._is_blocked(pt)
			prev = pt
		_check(clear, "Unobstructed route to " + node.id)
	_point(world, gate)
	_check(world.pending_node_id == "huaiyin_town" and world._walk_path.size() > 1, "Click gate behind solid town starts detour")
	await _wait(24)
	var paused: Vector2 = world.player.position
	await _key(KEY_M)
	await _wait(22)
	_check(world.overview_mode and world._overview_player_pin.position == paused and world.player.position == paused and not world._terrain_panel.visible and not world.hud._toolbar.visible, "M pauses travel with same-position marker")
	await _key(KEY_ESCAPE)
	_check(not world.overview_mode and world._terrain_panel.visible and world.hud._toolbar.visible, "Escape resumes walking")
	var crossed := false
	for i in 280:
		if GameState.current_scene != "overworld_map": break
		crossed = crossed or world._is_blocked(world.player.position)
		if i == 47: await _shot("140_r31_detour")
		await _wait(1)
	_check(not crossed and GameState.current_scene == "huaiyin_town" and GameState.overworld_pos.distance_to(gate) < 0.1, "Walk around wall and enter at gate")
	if GameState.current_scene != "huaiyin_town": return
	var town = await _wait()
	_point(town, Vector2(906, 506))
	await _wait(56)
	_check(GameState.current_scene == "zuiyue_tavern" and GameState.scene_return_stack.size() == 2, "Click tavern steps enters with two return anchors")

func _invite() -> void:
	var inn = get_tree().current_scene
	_check(GameState.save_to_slot(1), "Manual save before invitation")
	var manual := FileAccess.get_file_as_string(GameState.resolve_slot_path(1))
	await _key(KEY_E)
	await _choose_index(inn.dialogue, 1)
	_check(GameState.has_hero("xu_chu") and GameState.quest_stage == 2 and GameState.route_choice == "assault", "E and Enter choose Xu Chu assault route")
	var courage := GameState.courage
	var pos: Vector2 = inn.player.position
	var facing := GameState.player_dir
	GameState.reset_new_game()
	SceneRouter.go_to("main_menu")
	var title = await _wait()
	_check("醉月酒肆" in title._btn_cont.text, "Continue targets new tavern checkpoint")
	await _click(title._btn_cont)
	inn = await _wait()
	_check(GameState.current_scene == "zuiyue_tavern" and GameState.has_hero("xu_chu") and GameState.route_choice == "assault" and GameState.quest_stage == 2 and GameState.courage == courage, "Title Continue restores Xu Chu, route and virtues")
	if failures: return
	_check(not inn._npc_xuchu.visible and inn.player.position == pos and inn.player.visual.logical_dir == facing and GameState.scene_return_stack.size() == 2, "Returned inside tavern, no duplicate hero")
	await _shot("141_r31_resumed")
	_point(inn, Vector2(506, 502))
	await _wait(34)
	_check(GameState.current_scene == "huaiyin_town" and GameState.player_pos == Vector2(905, 575) and GameState.scene_return_stack.size() == 1, "Walk out through restored tavern door")
	_check(SceneRouter.load_saved_scene(1), "Load pre-recruitment manual slot")
	inn = await _wait()
	GameState.quest_stage = 4
	GameState.route_choice = "assault"
	inn._refresh_tavern_visuals()
	_check("许褚" in GameState.get_quest_objective(), "Solo clear gives local late recruitment clue")
	await _key(KEY_E)
	await _choose_index(inn.dialogue, 0)
	GameState.reset_new_game()
	_check(SceneRouter.load_saved_scene(0), "Reload late invitation autosave")
	await _wait()
	_check(GameState.has_hero("xu_chu") and GameState.quest_stage == 4 and GameState.route_choice == "assault" and GameState.courage == 10, "Late join persists without replaying route bonus")
	_check(manual == FileAccess.get_file_as_string(GameState.resolve_slot_path(1)), "Manual slot unchanged")

func _ford() -> void:
	GameState.reset_new_game()
	GameState.player_dir = "NW"
	var pos := Vector2(7503, 4014)
	SceneRouter.go_to("overworld_map", pos)
	var world = await _wait()
	await _key(KEY_E)
	await _read(world.dialogue)
	_check(world.dialogue._waiting_choice, "Ford offers a solo challenge")
	await _key(KEY_ENTER)
	var battle = await _wait()
	if not SceneRouter.is_in_battle:
		_check(false, "Enter ford by E")
		return
	await _read(battle._dialogue)
	await _key(KEY_W)
	await _key(KEY_ENTER)
	world = await _wait()
	_check(GameState.current_scene == "overworld_map" and world.player.position == pos and world.player.visual.logical_dir == "NW" and GameState.encounter_cooldown >= 14, "Solo retreat restores exact approach and direction")
