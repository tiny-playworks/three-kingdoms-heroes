class_name ExplorationScene
extends Node2D

var map_bounds: Rect2 = Rect2(80, 180, 1760, 940)
var extra_camera_margin_right: int = 0
var extra_camera_margin_bottom: int = 0
var walkable_polygons: Array[PackedVector2Array] = []
var walkable_obstacles: Array[Rect2] = []
var obstacle_polygons: Array[PackedVector2Array] = []
var interactables: Array[Dictionary] = []
var portals: Array[Dictionary] = []

var ground_layer: Node2D
var shadow_layer: Node2D
var ysort_world: Node2D
var fg_layer: Node2D
var player: CharacterActor
var camera: Camera2D
const WorldMarkers := preload("res://scripts/ui/world_markers_overlay.gd")
var hud: HudOverlay
var dialogue: DialogueBox
var markers_overlay: WorldMarkers
var occlusion: SceneOcclusion

var interaction_range := 140.0
var approach_distance := 62.0
var arrival_tolerance := 14.0
var move_speed: float = 250.0
var click_target: Vector2 = Vector2(-1, -1)
var pending_interact_id: String = ""
var _auto_interact: bool = false
var _auto_interact_door: bool = false
var _grid := AStarGrid2D.new()
var _grid_ready := false
var _route := PackedVector2Array()
var _feet: Array[Rect2] = []
var _stall_frames: int = 0
var _reach_cache_cell: Vector2i = Vector2i(-999, -999)
var _reach_cache: Dictionary = {}
var _click_ring_timer: float = 0.0
var _click_ring_pos: Vector2 = Vector2.ZERO
var _active_banter_id: String = ""
var _portal_grace_timer: float = 0.35
# Round 24 Diagonal-Release Stop-Turn Guard (prevents 1-3 frame W+D -> W release flicker on stop!)
var _recent_diag_dir: String = ""
var _recent_diag_timer: float = 0.0
var _cardinal_hold_timer: float = 0.0

func _ready() -> void:
	ground_layer = Node2D.new()
	ground_layer.name = "GroundLayer"
	add_child(ground_layer)

	shadow_layer = Node2D.new()
	shadow_layer.name = "ShadowLayer"
	shadow_layer.z_index = 1
	add_child(shadow_layer)

	ysort_world = Node2D.new()
	ysort_world.name = "YSortWorld"
	ysort_world.y_sort_enabled = true
	ysort_world.z_index = 4
	add_child(ysort_world)

	occlusion = SceneOcclusion.new(self, true)
	add_child(occlusion)

	fg_layer = Node2D.new()
	fg_layer.name = "ForegroundOverlay"
	fg_layer.z_index = 15
	add_child(fg_layer)

	hud = HudOverlay.new()
	add_child(hud)
	hud.banter_requested.connect(trigger_party_banter)
	hud.mentor_requested.connect(trigger_mentor_event)
	hud.modal_state_changed.connect(func(is_open: bool):
		if is_open:
			_clear_navigation()
	)

	dialogue = DialogueBox.new()
	add_child(dialogue)
	dialogue.dialogue_opened.connect(func():
		_clear_navigation()
		hud.set_toolbar_visible(false)
	)
	dialogue.choice_selected.connect(func(cid: String):
		hud.set_toolbar_visible(true)
		if _handle_mentor_choice(cid):
			return
		if not _handle_banter_choice(cid):
			_on_dialogue_choice(cid)
	)
	dialogue.dialogue_finished.connect(func():
		_active_banter_id = ""
		hud.set_toolbar_visible(true)
		_on_dialogue_finished()
	)

	GameState.discover("place."+GameState.current_scene)
	_build_scene()
	_spawn_player()
	markers_overlay = WorldMarkers.new(self)
	add_child(markers_overlay)
	for it in interactables:
		if is_instance_valid(it.node):
			it.node.name_lbl.hide()
			it.node.bubble_lbl.hide()
	if occlusion != null:
		occlusion.force_refresh()
	AudioManager.set_soundscape(_scene_soundscape(), _scene_music())

func _scene_music() -> String:
	return "town_bgm"

func _scene_soundscape() -> String:
	return "street"

func _build_scene() -> void:
	pass

func _get_default_spawn() -> Vector2:
	return Vector2(940, 650)

func _spawn_player() -> void:
	player = CharacterActor.new()
	player.actor_id = GameState.PROTAGONIST_ID
	player.display_name = GameState.get_protagonist_name()
	player.sprite_path = "res://assets/art_han25d/chars/lin_qingyun/idle_SE.webp"
	player.sprite_scale = 0.48
	player.initial_dir = GameState.player_dir
	var sp := SceneRouter.pending_spawn
	if sp.x < 0:
		sp = _get_default_spawn()
	SceneRouter.pending_spawn = Vector2(-1, -1)
	player.position = sp
	ysort_world.add_child(player)

	camera = Camera2D.new()
	camera.enabled = true
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(map_bounds.position.x + map_bounds.size.x + 80 + extra_camera_margin_right)
	camera.limit_bottom = int(map_bounds.position.y + map_bounds.size.y + 80 + extra_camera_margin_bottom)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.0
	player.add_child(camera)
	_prepare_paths()

func _exit_tree() -> void:
	_clear_navigation()

func _path_pitch() -> int:
	return 16

func _clear_navigation() -> void:
	click_target = Vector2(-1, -1)
	_route.clear()
	pending_interact_id = ""
	_auto_interact = false
	_auto_interact_door = false
	_stall_frames = 0
	if is_instance_valid(player):
		player.set_moving(false)

func _prepare_paths() -> void:
	var pitch := maxi(6, _path_pitch())
	_grid.region = Rect2i(Vector2i.ZERO, Vector2i((map_bounds.size / pitch).floor()) + Vector2i.ONE)
	_grid.cell_size = Vector2.ONE * pitch
	_grid.offset = map_bounds.position
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	for y in _grid.region.size.y:
		for x in _grid.region.size.x:
			var c := Vector2i(x, y)
			_grid.set_point_solid(c, _is_blocked(_grid.get_point_position(c)))

	for poly in obstacle_polygons:
		if poly.size() < 3:
			continue
		for padded in Geometry2D.offset_polygon(poly, pitch * 0.58, Geometry2D.JOIN_ROUND):
			var bounds := Rect2(padded[0], Vector2.ZERO)
			for vertex in padded:
				bounds = bounds.expand(vertex)
			var start := Vector2i(((bounds.position - _grid.offset) / pitch).floor())
			var end := Vector2i(((bounds.end - _grid.offset) / pitch).ceil())
			for y in range(start.y, end.y + 1):
				for x in range(start.x, end.x + 1):
					var cell := Vector2i(x, y)
					if _grid.region.has_point(cell) and Geometry2D.is_point_in_polygon(_grid.get_point_position(cell), padded):
						_grid.set_point_solid(cell)
	for rect in walkable_obstacles:
		var padded_r := rect.grow(pitch * 0.45)
		var start_r := Vector2i(((padded_r.position - _grid.offset) / pitch).floor())
		var end_r := Vector2i(((padded_r.end - _grid.offset) / pitch).ceil())
		for y in range(start_r.y, end_r.y + 1):
			for x in range(start_r.x, end_r.x + 1):
				var cell := Vector2i(x, y)
				if _grid.region.has_point(cell) and padded_r.has_point(_grid.get_point_position(cell)):
					_grid.set_point_solid(cell)
	for foot in _feet:
		var center := Vector2i(((foot.get_center() - _grid.offset) / pitch).round())
		for x in range(center.x - 4, center.x + 5):
			for y in range(center.y - 4, center.y + 5):
				var cell := Vector2i(x, y)
				if _grid.region.has_point(cell) and foot.grow(3).has_point(_grid.get_point_position(cell)):
					_grid.set_point_solid(cell)
	_grid_ready = true
	_reach_cache.clear()

func _nearest_cell(pt: Vector2, require_clear := false) -> Vector2i:
	var origin := Vector2i(((pt - _grid.offset) / _grid.cell_size).round()).clamp(Vector2i.ZERO, _grid.region.size - Vector2i.ONE)
	if require_clear:
		var max_r := mini(10, maxi(_grid.region.size.x, _grid.region.size.y))
		for radius in range(max_r + 1):
			var best_c := INF
			var res_c := origin
			for y in range(-radius, radius + 1):
				for x in range(-radius, radius + 1):
					if maxi(absi(x), absi(y)) != radius:
						continue
					var c := origin + Vector2i(x, y)
					if _grid.region.has_point(c) and not _grid.is_point_solid(c):
						var cell_pt := _grid.get_point_position(c)
						if _clear_line(pt, cell_pt):
							var d := pt.distance_squared_to(cell_pt)
							if d < best_c:
								best_c = d
								res_c = c
			if best_c < INF:
				return res_c
	for radius in range(maxi(_grid.region.size.x, _grid.region.size.y)):
		var best := INF
		var result := origin
		for y in range(-radius, radius + 1):
			for x in range(-radius, radius + 1):
				if maxi(absi(x), absi(y)) != radius:
					continue
				var c := origin + Vector2i(x, y)
				if _grid.region.has_point(c) and not _grid.is_point_solid(c):
					var d := pt.distance_squared_to(_grid.get_point_position(c))
					if d < best:
						best = d
						result = c
		if best < INF:
			return result
	return origin

func _clear_line(a: Vector2, b: Vector2) -> bool:
	var n := maxi(1, ceili(a.distance_to(b) / 3.0))
	for i in range(1, n + 1):
		if _is_blocked(a.lerp(b, float(i) / n)):
			return false
	return true

func _corridor_clear(a: Vector2, b: Vector2) -> bool:
	var dist := a.distance_to(b)
	if dist <= 1.0:
		return not _is_blocked(b)
	var perp := (b - a).normalized().orthogonal() * 3.5
	var n := maxi(2, ceili(dist / 3.0))
	for i in range(1, n + 1):
		var t := float(i) / n
		var pt := a.lerp(b, t)
		if _is_blocked(pt):
			return false
		# Keep corner clearance in world pixels. A percentage can skip an
		# entire obstacle at the start of a long smoothed segment.
		if dist > 14.0 and t * dist > 3.5 and (1.0 - t) * dist > 3.5:
			if _is_blocked(pt + perp) or _is_blocked(pt - perp):
				return false
	return true

func _plan_route_to(dest: Vector2) -> PackedVector2Array:
	var empty := PackedVector2Array()
	if not map_bounds.has_point(dest):
		return empty
	if not _is_blocked(dest) and _corridor_clear(player.position, dest):
		return PackedVector2Array([dest])
	if not _grid_ready:
		_prepare_paths()
	var start_cell := _nearest_cell(player.position, true)
	var dest_cell := _nearest_cell(dest, not _is_blocked(dest))
	if _grid.is_point_solid(start_cell) or _grid.is_point_solid(dest_cell) or not _clear_line(player.position, _grid.get_point_position(start_cell)):
		return empty
	# Reject unreachable destinations behind walls/cliffs when nearest open cell is far from dest.
	var max_snap := maxf(float(_path_pitch()) * 2.5, 42.0)
	if _grid.get_point_position(dest_cell).distance_to(dest) > max_snap:
		return empty
	var path := _grid.get_point_path(start_cell, dest_cell)
	if path.is_empty():
		return empty
	if not _is_blocked(dest) and _corridor_clear(path[-1], dest):
		path.append(dest)
	var smoothed := PackedVector2Array()
	var start := player.position
	var i := 0
	while i < path.size():
		var end := path.size() - 1
		while end > i and not _corridor_clear(start, path[end]):
			end -= 1
		start = path[end]
		smoothed.append(start)
		i = end + 1
	return smoothed

func _next_corner() -> void:
	if _route.is_empty():
		click_target = Vector2(-1, -1)
		return
	click_target = _route[0]
	_route.remove_at(0)

func _is_point_in_own_footprint(pt: Vector2, target_pos: Vector2) -> bool:
	if pt.distance_to(target_pos) <= 28.0:
		return true
	for r in walkable_obstacles:
		if r.has_point(pt) and r.grow(24.0).has_point(target_pos):
			return true
	for poly in obstacle_polygons:
		if Geometry2D.is_point_in_polygon(pt, poly):
			if Geometry2D.is_point_in_polygon(target_pos, poly):
				return true
			for v in poly:
				if v.distance_to(target_pos) <= 44.0:
					return true
	for foot in _feet:
		if foot.has_point(pt) and foot.grow(14.0).has_point(target_pos):
			return true
	return false

func _can_reach_interactable(from: Vector2, it: Dictionary) -> bool:
	if it.is_empty():
		return false
	if is_instance_valid(it.get("node", null)) and not it.node.visible:
		return false
	var target_pos: Vector2 = it.pos
	if it.has("approach") and from.distance_to(Vector2(it.approach)) <= arrival_tolerance + 14.0:
		return true
	if from.distance_to(target_pos) > interaction_range:
		return false
	var n := maxi(1, ceili(from.distance_to(target_pos) / 6.0))
	for i in range(1, n + 1):
		var sample := from.lerp(target_pos, float(i) / n)
		if not walkable_polygons.is_empty():
			var inside := false
			for wpoly in walkable_polygons:
				if Geometry2D.is_point_in_polygon(sample, wpoly):
					inside = true
					break
			if not inside:
				if sample.distance_to(target_pos) <= 32.0:
					continue
				return false
		if _is_blocked(sample) and not _is_point_in_own_footprint(sample, target_pos):
			return false
	return true

func _safe_approach(pt: Vector2) -> bool:
	if not map_bounds.has_point(pt) or _is_blocked(pt):
		return false
	for door in portals:
		if _in_doorway(door, pt, arrival_tolerance):
			return false
	return true

func _approach_candidates(it: Dictionary) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var center: Vector2 = it.pos
	if it.has("approach"):
		var explicit := Vector2(it.approach)
		if _safe_approach(explicit):
			out.append(explicit)
	var direct := center + center.direction_to(player.position) * approach_distance
	if _safe_approach(direct) and _can_reach_interactable(direct, it):
		out.append(direct)
	var ring_radii := [approach_distance, minf(interaction_range - arrival_tolerance - 4.0, approach_distance + 20.0), interaction_range - arrival_tolerance - 4.0]
	for rad in ring_radii:
		var r := maxf(18.0, float(rad))
		var ring_pts: Array[Vector2] = []
		for i in 16:
			var pt := center + Vector2.from_angle(TAU * i / 16.0) * r
			if _safe_approach(pt) and _can_reach_interactable(pt, it):
				ring_pts.append(pt)
		ring_pts.sort_custom(func(a: Vector2, b: Vector2) -> bool:
			return a.distance_squared_to(player.position) < b.distance_squared_to(player.position)
		)
		for p in ring_pts:
			out.append(p)
	return out

func _approach_point(it: Dictionary) -> Vector2:
	var center: Vector2 = it.pos
	if it.has("approach") and _safe_approach(Vector2(it.approach)):
		return Vector2(it.approach)
	if _can_reach_interactable(player.position, it) and _safe_approach(player.position):
		return player.position
	var candidates := _approach_candidates(it)
	if not candidates.is_empty():
		return candidates[0]
	return center + center.direction_to(player.position) * approach_distance

func _find_interact_route(it: Dictionary) -> PackedVector2Array:
	for pt in _approach_candidates(it):
		var route := _plan_route_to(pt)
		if not route.is_empty() and _can_reach_interactable(route[-1], it):
			return route
	return PackedVector2Array()

func _is_target_reachable(it: Dictionary) -> bool:
	if _can_reach_interactable(player.position, it):
		return true
	if not _grid_ready:
		_prepare_paths()
	var cur_cell := _nearest_cell(player.position)
	if cur_cell != _reach_cache_cell:
		_reach_cache_cell = cur_cell
		_reach_cache.clear()
	var id := String(it.get("id", ""))
	if _reach_cache.has(id):
		return bool(_reach_cache[id])
	var ok := not _find_interact_route(it).is_empty()
	_reach_cache[id] = ok
	return ok

# Place a real sliced @han_25d_town isometric building with true 2:1 diamond collision + contact shadow + Y-Sort!
func add_iso_building(building_id: String, ysort_pivot: Vector2, scale_v: float, diamond_poly: PackedVector2Array, visual_offset: Vector2 = Vector2.ZERO) -> Sprite2D:
	var manifest := DirectionalSprite2D.load_manifest()
	var bmeta: Dictionary = manifest.get("buildings", {}).get(building_id, {})
	var path := String(bmeta.get("path", ""))
	if path == "" or not ResourceLoader.exists(path):
		push_error("Missing @han_25d_town building asset: " + building_id)
		return null

	var sp := Sprite2D.new()
	sp.texture = load(path)
	sp.centered = false
	sp.position = ysort_pivot
	sp.scale = Vector2(scale_v, scale_v)
	var ax := float(bmeta.get("anchor_x", 260))
	var ay := float(bmeta.get("anchor_y", 490))
	sp.offset = Vector2(-ax, -ay) + visual_offset
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ysort_world.add_child(sp)

	if diamond_poly.size() >= 3:
		obstacle_polygons.append(diamond_poly)
		_add_soft_contact_shadow(sp, diamond_poly)
	return sp

# Place a real sliced @han_25d_town modular prop with anchor, Y-Sort, optional 2:1 diamond collision & contact shadow
func add_iso_prop(prop_id: String, ysort_pivot: Vector2, scale_v: float = 0.72, diamond_poly: PackedVector2Array = PackedVector2Array(), parent: Node = null, visual_offset: Vector2 = Vector2.ZERO) -> Sprite2D:
	var manifest := DirectionalSprite2D.load_manifest()
	var pmeta: Dictionary = manifest.get("props", {}).get(prop_id, {})
	var path := String(pmeta.get("path", ""))
	if path == "" or not ResourceLoader.exists(path):
		push_error("Missing @han_25d_town prop asset: " + prop_id)
		return null

	var sp := Sprite2D.new()
	sp.texture = load(path)
	sp.centered = false
	sp.position = ysort_pivot
	sp.scale = Vector2(scale_v, scale_v)
	var ax := float(pmeta.get("anchor_x", 100))
	var ay := float(pmeta.get("anchor_y", 200))
	sp.offset = Vector2(-ax, -ay) + visual_offset
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	(parent if parent != null else ysort_world).add_child(sp)

	if diamond_poly.size() >= 3:
		obstacle_polygons.append(diamond_poly)
		_add_soft_contact_shadow(sp, diamond_poly)
	return sp

# Visual contact only: keep collision geometry independent of the painted shadow.
static var _contact_shadow_texture: GradientTexture2D

func _add_soft_contact_shadow(sp: Sprite2D, footprint: PackedVector2Array) -> Sprite2D:
	if _contact_shadow_texture == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.42, 0.82, 1.0])
		g.colors = PackedColorArray([Color(0.11,0.09,0.06,0.32),Color(0.11,0.09,0.06,0.22),Color(0.11,0.09,0.06,0.05),Color(0.11,0.09,0.06,0.0)])
		_contact_shadow_texture = GradientTexture2D.new()
		_contact_shadow_texture.gradient = g
		_contact_shadow_texture.width = 128
		_contact_shadow_texture.height = 128
		_contact_shadow_texture.fill = GradientTexture2D.FILL_RADIAL
		_contact_shadow_texture.fill_from = Vector2(0.5,0.5)
		_contact_shadow_texture.fill_to = Vector2(1.0,0.5)
	var bounds := Rect2(footprint[0],Vector2.ZERO)
	for pt in footprint: bounds = bounds.expand(pt)
	var size := sp.texture.get_size()*sp.scale
	var width := minf(bounds.size.x, size.x*0.94)
	var height := minf(bounds.size.y, width*0.44)
	var sh := Sprite2D.new()
	sh.texture = _contact_shadow_texture
	sh.scale = Vector2(width,height)/128.0
	sh.position = sp.position + sp.offset*sp.scale + Vector2(size.x*0.5,size.y*0.89) + Vector2(4,5)
	sh.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shadow_layer.add_child(sh)
	return sh

func make_iso_diamond(center: Vector2, half_se: float, half_sw: float) -> PackedVector2Array:
	# True 2:1 isometric axes: SE = (+2, +1) normalized step, SW = (-2, +1)
	var v_se := Vector2(1.0, 0.5) * half_se
	var v_sw := Vector2(-1.0, 0.5) * half_sw
	return PackedVector2Array([
		center - v_se - v_sw, # North corner
		center + v_se - v_sw, # East corner
		center + v_se + v_sw, # South corner
		center - v_se + v_sw  # West corner
	])

func add_prop(tex_path: String, pos: Vector2, foot_offset_y: float, scale_v: float = 1.0, parent: Node = null, collision_rect: Rect2 = Rect2()) -> Sprite2D:
	var s := Sprite2D.new()
	if ResourceLoader.exists(tex_path):
		s.texture = load(tex_path)
	s.position = pos
	s.scale = Vector2(scale_v, scale_v)
	s.offset = Vector2(0, -foot_offset_y)
	(parent if parent != null else ysort_world).add_child(s)
	if collision_rect.size.x > 0:
		walkable_obstacles.append(collision_rect)
	return s

func add_plaque_label(text: String, pos: Vector2, font_size: int = 16, color: Color = Color(0.98, 0.90, 0.62), parent: Node = null) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = pos - Vector2(120, 14)
	l.size = Vector2(240, 28)
	l.add_theme_font_override("font", UITheme.get_title_font())
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.18, 0.11, 0.06, 0.92))
	l.add_theme_constant_override("outline_size", 3)
	(parent if parent != null else fg_layer).add_child(l)
	return l

func add_npc(id: String, name_str: String, sprite_path: String, pos: Vector2, bubble: String = "", init_dir: String = "SE", scale_v: float = 0.48) -> CharacterActor:
	var npc := CharacterActor.new()
	npc.actor_id = id
	npc.display_name = name_str
	npc.sprite_path = sprite_path
	npc.sprite_scale = scale_v
	npc.initial_dir = init_dir
	npc.position = pos
	ysort_world.add_child(npc)
	npc.set_bubble(bubble)
	interactables.append({
		"id": id,
		"node": npc,
		"pos": pos,
		"radius": 92.0
	})
	return npc

func add_spot_interactable(id: String, pos: Vector2, radius: float = 84.0) -> void:
	interactables.append({
		"id": id,
		"node": null,
		"pos": pos,
		"radius": radius
	})

# The stair painting extends beyond the walkable floor. Both the sign and
# the steps lead to the same walkable landing for clicks and keyboard interaction.
func add_portal(id: String, rect: Rect2, label_text: String) -> void:
	portals.append({"id": id, "rect": rect, "label": label_text})

func _process(delta: float) -> void:
	if camera:
		camera.position_smoothing_enabled = Preferences.options.camera
	if _portal_grace_timer > 0.0:
		_portal_grace_timer = maxf(0.0, _portal_grace_timer - delta)
	if _recent_diag_timer > 0.0:
		_recent_diag_timer = maxf(0.0, _recent_diag_timer - delta)
	if _click_ring_timer > 0.0:
		_click_ring_timer -= delta
		queue_redraw()

	if dialogue.is_open() or hud.is_modal_open():
		player.set_moving(false)
		return

	var input_vec := Vector2.ZERO
	if Input.is_key_pressed(Preferences.keys.up) or Input.is_key_pressed(KEY_UP): input_vec.y -= 1.0
	if Input.is_key_pressed(Preferences.keys.down) or Input.is_key_pressed(KEY_DOWN): input_vec.y += 1.0
	if Input.is_key_pressed(Preferences.keys.left) or Input.is_key_pressed(KEY_LEFT): input_vec.x -= 1.0
	if Input.is_key_pressed(Preferences.keys.right) or Input.is_key_pressed(KEY_RIGHT): input_vec.x += 1.0

	if input_vec.length_squared() > 0.01:
		click_target = Vector2(-1, -1)
		_route.clear()
		pending_interact_id = ""
		_auto_interact = false
		_auto_interact_door = false
		_stall_frames = 0
		var desired_dir := DirectionalSprite2D.vector_to_dir8(input_vec)
		var is_diag := desired_dir.length() == 2
		var use_dir := desired_dir
		if is_diag:
			_recent_diag_dir = desired_dir
			_recent_diag_timer = 0.095
			_cardinal_hold_timer = 0.0
		elif _recent_diag_timer > 0.0 and _recent_diag_dir != "" and _recent_diag_dir.contains(desired_dir):
			# Brief 65ms grace when lifting 1 key of a 2-key diagonal so stop-turn stays rock-solid!
			_cardinal_hold_timer += delta
			if _cardinal_hold_timer < 0.065:
				use_dir = _recent_diag_dir
			else:
				_recent_diag_dir = ""
				_recent_diag_timer = 0.0
		else:
			_cardinal_hold_timer = 0.0
		_move_player(input_vec.normalized() * move_speed * delta, use_dir)
	elif click_target.x >= 0:
		if not _route.is_empty() and player.position.distance_to(click_target) <= arrival_tolerance and _corridor_clear(player.position, _route[0]):
			_next_corner()
		var arrived_door := false
		if _auto_interact and _auto_interact_door and _route.is_empty() and not pending_interact_id.is_empty():
			for p in portals:
				if p.id == pending_interact_id and (Rect2(p.rect).has_point(player.position) or (p.has("landing") and player.position.distance_to(Vector2(p.landing)) <= 22.0)):
					arrived_door = true
					break
		var diff := click_target - player.position
		# A near corner with no clear line to the next leg must be reached
		# exactly. Cutting it early wedges the player against the anvil.
		var tolerance := arrival_tolerance if _route.is_empty() else 0.01
		if arrived_door or diff.length() <= tolerance:
			if not _route.is_empty():
				_next_corner()
			else:
				var should_trigger := _auto_interact and not pending_interact_id.is_empty()
				var target_id := pending_interact_id
				var target_is_door := _auto_interact_door
				_clear_navigation()
				if should_trigger:
					_complete_auto_interact(target_id, target_is_door)
		else:
			var before_pos := player.position
			_move_player(diff.limit_length(move_speed * delta))
			if before_pos.distance_to(player.position) <= 0.25:
				_stall_frames += 1
				if _stall_frames >= 8:
					var should_try := _auto_interact and not pending_interact_id.is_empty()
					var target_id := pending_interact_id
					var target_is_door := _auto_interact_door
					_clear_navigation()
					if should_try:
						_complete_auto_interact(target_id, target_is_door)
			else:
				_stall_frames = 0
	else:
		_cardinal_hold_timer = 0.0
		_stall_frames = 0
		player.set_moving(false)

	# Both arrival and stalled-route completion can detach this scene.
	# The router now owns the destination position and facing.
	if not is_inside_tree():
		return
	GameState.player_pos = player.position
	if player.visual:
		GameState.player_dir = player.visual.logical_dir


func _move_player(step: Vector2, forced_dir: String = "") -> void:
	if forced_dir != "":
		player.set_facing_dir(forced_dir)
	else:
		player.set_facing_vec(step)
	var prev_pos := player.position
	var full_next := Vector2(
		clampf(player.position.x + step.x, map_bounds.position.x, map_bounds.position.x + map_bounds.size.x),
		clampf(player.position.y + step.y, map_bounds.position.y, map_bounds.position.y + map_bounds.size.y)
	)
	if not _is_blocked(full_next):
		player.position = full_next
	else:
		var next_x := Vector2(full_next.x, player.position.y)
		if not _is_blocked(next_x):
			player.position.x = next_x.x
		var next_y := Vector2(player.position.x, full_next.y)
		if not _is_blocked(next_y):
			player.position.y = next_y.y
	# Prevent moonwalking in place when fully blocked by a building/obstacle wall!
	var moved_dist := prev_pos.distance_to(player.position)
	player.set_moving(moved_dist > 0.25)
	var surface := "wood" if GameState.current_scene in ["zuiyue_tavern", "zuiyue_guestroom"] else "dirt"
	AudioManager.player_step(moved_dist, move_speed * 0.30, surface)

func _is_blocked(pt: Vector2) -> bool:
	if not walkable_polygons.is_empty():
		var inside_any := false
		for wpoly in walkable_polygons:
			if Geometry2D.is_point_in_polygon(pt, wpoly):
				inside_any = true
				break
		if not inside_any:
			return true
	for r in walkable_obstacles:
		if r.has_point(pt):
			return true
	for poly in obstacle_polygons:
		if Geometry2D.is_point_in_polygon(pt, poly):
			return true
	for foot in _feet:
		if foot.has_point(pt):
			return true
	return false

const HIDDEN_REWARDS := {
	"scroll_table":"collect_star_rubbing_1", "curio_desk":"collect_star_rubbing_2",
	"secret_letter_table":"xuchang_letter_clue", "imperial_ledger_desk":"xuchang_ledger_clue",
	"tide_marker_spot":"collect_book_river_tides", "oil_crate_spot":"collect_fake_oil_seal"
}

func _hidden_unclaimed(id: String) -> bool:
	if id == "shrine_scroll":
		return not GameState.collected_spots.has("huaiyin_shrine_scroll")
	return HIDDEN_REWARDS.has(id) and not GameState.claimed_rewards.has(HIDDEN_REWARDS[id])

func _object_hit(it: Dictionary, at: Vector2) -> bool:
	if it.has("silhouette"):
		var sprite: Sprite2D = it.silhouette
		var local := sprite.to_local(to_global(at))
		if not sprite.is_visible_in_tree() or not sprite.is_pixel_opaque(local):
			return false
		if it.id in ["scroll_table","secret_letter_table"]:
			return GamePointer.over_scroll(local - sprite.get_rect().position)
		return true
	if it.id in ["curio_desk","imperial_ledger_desk"]:
		return Geometry2D.is_point_in_polygon(at,PackedVector2Array([
			Vector2(715,367),Vector2(733,352),Vector2(753,359),Vector2(757,369),Vector2(738,379),Vector2(717,372)]))
	return false

func cursor_at(screen: Vector2) -> String:
	if dialogue.is_open() or hud.is_modal_open():
		return "default_hand"
	return _cursor_for(make_canvas_position_local(screen))

func _cursor_for(at: Vector2) -> String:
	var target := _pointer_entity(at)
	if target.is_empty():
		return "forbidden" if _is_blocked(at) or not map_bounds.has_point(at) else "default_hand"
	if target.get("door", false):
		return "door"
	if target.node != null:
		return "grab_hand" if _is_target_reachable(target) else "forbidden"
	if _hidden_unclaimed(target.id):
		if _can_reach_interactable(player.position, target):
			return "pickup"
		return "treasure" if _is_target_reachable(target) else "forbidden"
	return "inspect" if _is_target_reachable(target) else "forbidden"

func _pointer_entity(at: Vector2) -> Dictionary:
	# The name may be displaced by the overlay to avoid a neighbour or a door.
	var name_id := markers_overlay.name_at(get_canvas_transform() * at) if markers_overlay else ""
	var front := {}
	var world_point := to_global(at)
	for it in interactables:
		var actor: CharacterActor = it.node
		if not is_instance_valid(actor) or not actor.is_visible_in_tree():
			continue
		if it.id == name_id:
			return it
		var hit := _object_hit(it, at) if it.has("silhouette") else actor.visual.hit_body(world_point)
		if hit and occlusion != null and occlusion.hides_actor(world_point, actor.position.y):
			hit = false
		if hit and (front.is_empty() or actor.position.y > front.node.position.y or (
				actor.position.y == front.node.position.y and actor.get_index() > front.node.get_index())):
			front = it

	var threshold := {}
	for door in portals:
		if door.has("marker_rect") and Rect2(door.marker_rect).has_point(at):
			return {"door": true, "id": door.id}
		# A painted facade may extend over walkable street. Only the actual
		# threshold or the blocked part of that painting is a door target.
		if Rect2(door.rect).has_point(at) or (door.has("hit") and Rect2(door.hit).has_point(at) and _is_blocked(at)):
			var door_y := float(door.get("landing", Rect2(door.rect).get_center()).y)
			if occlusion != null and occlusion.is_point_occluded_by_solid(world_point, door_y, 40.0, false):
				continue
			threshold = {"door": true, "id": door.id}
	if not front.is_empty():
		return front
	if not threshold.is_empty():
		return threshold

	var closest := INF
	var picked := {}
	var prop := {}
	for it in interactables:
		if it.node != null:
			continue
		var spot_y := Vector2(it.pos).y
		if occlusion != null and occlusion.is_point_occluded_by_solid(world_point, spot_y, 16.0, false):
			continue
		if it.has("silhouette") or it.id == "shrine_scroll" or HIDDEN_REWARDS.has(it.id):
			if _object_hit(it, at):
				if _hidden_unclaimed(it.id):
					return it
				prop = it
			continue
		var aim: Vector2 = it.get("aim", it.pos)
		var d := at.distance_to(aim)
		if d <= float(it.radius) and d < closest:
			closest = d
			picked = it
	return picked if not picked.is_empty() else prop

func _unhandled_input(event: InputEvent) -> void:
	if dialogue.is_open() or hud.is_modal_open():
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		AudioManager.play_sfx("click")
		if click_target.x >= 0 or not _route.is_empty() or _auto_interact or not pending_interact_id.is_empty():
			_clear_navigation()
		else:
			hud.toggle_menu()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var world_pt := make_canvas_position_local(event.position)
		_click_ring_pos = world_pt
		_click_ring_timer = 0.45
		queue_redraw()
		_clear_navigation()
		var picked := _pointer_entity(world_pt)
		if picked.get("door", false):
			_portal_grace_timer = 0.0
			for portal in portals:
				if portal.id != picked.id:
					continue
				if _in_doorway(portal, player.position):
					pending_interact_id = portal.id
					get_viewport().set_input_as_handled()
					_interact_nearest()
					return
				var dest: Vector2 = portal.get("landing", Rect2(portal.rect).get_center())
				var route := _plan_route_to(dest)
				if route.is_empty():
					hud.show_toast("此处过不去，请另寻通道。")
					get_viewport().set_input_as_handled()
					return
				pending_interact_id = portal.id
				_auto_interact = true
				_auto_interact_door = true
				_route = route
				_next_corner()
				get_viewport().set_input_as_handled()
				return
		elif not picked.is_empty():
			if _can_reach_interactable(player.position, picked):
				pending_interact_id = picked.id
				get_viewport().set_input_as_handled()
				_interact_nearest()
				return
			var route := _find_interact_route(picked)
			if route.is_empty():
				hud.show_toast("此处隔障难以到达，请换个方向靠近。")
				get_viewport().set_input_as_handled()
				return
			pending_interact_id = picked.id
			_auto_interact = true
			_auto_interact_door = false
			_route = route
			_next_corner()
			get_viewport().set_input_as_handled()
			return
		var ground_route := _plan_route_to(world_pt)
		if not ground_route.is_empty():
			_route = ground_route
			_next_corner()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == Preferences.keys.interact:
			get_viewport().set_input_as_handled()
			_interact_nearest()

func _complete_auto_interact(target_id: String, is_door: bool) -> void:
	if dialogue.is_open() or hud.is_modal_open():
		return
	if is_door:
		for portal in portals:
			if portal.id == target_id and _portal_grace_timer <= 0.0 and (_in_doorway(portal, player.position, 6.0) or player.position.distance_to(portal.get("landing", Rect2(portal.rect).get_center())) <= 28.0):
				pending_interact_id = target_id
				_interact_nearest()
				return
		return
	for it in interactables:
		if it.id == target_id:
			if _can_reach_interactable(player.position, it):
				pending_interact_id = target_id
				_interact_nearest()
			return

func _in_doorway(portal: Dictionary, pt: Vector2, margin := 0.0) -> bool:
	return Rect2(portal.rect).grow(5.0 + margin).has_point(pt) or (
		portal.has("landing") and pt.distance_to(portal.landing) < 22.0 + margin)

func _nearby_action() -> Dictionary:
	# Never fall back to a different doorway or resident during an approach.
	return _find_action(pending_interact_id)

func _find_action(focus: String) -> Dictionary:
	if _portal_grace_timer <= 0:
		for portal in portals:
			var margin := 6.0 if focus == portal.id else 0.0
			if (focus.is_empty() or focus == portal.id) and _in_doorway(portal, player.position, margin):
				return {"id": portal.id, "hint": portal.label, "door": true, "anchor": portal.get("anchor", Rect2(portal.rect).get_center() - Vector2(0, 25))}
	var best := {}
	var best_dist := interaction_range
	for it in interactables:
		if not focus.is_empty() and focus != it.id:
			continue
		if it.node != null and (not is_instance_valid(it.node) or not it.node.visible):
			continue
		var d := player.position.distance_to(Vector2(it.pos))
		if not _can_reach_interactable(player.position, it):
			continue
		var preferred: bool = it.id == focus
		if d < best_dist or preferred:
			best_dist = d
			var anchor := Vector2(it.pos) - Vector2(0, 28)
			var hint := String(it.get("hint", "调查"))
			if it.node != null:
				hint = it.node.display_name
				anchor = Vector2(it.pos) - Vector2(0, it.node.sprite_scale * 234.0)
				if it.node.name_lbl.visible:
					anchor.y = it.pos.y - (152 if it.node.bubble_lbl.text != "" else 128)
			best = {"id": it.id, "hint": hint, "anchor": anchor}
			if preferred:
				break
	return best

func _interact_nearest() -> void:
	var action := _nearby_action()
	if action.is_empty():
		return
	_clear_navigation()
	if action.get("door", false):
		var portal_id := String(action.id)
		if portal_id.begins_with("enter_"):
			AudioManager.play_sfx("door_open")
		elif portal_id in ["exit_shop", "exit_forge", "exit_armory", "exit_bookshop", "exit_to_town", "exit_to_yard", "exit_to_tavern"]:
			AudioManager.play_sfx("door_close")
		_on_portal_entered(action.id)
	else:
		for candidate in interactables:
			if candidate.id == action.id:
				player.set_facing_vec(Vector2(candidate.pos) - player.position)
				if player.visual:
					GameState.player_dir = player.visual.logical_dir
				if candidate.node != null:
					candidate.node.set_facing_vec(player.position - candidate.node.position)
					GameState.met(action.id)
				break
		_trigger_interact(action.id)

func _draw() -> void:
	if _click_ring_timer > 0.0:
		var alpha := clampf(_click_ring_timer / 0.45, 0.0, 1.0)
		var r := 10.0 + (1.0 - alpha) * 18.0
		draw_arc(_click_ring_pos, r, 0, TAU, 24, Color(0.98, 0.88, 0.46, alpha), 2.5)

func _trigger_interact(_id: String) -> void:
	pass

func _on_portal_entered(_portal_id: String) -> void:
	pass

func _on_dialogue_choice(_choice_id: String) -> void:
	pass

func trigger_mentor_event(hero_id: String) -> bool:
	if dialogue.is_open() or not GameState.has_hero(hero_id):
		return false
	var lines: Array = MentorSystem.build_event_lines(GameState, hero_id)
	if lines.is_empty():
		return false
	AudioManager.play_sfx("click")
	dialogue.start_dialogue(lines)
	return true

func _handle_mentor_choice(cid: String) -> bool:
	var res: Dictionary = MentorSystem.handle_choice(GameState, cid)
	if not bool(res.get("handled", false)):
		return false
	var rtype := String(res.get("result", ""))
	if rtype == "fail":
		hud.show_toast(String(res.get("toast", "")))
	elif rtype == "pass":
		if bool(res.get("newly_unlocked", false)):
			AudioManager.play_sfx("fanfare")
		var dlines: Array = Array(res.get("dialogue", []))
		if not dlines.is_empty():
			dialogue.start_dialogue(dlines)
	return true

func trigger_party_banter() -> bool:
	if dialogue.is_open() or hud.is_modal_open():
		return false
	var b: Dictionary = PartyBanter.pick_next_banter(GameState, GameState.current_scene)
	if b.is_empty():
		hud.show_toast("眼下无话可谈。可在队伍页调整出战人选。")
		return false
	var lines: Array = PartyBanter.build_banter_lines(GameState, b)
	if lines.is_empty():
		return false
	_active_banter_id = String(b.id)
	PartyBanter.mark_banter_seen(GameState, _active_banter_id)
	AudioManager.play_sfx("click")
	dialogue.start_dialogue(lines)
	return true

func _handle_banter_choice(cid: String) -> bool:
	var bid := _active_banter_id
	_active_banter_id = ""
	return PartyBanter.finish_choice(GameState, GameState.current_scene, bid, cid, hud)

func _on_dialogue_finished() -> void:
	pass
