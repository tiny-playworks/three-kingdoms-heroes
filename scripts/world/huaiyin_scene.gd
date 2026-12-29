extends ExplorationScene

# Shared by the Huaiyin street, shops and residential courtyard.
const BowlRack := preload("res://scripts/world/huaiyin_bowl_rack.gd")
const HUAIYIN_ART := "res://assets/art_han25d/huaiyin_hd/"
# Dedicated street assets are local to this vertical slice.
const LOCAL_IDLE := {
	"potter": "SW", "potter_daughter": "SW", "drug_porter": "SW",
	"rope": "SW", "porter": "NE", "forge_master": "SW",
	"mill": "SW", "heer": "SW", "writer": "SW", "watch_west": "NE", "axle": "SW", "loom": "SW"
}
var _facades: Array[Sprite2D] = []
var _grid := AStarGrid2D.new()
var _route := PackedVector2Array()
var _locals: Dictionary = {}
var _street := false
var _dye: Shader
const DistrictMap := preload("res://scripts/world/huaiyin_map.gd")
var _map: DistrictMap
var _speaker: CharacterActor
var _feet: Array[Rect2] = []
# R57: custom cursors share one hotspot. Use a different shape only for a
# real interactable; NPCs still require E, even when clicked.
const CURSOR_DIR := "res://assets/art_han25d/cursors/"
const CURSOR_HOTSPOT := Vector2(6, 4)
var _cursor_kind := ""
var _cursor_textures := {}

func _set_world_cursor(kind: String) -> void:
	if _cursor_kind == kind:
		return
	_cursor_kind = kind
	if not _cursor_textures.has(kind):
		_cursor_textures[kind] = load(CURSOR_DIR + kind + ".png")
	Input.set_custom_mouse_cursor(_cursor_textures[kind], Input.CURSOR_ARROW, CURSOR_HOTSPOT)

func _exit_tree() -> void:
	Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)

func _pointer_entity(at: Vector2) -> Dictionary:
	var facade := {}
	for door in portals:
		if Rect2(door.rect).has_point(at) or (door.has("sign") and door.sign.visible and door.sign.get_rect().has_point(at)):
			return {"door": true, "id": door.id}
		if door.has("hit") and Rect2(door.hit).has_point(at):
			facade = {"door": true, "id": door.id}
	var closest := INF
	var picked := {}
	for it in interactables:
		if is_instance_valid(it.node) and not it.node.visible:
			continue
		var pos: Vector2 = it.pos
		var aim: Vector2 = it.get("aim", pos if it.node == null else pos - Vector2(0, 35))
		var d := at.distance_to(aim)
		if d <= float(it.radius) and d < closest:
			closest = d
			picked = it
	return picked if not picked.is_empty() else facade

func _hidden_unclaimed(id: String) -> bool:
	if id == "shrine_scroll":
		return not GameState.collected_spots.has("huaiyin_shrine_scroll")
	if id == "curio_desk":
		return not GameState.claimed_rewards.has("collect_star_rubbing_2")
	return false

func _cursor_for(at: Vector2) -> String:
	var entity := _pointer_entity(at)
	if entity.get("door", false):
		return "door"
	if not entity.is_empty():
		if entity.get("node") != null:
			return "default_hand"
		if _hidden_unclaimed(String(entity.id)):
			return "treasure"
		return "inspect"
	return "forbidden" if _is_blocked(at) else "default_hand"

func _update_world_cursor() -> void:
	if dialogue.is_open() or hud.is_modal_open():
		_set_world_cursor("default_hand")
		return
	var hovered := get_viewport().gui_get_hovered_control()
	if hovered != null and hovered.mouse_filter == Control.MOUSE_FILTER_STOP:
		_set_world_cursor("default_hand")
		return
	_set_world_cursor(_cursor_for(get_local_mouse_position()))


func _zoom() -> float:
	return 1.55 if _street else 2.32

func _spawn_player() -> void:
	super._spawn_player()
	hud.quiet_street = true
	hud.set_toolbar_visible(true)
	player.name_lbl.hide()
	for it in interactables:
		if it.node != null:
			it.node.name_lbl.hide()
			it.node.bubble_lbl.hide()
	camera.zoom = Vector2.ONE * _zoom()
	dialogue.speaker_position = _speaker_position
	_map = DistrictMap.new(self, _street)
	hud.add_child(_map)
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
	# Only the Huaiyin sample uses the stronger near-camera contact treatment.
	player.visual.use_grounded_exploration()
	for it in interactables:
		if is_instance_valid(it.node):
			it.node.visual.use_grounded_exploration()
	_refresh_footprints()
	if _is_blocked(player.position):
		player.position = _grid.get_point_position(_nearest_cell(player.position))
	GameState.player_pos = player.position
	camera.reset_smoothing()

func _refresh_footprints() -> void:
	_feet.clear()
	for it in interactables:
		if is_instance_valid(it.node) and it.node.visible:
			var radius := Vector2(32, 16) if _street else Vector2(19, 10)
			_feet.append(Rect2(Vector2(it.pos) - radius, radius * 2))
	_prepare_paths()

func _is_blocked(pt: Vector2) -> bool:
	if super._is_blocked(pt):
		return true
	for foot in _feet:
		if foot.has_point(pt):
			return true
	return false

func _speaker_position(speaker: String) -> Vector2:
	var actor := player
	if speaker != player.display_name and is_instance_valid(_speaker) and _speaker.visible:
		if speaker.is_empty() or speaker.contains(_speaker.display_name) or _speaker.display_name.contains(speaker):
			actor = _speaker
	return get_canvas_transform() * (actor.position - Vector2(0, actor.sprite_scale * 219))

func _nearby_action() -> Dictionary:
	# A click commits to an approach, never to an action. Don't offer a
	# different door or resident along the route. Walking clears the intent.
	if not pending_interact_id.is_empty():
		var chosen := _find_action(pending_interact_id)
		if not chosen.is_empty() or click_target.x >= 0 or _portal_grace_timer > 0.0:
			return chosen
	return super._nearby_action()

func _interact_nearest() -> void:
	_speaker = null
	var id: String = _nearby_action().get("id", "")
	for it in interactables:
		if it.id == id:
			_speaker = it.node
			player.set_facing_vec(Vector2(it.pos) - player.position)
			# A story checkpoint can be written during the dialogue, before
			# movement processing resumes and copies this new facing.
			GameState.player_dir = player.visual.logical_dir
			if _speaker:
				_speaker.set_facing_vec(player.position - _speaker.position)
			break
	super._interact_nearest()

func _mark_threshold(door: Dictionary, words: String, offset: Vector2) -> void:
	var center: Vector2 = door.landing + offset
	var sign := add_plaque_label(words, center, 13 if _street else 10)
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign.size = Vector2(90, 20)
	sign.position = center - sign.size * 0.5
	sign.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	door.sign = sign
	door.anchor = center + Vector2(0, 15.0 / _zoom())

func _street_exit(id: String, bg: Sprite2D) -> void:
	# All three cutaways share the same sill. Join the main floor to the door.
	walkable_polygons.append(PackedVector2Array([Vector2(499,481), Vector2(567,505), Vector2(526,594), Vector2(485,572)]))
	var at := Vector2(508, 574)
	add_portal(id, Rect2(at - Vector2(33, 30), Vector2(66, 60)), "返回镇街")
	var door: Dictionary = portals.back()
	door.landing = at
	door.hit = Rect2(434, 494, 118, 148)
	_mark_threshold(door, "↙ 出口", Vector2(-19, 37))
	# Foreground jamb only, so the lintel never covers a face on the threshold.
	if id != "exit_to_town":
		_foreground(bg, 622, PackedVector2Array([Vector2(532,508),Vector2(543,514),Vector2(543,615),Vector2(532,621)]))
	_light_room(bg)

func _light_room(bg: Sprite2D) -> void:
	# Warm light from the doorway and counter, falling off into the cutaway walls.
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
void fragment() {
	vec2 p = UV * vec2(1280.0, 720.0);
	float edge = smoothstep(0.50, 1.0, length((p-vec2(638.0,414.0))/vec2(296.0,279.0)));
	float sun = 1.0 - smoothstep(0.0, 1.0, length((p-vec2(518.0,549.0))/vec2(138.0,126.0)));
	float lamp = 1.0 - smoothstep(0.0, 1.0, length((p-vec2(719.0,382.0))/vec2(141.0,111.0)));
	COLOR.rgb *= vec3(1.02,0.99,0.94) - edge * vec3(0.34,0.35,0.31) + (sun+lamp)*vec3(0.21,0.14,0.05);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	bg.material = mat
	for node in ysort_world.get_children():
		if node is Polygon2D and node.texture == bg.texture:
			node.material = mat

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
			# Rebuilding after a resident leaves must also free their old cells.
			_grid.set_point_solid(c, _is_blocked(_grid.get_point_position(c)))

	# A sharp corner can cross an edge between two free grid centres. Keep
	# route waypoints outside a half-cell apron. Actual WASD collision and
	# the final short approach to a door still use the exact footprint.
	for poly in obstacle_polygons:
		if poly.size() < 3:
			continue
		for padded in Geometry2D.offset_polygon(poly, pitch * 0.58, Geometry2D.JOIN_ROUND):
			var bounds := Rect2(padded[0],Vector2.ZERO)
			for vertex in padded:
				bounds = bounds.expand(vertex)
			var start := Vector2i(((bounds.position - _grid.offset) / pitch).floor())
			var end := Vector2i(((bounds.end - _grid.offset) / pitch).ceil())
			for y in range(start.y, end.y+1):
				for x in range(start.x, end.x+1):
					var cell := Vector2i(x,y)
					if _grid.region.has_point(cell) and Geometry2D.is_point_in_polygon(_grid.get_point_position(cell), padded):
						_grid.set_point_solid(cell)
	for foot in _feet:
		var center := Vector2i(((foot.get_center()-_grid.offset)/pitch).round())
		for x in range(center.x-4,center.x+5):
			for y in range(center.y-4,center.y+5):
				var cell := Vector2i(x,y)
				if _grid.region.has_point(cell) and foot.grow(3).has_point(_grid.get_point_position(cell)):
					_grid.set_point_solid(cell)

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

func _safe_approach(pt: Vector2) -> bool:
	if not map_bounds.has_point(pt) or _is_blocked(pt):
		return false
	for door in portals:
		if _in_doorway(door, pt, arrival_tolerance):
			return false
	return true

func _approach_point(it: Dictionary) -> Vector2:
	var center: Vector2 = it.pos
	var preferred := super._approach_point(it)
	if it.has("approach") and _safe_approach(preferred):
		return preferred
	if player.position.distance_to(center) < interaction_range and _safe_approach(player.position):
		return player.position
	if _safe_approach(preferred):
		return preferred
	# Try other sides of a person or prop when a sill, wall or another
	# resident occupies the near side. Keep the entire arrival disk in E range.
	var best := preferred
	var cost := INF
	for radius in [approach_distance, interaction_range - arrival_tolerance - 1.0]:
		for i in 16:
			var pt := center + Vector2.from_angle(TAU * i / 16.0) * float(radius)
			if not _safe_approach(pt):
				continue
			var d := pt.distance_squared_to(preferred)
			if d < cost:
				cost = d
				best = pt
	return best

func _unhandled_input(event: InputEvent) -> void:
	if dialogue.is_open() or hud.is_modal_open():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		_map.enabled = not _map.enabled
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var entity := _pointer_entity(make_canvas_position_local(event.position))
		# Only a genuine undiscovered secret may be opened by a nearby click.
		# Clicking from afar approaches it, and never triggers dialogue on arrival.
		if not entity.is_empty() and not entity.get("door", false) and _hidden_unclaimed(String(entity.id)):
			if player.position.distance_to(Vector2(entity.pos)) < interaction_range:
				_route.clear()
				pending_interact_id = String(entity.id)
				_interact_nearest()
				get_viewport().set_input_as_handled()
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
		pending_interact_id = ""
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
		elif not _route.is_empty() and player.position.distance_to(click_target) <= arrival_tolerance and _clear_line(player.position, _route[0]):
			_next_corner()
	super._process(delta)
	_update_world_cursor()
	if _hidden_unclaimed(String(_nearby_action().get("id", ""))):
		hud.show_interaction("", Vector2.ZERO)
	var exploring := not dialogue.is_open() and not hud.is_modal_open()
	for door in portals:
		if door.has("sign"):
			var nearby := _portal_grace_timer <= 0 and _in_doorway(door, player.position)
			door.sign.visible = exploring and not nearby

	if is_inside_tree() and not _facades.is_empty():
		_fade_foreground(delta)

func _fade_foreground(delta: float) -> void:
	# Keep the near street legible behind the opposite eaves. Only the
	# foreground painted area is involved, never its transparent padding.
	var targets: Array[Vector2] = [player.position]
	for it in interactables:
		if it.node != null and player.position.distance_squared_to(it.pos) < interaction_range * interaction_range:
			targets.append(it.pos)
	for facade in _facades:
		if not facade:
			continue
		var fade := false
		for feet in targets:
			if feet.y >= facade.position.y:
				continue
			var chest := facade.to_local(feet - Vector2(0, 52 if _street else 35))
			if facade.get_rect().has_point(chest) and facade.is_pixel_opaque(chest):
				fade = true
				break
		facade.modulate.a = move_toward(facade.modulate.a, 0.36 if fade else 1.0, delta * 4.0)

# Broad, soft shade on the ground only. The occluding objects keep their
# own sort pivots, contact shadows and collision footprints.
func _shade(at: Vector2, size: Vector2, angle: float) -> void:
	var shade := Sprite2D.new()
	shade.texture = _contact_shadow_texture
	shade.position = at
	shade.scale = size / 128.0
	shade.rotation = angle
	shade.modulate.a = 0.74
	shadow_layer.add_child(shade)

# Standalone furniture with a real foot anchor and independent footprint.
func _local_prop(asset: String, at: Vector2, factor: float, foot: Vector2, footprint: PackedVector2Array) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture = load(HUAIYIN_ART + asset + ".webp") as Texture2D
	sp.centered = false
	sp.position = at
	sp.scale = Vector2.ONE * factor
	sp.offset = -foot
	ysort_world.add_child(sp)
	_facades.append(sp)
	if footprint.size() >= 3:
		obstacle_polygons.append(footprint)
		_add_soft_contact_shadow(sp, footprint)
	return sp

func _ground_detail(asset: String, at: Vector2, factor: float, opacity: float = 0.78) -> void:
	var sp := Sprite2D.new()
	sp.texture = load(HUAIYIN_ART + asset + ".webp") as Texture2D
	sp.position = at
	sp.scale = Vector2.ONE * factor
	sp.modulate.a = opacity
	ground_layer.add_child(sp)

func _bowl_rack(at: Vector2, factor: float) -> BowlRack:
	_shade(at + Vector2(5, 1), Vector2(171, 51) * factor, atan(0.5))
	var rack := BowlRack.new()
	rack.position = at
	rack.scale = Vector2.ONE * factor
	ysort_world.add_child(rack)
	obstacle_polygons.append(make_iso_diamond(at, 51 * factor, 19 * factor))
	return rack

func _resident(id: String, title: String, skin: String, at: Vector2, dir: String, tint: Color, question: String, reply: String, after := "") -> void:
	var record := _worker(id, title, skin, at, dir, tint)
	_locals[id] = {"record": record, "question": question, "reply": reply, "after": after}

# Art IDs select available poses only. Identity and interaction use the resident ID.
func _worker(id: String, title: String, skin: String, at: Vector2, dir: String, tint: Color) -> Dictionary:
	var path := "res://assets/art_han25d/chars/%s/idle_%s.webp" % [skin, dir]
	var build := float({"hedong_spearman": 1.08, "sandbar_oarsman": 1.05, "refugee_woman": 0.91, "courier_ashun": 0.92}.get(skin, 1.0))
	var scale_v := (0.45 if _street else 0.31) * build
	var dedicated := LOCAL_IDLE.has(id)
	if dedicated:
		# Only use the real directions in the asset manifest; no fake SE or mirroring.
		skin = "huaiyin_axle_labor" if id == "axle" and _street else "huaiyin_" + id
		dir = LOCAL_IDLE[id]
		var frames: Dictionary = DirectionalSprite2D.load_manifest().characters[skin].idle
		path = frames[dir].path
		scale_v = 0.45 if _street else 0.31
	var actor := add_npc(skin, title, path, at, "", dir, scale_v)
	actor.actor_id = id
	var record: Dictionary = interactables.back()
	record.id = id
	record.radius = 56.0
	if dedicated:
		return record  # Already has its own colors; do not tint the new costume.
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
	return record

func _talk_neighbor(id: String, follow_up: String = "") -> bool:
	if not _locals.has(id):
		return false
	var local: Dictionary = _locals[id]
	var actor: CharacterActor = local.record.node
	var answer: String = local.after if GameState.quest_stage >= 3 and local.after != "" else local.reply
	var lines := [DialogueBox.player_line(local.question), {"speaker": actor.display_name, "text": answer}]
	if not follow_up.is_empty():
		lines.append({"speaker": actor.display_name, "text": follow_up})
	dialogue.start_dialogue(lines)
	return true

# Chen found one ledger in the medicine shipment. Either witness may hand it
# over. Respect both the old discovery flag and inventories imported without it.
func _ledger_available() -> bool:
	return GameState.quest_stage < 3 and not GameState.collected_spots.has("chen_salt_ledger") and not GameState.has_item("salt_ledger")

func _give_ledger(witness: String, reply: String) -> void:
	if not _ledger_available():
		return
	GameState.collected_spots["chen_salt_ledger"] = true
	GameState.add_item("salt_ledger", 1)
	GameState.save_story_checkpoint()
	dialogue.start_dialogue([DialogueBox.player_line("黑风寨的私盐，跟你们这车药有什么关系？"),
		{"speaker": witness, "text": reply}])
	hud.show_toast("收下盐铁密账，古渡可用来离间弓手。")
