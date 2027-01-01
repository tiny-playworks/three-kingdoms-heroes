extends Control

# Compact, non-modal district sketch for Xuchang Zhuque Avenue and its interior/courtyard subscenes.
# Portal pins and real local landmarks come directly from the active scene's world coordinates.
const Paving := preload("res://scripts/world/xuchang_paving.gd")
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
	if visible and is_instance_valid(scene.player) and last != scene.player.position:
		last = scene.player.position
		queue_redraw()

func _point(world: Vector2) -> Vector2:
	match GameState.current_scene:
		"xuchang_main_street":
			return Vector2(236, 174) + (world - Vector2(4680, 1520)) * 0.105
		"xuchang_granary_yard":
			return Vector2(234, 170) + (world - Vector2(800, 550)) * 0.34
		_:
			return Vector2(234, 168) + (world - Vector2(640, 462)) * 0.66

func _polygon(poly: PackedVector2Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for pt in poly:
		points.append(_point(pt))
	return points

func _scene_landmarks() -> Array[Dictionary]:
	match GameState.current_scene:
		"xuchang_main_street":
			return [
				{"name": "司仓官署", "pos": Paving.point(480, 320), "off": Vector2(-52, -10)},
				{"name": "布告栏", "pos": Paving.point(660, 490), "off": Vector2(-52, 12)},
				{"name": "东石灯", "pos": Paving.point(1230, 695), "off": Vector2(8, -5)},
				{"name": "茶亭", "pos": Paving.point(580, 1180), "off": Vector2(-38, 12)},
				{"name": "排期牌", "pos": Paving.point(1310, 1245), "off": Vector2(-52, 14)},
				{"name": "炭棚车", "pos": Paving.point(1855, 1245), "off": Vector2(8, 12)}
			]
		"xuchang_forge_interior":
			return [
				{"name": "工序台", "pos": Vector2(623, 450), "off": Vector2(-46, 5)},
				{"name": "炉台·老邢", "pos": Vector2(714, 433), "off": Vector2(8, -6)},
				{"name": "排期账案", "pos": Vector2(752, 505), "off": Vector2(8, 10)}
			]
		"xuchang_bookshop_interior":
			return [
				{"name": "官印底簿架", "pos": Vector2(616, 399), "off": Vector2(-62, -10)},
				{"name": "研墨石槽", "pos": Vector2(803, 471), "off": Vector2(8, 6)},
				{"name": "书肆柜台", "pos": Vector2(708, 435), "off": Vector2(8, -4)}
			]
		"xuchang_granary_yard":
			return [
				{"name": "偏院木案", "pos": Vector2(530, 610), "off": Vector2(-52, 14)},
				{"name": "西仓粮袋", "pos": Vector2(960, 470), "off": Vector2(8, -6)}
			]
	return []

func _place_label(font: Font, desired: Vector2, text: String, font_size: int, placed: Array[Rect2]) -> Vector2:
	var sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var rect := Rect2(Vector2(desired.x, desired.y - sz.y + 2.0), Vector2(sz.x, sz.y))
	rect.position.x = clampf(rect.position.x, 8.0, size.x - sz.x - 8.0)
	rect.position.y = clampf(rect.position.y, 38.0, size.y - sz.y - 8.0)
	var start := rect.position
	for step in 24:
		var dy := (1 if step % 2 == 1 else -1) * ceili(step * 0.5) * (sz.y + 3.0)
		rect.position.y = clampf(start.y + dy, 38.0, size.y - sz.y - 8.0)
		if not placed.any(func(used: Rect2): return used.intersects(rect)):
			break
	placed.append(rect.grow(2.0))
	return Vector2(rect.position.x, rect.position.y + sz.y - 2.0)

func _draw() -> void:
	var font := UITheme.get_body_font()
	var title_font := UITheme.get_title_font()
	draw_style_box(frame, Rect2(Vector2.ZERO, size))
	draw_line(Vector2(10, 32), Vector2(size.x - 10, 32), Color("7d684788"), 1.0)
	var header := "许昌朱雀大街图" if GameState.current_scene == "xuchang_main_street" else GameState.get_scene_display_name(GameState.current_scene)
	draw_string(title_font, Vector2(14, 24), header, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)

	draw_rect(Rect2(Vector2(246, 13), Vector2(8, 8)), INK, true)
	draw_string(font, Vector2(258, 22), "出入口", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)
	draw_circle(Vector2(316, 17), 3.5, LANDMARK_COL)
	draw_string(font, Vector2(324, 22), "地点", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, LANDMARK_COL)
	draw_circle(Vector2(368, 17), 4.0, PLAYER_COL)
	draw_string(font, Vector2(376, 22), "你在", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, PLAYER_COL)
	draw_string(font, Vector2(414, 22), "[M 关]", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("b4a78c"))

	if GameState.current_scene == "xuchang_main_street":
		for lane in [
			Vector4(980, 180, 980, 1920),
			Vector4(80, 650, 1690, 650),
			Vector4(1660, 360, 1660, 670),
			Vector4(980, 1275, 1880, 1275),
			Vector4(680, 1240, 980, 1240)
		]:
			draw_line(_point(Paving.point(lane.x, lane.y)), _point(Paving.point(lane.z, lane.w)), Color("918b7e"), 12, true)
	else:
		for floor_poly in scene.walkable_polygons:
			draw_colored_polygon(_polygon(floor_poly), Color("635d52"))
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
	for door in scene.portals:
		placed.append(Rect2(_point(door.get("landing", Rect2(door.rect).get_center())) - Vector2(6, 6), Vector2(12, 12)))
	for lm in _scene_landmarks():
		placed.append(Rect2(_point(lm.pos) - Vector2(5, 5), Vector2(10, 10)))
	if is_instance_valid(scene.player):
		placed.append(Rect2(_point(scene.player.position) - Vector2(7, 7), Vector2(14, 14)))

	for lm in _scene_landmarks():
		var p := _point(Vector2(lm.pos))
		draw_circle(p, 4.5, Color("101c23"))
		draw_circle(p, 3.3, LANDMARK_COL)
		var lpos := _place_label(font, p + Vector2(lm.off), String(lm.name), 14, placed)
		draw_string_outline(font, lpos, String(lm.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 3, Color("0d161cd8"))
		draw_string(font, lpos, String(lm.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, LANDMARK_COL)

	for door in scene.portals:
		var p := _point(door.get("landing", Rect2(door.rect).get_center()))
		var caption := String(door.get("sign_caption", door.label))
		for ch in ["↖", "↗", "↙", "↘", "↓", "↑", "←", "→", "▲", "▼"]:
			caption = caption.replace(ch, "")
		caption = caption.strip_edges()
		draw_rect(Rect2(p - Vector2(4.5, 4.5), Vector2(9, 9)), Color("101c23"), true)
		draw_rect(Rect2(p - Vector2(3.5, 3.5), Vector2(7, 7)), INK, true)
		var offset := Vector2(8, -6) if street else Vector2(8, 16)
		if door.id == "enter_granary_yard":
			offset = Vector2(8, -10)
		elif door.id == "enter_bookshop":
			offset = Vector2(-58, -10)
		elif door.id == "enter_armory":
			offset = Vector2(-68, -10)
		elif door.id == "exit_south_gate":
			offset = Vector2(10, -4)
		var lpos := _place_label(font, p + offset, caption, 14, placed)
		draw_string_outline(font, lpos, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 3, Color("0d161cd8"))
		draw_string(font, lpos, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)

	if is_instance_valid(scene.player):
		var here := _point(scene.player.position)
		draw_circle(here, 6.5, Color("101c23"))
		draw_circle(here, 4.5, PLAYER_COL)
