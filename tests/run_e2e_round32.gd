extends "res://tests/run_e2e_round26.gd"

func _run() -> void:
	get_tree().current_scene = null
	AudioManager._streams.clear()
	GameState.save_dir_override = "user://tests/r32_%d/" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(GameState.save_dir_override)
	GameState.active_save_path = GameState.resolve_slot_path(1)
	GameState.reset_new_game()
	if "--field-only" in OS.get_cmdline_user_args():
		await _field()
		print("R32 FIELD COMPLETE failures=", failures)
		get_tree().quit(1 if failures else 0)
		return
	await _keyboard()
	if not failures:
		await _receipts()
		# Exercise only the inherited R25 skill/chain forecast fixture.
		await _forecast()
	print("R32 COMPLETE failures=", failures)
	get_tree().quit(1 if failures else 0)

func _keyboard() -> void:
	SceneRouter.start_battle({"mode": "story", "return_scene": "huaiyin_town"})
	var b = await _wait()
	await _read(b._dialogue)
	# Last opponent at the far side of the fence. One real finishing blow.
	var hero: Dictionary = b.current_unit
	var enemy: Dictionary = b.units[1]
	var start := Vector2i(2, 1)
	var dest := Vector2i(4, 1)
	hero.cell = start
	b.turn_start_cell = start
	var holder: Node2D = b.unit_nodes[hero.uid]
	var sprite: DirectionalSprite2D = holder.get_node("DirSprite")
	holder.position = b.cell_to_screen(start)
	enemy.cell = Vector2i(5, 1)
	enemy.hp = 1
	b.unit_nodes[enemy.uid].position = b.cell_to_screen(enemy.cell)
	for u in b.units.slice(2):
		u.alive = false
		b._refresh_unit_visual(u)
	b._compute_reachable_cells(hero)
	var original := sprite.logical_dir
	for attempt in 2:
		await _key(KEY_ENTER)
		await _key(KEY_RIGHT)
		await _key(KEY_RIGHT)
		var preview: Array = b._hover_path_cells.duplicate()
		_check(preview.size() == 5 and preview.back() == dest and not preview.has(Vector2i(3, 1)) and "+48" in b._preview_lbl.text, "Four-step detour around occupied fence cell")
		if failures: return
		if attempt == 0: await _shot("142_r32_path")
		await _key(KEY_ENTER)
		var visited := [start]
		var on_route := true
		for i in 48:
			if hero.cell != visited.back(): visited.append(hero.cell)
			if b.battle_phase == "player_input": break
			var idx := visited.size() - 1
			var p: Vector2 = b.cell_to_screen(preview[idx])
			var q: Vector2 = b.cell_to_screen(preview[idx + 1])
			on_route = on_route and Geometry2D.get_closest_point_to_segment(holder.position, p, q).distance_to(holder.position) < 0.1
			await _wait(1)
		_check(on_route and visited == preview and b.moved_steps_this_turn == 4 and holder.position == b.cell_to_screen(dest), "Animated feet follow exact preview")
		if attempt == 0:
			await _key(KEY_ENTER)
			_check(b.moved_steps_this_turn == 0 and hero.cell == start and sprite.logical_dir == original, "Undo restores facing and steps")
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	await _key(KEY_ENTER)
	await _key(KEY_RIGHT)
	_check(b.input_mode == "target_select" and b.hovered_cell == enemy.cell and "可击破" in b._mode_hint_lbl.text, "Keyboard targets only enemy and previews defeat")
	await _key(KEY_ESCAPE)
	_check(b.input_mode == "submenu_skill", "Escape returns one level")
	await _key(KEY_ENTER)
	await _key(KEY_LEFT)
	await _key(KEY_SPACE)
	await _wait(42)
	_check(b.battle_phase == "victory" and not enemy.alive and GameState.quest_stage == 3, "Space confirms strike and resolves victory")
	if failures: return
	await _click(b._result_btn_box.get_child(0))
	GameState.reset_new_game()
	_check(SceneRouter.load_saved_scene(0), "Load homecoming checkpoint")
	await _wait()
	_check(GameState.current_scene == "huaiyin_town" and GameState.quest_stage == 3 and GameState.claimed_rewards.has("gudu_battle_victory") and GameState.player_pos == Vector2(1180, 770) and GameState.pre_battle_snapshot.is_empty(), "Homecoming restores rewards at safe town spawn")

func _receipts() -> void:
	# Simulate reentry at the settlement boundary, not seven full battles.
	for mode in ["xuchang_tuntian", "xuchang_granary", "stele_trial", "chaisang_lumeng_rescue", "chaisang_dock", "bowang_rescue", "nanyang_pursuit", "wild"]:
		GameState.reset_new_game()
		for attempt in 2:
			var jp := int(GameState.party.lin_qingyun.jp)
			var gold := GameState.gold
			var party := GameState.party.duplicate(true)
			var items := GameState.inventory.duplicate(true)
			SceneRouter.start_battle({"mode": mode, "enemies": ["blade_bandit"]})
			var b = await _wait()
			b._show_victory()
			b._show_victory()
			if attempt == 0 or mode == "wild":
				_check(GameState.party.lin_qingyun.jp > jp and b._result_btn_box.get_child_count() == 1, mode + " settles once for this fight")
			else:
				_check(GameState.party == party and GameState.gold == gold and GameState.inventory == items and "此前" in b._result_lbl.text, mode + " blocks repeat XP, JP and loot")
			SceneRouter.go_to("main_menu")
			await _wait(3)

func _field() -> void:
	GameState.recruit_hero("xu_chu")
	var original := Vector2(6590, 3240)
	GameState.player_dir = "SW"
	SceneRouter.go_to("overworld_map", original)
	var world = await _wait()
	world.present_wild_encounter(world.encounter_sys.build_encounter_payload("plains_grassland", ["blade_bandit"]))
	await _wait(3)
	await _key(KEY_ENTER)
	var b = await _wait()
	_check(b.battle_phase == "player_input" and b.current_unit.uid == "lin_qingyun", "Encounter choice enters standard formation")
	for is_xu in [false, true]:
		var actor: Dictionary = b.current_unit
		var dest := Vector2i(5, 3) if is_xu else Vector2i(4, 2)
		await _key(KEY_ENTER)
		if not is_xu: await _key(KEY_DOWN)
		for i in 3: await _key(KEY_RIGHT)
		await _key(KEY_ENTER)
		await _wait(35)
		_check(actor.cell == dest and b.battle_phase == "player_input", actor.name + " moves into range")
		if is_xu:
			_check(b.unit_nodes[actor.uid].get_node("NamePill").position.y > 0, "Front label clears rear hero")
		if failures: return
		await _key(KEY_S)
		await _key(KEY_ENTER)
		if is_xu: await _key(KEY_DOWN)
		await _key(KEY_ENTER)
		await _key(KEY_RIGHT)
		_check(b.hovered_cell == Vector2i(5, 2), actor.name + " locks the bandit")
		await _key(KEY_SPACE)
		await _wait(10 if is_xu else 7)
		var ds: DirectionalSprite2D = b.unit_nodes[actor.uid].get_node("DirSprite")
		_check(ds.anim_state == "attack" and ds._frame_idx == 1 and ds.has_combat_frames("attack", ds.logical_dir), actor.name + " native impact")
		await _shot("144_r32_field_hammer" if is_xu else "143_r32_field_sword")
		for i in 140:
			if b.battle_phase in ["player_input", "victory"]: break
			await _wait(1)
		if not is_xu:
			_check(actor.hp < actor.max_hp and b.current_unit.uid == "xu_chu", "Bandit retaliates before Xu Chu")
			if failures: return
	_check(b.battle_phase == "victory" and GameState.gold > 180, "Unmodified field encounter won")
	if failures: return
	await _click(b._result_btn_box.get_child(0))
	world = await _wait()
	_check(world.player.position == original and world.player.visual.logical_dir == "SW" and GameState.encounter_cooldown >= 18, "Victory returns to exact world position and facing with cooldown")
