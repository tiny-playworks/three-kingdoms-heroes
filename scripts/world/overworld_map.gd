extends Node2D

# Unified World Map (AGENTS.md 01:52 & WORLD_MAP_ART_BRIEF.md)
# - Real walkable Eastern Han world (10880 x 6120 unified coordinate system, 4x terrain canvas)
# - ZERO permanent yellow inter-city lines, ZERO node-routing UI, ZERO visible encounter boxes!
# - Real B3 oblique exterior facades (Cloud Valley, Huaiyin Town, Gudu Ford) ~5x larger than hero,
#   with solid footprint collision, Y-Sort, and actual gate/dock entrance anchors!
# - Real entrance-to-entrance walking rhythm (~38.8 logical steps Cloud Valley <-> Huaiyin Town,
#   ~25 logical steps Huaiyin Town <-> Gudu Ford) + terrain speed nuance + invisible random encounters!
# - M / Esc toggles zoomed-out 13-Province / 18-City Overview on the EXACT SAME coordinates (no permanent minimap!).

var player: CharacterActor
var camera: Camera2D
var hud: HudOverlay
var dialogue: DialogueBox
var encounter_sys: EncounterSystem

var move_speed: float = WorldRegistry.DEFAULT_WALK_SPEED
var _walk_path := PackedVector2Array()
var pending_node_id: String = ""
var overview_mode: bool = false
var logical_steps_walked: float = 0.0
var _click_ring_timer: float = 0.0
var _click_ring_pos: Vector2 = Vector2.ZERO
var _pending_encounter: Dictionary = {}

var _overview_bg: Sprite2D
var _local_hd_bg: Sprite2D
var _trail_layer: Node2D
var _ysort_world: Node2D
var _local_labels: Node2D
var _overview_markers: Node2D
var _overview_player_pin: Node2D
var _toggle_btn: Button
var _terrain_panel: PanelContainer
var _terrain_lbl: Label
var _cam_tween: Tween
var _obstacle_polygons: Array[PackedVector2Array] = []
var _occlusion := ShaderMaterial.new()

func _ready() -> void:
	encounter_sys = EncounterSystem.new()

	_overview_bg = Sprite2D.new()
	_overview_bg.texture = load("res://assets/art_han25d/scenes/han_world_terrain_2720.webp")
	_overview_bg.centered = false
	_overview_bg.scale = Vector2(WorldRegistry.TERRAIN_SCALE, WorldRegistry.TERRAIN_SCALE)
	_overview_bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_overview_bg.visible = false # ONLY shown in M Overview mode — NEVER leaks behind local exploration!
	add_child(_overview_bg)

	# 1:1 Crisp HD Tiled Local Terrain covering Songshan–Runan frontier + full viewport padding (4016x2676)
	# Guaranteed zero seam & zero blurry overview peek even when camera stands at frontier border!
	_local_hd_bg = Sprite2D.new()
	if ResourceLoader.exists("res://assets/art_han25d/scenes/songshan_runan_hd_terrain.webp"):
		_local_hd_bg.texture = load("res://assets/art_han25d/scenes/songshan_runan_hd_terrain.webp")
	_local_hd_bg.centered = false
	_local_hd_bg.position = WorldRegistry.HD_TERRAIN_ORIGIN
	_local_hd_bg.z_index = 1
	_local_hd_bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_local_hd_bg)

	# Subtle natural dirt trails embedded into landscape (NO bright yellow inter-city lines or encounter boxes!)
	_trail_layer = _NaturalTrailDraw.new()
	_trail_layer.z_index = 2
	add_child(_trail_layer)

	_ysort_world = Node2D.new()
	_ysort_world.y_sort_enabled = true
	_ysort_world.z_index = 5
	add_child(_ysort_world)

	_local_labels = Node2D.new()
	_local_labels.z_index = 9
	add_child(_local_labels)

	_overview_markers = Node2D.new()
	_overview_markers.z_index = 12
	_overview_markers.visible = false
	add_child(_overview_markers)

	_occlusion.shader = preload("res://scripts/world/world_occlusion.gdshader")
	_build_world_exteriors_and_overview()

	player = CharacterActor.new()
	player.actor_id = GameState.PROTAGONIST_ID
	player.display_name = GameState.get_protagonist_name()
	player.sprite_path = "res://assets/art/chars/lin_qingyun.svg"
	player.sprite_scale = 0.29
	player.initial_dir = GameState.player_dir
	var sp := SceneRouter.pending_spawn
	if sp.x < 0 or not WorldRegistry.ACTIVE_FRONTIER_RECT.grow(180.0).has_point(sp):
		sp = GameState.overworld_pos
	if not WorldRegistry.ACTIVE_FRONTIER_RECT.grow(180.0).has_point(sp):
		sp = Vector2(6855, 3575)
	SceneRouter.pending_spawn = Vector2(-1, -1)
	player.position = _clamp_to_frontier(sp)
	_occlusion.set_shader_parameter("traveller", player.position)
	_ysort_world.add_child(player)
	if player.name_lbl:
		player.name_lbl.add_theme_font_size_override("font_size", 12)
		player.name_lbl.position = Vector2(-56, -78)
		player.name_lbl.size = Vector2(112, 18)

	camera = Camera2D.new()
	camera.enabled = true
	camera.position = player.position
	camera.zoom = Vector2(1.0, 1.0)
	camera.limit_left = int(WorldRegistry.HD_TERRAIN_ORIGIN.x)
	camera.limit_top = int(WorldRegistry.HD_TERRAIN_ORIGIN.y)
	camera.limit_right = int(WorldRegistry.HD_TERRAIN_ORIGIN.x + WorldRegistry.HD_TERRAIN_SIZE.x)
	camera.limit_bottom = int(WorldRegistry.HD_TERRAIN_ORIGIN.y + WorldRegistry.HD_TERRAIN_SIZE.y)
	add_child(camera)

	hud = HudOverlay.new()
	add_child(hud)
	hud.set_scene_title("嵩山至汝南 · 中原山野")
	hud.banter_requested.connect(func():
		if dialogue.is_open() or hud.is_modal_open() or overview_mode:
			return
		var b: Dictionary = PartyBanter.pick_next_banter(GameState, "overworld_map")
		if b.is_empty():
			hud.show_toast("目前独自游历，结交名将同行后可随时开启【同行闲谈】。")
			return
		PartyBanter.mark_banter_seen(GameState, String(b.get("id", "")))
		var lines: Array = PartyBanter.build_banter_lines(GameState, b)
		if not lines.is_empty():
			AudioManager.play_sfx("click")
			dialogue.start_dialogue(lines)
	)
	hud.mentor_requested.connect(func(hid: String):
		if dialogue.is_open() or overview_mode or not GameState.has_hero(hid):
			return
		var lines: Array = MentorSystem.build_event_lines(GameState, hid)
		if not lines.is_empty():
			AudioManager.play_sfx("click")
			dialogue.start_dialogue(lines)
	)

	dialogue = DialogueBox.new()
	add_child(dialogue)
	dialogue.dialogue_opened.connect(func():
		hud.set_toolbar_visible(false)
		if _toggle_btn: _toggle_btn.hide()
		if _terrain_panel: _terrain_panel.visible = false
	)
	dialogue.choice_selected.connect(func(cid: String):
		hud.set_toolbar_visible(not overview_mode)
		_toggle_btn.show()
		if _terrain_panel: _terrain_panel.visible = not overview_mode
		var mres: Dictionary = MentorSystem.handle_choice(GameState, cid)
		if bool(mres.get("handled", false)):
			if String(mres.get("result", "")) == "fail":
				hud.show_toast(String(mres.get("toast", "")))
			elif String(mres.get("result", "")) == "pass":
				if bool(mres.get("newly_unlocked", false)):
					AudioManager.play_sfx("fanfare")
				var dlines: Array = Array(mres.get("dialogue", []))
				if not dlines.is_empty():
					dialogue.start_dialogue(dlines)
			return
		_on_dialogue_choice(cid)
	)
	dialogue.dialogue_finished.connect(func():
		hud.set_toolbar_visible(not overview_mode)
		_toggle_btn.show()
		if _terrain_panel: _terrain_panel.visible = not overview_mode
	)

	_build_map_hud_controls()
	hud.modal_state_changed.connect(func(is_open: bool):
		_toggle_btn.visible = not is_open and not dialogue.is_open()
		if _terrain_panel:
			_terrain_panel.visible = not is_open and not dialogue.is_open() and not overview_mode
	)
	if not bool(GameState.world_flags.get("ow_first_guide_seen", false)):
		GameState.world_flags["ow_first_guide_seen"] = true
		hud.show_toast("初入中原大地图：左键/WASD 自由行旅，按 M 开关九州总图；东南近邻「槐荫镇」，四方城池皆可自由探访！")
	AudioManager.play_bgm("town_bgm")

func _clamp_to_frontier(pt: Vector2) -> Vector2:
	var r := WorldRegistry.ACTIVE_FRONTIER_RECT
	return Vector2(clampf(pt.x, r.position.x, r.position.x + r.size.x), clampf(pt.y, r.position.y, r.position.y + r.size.y))

func _make_diamond(center: Vector2, half_x: float, half_y: float) -> PackedVector2Array:
	return PackedVector2Array([
		center + Vector2(0, -half_y),
		center + Vector2(half_x, 0),
		center + Vector2(0, half_y),
		center + Vector2(-half_x, 0)
	])

func _build_world_exteriors_and_overview() -> void:
	var manifest := DirectionalSprite2D.load_manifest()
	var exts: Dictionary = manifest.get("exteriors", {})

	# 1. Real B3 Oblique Exterior Facades (clearly ~5x larger than walking protagonist!) + Solid Collision + Gate Anchor
	for n in WorldRegistry.ACCESSIBLE_NODES:
		var nid := String(n["id"])
		var pos: Vector2 = n["pos"]
		var gate_pos: Vector2 = n["gate_pos"]
		var ext_id := String(n.get("exterior_id", ""))
		var sc := float(n.get("exterior_scale", 0.68))

		if ext_id != "" and exts.has(ext_id):
			var em: Dictionary = exts[ext_id]
			var p := String(em.get("path", ""))
			if ResourceLoader.exists(p):
				var sp := Sprite2D.new()
				sp.texture = load(p)
				sp.centered = false
				sp.position = pos + Vector2(0, 56) # Grounded Y-Sort pivot near southern wall/gate line
				sp.scale = Vector2(sc, sc)
				sp.offset = Vector2(-float(em.get("anchor_x", 220)), -float(em.get("anchor_y", 440)))
				if bool(em.get("align_to_gate", false)):
					sp.offset = -Vector2(float(em["gate_x"]), float(em["gate_y"])) + (gate_pos - sp.position) / sc
				sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
				sp.material = _occlusion
				if n.has("exterior_tint"):
					sp.modulate = Color(n["exterior_tint"])
				_ysort_world.add_child(sp)
				if not bool(em.get("align_to_gate", false)) and (nid == "xuchang_main_street" or nid == "nanyang_main_street" or nid == "chaisang_main_street"):
					# Modular prefectural/harbor gate lanterns flanking major city entrances (candidate until dedicated exteriors arrive)
					for lx_off in [-68.0, 68.0]:
						var lan := Sprite2D.new()
						lan.texture = load("res://assets/art_han25d/props/stone_lantern.webp")
						lan.position = gate_pos + Vector2(lx_off, -6.0)
						lan.scale = Vector2(0.36, 0.36)
						lan.offset = Vector2(0, -110)
						_ysort_world.add_child(lan)
				var ch: Vector2 = n.get("collision_half", Vector2(100, 80))
				# Solid footprint behind the gate so player walks around outer walls and approaches the real gate!
				_obstacle_polygons.append(_make_diamond(pos + Vector2(12, -38), ch.x, ch.y))
		elif nid == "runan_star_stele":
			# Wild forest mossy stone stele landmark using real B1 props
			var stele_h := Node2D.new()
			stele_h.position = pos
			_ysort_world.add_child(stele_h)
			var st_sp := Sprite2D.new()
			st_sp.texture = load("res://assets/art_han25d/props/scroll_table.webp")
			st_sp.scale = Vector2(0.42, 0.42)
			st_sp.offset = Vector2(0, -85)
			stele_h.add_child(st_sp)
			var lt_sp := Sprite2D.new()
			lt_sp.texture = load("res://assets/art_han25d/props/stone_lantern.webp")
			lt_sp.position = Vector2(54, -8)
			lt_sp.scale = Vector2(0.42, 0.42)
			lt_sp.offset = Vector2(0, -105)
			stele_h.add_child(lt_sp)
			_obstacle_polygons.append(_make_diamond(pos + Vector2(8, -14), 46.0, 28.0))

		# Subtle warm gate-entrance plaque right at the real entrance archway/dock (NOT a floating route node!)
		var glbl := Label.new()
		glbl.text = "%s（%s）" % [String(n["short"]), String(n["tag"])]
		glbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		glbl.position = gate_pos + Vector2(-95, 14)
		glbl.size = Vector2(190, 24)
		glbl.add_theme_font_override("font", UITheme.get_title_font())
		glbl.add_theme_font_size_override("font_size", 14)
		glbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.76))
		glbl.add_theme_color_override("font_outline_color", Color(0.14, 0.09, 0.05, 0.94))
		glbl.add_theme_constant_override("outline_size", 3)
		_local_labels.add_child(glbl)

	# Natural Y-Sorted woodland & ridge trees along the Songshan-Runan landscape for crisp 2.5D depth
	var tree_tex_path := "res://assets/art_han25d/props/ancient_locust_tree.webp"
	if ResourceLoader.exists(tree_tex_path):
		var tree_tex: Texture2D = load(tree_tex_path)
		var scatter_trees := [
			{"pos": Vector2(5670, 2810), "sc": 0.28},
			{"pos": Vector2(6075, 2860), "sc": 0.26},
			{"pos": Vector2(6365, 3860), "sc": 0.30},
			{"pos": Vector2(6610, 4050), "sc": 0.29},
			{"pos": Vector2(6340, 4075), "sc": 0.27},
			{"pos": Vector2(7185, 3440), "sc": 0.26}
		]
		for st in scatter_trees:
			var tsp := Sprite2D.new()
			tsp.texture = tree_tex
			tsp.centered = false
			tsp.position = Vector2(st["pos"])
			var scv := float(st["sc"])
			tsp.scale = Vector2(scv, scv)
			tsp.offset = Vector2(-180.0, -330.0)
			tsp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			tsp.material = _occlusion
			_ysort_world.add_child(tsp)

	# 2. M / Esc Zoomed-Out 13-Province & 18-City Overview Layer (EXACT SAME 10880x6120 coordinates!)
	for prov in WorldRegistry.PROVINCES:
		var pl := Label.new()
		pl.text = String(prov["name"])
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pl.position = Vector2(prov["pos"]) - Vector2(260, 76)
		pl.size = Vector2(520, 152)
		pl.add_theme_font_override("font", UITheme.get_title_font())
		pl.add_theme_font_size_override("font_size", 122)
		pl.add_theme_color_override("font_color", Color(0.32, 0.19, 0.10, 0.76))
		pl.add_theme_color_override("font_outline_color", Color(0.96, 0.91, 0.80, 0.86))
		pl.add_theme_constant_override("outline_size", 18)
		_overview_markers.add_child(pl)

	for pc in WorldRegistry.PLANNED_CITIES:
		var pos: Vector2 = pc["pos"]
		var pin := _MapPin.new()
		pin.position = pos
		pin.pin_color = Color(0.50, 0.52, 0.49)
		pin.is_accessible = false
		pin.radius = 44.0
		_overview_markers.add_child(pin)

		var cl := Label.new()
		cl.text = String(pc["name"])
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cl.position = pos + Vector2(-220, 48)
		cl.size = Vector2(440, 108)
		cl.add_theme_font_override("font", UITheme.get_body_font())
		cl.add_theme_font_size_override("font_size", 82)
		cl.add_theme_color_override("font_color", Color(0.96, 0.94, 0.86))
		cl.add_theme_color_override("font_outline_color", Color(0.15, 0.13, 0.10, 0.95))
		cl.add_theme_constant_override("outline_size", 16)
		_overview_markers.add_child(cl)

	for an in WorldRegistry.ACCESSIBLE_NODES:
		if String(an["id"]) == "runan_star_stele":
			continue
		var pos: Vector2 = an["gate_pos"]
		var pin := _MapPin.new()
		pin.position = pos
		pin.pin_color = Color(an["color"])
		pin.is_accessible = true
		pin.radius = 62.0
		_overview_markers.add_child(pin)

		var al := Label.new()
		al.text = "★" + String(an["short"])
		al.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		al.position = pos + Vector2(-340, -155)
		al.size = Vector2(680, 118)
		al.add_theme_font_override("font", UITheme.get_title_font())
		al.add_theme_font_size_override("font_size", 88)
		al.add_theme_color_override("font_color", Color(1.0, 0.92, 0.46))
		al.add_theme_color_override("font_outline_color", Color(0.20, 0.08, 0.04, 0.96))
		al.add_theme_constant_override("outline_size", 16)
		_overview_markers.add_child(al)

	# Live player position marker visible on M Overview (exact same coordinates!)
	_overview_player_pin = _PlayerOverviewPin.new()
	_overview_markers.add_child(_overview_player_pin)

func _build_map_hud_controls() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 16
	add_child(layer)

	_toggle_btn = Button.new()
	_toggle_btn.text = "九州总图 [M]"
	_toggle_btn.position = Vector2(1098, 94)
	_toggle_btn.focus_mode = Control.FOCUS_NONE
	_toggle_btn.size = Vector2(164, 42)
	_toggle_btn.add_theme_font_size_override("font_size", 16)
	UITheme.style_jade_button(_toggle_btn)
	_toggle_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		set_overview_mode(not overview_mode)
	)
	layer.add_child(_toggle_btn)

	# Compact bottom-left terrain & control strip (auto-hides during dialogue & overview, never overlaps toolbar!)
	_terrain_panel = PanelContainer.new()
	_terrain_panel.position = Vector2(16, 652)
	_terrain_panel.size = Vector2(588, 52)
	_terrain_panel.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.19, 0.14, 0.10, 0.88), Color(0.84, 0.68, 0.38), 2, 6))
	layer.add_child(_terrain_panel)

	_terrain_lbl = Label.new()
	_terrain_lbl.text = "汝南土路官道 · WASD/左键行走 · 走到城门按 E 进入 · [M] 十三州总图"
	_terrain_lbl.add_theme_font_override("font", UITheme.get_body_font())
	_terrain_lbl.add_theme_font_size_override("font_size", 13)
	_terrain_lbl.add_theme_color_override("font_color", Color(0.96, 0.90, 0.76))
	_terrain_panel.add_child(_terrain_lbl)

func set_overview_mode(enable: bool, instant: bool = false) -> void:
	overview_mode = enable
	_terrain_panel.visible = not enable
	hud.set_toolbar_visible(not enable)
	_toggle_btn.text = "返回行走 [M]" if overview_mode else "九州总图 [M]"
	_local_labels.visible = not overview_mode
	if _overview_bg:
		_overview_bg.visible = overview_mode
	if _local_hd_bg:
		_local_hd_bg.visible = not overview_mode
	_ysort_world.visible = not overview_mode
	_overview_markers.visible = overview_mode
	if overview_mode:
		camera.limit_left = 0
		camera.limit_top = 0
		camera.limit_right = int(WorldRegistry.WORLD_SIZE.x)
		camera.limit_bottom = int(WorldRegistry.WORLD_SIZE.y)
	else:
		camera.limit_left = int(WorldRegistry.HD_TERRAIN_ORIGIN.x)
		camera.limit_top = int(WorldRegistry.HD_TERRAIN_ORIGIN.y)
		camera.limit_right = int(WorldRegistry.HD_TERRAIN_ORIGIN.x + WorldRegistry.HD_TERRAIN_SIZE.x)
		camera.limit_bottom = int(WorldRegistry.HD_TERRAIN_ORIGIN.y + WorldRegistry.HD_TERRAIN_SIZE.y)
	if _overview_player_pin and player:
		_overview_player_pin.position = player.position
	hud.set_scene_title("东汉十三州 · 九州地理总图（同坐标系 · M/Esc关闭）" if overview_mode else "嵩山至汝南 · 中原山野")

	var target_zoom := Vector2(0.118, 0.118) if overview_mode else Vector2(1.0, 1.0)
	var target_pos := Vector2(5440.0, 3060.0) if overview_mode else player.position
	if _cam_tween and _cam_tween.is_valid():
		_cam_tween.kill()
	if instant:
		camera.zoom = target_zoom
		camera.position = target_pos
	else:
		_cam_tween = create_tween()
		_cam_tween.set_parallel(true)
		_cam_tween.tween_property(camera, "zoom", target_zoom, 0.32).set_trans(Tween.TRANS_SINE)
		_cam_tween.tween_property(camera, "position", target_pos, 0.32).set_trans(Tween.TRANS_SINE)

func _is_blocked(pt: Vector2) -> bool:
	for poly in _obstacle_polygons:
		if Geometry2D.is_point_in_polygon(pt, poly):
			return true
	return false

func _clear_segment(a: Vector2, b: Vector2) -> bool:
	for poly in _obstacle_polygons:
		for i in poly.size():
			if Geometry2D.segment_intersects_segment(a, b, poly[i - 1], poly[i]) != null:
				return false
	return true

# The exterior footprints are convex diamonds. Only build a visibility
# graph on a blocked click, using corners just outside the actual walls.
func _path_to(dest: Vector2) -> PackedVector2Array:
	var start := player.position
	if _is_blocked(dest):
		return PackedVector2Array()
	if _clear_segment(start, dest):
		return PackedVector2Array([dest])
	var graph := AStar2D.new()
	graph.add_point(0, start)
	graph.add_point(1, dest)
	for poly in _obstacle_polygons:
		var center := (poly[0] + poly[2]) * 0.5
		for corner in poly:
			var point := corner + center.direction_to(corner) * 10.0
			if point != _clamp_to_frontier(point) or _is_blocked(point):
				continue
			var id := graph.get_point_count()
			graph.add_point(id, point)
			for other in id:
				if _clear_segment(point, graph.get_point_position(other)):
					graph.connect_points(id, other)
	return graph.get_point_path(0, 1).slice(1)

func _walk_to(dest: Vector2, location := "") -> void:
	_walk_path = _path_to(_clamp_to_frontier(dest))
	pending_node_id = location if not _walk_path.is_empty() else ""
	if _walk_path.is_empty():
		player.set_moving(false)
		hud.show_toast("此处无法落脚，请点选附近空地。")

func _stop_walk() -> void:
	_walk_path.clear()
	pending_node_id = ""
	player.set_moving(false)

func _process(delta: float) -> void:
	if _click_ring_timer > 0.0:
		_click_ring_timer -= delta
		queue_redraw()

	if dialogue.is_open() or hud.is_modal_open() or overview_mode:
		player.set_moving(false)
		return

	var terrain := WorldRegistry.get_terrain_at(player.position)
	var eff_speed := move_speed * float(terrain.get("speed_mult", 1.0))

	var input_vec := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): input_vec.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): input_vec.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): input_vec.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): input_vec.x += 1.0

	var moved_dist := 0.0
	if input_vec.length_squared() > 0.01:
		if not _walk_path.is_empty():
			_stop_walk()
		moved_dist = _apply_step(input_vec.normalized() * eff_speed * delta)
	elif not _walk_path.is_empty():
		var next := _walk_path[0]
		var step := (next - player.position).limit_length(eff_speed * delta)
		if step.length_squared() < 0.001:
			_walk_path.remove_at(0)
			if _walk_path.is_empty():
				player.set_moving(false)
				if pending_node_id != "":
					trigger_location(pending_node_id)
					return
		else:
			# Follow the tested segment without axis sliding at a corner.
			player.set_facing_vec(step)
			player.position += step
			player.set_moving(true)
			moved_dist = step.length()
	else:
		player.set_moving(false)

	camera.position = camera.position.lerp(player.position, minf(1.0, delta * 9.0))
	GameState.overworld_pos = player.position
	if player.visual:
		GameState.player_dir = player.visual.logical_dir

	if _terrain_lbl:
		var region_id_lbl := String(terrain.get("encounter_region", "cloud_valley_road"))
		var th_lbl := EncounterSystem.assess_threat(GameState, region_id_lbl)
		var warn_prefix := "【强敌预警！】" if bool(th_lbl["is_danger"]) else ""
		var cd_note := " · 避敌冷却 %d步" % GameState.encounter_cooldown if GameState.encounter_cooldown > 0 else ""
		var smoke_cnt := GameState.get_item_count("smoke_bomb")
		var smoke_note := " · 烟雾弹×%d" % smoke_cnt if smoke_cnt > 0 else ""
		_terrain_lbl.text = "%s%s · 步 %d%s%s · [E]进城 · [M]总图" % [
			warn_prefix, String(terrain["label"]), int(round(logical_steps_walked)), cd_note, smoke_note
		]
		_terrain_lbl.add_theme_color_override("font_color", Color(1.0, 0.56, 0.36) if bool(th_lbl["is_danger"]) else Color(0.95, 0.90, 0.78))

	if moved_dist > 0.0:
		_occlusion.set_shader_parameter("traveller", player.position)
		var steps_d := moved_dist / WorldRegistry.LOGICAL_STEP_PX
		logical_steps_walked += steps_d
		TradeSystem.on_world_travel_steps(GameState, steps_d)
		var region_id := String(terrain.get("encounter_region", "cloud_valley_road"))
		var enc := encounter_sys.tick_movement(region_id, moved_dist)
		if bool(enc.get("triggered", false)):
			present_wild_encounter(enc)

func _apply_step(step: Vector2) -> float:
	player.set_facing_vec(step)
	var old_p := player.position
	var nx := _clamp_to_frontier(Vector2(player.position.x + step.x, player.position.y))
	if not _is_blocked(nx):
		player.position.x = nx.x
	var ny := _clamp_to_frontier(Vector2(player.position.x, player.position.y + step.y))
	if not _is_blocked(ny):
		player.position.y = ny.y
	var moved := old_p.distance_to(player.position)
	player.set_moving(moved > 0.25)
	return moved

func present_wild_encounter(enc: Dictionary) -> void:
	_stop_walk()
	_pending_encounter = enc.duplicate(true)

	var region_id := String(enc.get("region_id", "plains_grassland"))
	var enemies: Array = Array(enc.get("enemies", ["blade_bandit"]))
	var threat := EncounterSystem.assess_threat(GameState, region_id)
	var evade_pct := EncounterSystem.compute_evade_chance(GameState, region_id)
	var tier := int(enc.get("danger_tier", 1))

	var enemy_names: Array[String] = []
	for eid in enemies:
		var etpl := DataRegistry.get_enemy_template(String(eid))
		enemy_names.append(String(etpl.get("name", eid)))
	var enemy_str := "、".join(enemy_names)

	var choices: Array = [
		{"id": "enc_fight", "label": "【迎战历练】正面接战（胜后获对应地貌银两/EXP/JP/掉落，战中亦可撤退）", "style": "crimson"}
	]
	if GameState.has_item("smoke_bomb"):
		choices.append({"id": "enc_smoke", "label": "【避敌烟雾弹】消耗 1 枚烟雾弹 100%% 安全脱身（附 28 步安全冷却 · 剩 %d）" % GameState.get_item_count("smoke_bomb"), "style": "jade"})
	choices.append({"id": "enc_evade", "label": "【轻身绕行】凭身法/清心佩避战（成功率 %d%%，成功获 22 步冷却）" % evade_pct, "style": "jade"})
	var can_intimidate := tier <= 2 and (GameState.courage >= 16 or GameState.is_in_battle_squad("xu_chu") or GameState.is_in_battle_squad("guanyu"))
	if can_intimidate:
		choices.append({"id": "enc_intimidate", "label": "【侠威喝退】亮出猛将威名不战慑退低中阶流寇（免费 · 20 步冷却）", "style": "jade"})
	elif tier <= 2 and GameState.gold >= 25:
		choices.append({"id": "enc_bribe", "label": "【留财免战】丢下 25 两买路钱绕行（当前 %d 两 · 20 步冷却）" % GameState.gold})

	var title_str := "强敌预警 · %s" % String(enc.get("region_label", "中原山野")) if bool(threat["is_danger"]) else "暗雷遭遇 · %s" % String(enc.get("region_label", "中原山野"))
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	dialogue.start_dialogue([{
		"speaker": "{player_name}",
		"title": title_str,
		"portrait": p_lin,
		"text": "前方截路现身敌群：【%s】！\n%s" % [enemy_str, String(threat["warn_text"])],
		"choices": choices
	}])

func launch_wild_encounter(enemy_ids: Array = ["blade_bandit", "shield_bandit"], region_id: String = "plains_grassland") -> void:
	_stop_walk()
	var cfg := EncounterSystem.get_region_config(region_id)
	var biome := String(cfg.get("biome", "plains_grassland"))
	var btitle := String(cfg.get("battle_title", "中原山野 · 野外暗雷遭遇战"))
	var bsub := "地貌战棋（胜后结算对应银两/EXP/JP/掉落，允许撤退回原位）"
	if biome == "yangtze_riverbank":
		bsub = "淮江强敌水岸战（含 1 处可引爆火油桶！胜后高额银两/JP/回气丸掉落，允许撤退）"
	EncounterSystem.snapshot_return_point("overworld_map", player.position, GameState.player_dir)
	SceneRouter.start_battle({
		"mode": "wild",
		"biome": biome,
		"region_id": region_id,
		"is_story_battle": false,
		"enemies": enemy_ids.duplicate(),
		"return_scene": "overworld_map",
		"return_pos": player.position,
		"title": btitle,
		"subtitle": bsub
	})

func _unhandled_input(event: InputEvent) -> void:
	if dialogue.is_open() or hud.is_modal_open():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_M:
			AudioManager.play_sfx("click")
			set_overview_mode(not overview_mode)
			get_viewport().set_input_as_handled()
			return
		if overview_mode and event.keycode == KEY_ESCAPE:
			set_overview_mode(false)
			get_viewport().set_input_as_handled()
			return
		if not overview_mode and (event.keycode == KEY_E or event.keycode == KEY_SPACE or event.keycode == KEY_ENTER):
			_interact_nearest_gate()
			return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if overview_mode:
			set_overview_mode(false)
		else:
			AudioManager.play_sfx("click")
			hud.toggle_menu()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var wp := make_canvas_position_local(event.position)
		if overview_mode:
			for pc in WorldRegistry.PLANNED_CITIES:
				if wp.distance_to(Vector2(pc["pos"])) <= 180.0:
					trigger_location(String(pc["id"]))
					return
			for an in WorldRegistry.ACCESSIBLE_NODES:
				if wp.distance_to(Vector2(an["gate_pos"])) <= 180.0:
					set_overview_mode(false)
					return
			return

		_click_ring_pos = wp
		_click_ring_timer = 0.40
		queue_redraw()
		for n in WorldRegistry.ACCESSIBLE_NODES:
			var gp: Vector2 = n["gate_pos"]
			var bp: Vector2 = n["pos"]
			if wp.distance_to(gp) <= 78.0 or wp.distance_to(bp - Vector2(0, 48)) <= 125.0:
				if player.position.distance_to(gp) <= 96.0 and _clear_segment(player.position, gp):
					trigger_location(String(n["id"]))
				else:
					_walk_to(gp, String(n["id"]))
				return
		_walk_to(wp)

func _interact_nearest_gate() -> void:
	var best_id := ""
	var best_d := 118.0
	for n in WorldRegistry.ACCESSIBLE_NODES:
		var d := player.position.distance_to(Vector2(n["gate_pos"]))
		if d < best_d and _clear_segment(player.position, n["gate_pos"]):
			best_d = d
			best_id = String(n["id"])
	if best_id != "":
		trigger_location(best_id)

func trigger_location(node_id: String) -> void:
	_stop_walk()
	AudioManager.play_sfx("click")
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	match node_id:
		"xuchang_main_street":
			SceneRouter.enter_subscene("xuchang_main_street", Vector2(930, 835), "overworld_map", Vector2(6340, 2535), "S", "xuchang_south_gate")
		"nanyang_main_street":
			SceneRouter.enter_subscene("nanyang_main_street", Vector2(930, 835), "overworld_map", Vector2(5600, 3515), "S", "nanyang_south_gate")
		"chaisang_main_street":
			SceneRouter.enter_subscene("chaisang_main_street", Vector2(930, 320), "overworld_map", Vector2(7295, 4585), "SW", "chaisang_north_gate")
		"cloud_valley_observatory":
			SceneRouter.enter_subscene("cloud_valley_observatory", Vector2(1030, 660), "overworld_map", Vector2(5790, 2935), "SE", "cloud_valley_gate")
		"huaiyin_town":
			SceneRouter.enter_subscene("huaiyin_town", Vector2(930, 650), "overworld_map", Vector2(6855, 3575), "SW", "huaiyin_gate")
		"runan_star_stele":
			_inspect_runan_star_stele()
		"gudu_battle":
			if GameState.quest_stage >= 3:
				dialogue.start_dialogue([{
					"speaker": "{player_name}", "title": "南郊古渡口", "portrait": p_lin,
					"text": "古渡枯林的黑风寨主力已被肃清，汝南南道恢复畅通。若想切磋历练赚取 JP，可沿林间水岸继续巡查遭遇游散流寇。"
				}])
			elif not GameState.has_hero("xu_chu"):
				dialogue.start_dialogue([{
					"speaker": "{player_name}", "title": "强敌预警 · 古渡枯林", "portrait": p_lin,
					"text": "前方古渡口盘踞着黑风寨满编贼寇（推荐 2 人小队；槐荫镇醉月酒肆似乎有一位豪壮侠士正待同袍）。要孤身试探，还是先转道槐荫镇？",
					"choices": [
						{"id": "gudu_enter_solo", "label": "【自由冒险】孤身闯入古渡枯林试探（允许撤退）", "style": "crimson"},
						{"id": "gudu_go_huaiyin", "label": "先折返「汝南 · 槐荫镇」打听情势", "style": "jade"},
						{"id": "gudu_cancel", "label": "留在大地图再看看"}
					]
				}])
			else:
				EncounterSystem.snapshot_return_point("overworld_map", player.position, GameState.player_dir)
				SceneRouter.go_to("gudu_battle")
		_:
			for pc in WorldRegistry.PLANNED_CITIES:
				if String(pc["id"]) == node_id:
					dialogue.start_dialogue([{
						"speaker": "九州舆图", "title": "%s（%s）· 规划中" % [String(pc["name"]), String(pc["province"])], "portrait": p_lin,
						"text": String(pc["desc"])
					}])
					return

func _inspect_runan_star_stele() -> void:
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	if GameState.claimed_rewards.has("collect_star_rubbing_3"):
		dialogue.start_dialogue([
			{"speaker": "{player_name}", "title": "汝南残星碑", "portrait": p_lin,
			 "text": "碑上的【星碑拓片·天玑】已拓印妥当。这片荒林常有游散流寇出没，可随时巡林历练赚取技能经验 JP。",
			 "choices": [
				{"id": "wild_skirmish_now", "label": "【荒林巡查】主动搜寻一队游散流寇切磋（赚 EXP/JP）", "style": "crimson"},
				{"id": "wild_cancel", "label": "暂且离开"}
			 ]}
		])
		return
	if GameState.claim_reward_once("collect_star_rubbing_3", {"item": "star_rubbing_3", "wisdom": 2}):
		AudioManager.play_sfx("fanfare")
		dialogue.start_dialogue([{
			"speaker": "{player_name}", "title": "发现残碑 · 星碑拓片", "portrait": p_lin,
			"text": "拨开荒林藤蔓，石碑上赫然刻着「天玑」星图！拓下【星碑拓片·天玑】收入行囊（集齐云谷天枢、槐荫百工药肆天璇、荒林天玑三片即可解锁主角秘技「九曜星落斩」）。"
		}])

func _on_dialogue_choice(choice_id: String) -> void:
	match choice_id:
		"gudu_enter_solo":
			GameState.route_choice = "assault"
			EncounterSystem.snapshot_return_point("overworld_map", player.position, GameState.player_dir)
			SceneRouter.start_battle({
				"mode": "story",
				"is_story_battle": false,
				"return_scene": "overworld_map",
				"return_pos": player.position
			})
		"gudu_go_huaiyin":
			SceneRouter.enter_subscene("huaiyin_town", Vector2(930, 650), "overworld_map", Vector2(6855, 3575), "SW", "huaiyin_gate")
		"wild_skirmish_now":
			launch_wild_encounter(["blade_bandit", "forest_archer"], "mountain_woodland")
		"enc_fight":
			var enc_e: Array = Array(_pending_encounter.get("enemies", ["blade_bandit"]))
			var enc_r: String = String(_pending_encounter.get("region_id", "plains_grassland"))
			_pending_encounter.clear()
			launch_wild_encounter(enc_e, enc_r)
		"enc_smoke":
			if GameState.remove_item("smoke_bomb", 1):
				GameState.encounter_cooldown = maxi(GameState.encounter_cooldown, 28)
				_pending_encounter.clear()
				AudioManager.play_sfx("click")
				hud.show_toast("投掷【避敌烟雾弹】成功脱身！获得 28 步安全通行冷却。")
		"enc_evade":
			var er := String(_pending_encounter.get("region_id", "plains_grassland"))
			var pct := EncounterSystem.compute_evade_chance(GameState, er)
			var roll := randi_range(1, 100)
			if pct >= 100 or roll <= pct:
				GameState.encounter_cooldown = maxi(GameState.encounter_cooldown, 22)
				_pending_encounter.clear()
				hud.show_toast("借轻身步法绕开敌群（成功率 %d%%）！获得 22 步安全冷却。" % pct)
			else:
				hud.show_toast("绕行遭敌识破，被迫迎战（战中仍可撤退）！")
				var fe: Array = Array(_pending_encounter.get("enemies", ["blade_bandit"]))
				_pending_encounter.clear()
				launch_wild_encounter(fe, er)
		"enc_intimidate":
			GameState.encounter_cooldown = maxi(GameState.encounter_cooldown, 20)
			_pending_encounter.clear()
			hud.show_toast("猛将一声断喝震散流寇！获得 20 步安全通行冷却。")
		"enc_bribe":
			if GameState.gold >= 25:
				GameState.gold -= 25
				GameState.encounter_cooldown = maxi(GameState.encounter_cooldown, 20)
				_pending_encounter.clear()
				hud.show_toast("丢下 25 两买路钱绕行脱身，获得 20 步安全冷却。")

func _draw() -> void:
	if _click_ring_timer > 0.0 and not overview_mode:
		var alpha := clampf(_click_ring_timer / 0.40, 0.0, 1.0)
		draw_arc(_click_ring_pos, 10.0 + (1.0 - alpha) * 18.0, 0, TAU, 24, Color(0.98, 0.88, 0.46, alpha), 2.5)


class _NaturalTrailDraw extends Node2D:
	# Landscape terrain already carries hand-painted natural roads — draw ZERO artificial vector lines or encounter boxes!
	func _draw() -> void:
		pass


class _MapPin extends Node2D:
	var pin_color: Color = Color(0.92, 0.68, 0.24)
	var is_accessible: bool = true
	var radius: float = 48.0

	func _draw() -> void:
		if is_accessible:
			draw_circle(Vector2.ZERO, radius + 12.0, Color(0.14, 0.09, 0.05, 0.82))
			draw_circle(Vector2.ZERO, radius, pin_color)
			draw_arc(Vector2.ZERO, radius + 6.0, 0, TAU, 24, Color(1.0, 0.94, 0.72), 8.0)
			draw_circle(Vector2.ZERO, radius * 0.34, Color(1.0, 0.98, 0.90))
		else:
			draw_circle(Vector2.ZERO, radius, Color(0.24, 0.25, 0.24, 0.65))
			draw_arc(Vector2.ZERO, radius, 0, TAU, 20, Color(0.84, 0.85, 0.80, 0.82), 6.0)


class _PlayerOverviewPin extends Node2D:
	func _draw() -> void:
		draw_circle(Vector2.ZERO, 92.0, Color(0.95, 0.22, 0.16, 0.30))
		draw_arc(Vector2.ZERO, 88.0, 0, TAU, 28, Color(1.0, 0.92, 0.46), 14.0)
		draw_circle(Vector2.ZERO, 42.0, Color(0.95, 0.22, 0.16))
		draw_circle(Vector2.ZERO, 16.0, Color(1.0, 0.98, 0.90))
