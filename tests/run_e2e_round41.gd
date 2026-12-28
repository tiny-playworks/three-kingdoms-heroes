extends "res://tests/run_e2e_round31.gd"

const XU := "xuchang_main_street"
const WAN := "nanyang_main_street"

func _run() -> void:
	get_tree().current_scene = null
	AudioManager._streams.clear()
	GameState.save_dir_override = "res://.godot/r41_%d/" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(GameState.save_dir_override))
	GameState.active_save_path = GameState.resolve_slot_path(1)
	GameState.reset_new_game("方闻")
	GameState.world_flags.ow_first_guide_seen = true
	await _crossing()
	if not failures: await _roam()
	if not failures: await _saves()
	if not failures: await _ambush()
	print("R41 COMPLETE failures=", failures)
	get_tree().quit(1 if failures else 0)

func _write_legacy(data: Dictionary) -> void:
	data.erase("world_layout")
	var file := FileAccess.open(GameState.resolve_slot_path(1), FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()

func _hold(keys: Array, pressed: bool) -> void:
	for code in keys:
		var key := InputEventKey.new()
		key.keycode = code
		key.pressed = pressed
		Input.parse_input_event(key)
	Input.flush_buffered_events()

func _crossing() -> void:
	var old := GameState.to_save_dict()
	old.current_scene = "overworld_map"
	old.overworld_pos = [6340, 2515]
	old.encounter_cooldown = 50
	_write_legacy(old)
	SceneRouter.go_to("main_menu")
	var title = await _wait()
	await _click(title._btn_cont)
	var world = await _wait()
	var start: Vector2 = WorldRegistry.get_accessible_node(XU).gate_pos
	var end: Vector2 = WorldRegistry.get_accessible_node(WAN).gate_pos
	_check(GameState.current_scene == "overworld_map" and world.player.position == start, "Title Continue migrates old Xuchang gate")
	if failures: return
	await _shot("r41_xuchang")
	var trace := await _walk_clicks(world, [Vector2(6350, 2740), Vector2(6070, 2940), Vector2(5790, 3150), end], WAN)
	if failures: return
	_sample_encounters(trace)
	world = await _exit_south()
	_check(GameState.current_scene == "overworld_map" and world.player.position == WorldRegistry.gate_return(WAN) and GameState.player_dir == "S", "Walk out through Nanyang south portal")
	if failures: return
	await _shot("r41_nanyang")
	await _key(KEY_E)
	await _wait()
	_check(GameState.current_scene == WAN, "Re-enter Nanyang using E")

	if failures: return
	world = await _exit_south()
	GameState.encounter_cooldown = 60
	# A different line back, south and east of the pool, without repositioning.
	await _walk_clicks(world, [Vector2(5860, 3390), Vector2(6250, 3320), Vector2(6550, 3150),
			Vector2(6650, 2950), Vector2(6640, 2740), start], XU)

func _exit_south():
	await _wait(28)
	_hold([KEY_S], true)
	for i in 45:
		if GameState.current_scene == "overworld_map": break
		await _wait(1)
	_hold([KEY_S], false)
	return await _wait()

func _walk_clicks(world, clicks: Array, city: String) -> Array[Vector2]:
	var start: Vector2 = world.player.position
	var end: Vector2 = clicks[-1]
	var frames := Engine.get_process_frames()
	var steps := 0.0
	var safe := true
	var previous := start
	var trace: Array[Vector2] = [start]
	for dest in clicks:
		var screen: Vector2 = world.get_global_transform_with_canvas() * dest
		_check(Rect2(0, 90, 1280, 560).has_point(screen), "Visible ground click " + str(dest))
		_point(world, dest)
		for i in 240:
			if GameState.current_scene != "overworld_map": break
			var foot: Vector2 = world.player.position
			safe = safe and previous.distance_to(foot) < 2.6 and not world._is_blocked(foot) and world.camera.position.distance_to(foot) < 20
			if previous != foot: trace.append(foot)
			if dest == Vector2(6070, 2940) and i == 80:
				await _shot("r41_travel")
			previous = foot
			steps = world.logical_steps_walked
			if dest != end and foot.distance_to(dest) < 1: break
			await _wait(1)
		if GameState.current_scene != "overworld_map": break
	var elapsed := (Engine.get_process_frames() - frames) / 60.0
	print(city, " CROSSING %.2f px %.3f steps %.3f s (60 Hz), last foot " % [steps * 32, steps, elapsed], previous)
	_check(safe and steps >= 30 and (city != WAN or steps <= 50) and previous == end and GameState.current_scene == city, "Continuous walk into " + city)
	return trace

# Replay measured movement through the normal roll logic, with no initial protection.
# These are simulated chances, separate from the real encounter and retreat below.
func _sample_encounters(trace: Array[Vector2]) -> void:
	var saved := GameState.encounter_cooldown
	var counts := {}
	for n in range(1, 65):
		var system := EncounterSystem.new(n)
		GameState.encounter_cooldown = 0
		var hits := 0
		for i in range(1, trace.size()):
			var terrain := WorldRegistry.get_terrain_at(trace[i])
			if system.tick_movement(terrain.encounter_region, trace[i].distance_to(trace[i-1])).triggered:
				hits += 1
		counts[hits] = counts.get(hits, 0) + 1
	GameState.encounter_cooldown = saved
	print("64 traces, encounters -> count ", counts)
	_check(counts.get(0, 0) >= 6 and counts.has(1), "Crossing supports both quiet and interrupted trips")

func _roam() -> void:
	GameState.scene_return_stack.clear()
	GameState.encounter_cooldown = 50
	SceneRouter.go_to("overworld_map", Vector2(6010, 3090))
	var world = await _wait()
	await _shot("r41_field")
	for node in WorldRegistry.ACCESSIBLE_NODES:
		var path: PackedVector2Array = world._path_to(node.gate_pos)
		var prev: Vector2 = world.player.position
		var clear: bool = not path.is_empty() and path[-1] == node.gate_pos
		for pt in path:
			clear = clear and world._clear_segment(prev, pt) and not world._is_blocked(pt)
			prev = pt
		_check(clear, "Reachable " + node.id)
	var target := Vector2(6470, 3180)
	_point(world, target)
	_check(world._walk_path.size() > 1, "Click opposite bank detours around pond")
	await _wait(23)
	var paused: Vector2 = world.player.position
	await _key(KEY_M)
	await _wait(23)
	_check(world.overview_mode and world.player.position == paused and world._overview_player_pin.position == paused and world._local_hd_bg.visible, "M freezes walk at same position and terrain")
	await _shot("r41_atlas")
	await _key(KEY_ESCAPE)
	await _wait(22)
	_check(not world.overview_mode and world.player.position != paused and world.camera.position.distance_to(world.player.position) < 20, "Escape resumes at traveller")
	var dry := true
	for i in 330:
		if world._walk_path.is_empty(): break
		dry = dry and not world._is_blocked(world.player.position)
		await _wait(1)
	_check(dry and world.player.position == target, "Pond crossing stays dry")
	SceneRouter.go_to("overworld_map", Vector2(6980, 3050))
	world = await _wait()
	_point(world, Vector2(7220, 3080))
	var directions := [[KEY_W], [KEY_W, KEY_D], [KEY_D], [KEY_D, KEY_S], [KEY_S], [KEY_S, KEY_A], [KEY_A], [KEY_W, KEY_A]]
	var index := 0
	for dir in ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]:
		var pos: Vector2 = world.player.position
		var keys: Array = directions[index]
		_hold(keys, true)
		await _wait(10)
		_hold(keys, false)
		_check(world._walk_path.is_empty() and world.player.visual.logical_dir == dir and absf(pos.distance_to(world.player.position) - 148.0 / 6) < 0.2, "Free turn and equal speed " + dir)
		index += 1
	for probe in [[Vector2(6300, 3010), KEY_S], [Vector2(7600, 4150), KEY_D], [Vector2(5270, 3990), KEY_A],
			[Vector2(6970, 2250), KEY_W], [Vector2(7950, 2700), KEY_D], [Vector2(5900, 4730), KEY_S]]:
		SceneRouter.go_to("overworld_map", probe[0])
		world = await _wait()
		_hold([probe[1]], true)
		await _wait(55)
		var stopped: Vector2 = world.player.position
		var count: float = world.logical_steps_walked
		await _wait(10)
		_hold([probe[1]], false)
		_check(stopped != probe[0] and stopped == world.player.position and world.logical_steps_walked == count and not world._is_blocked(stopped), "Solid bank or edge, no phantom steps " + str(stopped))

func _saves() -> void:
	var old := GameState.to_save_dict()
	old.current_scene = XU
	old.player_pos = [930, 835]
	old.scene_return_stack = [{"scene": "overworld_map", "pos": [6340, 2535], "dir": "S", "anchor": "xuchang_south_gate"}]
	_write_legacy(old)
	_check(SceneRouter.load_saved_scene(1), "Old indoor save loads")
	var world = await _exit_south()
	_check(GameState.current_scene == "overworld_map" and world.player.position == WorldRegistry.gate_return(XU) and GameState.scene_return_stack.is_empty(), "Migrated Xuchang return stack")
	if failures: return
	await _key(KEY_E)
	await _wait()
	_check(GameState.current_scene == XU, "Re-enter Xuchang")
	old.current_scene = "overworld_map"
	old.scene_return_stack = []
	old.player_dir = "NW"
	old.overworld_pos = [6260, 3140]
	old.pre_battle_snapshot = {"scene": "overworld_map", "pos": [5600, 3515], "dir": "S"}
	_write_legacy(old)
	_check(GameState.load_from_slot(1) and GameState.pre_battle_snapshot.pos == [5510.0, 3390.0], "Legacy Nanyang battle origin")
	_check(SceneRouter.load_saved_scene(1), "Load old field slot")
	world = await _wait()
	var foot: Vector2 = world.player.position
	_check(not world._is_blocked(foot) and foot.distance_to(Vector2(6260, 3140)) < 120 and GameState.player_dir == "NW", "Old pond save reaches nearest shore")
	_check(GameState.save_to_slot(2) and SceneRouter.load_saved_scene(2), "Round trip field slot")
	world = await _wait()
	_check(foot.is_equal_approx(world.player.position) and GameState.player_dir == "NW" and GameState.encounter_cooldown == old.encounter_cooldown, "Dry save keeps foot, facing and cooldown")
	var modern := GameState.to_save_dict()
	modern.overworld_pos = [6340, 2535]
	_check(GameState.from_save_dict(modern) and GameState.overworld_pos == Vector2(6340, 2535), "New saves at former gate do not migrate twice")
	for pc in WorldRegistry.PLANNED_CITIES:
		if pc.id == "planned_xinye":
			var d := WorldRegistry.measure_logical_steps(WorldRegistry.get_accessible_node(WAN).gate_pos, pc.pos)
			_check(d >= 30 and d <= 50 and not world._is_blocked(pc.pos) and WorldRegistry.get_accessible_node(pc.id).is_empty(), "Xinye reserved only, %.2f steps" % d)

func _ambush() -> void:
	GameState.encounter_cooldown = 0
	SceneRouter.go_to("overworld_map", WorldRegistry.gate_return(XU))
	var world = await _wait()
	world.encounter_sys = EncounterSystem.new(3)
	_hold([KEY_D], true)
	for i in 520:
		if world.dialogue.is_open(): break
		await _wait(1)
	_hold([KEY_D], false)
	var foot: Vector2 = world.player.position
	var facing := GameState.player_dir
	print("AMBUSH ", foot, " steps=", world.logical_steps_walked)
	_check(world.dialogue.is_open() and WorldRegistry.get_terrain_at(foot).danger_tier > 0 and world.logical_steps_walked > 6, "Seeded movement triggers wild encounter outside safe apron")
	if failures: return
	await _read(world.dialogue)
	await _shot("r41_ambush")
	await _key(KEY_ENTER)
	var battle = await _wait()
	_check(SceneRouter.is_in_battle, "Enter field battle through encounter choice")
	if failures: return
	await _read(battle._dialogue)
	await _key(KEY_W)
	await _key(KEY_ENTER)
	world = await _wait()
	_check(not SceneRouter.is_in_battle and world.player.position == foot and GameState.player_dir == facing and GameState.encounter_cooldown >= 14, "Retreat restores exact field position and protection")
	if failures: return
	var cd := GameState.encounter_cooldown
	_hold([KEY_S], true)
	await _wait(43)
	_hold([KEY_S], false)
	_check(not world.dialogue.is_open() and GameState.encounter_cooldown == cd - 3, "Cooldown consumes only distance actually walked")
