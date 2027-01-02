extends ExplorationScene

const Layout := preload("res://scripts/world/valley_layout.gd")
const Sketch := preload("res://scripts/world/valley_map.gd")
const Events := preload("res://scripts/world/valley_events.gd")
const STONE_EMBED_SHADER := preload("res://scripts/world/valley_stone_embed.gdshader")
const ART := "res://assets/art_han25d/"
const SE := Vector2(1, 0.5)
const SW := Vector2(-1, 0.5)
const RITUAL_POS := {"nanhua": Vector2(3260, 1650), "yuji": Vector2(3540, 1650), "zuoci": Vector2(3650, 1570)}
const ROOM_NPC_POS := {"zuoci": Vector2(604, 416), "yuji": Vector2(680, 420), "nanhua": Vector2(599, 410)}
# Rock-edge + pine pairs in isometric (SE, SW) coordinates relative to AWAKEN.
# Every anchor is strictly outside walkable polygons, paths, and parapet walls.
const RIDGE_PAIRS := [
	[Vector2(-580, 290), Vector2(-560, 325)],
	[Vector2(-545, -285), Vector2(-520, -310)],
	[Vector2(-325, -495), Vector2(-300, -520)],
	[Vector2(310, -520), Vector2(345, -500)],
	[Vector2(500, -800), Vector2(525, -825)],
	[Vector2(-1030, 570), Vector2(-1005, 595)],
	[Vector2(1040, 395), Vector2(1065, 425)],
	[Vector2(1615, 365), Vector2(1640, 395)]
]

@export var room := ""
var _map: Sketch
var _ritual := false
var _embed_mat: ShaderMaterial

func _iso(a: float, b: float) -> Vector2:
	return Layout.AWAKEN + SE * a + SW * b

func _stone_mat() -> ShaderMaterial:
	if _embed_mat == null:
		_embed_mat = ShaderMaterial.new()
		_embed_mat.shader = STONE_EMBED_SHADER
	return _embed_mat

func _scene_music() -> String:
	return "valley_bgm"

func _path_pitch() -> int:
	return 20 if room.is_empty() else 8

func _get_default_spawn() -> Vector2:
	return Layout.AWAKEN if room.is_empty() else Layout.ROOMS[room].inside

func _spawn_player() -> void:
	var outside := room.is_empty()
	super._spawn_player()
	occlusion.set_outdoors(outside)
	hud.quiet_street = true
	hud.set_toolbar_visible(true)
	player.name_lbl.hide()
	camera.zoom = Vector2.ONE * (1.55 if outside else 2.32)
	camera.position_smoothing_speed = 9.0
	move_speed = 202 if outside else 124
	interaction_range = 114 if outside else 72
	approach_distance = 68 if outside else 46
	arrival_tolerance = 3.5
	if not outside:
		player.sprite_scale = 0.32
		player.visual.setup_character(player.actor_id, player.sprite_path, player.sprite_scale)
		player.visual.set_direction(GameState.player_dir)
		camera.limit_left = 305
		camera.limit_right = 975
		camera.limit_top = 145
		camera.limit_bottom = 602
	player.visual.use_grounded_exploration()
	if _is_blocked(player.position):
		player.position = _grid.get_point_position(_nearest_cell(player.position, true))
	GameState.player_pos = player.position
	if _ritual:
		camera.position = Vector2(3400, 1632) - player.position
	camera.reset_smoothing()
	_map = Sketch.new(self, false)
	hud.add_child(_map)
	hud.menu_modal.map_button.show()
	hud.menu_modal.map_button.pressed.connect(func():
		hud.close_modals()
		_clear_navigation()
		_map.enabled = true
	)

func _unhandled_input(event: InputEvent) -> void:
	if dialogue.is_open() or hud.is_modal_open():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == Preferences.keys.map:
		_clear_navigation()
		_map.enabled = not _map.enabled
		get_viewport().set_input_as_handled()
	elif _map.enabled and ((event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE) or (event is InputEventMouseButton and event.pressed)):
		_map.enabled = false
		get_viewport().set_input_as_handled()
	else:
		super._unhandled_input(event)

func _hermit_anchor(id: String) -> Vector2:
	if room.is_empty():
		return RITUAL_POS[id] if _ritual else Layout.ROOMS[id].at
	return ROOM_NPC_POS[id]

func _person(id: String, at: Vector2) -> void:
	var npc := add_npc(id, Layout.ROOMS[id].name + "道长", ART + "chars/" + id + "/idle_SE.webp", at, "", "SE", 0.49 if room.is_empty() else 0.33)
	npc.visual.use_grounded_exploration()
	if is_instance_valid(markers_overlay):
		npc.name_lbl.hide()
		npc.bubble_lbl.hide()

func _rebuild_hermit_feet() -> void:
	_feet.clear()
	var radius := Vector2(32, 16) if room.is_empty() else Vector2(19, 10)
	for it in interactables:
		if it.node != null and is_instance_valid(it.node) and Layout.ROOMS.has(it.id):
			_feet.append(Rect2(Vector2(it.pos) - radius, radius * 2))

# Reconcile spawned hermit actors in the active scene with the single
# authoritative location state in ValleyEvents.hermit_location().
func _sync_hermit_presence(with_veil := false, reset_camera := false) -> bool:
	var candidates: Array = Layout.ROOMS.keys() if room.is_empty() else [room]
	var changed := false
	for id in candidates:
		var should_show := Events.is_present_in(id, room, _ritual)
		var existing_idx := -1
		for i in interactables.size():
			if interactables[i].id == id and interactables[i].node != null:
				existing_idx = i
				break
		if should_show:
			var target_pos := _hermit_anchor(id)
			if existing_idx >= 0:
				var it: Dictionary = interactables[existing_idx]
				if not Vector2(it.pos).is_equal_approx(target_pos):
					it.pos = target_pos
					it.node.position = target_pos
					changed = true
			else:
				_person(id, target_pos)
				changed = true
		elif existing_idx >= 0:
			var old_node: Node = interactables[existing_idx].node
			interactables.remove_at(existing_idx)
			if is_instance_valid(old_node):
				if old_node is CanvasItem:
					old_node.visible = false
				old_node.queue_free()
			changed = true
	_rebuild_hermit_feet()
	if changed and is_instance_valid(player):
		_prepare_paths()
		occlusion.force_refresh()
		if is_instance_valid(_map):
			_map.queue_redraw()
	if with_veil and (changed or reset_camera) and is_instance_valid(hud):
		var veil := ColorRect.new()
		veil.color = Color(0.94, 0.94, 0.86, 0.78)
		veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hud.add_child(veil)
		var tween := create_tween()
		tween.tween_property(veil, "modulate:a", 0.0, 0.36)
		if reset_camera and is_instance_valid(camera):
			tween.parallel().tween_property(camera, "position", Vector2.ZERO, 0.32)
		tween.tween_callback(veil.queue_free)
	return changed

func _door(id: String, title: String, at: Vector2, size: Vector2, offset: Vector2) -> void:
	add_portal(id, Rect2(at - size * 0.5, size), title)
	var d: Dictionary = portals.back()
	d.landing = at
	d.hit = Rect2(d.rect).expand(at - Vector2(0, 150 if room.is_empty() else 76))
	d.sign_world_pos = at + offset
	d.anchor = at + offset + Vector2(0, 11)

func _spot(id: String, title: String, sp: Sprite2D, at: Vector2, approach: Vector2) -> void:
	add_spot_interactable(id, at)
	var it: Dictionary = interactables.back()
	it.silhouette = sp
	it.hint = title
	it.approach = approach

# Separate visual foot, collision and sorting anchors. A negative X scale
# is used only for anonymous, non-lettered architecture.
func _piece(path: String, at: Vector2, scale_v: float, foot: Vector2, half := Vector2.ZERO, kind := -1, flip := false) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture = load(ART + path + ".webp")
	sp.centered = false
	sp.position = at
	sp.scale = Vector2(-scale_v if flip else scale_v, scale_v)
	sp.offset = -foot
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var layer := ground_layer if half == Vector2.ZERO and kind == -1 else ysort_world
	layer.add_child(sp)
	if half != Vector2.ZERO:
		var shape := make_iso_diamond(at, half.x, half.y)
		obstacle_polygons.append(shape)
		var shadow := _add_soft_contact_shadow(sp, shape)
		shadow.position = at + Vector2(2, 4)
		shadow.scale = Vector2(half.x + half.y, (half.x + half.y) * 0.44) / 104.0
	match kind:
		SceneOcclusion.KIND_TREE: occlusion.register_tree(sp)
		SceneOcclusion.KIND_BUILDING: occlusion.register_building(sp)
		SceneOcclusion.KIND_PROP: occlusion.register_tall_prop(sp)
	return sp

func _pave_stone(at: Vector2, scale_v: float, flip: bool) -> Sprite2D:
	var sp := _piece("valley/stones", at, scale_v, Vector2(173, 98), Vector2.ZERO, -1, flip)
	sp.material = _stone_mat()
	return sp

func _build_exterior() -> void:
	hud.set_scene_title("嵩山南 · 云谷")
	map_bounds = Rect2(1600, 560, 4100, 2480)
	var field := Polygon2D.new()
	field.polygon = PackedVector2Array([Vector2(800, 100), Vector2(6200, 100), Vector2(6200, 3500), Vector2(800, 3500)])
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/world/valley_ground.gdshader")
	for key in ["mountain", "earth", "trail", "soil"]:
		material.set_shader_parameter(key, load(ART + "valley/" + key + ".webp"))
	material.set_shader_parameter("terrace", load(ART + "scenes/cloud_valley_ground.webp"))
	field.material = material
	ground_layer.add_child(field)
	walkable_polygons.append(make_iso_diamond(Vector2(3400, 1600), 296, 296))
	walkable_polygons.append(make_iso_diamond((Layout.AWAKEN + Layout.TRAINING) / 2, 550, 116))
	walkable_polygons.append(make_iso_diamond((Layout.AWAKEN + Layout.ROOMS.yuji.return_at) / 2, 116, 550))
	walkable_polygons.append(make_iso_diamond((Layout.AWAKEN + Layout.GATE) / 2, 995, 180))
	var sphere := add_iso_prop("armillary_sphere", Layout.SPHERE, 0.56, make_iso_diamond(Layout.SPHERE, 64, 64))
	occlusion.register_tall_prop(sphere)
	_spot("armillary_sphere", "九曜浑仪", sphere, Layout.SPHERE, Vector2(3400, 1650))
	var table := add_iso_prop("scroll_table", Layout.TABLE, 0.59, make_iso_diamond(Layout.TABLE, 54, 46))
	_spot("scroll_table", "石案竹简", table, Layout.TABLE, Vector2(3090, 1660))
	for id in Layout.ROOMS:
		var home: Dictionary = Layout.ROOMS[id]
		if id == "nanhua":
			# Keep Nanhua's courtyard bounded inside the SW stone parapet wall (b <= +180).
			walkable_polygons.append(make_iso_diamond(home.return_at - SW * 85, 350, 265))
		else:
			walkable_polygons.append(make_iso_diamond(home.return_at, 350, 350))
		_house(id, home)
		_door("enter_" + id, home.title, home.door, Vector2(136, 76), Vector2(0, 30))
		# Click the painted opening above the distinct landing on the steps.
		var offset: Vector2 = {"nanhua": Vector2(68, -145), "yuji": Vector2(47, -155), "zuoci": Vector2(-43, -141)}[id]
		portals.back().hit = Rect2(home.door + offset - Vector2(43, 79), Vector2(86, 158))
	_sync_hermit_presence(false)
	_yards()
	_mountain()
	_gate()

func _house(id: String, home: Dictionary) -> void:
	var reverse := id != "zuoci"
	var base: Vector2 = home.return_at - (SW if reverse else SE) * 360
	# Separate gable-door and long-wall footprints. The masks of each house
	# share one image origin and only the foundation blocks walking.
	var spec: Dictionary = {
		"zuoci": ["training", 0.82, Vector2(443, 663), Vector2(201, 222)],
		"nanhua": ["study", 0.41, Vector2(1070, 1323), Vector2(216, 171)],
		"yuji": ["pharmacy", 0.41, Vector2(959, 1448), Vector2(153, 213)]}
	var facade: Array = spec[id]
	for layer in ["house", "posts", "eaves"]:
		var half: Vector2 = facade[3] if layer == "house" else Vector2.ZERO
		_piece("valley/" + facade[0] + "_" + layer, base, facade[1], facade[2], half, SceneOcclusion.KIND_BUILDING)
	var ornament: Dictionary = {
		"nanhua": ["blue", 0.42, Vector2(113, 12)],
		"yuji": ["gourd", 0.58, Vector2(64, 8)],
		"zuoci": ["banner", 0.62, Vector2(47, 5)]}
	var item: Array = ornament[id]
	var hooks := {"nanhua": Vector2(207, -186), "yuji": Vector2(141, -174), "zuoci": Vector2(-139, -195)}
	var hook: Vector2 = home.door + hooks[id]
	var hanger := _piece("valley/" + item[0], base, item[1], item[2], Vector2.ZERO, SceneOcclusion.KIND_PROP, id == "nanhua")
	hanger.offset += (hook - base) / hanger.scale

func _yards() -> void:
	var pile := Vector2(2100, 1260)
	var dummy := add_iso_prop("training_dummy", pile, 0.58, make_iso_diamond(pile, 36, 36))
	_spot("training_dummy", "演武木桩", dummy, pile, Vector2(2170, 1300))
	var tree_at := Vector2(2650, 1060)
	var pine := _piece("props/central_plains_pine", tree_at, 1.3, Vector2(180, 304), Vector2(50, 44), SceneOcclusion.KIND_TREE)
	_spot("roots", "松根", pine, tree_at, tree_at + Vector2(0, 68))
	var garden := Vector2(4660, 1290)
	var plot := _piece("valley/herbs", garden, 0.68, Vector2(188, 119), Vector2(58, 86))
	_spot("leaves", "辨认药叶", plot, garden, Vector2(4540, 1280))
	var rack_at := Vector2(4160, 1070)
	var rack := _piece("valley/rack", rack_at, 0.51, Vector2(136, 401), Vector2(51, 50), SceneOcclusion.KIND_PROP)
	_spot("yuji_rack", "晒药架", rack, rack_at, Vector2(4235, 1125))
	_piece("valley/fence", Vector2(4750, 1340), 0.66, Vector2(143, 208), Vector2(12, 92), SceneOcclusion.KIND_PROP)
	_piece("valley/stove", Vector2(4730, 1220), 0.46, Vector2(88, 256), Vector2(32, 32), SceneOcclusion.KIND_PROP)
	# Keep Nanhua's outdoor scroll desk cleanly between the main road and parapet wall.
	var desk_at := Vector2(4540, 2380)
	var stone := add_iso_prop("scroll_table", desk_at, 0.51, make_iso_diamond(desk_at, 45, 40))
	_spot("star_notes", "校星简", stone, desk_at, desk_at + Vector2(-56, -28))

func _gate() -> void:
	var at := Layout.GATE
	for side in [-1, 1]:
		obstacle_polygons.append(make_iso_diamond(at + SW * side * 118, 32, 61))
	_piece("valley/gate", at, 0.95, Vector2(266, 306), Vector2.ZERO, SceneOcclusion.KIND_PROP)
	_piece("valley/gate_roof", at, 0.95, Vector2(266, 475), Vector2.ZERO, SceneOcclusion.KIND_BUILDING)
	_door("exit_to_overworld", "出谷 · 中原官道", at, Vector2(134, 78), Vector2(0, 44))

func _mountain() -> void:
	for j in [220, 560, 805, 1400]:
		var pos: Vector2 = Layout.AWAKEN + SE * j - SW * 151
		var lamp := add_iso_prop("stone_lantern", pos, 0.52, make_iso_diamond(pos, 24, 24))
		occlusion.register_tall_prop(lamp)
	# Continuous ground-embedded flagstone road from terrace SE rim to valley gate.
	for j in [215, 405, 595, 785, 975, 1165, 1355, 1545, 1735]:
		_pave_stone(_iso(j, 0.0), 0.74, true)
	# Flat side trails on the same plane: continuous narrower embedded flagstones
	# from terrace NW/NE rims into Zuoci's and Yuji's courtyards (no fake raised step blocks).
	for j in [-470, -610, -750]:
		_pave_stone(_iso(j, 0.0), 0.56, true)
		_pave_stone(_iso(0.0, j), 0.56, false)
	var wall_tint := Color(0.96, 0.92, 0.86)
	for j in [450, 633, 816, 999, 1182, 1365, 1548, 1731]:
		var w := _piece("valley/wall", Layout.AWAKEN + SE * j + SW * 221, 0.61, Vector2(155, 172), Vector2.ZERO, SceneOcclusion.KIND_PROP, true)
		w.modulate = wall_tint
	var c := _piece("valley/corner", Vector2(3330, 1945), 0.64, Vector2(186, 117), Vector2.ZERO, SceneOcclusion.KIND_PROP)
	c.modulate = wall_tint
	var e1 := _piece("valley/end", Vector2(3100, 1806), 0.70, Vector2(160, 158), Vector2.ZERO, SceneOcclusion.KIND_PROP)
	e1.modulate = wall_tint
	var e2 := _piece("valley/end", Vector2(3690, 1360), 0.70, Vector2(160, 158), Vector2.ZERO, SceneOcclusion.KIND_PROP, true)
	e2.modulate = wall_tint

	# Broken rock ridges and pines strictly outside all walkable corridors and parapet walls.
	for pair in RIDGE_PAIRS:
		var rock_pt := _iso(pair[0].x, pair[0].y)
		var pine_pt := _iso(pair[1].x, pair[1].y)
		_piece("props/overworld_layered_rock_outcrop", rock_pt, 1.08, Vector2(175, 134))
		_piece("props/central_plains_pine", pine_pt, 1.02, Vector2(180, 304), Vector2.ZERO, SceneOcclusion.KIND_TREE)
	for j in range(6):
		var at := _iso(860.0 + j * 250.0, 505.0)
		_piece("props/overworld_layered_rock_outcrop", at, 1.44, Vector2(175, 138))
		_piece("props/central_plains_shrub", at + Vector2(20, -20), 0.73, Vector2(165, 140))
		_piece("props/central_plains_pine", at, 1.16, Vector2(180, 304), Vector2.ZERO, SceneOcclusion.KIND_TREE)

func _inside() -> void:
	var home: Dictionary = Layout.ROOMS[room]
	hud.set_scene_title("云谷 · " + home.title)
	map_bounds = Rect2(368, 308, 544, 310)
	var origin := Vector2(640, 294)
	walkable_polygons.append(PackedVector2Array([Vector2(640, 316), Vector2(906, 462), Vector2(640, 608), Vector2(374, 462)]))
	_piece("huaiyin_hd/miao_house_floor", origin, 0.72, Vector2(420, 2))
	_piece("valley/window", origin + Vector2(5, 8), 0.78, Vector2(394, 288))
	_piece("huaiyin_hd/miao_house_wall_right", origin + Vector2(-5, 11), 0.60, Vector2(2, 374))
	var side := 1 if room == "zuoci" else -1
	var door := Vector2(640 + side * 146, 524)
	_piece("huaiyin_hd/miao_house_door", door + Vector2(side * 16, 9), 0.28, Vector2(205, 510), Vector2.ZERO, SceneOcclusion.KIND_PROP, side < 0)
	for j in [-1, 1]:
		obstacle_polygons.append(make_iso_diamond(door + Vector2(16 * side, 9) + Vector2(-side, 0.55) * 43 * j, 10, 10))
	_door("exit_to_yard", "回院", door, Vector2(48, 34), Vector2(30 * side, 25))
	_sync_hermit_presence(false)
	match room:
		"zuoci":
			var rack_at := Vector2(734, 388)
			var rack := _piece("props/xuchang_military_blanks_rack", rack_at, 0.54, Vector2(110, 150), Vector2(43, 18), SceneOcclusion.KIND_PROP)
			_spot("zuoci_rack", "演武兵架", rack, rack_at, Vector2(702, 434))
			var at := Vector2(532, 504)
			var sp := _piece("huaiyin_hd/zhao_writing_desk_muse", at, 0.29, Vector2(180, 191), Vector2(38, 25), SceneOcclusion.KIND_PROP)
			_spot("steps", "步谱", sp, at, at + Vector2(58, 8))
		"yuji":
			var cab_at := Vector2(758, 396)
			var cab := _piece("huaiyin_hd/miao_house_cabinet", cab_at, 0.37, Vector2(160, 210), Vector2(42, 18), SceneOcclusion.KIND_PROP)
			_spot("yuji_cabinet", "百草药柜", cab, cab_at, Vector2(716, 444))
			var stove_at := Vector2(534, 415)
			var stove := _piece("valley/stove", stove_at, 0.36, Vector2(88, 256), Vector2(23, 23), SceneOcclusion.KIND_PROP)
			_spot("yuji_stove", "煎药炉", stove, stove_at, Vector2(580, 448))
			var at := Vector2(737, 490)
			var sp := _piece("valley/mill", at, 0.37, Vector2(160, 171), Vector2(22, 41), SceneOcclusion.KIND_PROP)
			_spot("sort", "辨药", sp, at, at - Vector2(60, 0))
		"nanhua":
			var at := Vector2(697, 425)
			var sp := _piece("huaiyin_hd/zhao_writing_desk_muse", at, 0.37, Vector2(180, 191), Vector2(48, 32), SceneOcclusion.KIND_PROP)
			_spot("star_notes", "星图", sp, at, at + Vector2(0, 58))
			var shelf := Vector2(506, 413)
			var cabinet := _piece("huaiyin_hd/miao_house_cabinet", shelf, 0.32, Vector2(160, 210), Vector2(16, 36), SceneOcclusion.KIND_PROP, true)
			_spot("shelf", "半卷校注", cabinet, shelf, shelf + Vector2(43, 37))
