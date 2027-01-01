extends Node

# Independent headless visual-state fixture. Does not judge player-visible graphical quality.
# Launch with /Applications/Godot.app/Contents/MacOS/Godot --headless --path . res://tests/e2e_r68_chaisang_prop_states.tscn
var _verified := 0
var _failed := false

func _ready() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if not ok:
		_failed = true
		push_error("R68 Chaisang art: " + label)
	else:
		_verified += 1
		print("PASS: ", label)

func _frames() -> void:
	for i in range(12):
		await get_tree().process_frame

func _expect(sprite: Sprite2D, visible: bool, label: String) -> void:
	_check(is_instance_valid(sprite) and sprite.texture != null and sprite.visible == visible, label)

func _route(route: String, matched: bool) -> void:
	if route.is_empty():
		GameState.world_flags.erase("ferry_route")
	else:
		GameState.world_flags["ferry_route"] = route
	GameState.world_flags["ferry_matched"] = matched

func _run() -> void:
	# Detach test Node so SceneRouter does not destroy fixture during scene swaps.
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	GameState.save_dir_override = "user://test_r68_chaisang_props/"
	GameState.reset_new_game("R68道具测试", false)
	_route("", false)
	SceneRouter.go_to("chaisang_main_street", Vector2(930, 320))
	await _frames()
	var shed = get_tree().current_scene
	_check(shed != null, "柴桑集市加载")
	var obstacle_count: int = shed.obstacle_polygons.size()
	var interact_count: int = shed.interactables.size()
	for row in [["", false, true, false, false, false], ["", true, false, false, false, false], ["shoal_beacon", true, false, true, true, false], ["rope_coop", true, false, true, false, false], ["ganning_bells", true, false, true, false, true], ["lusu_fund", true, false, false, false, false]]:
		_route(str(row[0]), bool(row[1]))
		shed._refresh_chaisang_visuals()
		var label: String = "%s/%s" % [row[0],row[1]]
		_expect(shed._ferry_shed_half, bool(row[2]), label + " 棚半牌")
		_expect(shed._ferry_shed_matched, bool(row[3]), label + " 棚公记")
		_expect(shed._ferry_shed_lamp, bool(row[4]), label + " 棚灯")
		_expect(shed._ferry_shed_bell, bool(row[5]), label + " 棚单铃")
		_check(shed.obstacle_polygons.size() == obstacle_count and shed.interactables.size() == interact_count, label + " 碰撞和互动数不变")
	_route("", false)
	SceneRouter.go_to("chaisang_dock_pier", Vector2(360, 560))
	await _frames()
	var pier = get_tree().current_scene
	_check(pier != null, "柴桑栈桥加载")
	obstacle_count = pier.obstacle_polygons.size()
	interact_count = pier.interactables.size()
	for row in [["", false, true, false, false], ["", true, false, false, false], ["shoal_beacon", true, false, true, false], ["rope_coop", true, false, false, false], ["ganning_bells", true, false, true, true], ["lusu_fund", true, false, false, false]]:
		_route(str(row[0]), bool(row[1]))
		pier._refresh_pier_visuals()
		var label: String = "%s/%s" % [row[0],row[1]]
		_expect(pier._ferry_railing_half, bool(row[2]), label + " 栏半牌")
		_expect(pier._ferry_railing_lamp, bool(row[3]), label + " 栏灯")
		_expect(pier._ferry_railing_chimes, bool(row[4]), label + " 栏铜铃")
		_check(pier.obstacle_polygons.size() == obstacle_count and pier.interactables.size() == interact_count, label + " 碰撞和互动数不变")
	print("R68 CHAISANG PROPS: ", _verified, " assertions passed")
	# Drain looping audio before headless teardown (prevents Ogg leak reports).
	await AudioManager.stop_playback()
	GameState.save_dir_override = ""
	get_tree().quit(1 if _failed else 0)
