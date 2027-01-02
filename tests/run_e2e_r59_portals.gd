extends "res://tests/run_e2e_r59_huaiyin.gd"

# Guest -> return -> revisit and main -> resume share their own isolated slots.
const PHASES := ["--guest", "--return", "--revisit", "--compat", "--mouse", "--controls", "--main", "--resume"]
const XuchangPaving := preload("res://scripts/world/xuchang_paving.gd")
const TOWN := "huaiyin_town"
const TAVERN := "zuiyue_tavern"
const ROOM := "zuiyue_guestroom"
var phase: String
var routed := {}
var departing := {}
var screenshot_index := 0

func _ready() -> void:
	tree = get_tree()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := OS.get_environment("APPDATA").simplify_path()
	if "--r59-verify" not in args or not root.begins_with(ProjectSettings.globalize_path("res://.godot/")) or not root.ends_with("/r59-verify"):
		printerr("R59 portals require --r59-verify and isolated APPDATA under .godot/.../r59-verify")
		tree.quit(2)
		return
	phase = args[-1]
	if phase not in PHASES:
		tree.quit(2)
		return
	var group := "portals" if phase in ["--guest", "--return", "--revisit"] else phase.trim_prefix("--")
	if phase == "--resume":
		group = "main"
	GameState.save_dir_override = root + "/" + group
	Preferences.path = root + "/" + group + ".cfg"
	if DisplayServer.get_name() != "headless":
		get_window().unfocusable = true
	tree.node_added.connect(_capture_route)
	_run.call_deferred()

func _on_departure() -> void:
	departing = {"pos": _position(), "dir": GameState.player_dir}

func _capture_route(node: Node) -> void:
	# Observe after the outgoing _process, before the destination _ready
	# can mask a stale GameState.player_pos by spawning from pending_spawn.
	if node.get_parent() == tree.root and not node.scene_file_path.is_empty():
		node.tree_exiting.connect(_on_departure)
		routed = {"scene": GameState.current_scene, "pos": _position(), "dir": GameState.player_dir}

func _position() -> Vector2:
	return GameState.overworld_pos if GameState.current_scene == "overworld_map" else GameState.player_pos

func _fail(why: String) -> void:
	printerr("R59 PORTAL FAIL ", why, " routed=", routed, " now=", GameState.current_scene, " ", _position(), " ", GameState.player_dir)
	tree.quit(1)
	await tree.process_frame  # quit is deferred until the end of the frame.

func _landing(scene: String, pos: Vector2, facing: String = "") -> void:
	var actor = tree.current_scene.player
	var expected := facing if facing != "" else String(departing.dir)
	# The town sends no explicit spawn to the ford. Its _ready supplies the default.
	var before: Vector2 = departing.pos if scene == "gudu_ford" else pos
	await _check(routed.scene == scene and routed.pos.is_equal_approx(before) and routed.dir == expected,
		"before spawn %s %s %s" % [scene, before, expected])
	await _check(GameState.current_scene == scene and _position().is_equal_approx(pos) and GameState.player_dir == expected
		and actor.position.is_equal_approx(pos) and actor.visual.logical_dir == expected,
		"settled actor and state %s %s %s" % [scene, pos, expected])

	await _snap(scene)

func _snap(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		screenshot_index += 1
		RenderingServer.force_draw(false)
		var image := get_viewport().get_texture().get_image()
		var path := GameState.save_dir_override.get_base_dir() + "/%s_%02d_%s.webp" % [phase.trim_prefix("--"), screenshot_index, label]
		await _check(image != null and image.save_webp(path, false, 0.92) == OK, "captured " + path)

func _portal(id: String, scene: String, pos: Vector2, facing: String = "") -> void:
	await _click_portal(id, scene)
	await _landing(scene, pos, facing)

func _save(slot: int) -> void:
	await _click(Vector2(80, 240), MOUSE_BUTTON_RIGHT)
	await _press("系统")
	await _press("存入此档")
	await _frames(6)
	var file := GameState.resolve_slot_path(slot)
	await _check(FileAccess.file_exists(file), "system menu saved slot %d" % slot)
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	await _check(saved.current_scene == GameState.current_scene and Vector2(saved.player_pos[0], saved.player_pos[1]).is_equal_approx(_position())
		and saved.player_dir == GameState.player_dir and saved.scene_return_stack.size() == GameState.scene_return_stack.size(),
		"on-disk scene, position, direction and stack depth")

func _run() -> void:
	reparent(tree.root)
	await _frames(30)
	match phase:
		"--guest":
			await _start_from_title()
			await _portal("exit_to_overworld", "overworld_map", Vector2(5790, 2935), "SE")
			await _overworld_gate(TOWN)
			await _scene(TOWN)
			await _portal("enter_tavern", TAVERN, Vector2(565, 490))
			await _click_talk_or_use("liu_erniang", "grab_hand")
			await _choose("liu_room")
			await _scene(ROOM)
			await _landing(ROOM, Vector2(578, 523), "NE")
			await _check(GameState.scene_return_stack.size() == 3, "gate, tavern and stairs pushed")
			await _save(1)
		"--return":
			await _press("读取档位")
			await _press("读取此档")
			await _scene(ROOM)
			await _landing(ROOM, Vector2(578, 523), "NE")
			await _portal("exit_to_tavern", TAVERN, Vector2(687, 452), "SW")
			await _portal("exit_to_town", TOWN, Paving.point(422, 336), "SE")
			await _check(GameState.scene_return_stack.size() == 1 and GameState.scene_return_stack[0].anchor == "huaiyin_gate", "only gate remains")
			await _save(2)
		"--revisit":
			await _button(tree.current_scene._btn_cont)
			await _scene(TOWN)
			await _landing(TOWN, Paving.point(422, 336), "SE")
			await _revisit()
		"--main":
			await _run_main()
		"--resume":
			await _run_resume()
		"--controls":
			await _controls()
		"--mouse":
			await _run_negative()
		"--compat":
			await _compat()
	print("R59 PORTALS PASS ", phase, " checks=", checks_passed)
	await AudioManager.quit_game()

func _revisit() -> void:
	await _portal("enter_tavern", TAVERN, Vector2(565, 490))
	await _stalled_exit()
	await _portal("enter_shop", "huaiyin_shop_interior", Vector2(548, 502))
	await _portal("exit_shop", TOWN, Paving.point(1404, 280), "SW")
	await _portal("enter_forge", "huaiyin_forge_interior", Vector2(543, 520))
	await _portal("exit_forge", TOWN, Paving.point(1850, 727), "SW")
	await _portal("go_gudu_battle", "gudu_ford", Vector2(492, 348), "SE")
	await _portal("town", TOWN, Paving.gudu_return(), "NW")
	await _portal("go_gudu_battle", "gudu_ford", Vector2(492, 348), "SE")
	await _portal("road", "overworld_map", WorldRegistry.gate_return("gudu_battle"), "SW")
	await _check(GameState.scene_return_stack.is_empty(), "ford cleared the town gate")
	await _overworld_gate(TOWN)
	await _scene(TOWN)
	await _portal("enter_potter", "huaiyin_potter_yard", Vector2(698, 491), "NW")
	await _portal("enter_potter_house", "huaiyin_potter_house", Vector2(671, 534.35), "NW")
	await _portal("exit_to_yard", "huaiyin_potter_yard", Vector2(570, 434), "SE")
	await _portal("exit_to_town", TOWN, Paving.point(396, 1232), "SE")
	await _portal("exit_to_overworld", "overworld_map", Vector2(6855, 3575), "SW")
	await _check(GameState.scene_return_stack.is_empty(), "gate popped")

func _stalled_exit() -> void:
	var s = tree.current_scene
	var door: Dictionary = s.portals[0]
	await _click(await _bring_onscreen("exit_to_town"))
	# Introduce a temporary obstruction after pathfinding, just outside the
	# threshold but in reach. Let normal movement accumulate the eight stalls.
	for _i in 100:
		if not is_instance_valid(s):
			break
		if s._in_doorway(door, s.player.position, 6.0):
			s.walkable_obstacles.append(Rect2(s.player.position - Vector2(10, 10), Vector2(20, 20)))
			break
		await _frames(1)
	await _frames(7)
	await _check(is_instance_valid(s) and s._stall_frames == 7 and s._auto_interact_door, "seven blocked steps before retry")
	await _scene(TOWN)
	await _landing(TOWN, Paving.point(422, 336), "SE")

# Isolate the shared scene code from random inter-city encounters. Only
# position at each world gate, then use the normal gate and mouse controls.
func _compat() -> void:
	await _start_from_title()
	await _portal("exit_to_overworld", "overworld_map", Vector2(5790, 2935), "SE")
	for city in ["xuchang_main_street", "nanyang_main_street", "chaisang_main_street"]:
		SceneRouter.go_to("overworld_map", WorldRegistry.gate_return(city))
		await _scene("overworld_map")
		await _overworld_gate(city)
		await _scene(city)
		match city:
			"xuchang_main_street":
				await _portal("enter_bookshop", "xuchang_bookshop_interior", Vector2(585, 522))
				await _portal("exit_bookshop", city, XuchangPaving.bookshop_return(), "SW")
				await _portal("enter_granary_yard", "xuchang_granary_yard", Vector2(780, 620))
				await _portal("exit_granary", city, XuchangPaving.granary_return(), "SE")
			"nanyang_main_street":
				var s = tree.current_scene
				await _click(await _bring_onscreen("xieliang_elder"))
				await _check(s._auto_interact, "distant elder click approaches")
				await _click(Vector2(90, 230), MOUSE_BUTTON_RIGHT)
				await _frames(90)
				await _check(not s._auto_interact and s.click_target.x < 0 and not s.dialogue.is_open() and not s.hud.is_modal_open(), "right click cancels without talking or opening menu")
				await _click_talk_or_use("xieliang_elder", "grab_hand")
				await _close_lines()
				await _check(GameState.world_flags.get("origin_guanyu", false), "first conversation played the memory")
				await _click_talk_or_use("xieliang_elder", "grab_hand")
				await _choose("leave")
				await _close_lines()
				await _portal("enter_west_post", "nanyang_west_post", Vector2(965, 625))
				await _portal("exit_to_nanyang", city, Vector2(323, 490), "SE")
			"chaisang_main_street":
				await _portal("enter_dock_pier", "chaisang_dock_pier", Vector2(360, 560))
				await _portal("exit_to_chaisang", city, Vector2(1380, 610), "SW")
		if city == "chaisang_main_street":
			await _portal("exit_north_gate", "overworld_map", Vector2(7295, 4585), "SW")
		else:
			await _portal("exit_south_gate", "overworld_map", WorldRegistry.gate_return(city), "S")
		await _check(GameState.scene_return_stack.is_empty(), city + " gate popped")

func _right() -> void:
	await _click(Vector2(70, 240), MOUSE_BUTTON_RIGHT)

func _controls() -> void:
	await _press("启程入世")
	await _right()
	await _check(not tree.current_scene._naming_modal.visible, "right click dismisses naming")
	await _start_from_title()
	var valley = tree.current_scene
	var scroll := await _frame_scroll()
	# Block all paths to the scroll, then restore the original terrace.
	valley.walkable_obstacles.append(Rect2(GameState.Valley.TABLE - Vector2(150,150),Vector2(300,300)))
	valley._prepare_paths()
	await _hover(scroll)
	await _check(valley.cursor_at(scroll) == "forbidden", "blocked scroll hover")
	await _click(scroll)
	await _frames(45)
	await _check(not valley._auto_interact and not valley.dialogue.is_open() and not GameState.has_item("star_rubbing_1"), "blocked scroll cannot be taken")
	valley.walkable_obstacles.pop_back()
	valley._prepare_paths()
	await _click_talk_or_use("scroll_table", "treasure")
	await _close_lines()
	await _click_talk_or_use("scroll_table", "inspect")
	await _close_lines()
	await _check(GameState.get_item_count("star_rubbing_1") == 1, "mouse pickup once")
	await _click_portal("exit_to_overworld", "overworld_map")
	var world = tree.current_scene
	await _press("九州总图")
	await _frames(42)
	await _check(world.overview_mode, "atlas open")
	await _right()
	await _frames(42)
	await _click(_world_to_screen(world.player.position + Vector2(175, 100)))
	await _check(not world._walk_path.is_empty(), "outdoor travel started")
	await _right()
	await _check(world._walk_path.is_empty() and not world.hud.is_modal_open(), "outdoor right stops travel")
	await _overworld_gate(TOWN)
	await _scene(TOWN)
	var s = tree.current_scene
	var near_zhou := Paving.point(357, 901) + Vector2(-46, -40)
	await _check(s._pointer_entity(near_zhou).is_empty(), "transparent ground within old radius is not Zhou")
	await _click(_world_to_screen(near_zhou))
	await _check(s.click_target.x >= 0 and not s._auto_interact, "empty ground only moves")
	await _right()
	await _check(s.click_target.x < 0 and not s.hud.is_modal_open(), "first right cancels")
	var before: Vector2 = s.player.position
	await _right()
	await _snap("menu")
	await _click(Vector2(50, 420))
	await _frames(15)
	await _check(not s.hud.is_modal_open() and s.click_target.x < 0 and s.player.position == before and not s.dialogue.is_open(), "outside press closes without leaking")
	await _right()
	await _press("地图")
	await _check(s._map.visible and not s.hud.is_modal_open(), "district map via menu")
	await _right()
	await _check(not s._map.visible and not s.hud.is_modal_open(), "dismiss district map only")
	await _right()
	await _press("技能")
	var hero: Dictionary = GameState.party[GameState.PROTAGONIST_ID]
	await _press("卸下")
	await _check(not hero.equipped_active.has("chuanyun_sword"), "removed first skill")
	await _press("装配")
	await _check(hero.equipped_active.has("chuanyun_sword"), "re-equipped first skill")
	await _press("系统")
	await _press("系统设置")
	var overlay = Preferences.overlay
	for b in overlay.find_children("*", "Button", true, false):
		if b.text == "即时跟随":
			await _button(b)
			break
	await _check(not Preferences.options.camera and FileAccess.file_exists(Preferences.path), "mouse setting persisted in isolation")
	await _right()
	await _check(not is_instance_valid(Preferences.overlay) and s.hud.is_modal_open(), "settings return to menu only")
	await _right()
	await _click_portal("enter_shop", "huaiyin_shop_interior")
	await _trade()
	await _click_portal("exit_shop", TOWN)
	await _click_portal("enter_tavern", TAVERN)
	await _overlap()

func _trade() -> void:
	await _click_talk_or_use("merchant_chen", "grab_hand")
	await _choose("wares")
	await _choose("open_trade_huaiyin")
	await _choose("trade_buy_huaiyin")
	await _check(GameState.get_item_count("trade_runan_herbs") == 1, "bought local goods")
	await _choose("trade_sell_huaiyin__trade_runan_herbs")
	await _check(GameState.get_item_count("trade_runan_herbs") == 0, "sold local goods")
	await _right()
	await _check(not tree.current_scene.dialogue.is_open() and not tree.current_scene.hud.is_modal_open(), "commerce closes without opening menu")
	await _click_talk_or_use("merchant_chen", "grab_hand")
	await _choose("wares")
	await _choose("buy_iron_charm")
	await _check(GameState.get_item_count("iron_guard_charm") == 1, "bought accessory")
	await _right()
	await _press("装备")
	for label in tree.current_scene.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and "护身铁佩" in label.text:
			await _click(label.get_global_rect().get_center())
			break
	await _check(tree.current_scene.hud.menu_modal._popup != null, "equipment popup")
	await _right()
	await _check(tree.current_scene.hud.is_modal_open() and tree.current_scene.hud.menu_modal._popup == null, "right closes popup only")
	for label in tree.current_scene.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and "护身铁佩" in label.text:
			await _click(label.get_global_rect().get_center())
			break
	await _press("换上")
	await _check(GameState.party[GameState.PROTAGONIST_ID].accessory == "iron_guard_charm", "equipped purchased charm")
	await _right()

func _overlap() -> void:
	var s = tree.current_scene
	# Controlled geometry only. Keep the existing actors, handlers and navigation.
	var rear: CharacterActor = s._npc_liu
	var front: CharacterActor
	for it in s.interactables:
		if it.id == "tea_runner":
			front = it.node
			front.position = rear.position + Vector2(3, 12)
			it.pos = front.position
	s._refresh_footprints()
	await _frames(8)
	var common := rear.position - Vector2(0, 30)
	await _check(rear.visual.hit_body(common) and front.visual.hit_body(common) and s._pointer_entity(common).id == "tea_runner", "frontmost opaque actor wins")
	var plates: Dictionary = s.markers_overlay._canvas._name_rects
	await _check(plates.has("liu_erniang") and plates.has("tea_runner") and not plates.liu_erniang.intersects(plates.tea_runner), "overlap has two distinct plates")
	var plate: Vector2 = plates.liu_erniang.get_center()
	await _hover(plate)
	await _check(s.cursor_at(plate) == "grab_hand" and s._pointer_entity(s.make_canvas_position_local(plate)).id == "liu_erniang", "rear name selects Liu")
	await _snap("overlap")
	# A temporary threshold across the path must not steal the NPC click.
	var crossing := Rect2(s.player.position + Vector2(12, -55), Vector2(20, 110))
	s.add_portal("exit_to_town", crossing, "返回镇街")
	var opened := [0]
	s.dialogue.dialogue_opened.connect(func(): opened[0] += 1)
	await _click(plate)
	var crossed := false
	for _i in 300:
		if not is_instance_valid(s) or s.dialogue.is_open():
			break
		crossed = crossed or crossing.has_point(s.player.position)
		await _frames(1)
	await _check(is_instance_valid(s) and crossed and s.dialogue.is_open() and "liu_room" in str(s.dialogue._lines), "walked across doorway to selected rear NPC")
	await _right()
	await _frames(30)
	await _check(opened[0] == 1 and not s.dialogue.is_open() and not s.hud.is_modal_open(), "one activation, right returns without menu")
