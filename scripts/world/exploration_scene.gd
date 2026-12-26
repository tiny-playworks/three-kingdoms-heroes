class_name ExplorationScene
extends Node2D

var map_bounds: Rect2 = Rect2(60, 260, 1480, 660)
var walkable_obstacles: Array[Rect2] = []
var interactables: Array[Dictionary] = []
var portals: Array[Dictionary] = []

var ground_layer: Node2D
var ysort_world: Node2D
var fg_layer: Node2D
var player: CharacterActor
var camera: Camera2D
var hud: HudOverlay
var dialogue: DialogueBox

var move_speed: float = 250.0
var click_target: Vector2 = Vector2(-1, -1)
var pending_interact_id: String = ""
var _click_ring_timer: float = 0.0
var _click_ring_pos: Vector2 = Vector2.ZERO

func _ready() -> void:
	ground_layer = Node2D.new()
	ground_layer.name = "GroundLayer"
	add_child(ground_layer)

	ysort_world = Node2D.new()
	ysort_world.name = "YSortWorld"
	ysort_world.y_sort_enabled = true
	add_child(ysort_world)

	fg_layer = Node2D.new()
	fg_layer.name = "ForegroundOverlay"
	fg_layer.z_index = 15
	add_child(fg_layer)

	hud = HudOverlay.new()
	add_child(hud)

	dialogue = DialogueBox.new()
	add_child(dialogue)
	dialogue.choice_selected.connect(_on_dialogue_choice)
	dialogue.dialogue_finished.connect(_on_dialogue_finished)

	_build_scene()
	_spawn_player()
	AudioManager.play_bgm("town_bgm")

func _build_scene() -> void:
	pass

func _get_default_spawn() -> Vector2:
	return Vector2(640, 520)

func _spawn_player() -> void:
	player = CharacterActor.new()
	player.actor_id = "player"
	player.display_name = "林青云"
	player.sprite_path = "res://assets/art/chars/lin_qingyun.svg"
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
	camera.limit_right = int(map_bounds.position.x + map_bounds.size.x + 60)
	camera.limit_bottom = int(map_bounds.position.y + map_bounds.size.y + 40)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.0
	player.add_child(camera)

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

func add_plaque_label(text: String, pos: Vector2, font_size: int = 18, color: Color = Color(0.98, 0.89, 0.58), parent: Node = null) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = pos - Vector2(120, 14)
	l.size = Vector2(240, 28)
	l.add_theme_font_override("font", UITheme.get_title_font())
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.18, 0.09, 0.04, 0.95))
	l.add_theme_constant_override("outline_size", 3)
	(parent if parent != null else fg_layer).add_child(l)
	return l

func add_npc(id: String, name_str: String, sprite_path: String, pos: Vector2, bubble: String = "") -> CharacterActor:
	var npc := CharacterActor.new()
	npc.actor_id = id
	npc.display_name = name_str
	npc.sprite_path = sprite_path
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

func add_spot_interactable(id: String, pos: Vector2, radius: float = 82.0) -> void:
	interactables.append({
		"id": id,
		"node": null,
		"pos": pos,
		"radius": radius
	})

func add_portal(id: String, rect: Rect2, label_text: String) -> void:
	portals.append({"id": id, "rect": rect, "label": label_text})

func _process(delta: float) -> void:
	if _click_ring_timer > 0.0:
		_click_ring_timer -= delta
		queue_redraw()

	if dialogue.is_open() or hud.is_modal_open():
		player.is_moving = false
		return

	var input_vec := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): input_vec.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): input_vec.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): input_vec.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): input_vec.x += 1.0

	if input_vec.length_squared() > 0.01:
		click_target = Vector2(-1, -1)
		pending_interact_id = ""
		_move_player(input_vec.normalized() * move_speed * delta)
	elif click_target.x >= 0:
		var diff := click_target - player.position
		if diff.length() <= 14.0:
			click_target = Vector2(-1, -1)
			player.is_moving = false
			if pending_interact_id != "":
				var tid := pending_interact_id
				pending_interact_id = ""
				_trigger_interact(tid)
		else:
			_move_player(diff.normalized() * move_speed * delta)
	else:
		player.is_moving = false

	GameState.player_pos = player.position

	# Check portals
	for p in portals:
		var r: Rect2 = p["rect"]
		if r.has_point(player.position):
			click_target = Vector2(-1, -1)
			_on_portal_entered(String(p["id"]))
			break

func _move_player(step: Vector2) -> void:
	player.is_moving = true
	player.set_facing(step.x)
	var next_x := Vector2(clampf(player.position.x + step.x, map_bounds.position.x, map_bounds.position.x + map_bounds.size.x), player.position.y)
	if not _is_blocked(next_x):
		player.position.x = next_x.x
	var next_y := Vector2(player.position.x, clampf(player.position.y + step.y, map_bounds.position.y, map_bounds.position.y + map_bounds.size.y))
	if not _is_blocked(next_y):
		player.position.y = next_y.y

func _is_blocked(pt: Vector2) -> bool:
	for r in walkable_obstacles:
		if r.has_point(pt):
			return true
	return false

func _unhandled_input(event: InputEvent) -> void:
	if dialogue.is_open() or hud.is_modal_open():
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var world_pt := get_global_mouse_position()
		_click_ring_pos = world_pt
		_click_ring_timer = 0.45
		queue_redraw()
		# Check if clicking near an interactable
		for it in interactables:
			var p: Vector2 = it["pos"]
			if it["node"] != null and is_instance_valid(it["node"]) and not it["node"].visible:
				continue
			if world_pt.distance_to(p - Vector2(0, 35)) <= float(it["radius"]):
				if player.position.distance_to(p) <= float(it["radius"]) + 36.0:
					_trigger_interact(String(it["id"]))
				else:
					pending_interact_id = String(it["id"])
					click_target = p + (player.position - p).normalized() * 58.0
				return
		pending_interact_id = ""
		click_target = world_pt
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_E or event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			_interact_nearest()

func _interact_nearest() -> void:
	var best_id := ""
	var best_dist := 135.0
	for it in interactables:
		if it["node"] != null and is_instance_valid(it["node"]) and not it["node"].visible:
			continue
		var d := player.position.distance_to(Vector2(it["pos"]))
		if d < best_dist:
			best_dist = d
			best_id = String(it["id"])
	if best_id != "":
		_trigger_interact(best_id)

func _draw() -> void:
	if _click_ring_timer > 0.0:
		var alpha := clampf(_click_ring_timer / 0.45, 0.0, 1.0)
		var r := 10.0 + (1.0 - alpha) * 20.0
		draw_arc(_click_ring_pos, r, 0, TAU, 24, Color(0.98, 0.86, 0.42, alpha), 2.5)

func _trigger_interact(_id: String) -> void:
	pass

func _on_portal_entered(_portal_id: String) -> void:
	pass

func _on_dialogue_choice(_choice_id: String) -> void:
	pass

func _on_dialogue_finished() -> void:
	pass
