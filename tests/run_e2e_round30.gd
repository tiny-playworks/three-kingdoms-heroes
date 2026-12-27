extends "res://tests/run_e2e_round25.gd"

const OFFSETS := {"SE": Vector2i.RIGHT, "SW": Vector2i.DOWN, "NE": Vector2i.UP, "NW": Vector2i.LEFT}
var b
var hero: Dictionary
var xu: Dictionary
var foe: Dictionary

func _run() -> void:
	get_tree().current_scene = null
	AudioManager._streams.clear()
	GameState.save_dir_override = "user://tests/r30_%d/" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(GameState.save_dir_override)
	GameState.active_save_path = GameState.resolve_slot_path(1)
	GameState.reset_new_game()
	GameState.recruit_hero("xu_chu")
	SceneRouter.start_battle({"mode": "wild", "enemies": ["blade_bandit", "shield_bandit"]})
	b = await _wait()
	hero = b.units[0]
	xu = b.units[1]
	foe = b.units[2]
	_check(b.battle_phase == "player_input" and b.current_unit == hero, "Player opens wild encounter")
	await _commands()
	if not failures:
		await _directions()
	print("R30 COMPLETE failures=", failures)
	get_tree().quit(1 if failures else 0)

func _ds(u: Dictionary) -> DirectionalSprite2D:
	return b.unit_nodes[u.uid].get_node("DirSprite")

func _place(u: Dictionary, cell: Vector2i) -> void:
	u.cell = cell
	b.unit_nodes[u.uid].position = b.cell_to_screen(cell)
	b._refresh_unit_visual(u)

func _click_cell(cell: Vector2i) -> void:
	var pt: Vector2 = b.cell_to_screen(cell) + Vector2(0, 9)
	var motion := InputEventMouseMotion.new()
	motion.position = pt
	get_viewport().push_input(motion, true)
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = pt
		ev.pressed = down
		get_viewport().push_input(ev, true)

func _until_beat(ds: DirectionalSprite2D, state: String, beat: int) -> void:
	for i in 90:
		if ds.anim_state == state and ds._frame_idx == beat:
			return
		await _wait(1)
	_check(false, "Timeout %s %s %d" % [ds.character_id, state, beat])

func _commands() -> void:
	# Controlled formation and clocks, normal menu, HP-bar clicks and enemy AI.
	_place(hero, Vector2i(4, 2))
	_place(xu, Vector2i(5, 3))
	foe.next_time = 11.0
	xu.next_time = 12.0
	b.units[3].next_time = 400.0
	var initial := int(foe.hp)
	var before := int(hero.hp)
	var damage: int = b._estimate_skill_damage(hero, DataRegistry.get_skill("basic_attack"), foe, b.units)
	await _click(b._cmd_buttons[1])
	await _click(b._submenu_buttons[0])
	_click_cell(foe.cell)
	_check(b.battle_phase == "animating" and _ds(hero).anim_state == "attack" and foe.hp == initial, "HP-bar click winds up before damage")
	if failures: return
	_click_cell(foe.cell)
	await _until_beat(_ds(hero), "attack", 1)
	_check(foe.hp == initial - damage and _ds(foe).anim_state == "hit" and not b._cmd_menu_panel.visible, "Impact changes HP once and locks commands")
	await _shot("136_r30_sword")
	await _until_beat(_ds(hero), "hit", 0)
	_check(hero.hp < before and _ds(hero).logical_dir == "SE" and _ds(foe).anim_state == "attack", "Enemy AI hits hero on its strike")
	await _shot("137_r30_recoil")
	for i in 60:
		if b.battle_phase == "player_input": break
		await _wait(1)
	_check(b.current_unit == xu and _ds(hero).anim_state == "idle" and _ds(hero).position == Vector2.ZERO, "Menu waits for recoil recovery")
	if failures: return
	await _click(b._cmd_buttons[1])
	await _click(b._submenu_buttons[1])
	_click_cell(foe.cell)
	await _until_beat(_ds(xu), "attack", 1)
	_check(_ds(xu).logical_dir == "NE" and foe.next_time > 110 and xu.mp < xu.max_mp, "Tiger smash NE pushes clock at contact")
	await _shot("138_r30_hammer")
	for entry in b._active_float_rects:
		for other in b._active_float_rects:
			if entry != other and entry.rect.intersects(other.rect):
				_check(false, "Floating damage lanes must not overlap")
	await _wait(30)

func _directions() -> void:
	b.battle_phase = "animating"
	b._hide_action_menus()
	foe.alive = true
	foe.hp = 300
	foe.max_hp = 300
	_place(b.units[3], Vector2i(7, 5))
	var count := 0
	var sheet := Image.create(7 * 224, 8 * 184, false, Image.FORMAT_RGB8)
	for u in [hero, xu]:
		_place(xu if u == hero else hero, Vector2i(0, 4))
		_place(u, Vector2i(5, 2))
		var ds := _ds(u)
		for dir in OFFSETS:
			_place(foe, u.cell + OFFSETS[dir])
			ds.set_direction(dir)
			var row := OFFSETS.keys().find(dir) + (4 if u == xu else 0)
			await _sample(sheet, row, 0, u)
			for state in ["attack", "hit"]:
				var native: bool = dir != "NW" or (u == xu and state == "attack")
				var src: Dictionary = u if state == "attack" else foe
				var dest: Dictionary = foe if state == "attack" else u
				dest.hp = 300
				dest.max_hp = 300
				if state == "hit": ds.set_direction("W")
				b._apply_skill_effect(src, DataRegistry.get_skill("basic_attack"), dest.cell)
				var valid := true
				for beat in 3:
					await _until_beat(ds, state, beat)
					var audit := ds.get_direction_audit()
					var frame := "%s_%s_%d.webp" % [state, dir, beat] if native else "idle_%s.webp" % dir
					valid = valid and not audit.flip_h and audit.rendered_dir == dir and audit.uses_combat_frames == native and ds._sprite.texture.resource_path.ends_with(frame)
					if native:
						var f: Dictionary = DirectionalSprite2D.load_manifest().characters[u.char_id][state][dir][beat]
						valid = valid and ds._sprite.offset == -Vector2(f.foot_x, f.foot_y)
						count += 1
					await _sample(sheet, row, (1 if state == "attack" else 4) + beat, u)
				await _wait(16)
				valid = valid and ds.anim_state == "idle" and ds.position == Vector2.ZERO and ds.modulate == Color.WHITE and ds.logical_dir == ("W" if state == "hit" else dir)
				_check(valid and b.unit_nodes[u.uid].position == b.cell_to_screen(u.cell), "%s %s %s exact frames, feet & recovery" % [u.uid, state, dir])
		for dir in ["E", "S", "W", "N"]:
			_check(not ds.has_combat_frames("attack", dir) and not ds.has_combat_frames("hit", dir), u.uid + " static " + dir)
	_check(count == 39, "All 39 native combat frames exercised")
	if DisplayServer.get_name() != "headless":
		_check(sheet.save_webp(GameState.save_dir_override + "139_r30_beats.webp", false, 0.95) == OK, "Save 1:1 viewport crops")
	foe.hp = 1
	await b._apply_skill_effect(xu, DataRegistry.get_skill("zhenshan_roar"), xu.cell)
	_check(not foe.alive and not b.unit_nodes[foe.uid].visible and _ds(foe).anim_state == "idle", "Lethal area attack leaves no ghost")

func _sample(sheet: Image, row: int, col: int, u: Dictionary) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var pt := Vector2i(b.cell_to_screen(u.cell))
	sheet.blit_rect(img, Rect2i(pt - Vector2i(112, 158), Vector2i(224, 184)), Vector2i(col * 224, row * 184))
