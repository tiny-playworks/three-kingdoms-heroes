extends Control

# A small, non-modal sketch. Its door pins always come from the active scene.
const Paving := preload("res://scripts/world/huaiyin_paving.gd")
const INK := Color("ebd29b")
var scene: ExplorationScene
var street: bool
var enabled := false
var frame := StyleBoxFlat.new()
var last := Vector2.INF

func _init(owner_scene: ExplorationScene, outdoors: bool) -> void:
	scene = owner_scene
	street = outdoors
	mouse_filter = MOUSE_FILTER_STOP
	position = Vector2(16, 16)
	size = Vector2(326, 222)
	frame.bg_color = Color("15232bf2")
	frame.border_color = Color("ab916a")
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(9)
	hide()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		enabled = false
		accept_event()

func _process(_delta: float) -> void:
	visible = enabled and not scene.dialogue.is_open() and not scene.hud.is_modal_open()
	if visible and last != scene.player.position:
		last = scene.player.position
		queue_redraw()

func _point(world: Vector2) -> Vector2:
	if GameState.current_scene == "gudu_ford":
		return Vector2(163, 120) + (world - Vector2(1280,720)) * 0.124
	if street:
		return Vector2(163, 121) + (world - Vector2(4500, 1510)) * 0.073
	return Vector2(163, 117) + (world - Vector2(640, 462)) * 0.48

func _polygon(poly: PackedVector2Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for pt in poly:
		points.append(_point(pt))
	return points

func _draw() -> void:
	var font := UITheme.get_body_font()
	draw_style_box(frame, Rect2(Vector2.ZERO, size))
	draw_string(font, Vector2(12, 23), "槐荫镇街" if street and GameState.current_scene != "gudu_ford" else GameState.get_scene_display_name(GameState.current_scene), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
	draw_string(font, Vector2(199, 23), "青点为你", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("92e7d9"))
	if street and GameState.current_scene != "gudu_ford":
		for lane in [Vector4(-256,800,2400,800), Vector4(450,-76,450,1640), Vector4(1425,-76,1425,1640), Vector4(450,1640,1425,1640), Vector4(450,-76,1425,-76),
			Vector4(191,318,481,318),Vector4(191,1232,481,1232),Vector4(1182,274,1458,274),Vector4(1850,563,1850,831)]:
			draw_line(_point(Paving.point(lane.x,lane.y)), _point(Paving.point(lane.z,lane.w)), Color("91836a"), 9, true)
	else:
		for floor_poly in scene.walkable_polygons:
			draw_colored_polygon(_polygon(floor_poly), Color("635846"))
	for obstacle in scene.obstacle_polygons:
		var poly := _polygon(obstacle)
		var bounds := Rect2(poly[0], Vector2.ZERO)
		for p in poly:
			bounds = bounds.expand(p)
		if bounds.size.x > 8 and Rect2(4, 32, 318, 186).encloses(bounds):
			draw_colored_polygon(poly, Color("394349"))
	for door in scene.portals:
		var p := _point(door.landing)
		var caption := String(door.label).replace("出镇上官道", "官道出口").replace("南郊古渡", "古渡")
		draw_circle(p, 5, INK)
		var offset := Vector2(8, -6) if street else Vector2(6, 18)
		if door.id == "enter_potter":
			offset = Vector2(-54, 21)
		elif door.id == "enter_potter_house":
			offset = Vector2(-28, -10)
		elif door.id == "go_gudu_battle":
			offset = Vector2(-36, 20)
		draw_string(font, p + offset, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)
	if GameState.current_scene == "gudu_ford":
		var ford := _point(Vector2(1520,790))
		draw_circle(ford, 4, INK)
		var waiting: bool = GameState.quest_stage < 3 or GameState.world_flags.get("ford_rescue_pending",false)
		draw_string(font, ford + Vector2(7, 2), "粮车" if waiting else "渡口", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)
	var here := _point(scene.player.position)
	draw_circle(here, 6, Color("101c23"))
	draw_circle(here, 4, Color("69ffe0"))
