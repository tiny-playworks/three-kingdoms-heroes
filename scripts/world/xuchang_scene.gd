extends ExplorationScene

# Shared base for Xuchang Zhuque Avenue and its interior/courtyard subscenes.
# Mirrors HuaiyinScene's proven near-camera scale, facade fade, grounded shadows,
# M district map, and clean threshold markers while keeping Xuchang's ordered imperial tone.
const XuchangMap := preload("res://scripts/world/xuchang_map.gd")
const STREET_ZOOM := 1.48

var _street := false
var _dye: Shader
var _map: XuchangMap
var _speaker: CharacterActor

func _zoom() -> float:
	return STREET_ZOOM if _street else 2.24

func _scene_soundscape() -> String:
	return "street" if _street else "interior"

func _path_pitch() -> int:
	return 20 if _street else 8

func _spawn_player() -> void:
	super._spawn_player()
	if occlusion != null:
		occlusion.set_outdoors(_street)
	hud.quiet_street = true
	hud.set_toolbar_visible(true)
	player.name_lbl.hide()
	for it in interactables:
		if it.node != null:
			it.node.name_lbl.hide()
			it.node.bubble_lbl.hide()
	camera.zoom = Vector2.ONE * _zoom()
	dialogue.speaker_position = _speaker_position
	_map = XuchangMap.new(self, _street)
	hud.add_child(_map)
	hud.menu_modal.map_button.show()
	hud.menu_modal.map_button.pressed.connect(func():
		hud.close_modals()
		_map.enabled = true
	)
	interaction_range = 114.0 if _street else 72.0
	approach_distance = 68.0 if _street else 46.0
	arrival_tolerance = 3.5
	move_speed = 204.0 if _street else 124.0
	camera.position_smoothing_speed = 9.0
	if not _street:
		player.sprite_scale = 0.34
		player.visual.setup_character(player.actor_id, player.sprite_path, player.sprite_scale)
		player.visual.set_direction(GameState.player_dir)
		camera.limit_left = 290
		camera.limit_right = 990
		camera.limit_top = 140
		camera.limit_bottom = 690
		for it in interactables:
			it.radius = minf(it.radius, 46.0)
			if it.node:
				it.radius = 42.0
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
			var radius := Vector2(30, 15) if _street else Vector2(18, 9)
			_feet.append(Rect2(Vector2(it.pos) - radius, radius * 2.0))
	_prepare_paths()

func _speaker_position(speaker: String) -> Vector2:
	var actor := player
	if speaker != player.display_name and is_instance_valid(_speaker) and _speaker.visible:
		if speaker.is_empty() or speaker.contains(_speaker.display_name) or _speaker.display_name.contains(speaker):
			actor = _speaker
	return get_canvas_transform() * (actor.position - Vector2(0, actor.sprite_scale * 219.0))

func _interact_nearest() -> void:
	_speaker = null
	var id: String = _nearby_action().get("id", "")
	for it in interactables:
		if it.id == id:
			_speaker = it.node
			player.set_facing_vec(Vector2(it.pos) - player.position)
			GameState.player_dir = player.visual.logical_dir
			if _speaker:
				_speaker.set_facing_vec(player.position - _speaker.position)
			break
	super._interact_nearest()

func _mark_threshold(door: Dictionary, words: String, offset: Vector2) -> void:
	var center: Vector2 = door.landing + offset
	door.sign_caption = words
	door.sign_offset = offset
	door.sign_world_pos = center
	door.anchor = center + Vector2(0, 15.0 / _zoom())

func _unhandled_input(event: InputEvent) -> void:
	if dialogue.is_open() or hud.is_modal_open():
		return
	var back: bool = _map != null and _map.enabled and ((event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT) or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE))
	if back or (event is InputEventKey and event.pressed and not event.echo and event.keycode == Preferences.keys.map):
		if _map != null:
			_clear_navigation()
			_map.enabled = not _map.enabled
			get_viewport().set_input_as_handled()
			return
	super._unhandled_input(event)

func _process(delta: float) -> void:
	super._process(delta)

func _shade(at: Vector2, size: Vector2, angle: float) -> void:
	if _contact_shadow_texture == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.42, 0.82, 1.0])
		g.colors = PackedColorArray([Color(0.11, 0.09, 0.06, 0.32), Color(0.11, 0.09, 0.06, 0.22), Color(0.11, 0.09, 0.06, 0.05), Color(0.11, 0.09, 0.06, 0.0)])
		_contact_shadow_texture = GradientTexture2D.new()
		_contact_shadow_texture.gradient = g
		_contact_shadow_texture.width = 128
		_contact_shadow_texture.height = 128
		_contact_shadow_texture.fill = GradientTexture2D.FILL_RADIAL
		_contact_shadow_texture.fill_from = Vector2(0.5, 0.5)
		_contact_shadow_texture.fill_to = Vector2(1.0, 0.5)
	var shade := Sprite2D.new()
	shade.texture = _contact_shadow_texture
	shade.position = at
	shade.scale = size / 128.0
	shade.rotation = angle
	shade.modulate.a = 0.72
	shadow_layer.add_child(shade)

func _foreground(bg: Sprite2D, depth: float, corners: PackedVector2Array) -> Polygon2D:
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
	occlusion.register_pointer_face(face)
	return face

# Spawn a Xuchang resident using an approved static sprite base while keeping
# a strictly independent actor_id and dyed tunic (never borrowing another town's identity).
func _resident_actor(id: String, title: String, skin: String, at: Vector2, dir: String, tint: Color, scale_mult: float = 1.0) -> CharacterActor:
	var path := "res://assets/art_han25d/chars/%s/idle_%s.webp" % [skin, dir]
	var scale_v := (0.45 if _street else 0.32) * scale_mult
	var actor := add_npc(skin, title, path, at, "", dir, scale_v)
	actor.actor_id = id
	var record: Dictionary = interactables.back()
	record.id = id
	record.radius = 58.0 if _street else 42.0
	if tint != Color.WHITE:
		if not _dye:
			_dye = Shader.new()
			_dye.code = """
shader_type canvas_item;
uniform vec4 cloth : source_color;
void fragment() {
	vec3 c = COLOR.rgb;
	float v = dot(c, vec3(0.299, 0.587, 0.114));
	float belt = smoothstep(0.27, 0.35, UV.y) * (1.0 - smoothstep(0.60, 0.71, UV.y));
	float skin = smoothstep(0.04, 0.13, c.r - c.b) * smoothstep(0.44, 0.68, v);
	COLOR.rgb = mix(c, v * cloth.rgb * 1.75, belt * (1.0 - skin) * 0.85);
}
"""
		var dye := ShaderMaterial.new()
		dye.shader = _dye
		dye.set_shader_parameter("cloth", tint)
		actor.visual._sprite.material = dye
	return actor

# Visual-only resident gesture. Authored poses use the work station's real
# direction; restore the actor's conversation-facing direction afterwards.
func _play_resident_action(actor: CharacterActor, action: String, dir: String, foot: Vector2, frame_seconds: Array[float]) -> bool:
	if not is_instance_valid(actor) or actor.visual == null or actor.visual.is_stationary_event_playing():
		return false
	var paths: Array[String] = []
	for i in frame_seconds.size():
		paths.append("res://assets/art_han25d/chars/%s/%s_%d.webp" % [actor.actor_id, action, i])
	var original_dir := actor.visual.logical_dir
	actor.set_facing_dir(dir)
	if not actor.visual.play_stationary_event(paths, dir, foot, frame_seconds):
		actor.set_facing_dir(original_dir)
		return false
	actor.visual.stationary_event_finished.connect(func(completed: bool):
		if completed and is_instance_valid(actor):
			actor.set_facing_dir(original_dir), CONNECT_ONE_SHOT)
	return true
