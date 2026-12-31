extends Control

# A compact, non-modal district sketch. Portal pins and real local landmarks
# always come from the active scene's actual world coordinates.
const Paving := preload("res://scripts/world/huaiyin_paving.gd")
const INK := Color("ebd29b")
const LANDMARK_COL := Color("9ce3c6")
const PLAYER_COL := Color("69ffe0")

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
	size = Vector2(468, 316)
	frame.bg_color = Color("14222af2")
	frame.border_color = Color("b29569")
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(4)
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
		return Vector2(234, 170) + (world - Vector2(1280, 720)) * 0.172
	if street:
		return Vector2(234, 172) + (world - Vector2(4500, 1510)) * 0.102
	return Vector2(234, 168) + (world - Vector2(640, 462)) * 0.66

func _polygon(poly: PackedVector2Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for pt in poly:
		points.append(_point(pt))
	return points

func _scene_landmarks() -> Array[Dictionary]:
	match GameState.current_scene:
		"huaiyin_town":
			return [
				{"name": "五碗摊", "pos": Paving.point(360, 1008), "off": Vector2(-64, -9)},
				{"name": "粮棚", "pos": Paving.point(666, 494), "off": Vector2(7, -5)},
				{"name": "书案", "pos": Paving.point(645, 982), "off": Vector2(7, 4)},
				{"name": "车棚", "pos": Paving.point(670, 1435), "off": Vector2(-42, 14)},
				{"name": "晾线处", "pos": Paving.point(960, 1730), "off": Vector2(7, 13)},
				{"name": "村井", "pos": Paving.point(1325, 1270), "off": Vector2(8, 5)},
				{"name": "驿牌", "pos": Paving.point(1550, 62), "off": Vector2(8, 4)}
			]
		"gudu_ford":
			var waiting: bool = GameState.quest_stage < 3 or GameState.world_flags.get("ford_rescue_pending", false)
			return [
				{"name": "渡口木棚", "pos": Vector2(508, 289) * 2.0, "off": Vector2(-34, -10)},
				{"name": "绕坡车辙", "pos": Vector2(600, 400) * 2.0, "off": Vector2(-62, 14)},
				{"name": "旧渡泊船", "pos": Vector2(854, 254) * 2.0, "off": Vector2(-28, -10)},
				{"name": "粮车" if waiting else "渡口", "pos": Vector2(1520, 790), "off": Vector2(8, 4)}
			]
		"huaiyin_potter_yard":
			var origin := Vector2(640, 318)
			return [
				{"name": "修坯案", "pos": origin + Vector2(63 - 230, (63 + 230) * 0.5), "off": Vector2(-44, 15)},
				{"name": "晾碗架", "pos": origin + Vector2(159 - 237, (159 + 237) * 0.5), "off": Vector2(8, 14)}
			]
		"huaiyin_potter_house":
			var origin := Vector2(640, 294)
			return [
				{"name": "木柜", "pos": origin + Vector2(117 - 36, (117 + 36) * 0.55), "off": Vector2(8, -4)},
				{"name": "草席", "pos": origin + Vector2(68 - 106, (68 + 106) * 0.55), "off": Vector2(-38, 4)},
				{"name": "饭案", "pos": origin + Vector2(148 - 206, (148 + 206) * 0.55), "off": Vector2(-38, 12)}
			]
		"huaiyin_shop_interior":
			return [
				{"name": "药碾", "pos": Vector2(664, 529), "off": Vector2(8, 5)},
				{"name": "药柜", "pos": Vector2(746, 444), "off": Vector2(8, -4)}
			]
		"huaiyin_forge_interior":
			return [
				{"name": "铁砧", "pos": Vector2(612, 451), "off": Vector2(-38, 4)},
				{"name": "炉台", "pos": Vector2(714, 433), "off": Vector2(8, -4)}
			]
		"zuiyue_tavern":
			return [
				{"name": "前桌", "pos": Vector2(618, 396), "off": Vector2(-38, -4)},
				{"name": "酒柜", "pos": Vector2(730, 417), "off": Vector2(8, -4)}
			]
		"zuiyue_guestroom":
			return [
				{"name": "木榻", "pos": Vector2(790, 413), "off": Vector2(-42, -8)},
				{"name": "木盆", "pos": Vector2(450, 412), "off": Vector2(8, 4)}
			]
	return []

func _place_label(font: Font, desired: Vector2, text: String, font_size: int, placed: Array[Rect2]) -> Vector2:
	var sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var rect := Rect2(Vector2(desired.x, desired.y - sz.y + 2.0), Vector2(sz.x, sz.y))
	rect.position.x = clampf(rect.position.x, 8.0, size.x - sz.x - 8.0)
	rect.position.y = clampf(rect.position.y, 38.0, size.y - sz.y - 8.0)
	var start := rect.position
	for step in 24:
		var dy := (1 if step%2 == 1 else -1) * ceili(step*0.5)*(sz.y+3)
		rect.position.y = clampf(start.y + dy,38.0,size.y-sz.y-8.0)
		if not placed.any(func(used: Rect2): return used.intersects(rect)):
			break
	placed.append(rect.grow(2.0))
	return Vector2(rect.position.x, rect.position.y + sz.y - 2.0)

func _draw() -> void:
	var font := UITheme.get_body_font()
	var title_font := UITheme.get_title_font()
	draw_style_box(frame, Rect2(Vector2.ZERO, size))
	draw_line(Vector2(10, 32), Vector2(size.x - 10, 32), Color("7d684788"), 1.0)
	var header := "槐荫镇街图" if street and GameState.current_scene != "gudu_ford" else GameState.get_scene_display_name(GameState.current_scene)
	draw_string(title_font, Vector2(14, 24), header, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)

	# Compact legend
	draw_rect(Rect2(Vector2(246, 13), Vector2(8, 8)), INK, true)
	draw_string(font, Vector2(258, 22), "出入口", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)
	draw_circle(Vector2(316, 17), 3.5, LANDMARK_COL)
	draw_string(font, Vector2(324, 22), "地点", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, LANDMARK_COL)
	draw_circle(Vector2(368, 17), 4.0, PLAYER_COL)
	draw_string(font, Vector2(376, 22), "你在", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, PLAYER_COL)
	draw_string(font, Vector2(414, 22), "[M 关]", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("b4a78c"))

	if street and GameState.current_scene != "gudu_ford":
		for lane in [Vector4(-256,800,2400,800), Vector4(450,-76,450,1640), Vector4(1425,-76,1425,1640), Vector4(450,1640,1425,1640), Vector4(450,-76,1425,-76),
			Vector4(191,318,481,318),Vector4(191,1232,481,1232),Vector4(1182,274,1458,274),Vector4(1850,563,1850,831)]:
			draw_line(_point(Paving.point(lane.x,lane.y)), _point(Paving.point(lane.z,lane.w)), Color("91836a"), 11, true)
	else:
		for floor_poly in scene.walkable_polygons:
			draw_colored_polygon(_polygon(floor_poly), Color("635846"))
	var map_clip := Rect2(6, 36, size.x - 12, size.y - 42)
	for obstacle in scene.obstacle_polygons:
		var poly := _polygon(obstacle)
		if poly.is_empty():
			continue
		var bounds := Rect2(poly[0], Vector2.ZERO)
		for p in poly:
			bounds = bounds.expand(p)
		if bounds.size.x > 6 and map_clip.encloses(bounds):
			draw_colored_polygon(poly, Color("394349"))

	var placed: Array[Rect2] = []

	# Reserve pins before laying out labels. The pottery gate and the five
	# bowls are only a few pixels apart at this scale.
	for door in scene.portals:
		placed.append(Rect2(_point(door.get("landing",Rect2(door.rect).get_center()))-Vector2(6,6),Vector2(12,12)))
	for lm in _scene_landmarks():
		placed.append(Rect2(_point(lm.pos)-Vector2(5,5),Vector2(10,10)))
	placed.append(Rect2(_point(scene.player.position)-Vector2(7,7),Vector2(14,14)))

	# 1. Real physical landmarks (车棚, 村井, 粮棚, 书案, 五碗摊, etc.)
	for lm in _scene_landmarks():
		var p := _point(Vector2(lm.pos))
		draw_circle(p, 4.5, Color("101c23"))
		draw_circle(p, 3.3, LANDMARK_COL)
		var lpos := _place_label(font, p + Vector2(lm.off), String(lm.name), 15, placed)
		draw_string_outline(font, lpos, String(lm.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 3, Color("0d161cd8"))
		draw_string(font, lpos, String(lm.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, LANDMARK_COL)

	# 2. Scene entrances and exits
	for door in scene.portals:
		var p := _point(door.get("landing", Rect2(door.rect).get_center()))
		var caption := String(door.label).replace("出镇上官道", "官道出口").replace("南郊古渡", "古渡口")
		draw_rect(Rect2(p - Vector2(4.5, 4.5), Vector2(9, 9)), Color("101c23"), true)
		draw_rect(Rect2(p - Vector2(3.5, 3.5), Vector2(7, 7)), INK, true)
		var offset := Vector2(8, -6) if street else Vector2(8, 16)
		if door.id == "enter_potter":
			offset = Vector2(-62, 18)
		elif door.id == "enter_shop":
			offset = Vector2(-56, -9)
		elif door.id == "enter_potter_house":
			offset = Vector2(-32, -10)
		elif door.id == "go_gudu_battle":
			offset = Vector2(-46, 18)
		elif door.id == "exit_to_overworld":
			offset = Vector2(8, -8)
		var lpos := _place_label(font, p + offset, caption, 15, placed)
		draw_string_outline(font, lpos, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 3, Color("0d161cd8"))
		draw_string(font, lpos, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)

	# 3. Current player pin
	var here := _point(scene.player.position)
	draw_circle(here, 6.5, Color("101c23"))
	draw_circle(here, 4.5, PLAYER_COL)
