extends ExplorationScene

# Shared by the three Huaiyin rooms only. Work in the painted floor coordinates.
var _grid := AStarGrid2D.new()
var _route := PackedVector2Array()
var _locals: Dictionary = {}
var _street := false
var _dye: Shader

func _spawn_player() -> void:
	super._spawn_player()
	hud.quiet_street = true
	hud.set_toolbar_visible(true)
	player.name_lbl.hide()
	for it in interactables:
		if it.node != null:
			it.node.name_lbl.hide()
			it.node.bubble_lbl.hide()
	camera.zoom = Vector2.ONE * (1.55 if _street else 2.32)
	interaction_range = 114 if _street else 72
	approach_distance = 68 if _street else 46
	arrival_tolerance = 3.5
	move_speed = 202 if _street else 124
	camera.position_smoothing_speed = 9.0
	if not _street:
		player.sprite_scale = 0.32
		player.visual.setup_character(player.actor_id, player.sprite_path, player.sprite_scale)
		player.visual.set_direction(GameState.player_dir)
		camera.limit_left = 305
		camera.limit_right = 975
		camera.limit_top = 145
		camera.limit_bottom = 682
		for it in interactables:
			it.radius = minf(it.radius, 43)
			if it.node:
				it.radius = 40.0
	_prepare_paths()
	if _is_blocked(player.position):
		player.position = _grid.get_point_position(_nearest_cell(player.position))
	GameState.player_pos = player.position
	camera.reset_smoothing()

# Lift only painted furniture faces in front of feet that actually pass
# behind them. Original room pixels stay in the same coordinates.
# Swap in 2x source pixels only; the original world geometry and anchor stay fixed.
func _use_hd(sp: Sprite2D, asset_id: String) -> void:
	if sp == null or sp.texture == null:
		return
	var path := "res://assets/art_han25d/huaiyin_hd/%s.webp" % asset_id
	if not ResourceLoader.exists(path):
		return
	var hd := load(path) as Texture2D
	if hd == null or hd.get_size() != sp.texture.get_size() * 2.0:
		return
	sp.texture = hd
	sp.scale *= 0.5
	sp.offset *= 2.0

func _foreground(bg: Sprite2D, depth: float, corners: PackedVector2Array) -> void:
	var face := Polygon2D.new()
	face.position.y = depth
	var uv_points := PackedVector2Array()
	for p in corners:
		uv_points.append(p / bg.scale)
	face.uv = uv_points
	var shape := PackedVector2Array()
	for p in corners:
		shape.append(p - face.position)
	face.polygon = shape
	face.texture = bg.texture
	ysort_world.add_child(face)

func _prepare_paths() -> void:
	var pitch := 20 if _street else 8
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
			if _is_blocked(_grid.get_point_position(c)):
				_grid.set_point_solid(c)

func _nearest_cell(pt: Vector2) -> Vector2i:
	var origin := Vector2i(((pt - _grid.offset) / _grid.cell_size).round()).clamp(Vector2i.ZERO, _grid.region.size - Vector2i.ONE)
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
	var n := maxi(1, ceili(a.distance_to(b) / 5.0))
	for i in range(1, n + 1):
		if _is_blocked(a.lerp(b, float(i) / n)):
			return false
	return true

func _unhandled_input(event: InputEvent) -> void:
	if dialogue.is_open() or hud.is_modal_open():
		return
	super._unhandled_input(event)
	if not is_inside_tree() or not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	_route.clear()
	if _clear_line(player.position, click_target):
		return
	var path := _grid.get_point_path(_nearest_cell(player.position), _nearest_cell(click_target))
	if path.is_empty():
		click_target = Vector2(-1, -1)
		return
	if _clear_line(path[-1], click_target):
		path.append(click_target)
	# Straight runs between bends avoid the sawtooth of cell-by-cell movement.
	var start := player.position
	var i := 0
	while i < path.size():
		var end := path.size() - 1
		while end > i and not _clear_line(start, path[end]):
			end -= 1
		start = path[end]
		_route.append(start)
		i = end + 1
	_next_corner()

func _next_corner() -> void:
	click_target = _route[0]
	_route.remove_at(0)

func _process(delta: float) -> void:
	if not dialogue.is_open() and not hud.is_modal_open():
		if click_target.x < 0:
			_route.clear()
		elif not _route.is_empty() and player.position.distance_to(click_target) <= arrival_tolerance:
			_next_corner()
		_tick_neighbors(delta)
	super._process(delta)

func _resident(id: String, title: String, skin: String, at: Vector2, dir: String, tint: Color, question: String, reply: String, after := "", walk := Vector2.ZERO) -> void:
	var path := "res://assets/art_han25d/chars/%s/idle_%s.webp" % [skin, dir]
	var scale_v := (0.45 if _street else 0.31) + (float(_locals.size() % 3) - 1.0) * 0.015
	var actor := add_npc(skin, title, path, at, "", dir, scale_v)
	actor.actor_id = id
	var record: Dictionary = interactables.back()
	record.id = id
	record.radius = 56.0
	# Keep face, headwear and outlines intact. Vary the central tunic fabric.
	if not _dye:
		_dye = Shader.new()
		_dye.code = """
shader_type canvas_item;
uniform vec4 cloth : source_color;
void fragment() {
	vec3 c = COLOR.rgb;
	float v = dot(c, vec3(0.299,0.587,0.114));
	float belt = smoothstep(0.27,0.35,UV.y) * (1.0 - smoothstep(0.60,0.71,UV.y));
	float skin = smoothstep(0.04,0.13,c.r-c.b) * smoothstep(0.44,0.68,v);
	COLOR.rgb = mix(c, v * cloth.rgb * 1.8, belt * (1.0-skin) * 0.88);
}
"""
	var dye := ShaderMaterial.new()
	dye.shader = _dye
	dye.set_shader_parameter("cloth", tint)
	actor.visual._sprite.material = dye
	_locals[id] = {"record": record, "question": question, "reply": reply, "after": after,
		"from": at, "to": at + walk, "wait": 0.6 + _locals.size() * 0.73}

func _tick_neighbors(delta: float) -> void:
	for local in _locals.values():
		if local.from == local.to:
			continue
		var it: Dictionary = local.record
		var actor: CharacterActor = it.node
		if player.position.distance_to(actor.position) < 105 or pending_interact_id == it.id:
			actor.set_moving(false)
			continue
		local.wait -= delta
		if local.wait > 0:
			continue
		var step := actor.position.move_toward(local.to, 40.0 * delta)
		actor.set_facing_vec(step - actor.position)
		if actor.visual.get_walk_frame_count(actor.visual.logical_dir) < 2:
			actor.set_moving(false)
			local.to = local.from
			continue
		if actor.position == local.to or _is_blocked(step):
			var old: Vector2 = local.from
			local.from = actor.position
			local.to = old
			local.wait = 3.5
			actor.set_moving(false)
			continue
		actor.set_facing_vec(step - actor.position)
		actor.set_moving(true)
		actor.position = step
		it.pos = step

func _talk_neighbor(id: String) -> bool:
	if not _locals.has(id):
		return false
	var local: Dictionary = _locals[id]
	var actor: CharacterActor = local.record.node
	actor.set_facing_vec(player.position - actor.position)
	player.set_facing_vec(actor.position - player.position)
	var answer: String = local.after if GameState.quest_stage >= 3 and local.after != "" else local.reply
	dialogue.start_dialogue([DialogueBox.player_line(local.question), {"speaker": actor.display_name, "text": answer}])
	return true
