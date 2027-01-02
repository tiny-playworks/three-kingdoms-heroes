extends Node2D

# World positions and collisions stay in unscaled pixels at both camera scales.
const TRAVEL_ZOOM := 1.08
const ATLAS_ZOOM := 1280.0 / WorldRegistry.WORLD_SIZE.x

var player: CharacterActor
var camera: Camera2D
var hud: HudOverlay
var dialogue: DialogueBox
var encounter_sys: EncounterSystem

var move_speed: float = WorldRegistry.DEFAULT_WALK_SPEED
var _walk_path := PackedVector2Array()
var _gate_target := ""
var _exteriors: Dictionary[String, Sprite2D] = {}
var overview_mode: bool = false
var logical_steps_walked: float = 0.0
var _click_ring_timer: float = 0.0
var _click_ring_pos: Vector2 = Vector2.ZERO
var _pending_encounter: Dictionary = {}
var _active_banter_id := ""

var _overview_bg: Sprite2D
var _local_hd_bg: Sprite2D
var _ysort_world: Node2D
var _countryside_ground_details: Node2D
var _local_labels: Node2D
var _overview_markers: Node2D
var _overview_player_pin: Node2D
var _atlas_gate_names: Dictionary = {}
var _toggle_btn: Button
var _terrain_panel: PanelContainer
var _terrain_lbl: Label
var _stele: Sprite2D
var _cam_tween: Tween
var _obstacle_polygons: Array[PackedVector2Array] = []
var _obstacle_bounds: Array[Rect2] = []
var _poi_obstacle_polygons: Array[PackedVector2Array] = []
var _poi_obstacle_bounds: Array[Rect2] = []
var _poi_sprites: Dictionary = {}
var _peddler_cart: Sprite2D
var _peddler_departed_cart: Sprite2D
var _occlusion := ShaderMaterial.new()

func _ready() -> void:
	encounter_sys = EncounterSystem.new()
	encounter_sys._accum_px = GameState.encounter_partial_px
	encounter_sys._post_cd_steps = GameState.encounter_pressure_steps

	_overview_bg = Sprite2D.new()
	_overview_bg.texture = load("res://assets/art_han25d/scenes/han_world_terrain_2720.webp")
	_overview_bg.centered = false
	_overview_bg.scale = Vector2(WorldRegistry.TERRAIN_SCALE, WorldRegistry.TERRAIN_SCALE)
	_overview_bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	add_child(_overview_bg)

	_local_hd_bg = Sprite2D.new()
	_local_hd_bg.texture = preload("res://assets/art_han25d/scenes/songshan_runan_hd_terrain.webp")
	_local_hd_bg.centered = false
	_local_hd_bg.position = WorldRegistry.HD_TERRAIN_ORIGIN
	_local_hd_bg.z_index = 1
	_local_hd_bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var terrain := ShaderMaterial.new()
	terrain.shader = preload("res://scripts/world/atlas_ground.gdshader")
	terrain.set_shader_parameter("atlas", 0.0)
	_local_hd_bg.material = terrain
	add_child(_local_hd_bg)

	_countryside_ground_details = Node2D.new()
	_countryside_ground_details.z_index = 2
	add_child(_countryside_ground_details)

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
	player.sprite_path = "res://assets/art_han25d/chars/lin_qingyun/idle_SE.webp"
	player.sprite_scale = 0.54
	player.initial_dir = GameState.player_dir
	var sp := SceneRouter.pending_spawn
	if sp.x < 0 or not WorldRegistry.ACTIVE_FRONTIER_RECT.grow(180.0).has_point(sp):
		sp = GameState.overworld_pos
	if not WorldRegistry.ACTIVE_FRONTIER_RECT.grow(180.0).has_point(sp):
		sp = Vector2(6855, 3575)
	SceneRouter.pending_spawn = Vector2(-1, -1)
	player.position = _safe_spawn(_clamp_to_frontier(sp))
	GameState.overworld_pos = player.position
	_update_occlusion()
	_ysort_world.add_child(player)
	# The traveller is alone in the field. Keep their silhouette clear of gate labels.
	player.name_lbl.hide()

	camera = Camera2D.new()
	camera.enabled = true
	camera.position = player.position
	camera.zoom = Vector2.ONE * TRAVEL_ZOOM
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(WorldRegistry.WORLD_SIZE.x)
	camera.limit_bottom = int(WorldRegistry.WORLD_SIZE.y)
	add_child(camera)

	hud = HudOverlay.new()
	add_child(hud)
	hud.set_scene_title("嵩山至汝南 · 中原山野")
	hud.banter_requested.connect(func():
		if dialogue.is_open() or hud.is_modal_open() or overview_mode:
			return
		var b: Dictionary = PartyBanter.pick_next_banter(GameState, "overworld_map")
		if b.is_empty():
			hud.show_toast("眼下无话可谈。可在队伍页调整出战人选。")
			return
		var lines: Array = PartyBanter.build_banter_lines(GameState, b)
		if not lines.is_empty():
			_active_banter_id = String(b.id)
			PartyBanter.mark_banter_seen(GameState, _active_banter_id)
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
		_stop_walk()
		hud.set_toolbar_visible(false)
		if _toggle_btn: _toggle_btn.hide()
		if _terrain_panel: _terrain_panel.visible = false
	)
	dialogue.choice_selected.connect(func(cid: String):
		hud.set_toolbar_visible(not overview_mode)
		_toggle_btn.show()
		if _terrain_panel: _terrain_panel.visible = not overview_mode
		var bid := _active_banter_id
		_active_banter_id = ""
		if PartyBanter.finish_choice(GameState, "overworld_map", bid, cid, hud):
			return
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
		_active_banter_id = ""
		hud.set_toolbar_visible(not overview_mode)
		_toggle_btn.show()
		if _terrain_panel: _terrain_panel.visible = not overview_mode
	)

	_build_map_hud_controls()
	hud.modal_state_changed.connect(func(is_open: bool):
		if is_open:
			_stop_walk()
		_toggle_btn.visible = not is_open and not dialogue.is_open()
		if _terrain_panel:
			_terrain_panel.visible = not is_open and not dialogue.is_open() and not overview_mode
	)
	if not bool(GameState.world_flags.get("ow_first_guide_seen", false)):
		GameState.world_flags["ow_first_guide_seen"] = true
		hud.show_toast("山路尽头，官道向东南延伸。")
	AudioManager.set_soundscape("field", "town_bgm")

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
				_exteriors[nid] = sp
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
				if n.city_id in ["xuchang", "nanyang"]:
					# The south wall is flat except for the cut-away corners.
					var wall := PackedVector2Array()
					for corner in [Vector2(-0.64, 0), Vector2(-1, -0.46), Vector2(-0.8, -1.65),
							Vector2(0.8, -1.65), Vector2(1, -0.46), Vector2(0.64, 0)]:
						wall.append(gate_pos + Vector2(0, -12) + ch * corner)
					_obstacle_polygons.append(wall)
				else:
					_obstacle_polygons.append(_make_diamond(pos + Vector2(12, -38), ch.x, ch.y))
		elif nid == "runan_star_stele":
			# Dedicated stone monument replaces the borrowed bamboo-scroll table.
			# Keep the original position, collision and interaction destination.
			var stele_h := Node2D.new()
			stele_h.position = pos
			_ysort_world.add_child(stele_h)
			var st_sp := Sprite2D.new()
			var stele_meta: Dictionary = manifest.props.overworld_roadside_stele
			st_sp.texture = load(stele_meta.path)
			st_sp.centered = false
			st_sp.scale = Vector2.ONE * 0.64
			st_sp.offset = -Vector2(stele_meta.anchor_x, stele_meta.anchor_y)
			st_sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			st_sp.material = _occlusion
			stele_h.add_child(st_sp)
			_stele = st_sp
			var lt_sp := Sprite2D.new()
			lt_sp.texture = load("res://assets/art_han25d/props/stone_lantern.webp")
			lt_sp.position = Vector2(54, -8)
			lt_sp.scale = Vector2(0.42, 0.42)
			lt_sp.offset = Vector2(0, -105)
			stele_h.add_child(lt_sp)
			_obstacle_polygons.append(_make_diamond(pos + Vector2(8, -14), 46.0, 28.0))
			continue

		# Subtle warm gate-entrance plaque right at the real entrance archway/dock (NOT a floating route node!)
		var glbl := Label.new()
		glbl.text = String(n["short"])
		glbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var width := 24 + glbl.text.length() * 17
		glbl.position = gate_pos + Vector2(-width * 0.5, 43)
		glbl.size = Vector2(width, 26)
		glbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var plaque := StyleBoxFlat.new()
		plaque.bg_color = Color("372412cf")
		plaque.set_corner_radius_all(4)
		glbl.add_theme_stylebox_override("normal", plaque)
		glbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glbl.add_theme_font_override("font", UITheme.get_title_font())
		glbl.add_theme_font_size_override("font_size", 16)
		glbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.76))
		glbl.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_local_labels.add_child(glbl)

	_obstacle_polygons.append_array(WorldRegistry.water_polygons())
	_build_countryside(manifest["props"])
	for polygon in _obstacle_polygons:
		var bounds := Rect2(polygon[0], Vector2.ZERO)
		for pt in polygon:
			bounds = bounds.expand(pt)
		_obstacle_bounds.append(bounds.grow(0.1))

	_build_huaixu_route_pois(manifest["props"])

	for prov in WorldRegistry.PROVINCES:
		_atlas_name(prov.name, prov.pos, 16, Color("593619"), Color("ecd7ae"))
	for pc in WorldRegistry.PLANNED_CITIES:
		var pin := _MapPin.new()
		pin.position = pc.pos
		pin.is_accessible = false
		pin.radius = 44.0
		_overview_markers.add_child(pin)
		_atlas_name(pc.name, pc.pos + Vector2(0, 130), 13, Color("faf1dc"), Color("392d23"))
	for an in WorldRegistry.ACCESSIBLE_NODES:
		if an.id == "runan_star_stele":
			continue
		var pin := _MapPin.new()
		pin.position = an.gate_pos
		pin.pin_color = an.color
		pin.radius = 62.0
		_overview_markers.add_child(pin)
		_atlas_gate_names[an.gate_pos] = _atlas_name(an.short, an.gate_pos, 16, Color("ffe594"), Color("381f10"))

	# Live player position marker visible on M Overview (exact same coordinates!)
	_overview_player_pin = _PlayerOverviewPin.new()
	_overview_markers.add_child(_overview_player_pin)

	for poi in WorldRegistry.ROUTE_POIS:
		var albl := String(poi.get("atlas_label", ""))
		if albl.is_empty():
			continue
		var apos: Vector2 = poi.get("atlas_pos", poi["pos"])
		var col := Color("f6c28b") if String(poi.get("route", "")) == "ridge" else Color("f6e3b0")
		_atlas_name(albl, apos, 12, col, Color("382210"))

# Render at screen font size instead of shrinking large outlined glyphs 8.5x.
func _atlas_name(title: String, center: Vector2, size_px: int, ink: Color, stroke: Color) -> Label:
	var label := Label.new()
	label.text = title
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size = Vector2(112, 24)
	label.scale = Vector2.ONE / ATLAS_ZOOM
	label.position = (center * ATLAS_ZOOM - label.size * 0.5).round() / ATLAS_ZOOM
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", UITheme.get_title_font())
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", ink)
	label.add_theme_color_override("font_outline_color", stroke)
	label.add_theme_constant_override("outline_size", 4)
	_overview_markers.add_child(label)
	return label

func _build_countryside(props: Dictionary) -> void:
	# Small, irregular stands leave room to cross the meadow in any direction.
	# Each tree has a solid trunk, but players can walk under its canopy.
	var groves := [
		Vector2(5410, 2480), Vector2(5660, 2780), Vector2(5960, 2360),
		Vector2(6130, 2830), Vector2(6330, 2530), Vector2(6930, 2500),
		Vector2(7060, 2880), Vector2(7420, 2660), Vector2(7800, 3050),
		Vector2(6500, 3030), Vector2(6120, 3250), Vector2(5910, 3390),
		Vector2(5290, 3300), Vector2(5360, 3720), Vector2(5870, 3790),
		Vector2(5970, 4250), Vector2(5440, 4430), Vector2(5830, 4660),
		Vector2(6380, 3870), Vector2(6650, 4050), Vector2(6280, 4140),
		Vector2(7160, 3410), Vector2(7430, 3650), Vector2(6850, 4300)
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for grove_index in groves.size():
		var center: Vector2 = groves[grove_index]
		for i in rng.randi_range(3, 6):
			var foot: Vector2 = center + Vector2(rng.randf_range(-105, 105), rng.randf_range(-48, 48))
			if _is_blocked(foot) or _is_blocked(foot + Vector2(0, 24)):
				continue
			var sc := rng.randf_range(0.26, 0.51)
			# No extra RNG draws, collision changes or relocated feet. The same
			# procedural stands now vary by terrain instead of borrowing one locust.
			var key := _countryside_variant(grove_index, i)
			var visual_scale := sc
			if key == "overworld_layered_rock_outcrop":
				visual_scale *= 0.23
			elif key == "overworld_boulder_cluster":
				visual_scale *= 0.29
			elif key == "central_plains_shrub":
				visual_scale *= 0.39
			_place_prop(props[key], foot, visual_scale, Vector2(31, 19), sc)
	# The former roadside cart footprint is reused for a weathered shelter,
	# never adding obstacles to the crossing or implying a new location.
	_place_prop(props.overworld_abandoned_pavilion, Vector2(6760, 2630), 0.29, Vector2(80, 38), 0.48)
	_place_prop(props.courier_signpost, Vector2(6290, 2825), 0.46, Vector2(16, 10))
	_place_prop(props.shrine_niche, Vector2(6010, 3050), 0.49, Vector2(50, 27))
	_place_prop(props.stone_lantern, Vector2(5960, 3070), 0.34, Vector2(35, 18))
	_place_prop(props.courier_signpost, Vector2(5680, 3450), 0.45, Vector2(16, 10))
	# Small terrain transitions are intentionally passable, drawn beneath
	# travellers; reeds and mooring piles sit within the existing shallows.
	_place_ground_detail(props.overworld_grass_earth_bank, Vector2(5580, 2640), 0.32)
	_place_ground_detail(props.overworld_grass_earth_bank, Vector2(5790, 2690), 0.25)
	_place_ground_detail(props.overworld_grass_earth_bank, Vector2(7190, 4190), 0.27)
	for reed_foot in [Vector2(6170, 3150), Vector2(6375, 3080), Vector2(7705, 4090), Vector2(7515, 4540)]:
		if _is_blocked(reed_foot):
			_place_ground_detail(props.overworld_reed_clump, reed_foot, 0.32)
	# Piles are set in already-blocked shallows south of the ford; the
	# river geometry and nearby gate return positions remain untouched.
	_place_visual_prop(props.overworld_mooring_posts, Vector2(7690, 4160), 0.33)

func _countryside_variant(grove_index: int, tree_index: int) -> String:
	if grove_index in [0, 1, 2, 3]:
		# Rocky Songshan foothills alternate evergreen and low stone outcrops.
		return ["central_plains_pine", "overworld_layered_rock_outcrop", "central_plains_cypress", "overworld_boulder_cluster", "ancient_locust_tree", "central_plains_pine"][tree_index % 6]
	if grove_index in [8, 21, 22, 23]:
		return ["central_plains_willow", "central_plains_poplar", "ancient_locust_tree", "central_plains_willow"][tree_index % 4]
	if grove_index in [9, 10, 15, 18, 19, 20]:
		return ["central_plains_elm", "ancient_locust_tree", "central_plains_shrub", "central_plains_poplar"][tree_index % 4]
	return ["ancient_locust_tree", "central_plains_elm", "central_plains_poplar", "ancient_locust_tree"][tree_index % 4]

func _place_ground_detail(meta: Dictionary, foot: Vector2, sc: float) -> void:
	var detail := Sprite2D.new()
	detail.texture = load(meta.path)
	detail.centered = false
	detail.position = foot
	detail.offset = -Vector2(meta.anchor_x, meta.anchor_y)
	detail.scale = Vector2.ONE * sc
	detail.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_countryside_ground_details.add_child(detail)

func _place_visual_prop(meta: Dictionary, foot: Vector2, sc: float) -> void:
	var prop := Sprite2D.new()
	prop.texture = load(meta.path)
	prop.centered = false
	prop.position = foot
	prop.offset = -Vector2(meta.anchor_x, meta.anchor_y)
	prop.scale = Vector2.ONE * sc
	prop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	prop.material = _occlusion
	_ysort_world.add_child(prop)

func _place_prop(meta: Dictionary, foot: Vector2, sc: float, half_size: Vector2, collision_scale: float = -1.0) -> void:
	_place_visual_prop(meta, foot, sc)
	var footprint_scale := sc if collision_scale < 0.0 else collision_scale
	_obstacle_polygons.append(_make_diamond(foot, half_size.x * footprint_scale, half_size.y * footprint_scale))

func _add_poi_obstacle(poly: PackedVector2Array) -> void:
	_poi_obstacle_polygons.append(poly)
	var bounds := Rect2(poly[0], Vector2.ZERO)
	for pt in poly:
		bounds = bounds.expand(pt)
	_poi_obstacle_bounds.append(bounds.grow(0.1))

func _place_poi_sprite(poi_id: String, meta: Dictionary, foot: Vector2, sc: float) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture = load(meta.path)
	sp.centered = false
	sp.position = foot
	sp.offset = -Vector2(meta.anchor_x, meta.anchor_y)
	sp.scale = Vector2.ONE * sc
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sp.material = _occlusion
	_ysort_world.add_child(sp)
	if not _poi_sprites.has(poi_id):
		_poi_sprites[poi_id] = []
	_poi_sprites[poi_id].append(sp)
	return sp

func _add_local_plaque(title: String, pos: Vector2, tint: Color = Color(1.0, 0.95, 0.76)) -> void:
	var glbl := Label.new()
	glbl.text = title
	glbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var width := 22 + glbl.text.length() * 15
	glbl.position = pos + Vector2(-width * 0.5, 22)
	glbl.size = Vector2(width, 24)
	glbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var plaque := StyleBoxFlat.new()
	plaque.bg_color = Color("372412c4")
	plaque.set_corner_radius_all(4)
	glbl.add_theme_stylebox_override("normal", plaque)
	glbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glbl.add_theme_font_override("font", UITheme.get_title_font())
	glbl.add_theme_font_size_override("font_size", 14)
	glbl.add_theme_color_override("font_color", tint)
	glbl.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_local_labels.add_child(glbl)

func _build_huaixu_route_pois(props: Dictionary) -> void:
	# Ground earth-bank transitions mark the ridge shortcut visually without adding fake road lines.
	_place_ground_detail(props.overworld_grass_earth_bank, Vector2(6740, 3230), 0.28)
	_place_ground_detail(props.overworld_grass_earth_bank, Vector2(6660, 2830), 0.26)
	var peddler_state := String(GameState.world_flags.get("huaixu_ridge_peddler", ""))
	for poi in WorldRegistry.ROUTE_POIS:
		var pid := String(poi["id"])
		var pos: Vector2 = poi["pos"]
		var ch: Vector2 = poi["collision_half"]
		match pid:
			"huaixu_post_station":
				_place_ground_detail(props.overworld_grass_earth_bank, pos + Vector2(-6, 12), 0.34)
				_place_poi_sprite(pid, props.huaixu_post_station, pos + Vector2(10, -6), 0.43)
				_place_poi_sprite(pid, props.huaixu_station_attendant, pos + Vector2(-53, 22), 0.47)
				_place_poi_sprite(pid, props.courier_signpost, pos + Vector2(83, 20), 0.40)
				_add_poi_obstacle(_make_diamond(pos, ch.x, ch.y))
				_add_poi_obstacle(_make_diamond(pos + Vector2(-53, 22), 10.0, 7.0))
				_add_poi_obstacle(_make_diamond(pos + Vector2(83, 20), 9.0, 6.0))
				_add_local_plaque(String(poi["name"]), pos, Color(0.98, 0.92, 0.72))
			"huaixu_ridge_peddler":
				_place_ground_detail(props.overworld_grass_earth_bank, pos + Vector2(4, 10), 0.32)
				_place_poi_sprite(pid, props.overworld_boulder_cluster, pos + Vector2(-10, -3), 0.20)
				_peddler_cart = _place_poi_sprite(pid, props.huaixu_injured_peddler, pos + Vector2(7, 6), 0.35)
				_peddler_departed_cart = _place_poi_sprite(pid, props.grain_cart, pos + Vector2(-10, -15), 0.29)
				_refresh_peddler_visual(peddler_state)
				_add_poi_obstacle(_make_diamond(pos, ch.x, ch.y))
				_add_local_plaque(String(poi["name"]), pos, Color(1.0, 0.78, 0.56))
			"huaixu_fork_signpost":
				_place_poi_sprite(pid, props.courier_signpost, pos, 0.46)
				_add_poi_obstacle(_make_diamond(pos, ch.x, ch.y))
			"huaixu_north_milestone":
				_place_poi_sprite(pid, props.overworld_roadside_stele, pos, 0.40)
				_add_poi_obstacle(_make_diamond(pos, ch.x, ch.y))
	# Subtle feathered terrain textures, not an overlay route line. Preserve free cross-country travel.
	_stamp_route_surface([Vector2(6855, 3555), Vector2(6735, 3040), Vector2(6630, 2540)], "huaixu_ridge", preload("res://assets/art_han25d/terrain/huaixu_trail_worn.webp"), 54.0, 0.66)
	_stamp_route_surface([Vector2(6855, 3555), Vector2(7015, 3355), Vector2(7165, 3145), Vector2(7025, 2735), Vector2(6630, 2540)], "huaixu_guandao", preload("res://assets/art_han25d/terrain/huaixu_road_worn.webp"), 92.0, 0.78)

func _refresh_peddler_visual(state: String) -> void:
	if is_instance_valid(_peddler_cart):
		_peddler_cart.visible = state.is_empty()
	if is_instance_valid(_peddler_departed_cart):
		_peddler_departed_cart.visible = state == "guided"

func _stamp_route_surface(points: Array, region: String, tex: Texture2D, width: float, opacity: float) -> void:
	for i in range(points.size() - 1):
		var start: Vector2 = points[i]
		var finish: Vector2 = points[i + 1]
		var d := finish - start
		var count := maxi(1, ceili(d.length() / 34.0))
		for j in range(count + 1):
			var at := start.lerp(finish, float(j) / float(count))
			if _is_blocked(at) or String(WorldRegistry.get_terrain_at(at)["encounter_region"]) != region:
				continue
			var stamp := Sprite2D.new()
			stamp.texture = tex
			stamp.position = at
			stamp.rotation = d.angle()
			stamp.scale = Vector2(86.0, width) / tex.get_size()
			stamp.modulate.a = opacity
			stamp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			_countryside_ground_details.add_child(stamp)

func _build_map_hud_controls() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 16
	add_child(layer)

	_toggle_btn = Button.new()
	_toggle_btn.text = "九州总图"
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

	# Show terrain and travel state without a permanent key legend.
	_terrain_panel = PanelContainer.new()
	_terrain_panel.position = Vector2(16, 652)
	_terrain_panel.size = Vector2(588, 52)
	_terrain_panel.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.19, 0.14, 0.10, 0.88), Color(0.84, 0.68, 0.38), 2, 6))
	layer.add_child(_terrain_panel)

	_terrain_lbl = Label.new()
	_terrain_lbl.text = "汝南土路官道"
	_terrain_lbl.add_theme_font_override("font", UITheme.get_body_font())
	_terrain_lbl.add_theme_font_size_override("font_size", 13)
	_terrain_lbl.add_theme_color_override("font_color", Color(0.96, 0.90, 0.76))
	_terrain_panel.add_child(_terrain_lbl)

func set_overview_mode(enable: bool, instant: bool = false) -> void:
	_stop_walk()
	overview_mode = enable
	_terrain_panel.visible = not enable
	hud.set_toolbar_visible(not enable)
	_toggle_btn.text = "返回行走" if overview_mode else "九州总图"
	_local_labels.visible = not overview_mode
	player.visible = not enable
	_ysort_world.modulate.a = 0.52 if enable else 1.0
	_countryside_ground_details.modulate.a = _ysort_world.modulate.a
	_overview_markers.visible = instant and enable
	if enable:
		_overview_player_pin.position = player.position
		for gate: Vector2 in _atlas_gate_names:
			var name_label: Label = _atlas_gate_names[gate]
			var offset := (player.position - gate) * ATLAS_ZOOM
			var above := absf(offset.x) < 54 and offset.y > 2 and offset.y < 42
			var center := gate * ATLAS_ZOOM + Vector2(0, -22 if above else 22)
			name_label.position = (center - name_label.size * 0.5).round() / ATLAS_ZOOM
	hud.set_scene_title("东汉十三州 · 九州地理总图" if overview_mode else "嵩山至汝南 · 中原山野")

	var target_zoom := Vector2.ONE * (ATLAS_ZOOM if overview_mode else TRAVEL_ZOOM)
	var target_pos := WorldRegistry.WORLD_SIZE * 0.5 if overview_mode else player.position
	if _cam_tween and _cam_tween.is_valid():
		_cam_tween.kill()
	var ground := _local_hd_bg.material as ShaderMaterial
	var blend := 1.0 if enable else 0.0
	if instant:
		ground.set_shader_parameter("atlas", blend)
		camera.zoom = target_zoom
		camera.position = target_pos
	else:
		_cam_tween = create_tween()
		_cam_tween.set_parallel(true)
		_cam_tween.tween_property(ground, "shader_parameter/atlas", blend, 0.32)
		if enable:
			_cam_tween.finished.connect(_overview_markers.show)
		_cam_tween.tween_property(camera, "zoom", target_zoom, 0.32).set_trans(Tween.TRANS_SINE)
		_cam_tween.tween_property(camera, "position", target_pos, 0.32).set_trans(Tween.TRANS_SINE)

func _all_obstacle_count() -> int:
	return _obstacle_polygons.size() + _poi_obstacle_polygons.size()

func _get_obstacle_poly(idx: int) -> PackedVector2Array:
	if idx < _obstacle_polygons.size():
		return _obstacle_polygons[idx]
	return _poi_obstacle_polygons[idx - _obstacle_polygons.size()]

func _get_obstacle_bound(idx: int) -> Rect2:
	if idx < _obstacle_bounds.size():
		return _obstacle_bounds[idx]
	return _poi_obstacle_bounds[idx - _obstacle_bounds.size()]

func _is_blocked(pt: Vector2) -> bool:
	for poly in _obstacle_polygons:
		if Geometry2D.is_point_in_polygon(pt, poly):
			return true
	for poly in _poi_obstacle_polygons:
		if Geometry2D.is_point_in_polygon(pt, poly):
			return true
	return false

# A saved foot may now be inside a wall, a trunk or the river. Only invalid
# feet are corrected. Prefer the closest dry bank inside the playable area.
func _safe_spawn(pos: Vector2) -> Vector2:
	if not _is_blocked(pos):
		return pos
	var best := WorldRegistry.gate_return("huaiyin_town")
	for idx in _all_obstacle_count():
		var poly := _get_obstacle_poly(idx)
		if not Geometry2D.is_point_in_polygon(pos, poly):
			continue
		for i in poly.size():
			var edge := Geometry2D.get_closest_point_to_segment(pos, poly[i - 1], poly[i])
			var outward := pos.direction_to(edge)
			if outward.is_zero_approx():
				outward = (poly[i] - poly[i - 1]).orthogonal().normalized()
				if Geometry2D.is_point_in_polygon(edge + outward, poly):
					outward = -outward
			var candidate := _clamp_to_frontier(edge + outward * 12.0)
			if pos.distance_squared_to(candidate) < pos.distance_squared_to(best) and not _is_blocked(candidate):
				best = candidate
	return best

func _blocking_polygon(a: Vector2, b: Vector2) -> int:
	var segment := Rect2(a, b - a).abs()
	for idx in _all_obstacle_count():
		if not _get_obstacle_bound(idx).intersects(segment, true):
			continue
		var poly := _get_obstacle_poly(idx)
		for i in poly.size():
			if Geometry2D.segment_intersects_segment(a, b, poly[i - 1], poly[i]) != null:
				return idx
	return -1

func _clear_segment(a: Vector2, b: Vector2) -> bool:
	return _blocking_polygon(a, b) < 0

# Clicks travel directly wherever possible. Add corners only for obstacles
# actually hit by a proposed segment, never for roads or other locations.
func _path_to(dest: Vector2) -> PackedVector2Array:
	var start := player.position
	if _is_blocked(dest):
		return PackedVector2Array()
	if _clear_segment(start, dest):
		return PackedVector2Array([dest])
	var graph := AStar2D.new()
	graph.add_point(0, start)
	graph.add_point(1, dest)
	graph.connect_points(0, 1)
	var expanded := {}
	while true:
		var ids := graph.get_id_path(0, 1)
		if ids.is_empty():
			return PackedVector2Array()
		var clear := true
		for i in range(1, ids.size()):
			var a := ids[i - 1]
			var b := ids[i]
			var hit := _blocking_polygon(graph.get_point_position(a), graph.get_point_position(b))
			if hit < 0:
				continue
			clear = false
			graph.disconnect_points(a, b)
			if expanded.has(hit):
				continue
			expanded[hit] = true
			for outline in Geometry2D.offset_polygon(_get_obstacle_poly(hit), 7.0, Geometry2D.JOIN_MITER):
				for pt in outline:
					if pt != _clamp_to_frontier(pt) or _is_blocked(pt):
						continue
					var id := graph.get_point_count()
					graph.add_point(id, pt)
					for other in id:
						graph.connect_points(id, other)
		if clear:
			return graph.get_point_path(0, 1).slice(1)
	return PackedVector2Array()

func _walk_to(dest: Vector2, gate_id := "") -> void:
	_gate_target = gate_id
	_walk_path = _path_to(_clamp_to_frontier(dest))
	if _walk_path.is_empty():
		_stop_walk()
		hud.show_toast("此处无法落脚，请点选附近空地。")

func _stop_walk() -> void:
	_gate_target = ""
	_walk_path.clear()
	player.set_moving(false)

func _process(delta: float) -> void:
	if _click_ring_timer > 0.0:
		_click_ring_timer -= delta
		queue_redraw()

	if dialogue.is_open() or hud.is_modal_open() or overview_mode or (_cam_tween and _cam_tween.is_running()):
		player.set_moving(false)
		return

	var eff_speed := move_speed * float(WorldRegistry.get_terrain_at(player.position).speed_mult)

	var input_vec := Vector2.ZERO
	if Input.is_key_pressed(Preferences.keys.up) or Input.is_key_pressed(KEY_UP): input_vec.y -= 1.0
	if Input.is_key_pressed(Preferences.keys.down) or Input.is_key_pressed(KEY_DOWN): input_vec.y += 1.0
	if Input.is_key_pressed(Preferences.keys.left) or Input.is_key_pressed(KEY_LEFT): input_vec.x -= 1.0
	if Input.is_key_pressed(Preferences.keys.right) or Input.is_key_pressed(KEY_RIGHT): input_vec.x += 1.0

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

	var terrain := WorldRegistry.get_terrain_at(player.position)
	if _terrain_lbl:
		var region_id_lbl := String(terrain.get("encounter_region", "cloud_valley_road"))
		var th_lbl := EncounterSystem.assess_threat(GameState, region_id_lbl)
		var warn_prefix := "【强敌预警！】" if bool(th_lbl["is_danger"]) else ""
		var cd_note := " · 避敌冷却 %d步" % GameState.encounter_cooldown if GameState.encounter_cooldown > 0 else ""
		var smoke_cnt := GameState.get_item_count("smoke_bomb")
		var smoke_note := " · 烟雾弹×%d" % smoke_cnt if smoke_cnt > 0 else ""
		_terrain_lbl.text = "%s%s · 步 %d%s%s" % [
			warn_prefix, String(terrain["label"]), int(round(logical_steps_walked)), cd_note, smoke_note
		]
		_terrain_lbl.add_theme_color_override("font_color", Color(1.0, 0.56, 0.36) if bool(th_lbl["is_danger"]) else Color(0.95, 0.90, 0.78))

	if moved_dist > 0.0:
		AudioManager.player_step(moved_dist, move_speed * 0.32, String(terrain.get("surface", "grass")))
		_update_occlusion()
		var steps_d := moved_dist / WorldRegistry.LOGICAL_STEP_PX
		logical_steps_walked += steps_d
		TradeSystem.on_world_travel_steps(GameState, steps_d)
		var region_id := String(terrain.get("encounter_region", "cloud_valley_road"))
		var enc := encounter_sys.tick_movement(region_id, moved_dist)
		GameState.encounter_partial_px = encounter_sys._accum_px
		GameState.encounter_pressure_steps = encounter_sys._post_cd_steps
		if bool(enc.get("triggered", false)):
			present_wild_encounter(enc)

	# Only a deliberate gate click can trigger entry. A new walk, encounter
	# or menu cancels that intention, even when its path crosses a gate.
	if not _gate_target.is_empty() and _nearby_gate().get("id") == _gate_target:
		trigger_location(_gate_target)
		return

func _update_occlusion() -> void:
	_occlusion.set_shader_parameter("traveller", player.position)
	for label in _local_labels.get_children():
		var rel: Vector2 = player.position - label.position
		label.visible = not Rect2(-26, -4, label.size.x + 52, 148).has_point(rel)

func _apply_step(step: Vector2) -> float:
	player.set_facing_vec(step)
	var old_p := player.position
	var nx := _clamp_to_frontier(Vector2(player.position.x + step.x, player.position.y))
	if nx != player.position and not _is_blocked(nx) and _clear_segment(player.position, nx):
		player.position.x = nx.x
	var ny := _clamp_to_frontier(Vector2(player.position.x, player.position.y + step.y))
	if ny != player.position and not _is_blocked(ny) and _clear_segment(player.position, ny):
		player.position.y = ny.y
	var moved := old_p.distance_to(player.position)
	player.set_moving(moved > 0.001)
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
		{"id": "enc_fight", "label": "【迎战历练】正面接战（战中亦可撤退）", "style": "crimson"}
	]
	if GameState.has_item("smoke_bomb"):
		choices.append({"id": "enc_smoke", "label": "【避敌烟雾弹】掷弹脱身并避敌 28 步（剩 %d）" % GameState.get_item_count("smoke_bomb"), "style": "jade"})
	choices.append({"id": "enc_evade", "label": "【轻身绕行】借身法避战（成功率 %d%%，避敌 22 步）" % evade_pct, "style": "jade"})
	var can_intimidate := tier <= 2 and (GameState.courage >= 16 or GameState.is_in_battle_squad("xu_chu") or GameState.is_in_battle_squad("guanyu"))
	if can_intimidate:
		choices.append({"id": "enc_intimidate", "label": "【侠威喝退】亮出猛将威名慑退游寇（避敌 20 步）", "style": "jade"})
	elif tier <= 2 and GameState.gold >= 25:
		choices.append({"id": "enc_bribe", "label": "【留财免战】丢下 25 两买路钱绕行（避敌 20 步）"})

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
	var bsub := "可原地撤退 · 胜得银两、EXP 和 JP"
	if biome == "yangtze_riverbank":
		bsub = "可原地撤退 · 水岸强敌，火油桶可引爆"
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

func _on_stele(at: Vector2) -> bool:
	if not _stele or GameState.claimed_rewards.has("collect_star_rubbing_3"):
		return false
	# Sprite2D's true pixel mask follows the new offset/scale and excludes
	# transparent corners, without changing scroll-table hotspots elsewhere.
	return _stele.is_pixel_opaque(_stele.to_local(to_global(at)))

func _on_poi(poi_id: String, at: Vector2) -> bool:
	var sprites: Array = _poi_sprites.get(poi_id, [])
	for sp in sprites:
		if is_instance_valid(sp) and sp.visible and sp.is_pixel_opaque(sp.to_local(to_global(at))):
			return true
	return false

func _gate_at(at: Vector2) -> String:
	if _on_stele(at):
		return "runan_star_stele"
	for poi in WorldRegistry.ROUTE_POIS:
		if not bool(poi.get("interactive", false)):
			continue
		var pid := String(poi["id"])
		if at.distance_to(Vector2(poi["pos"])) <= 38.0 or _on_poi(pid, at):
			return pid
	for n in WorldRegistry.ACCESSIBLE_NODES:
		if n.id == "runan_star_stele":
			continue
		if at.distance_to(n.gate_pos) <= 78.0:
			return n.id
		if _exteriors.has(n.id) and at.distance_to(n.pos - Vector2(0, 48)) <= 125.0:
			var face := _exteriors[n.id]
			if face.is_pixel_opaque(face.to_local(to_global(at))):
				return n.id
	return ""

func cursor_at(screen: Vector2) -> String:
	if dialogue.is_open() or hud.is_modal_open() or overview_mode:
		return "default_hand"
	var at := make_canvas_position_local(screen)
	var gate := _gate_at(at)
	if gate == "runan_star_stele":
		return "pickup" if _nearby_gate().get("id") == gate else "treasure"
	var poi := WorldRegistry.get_route_poi(gate)
	if not poi.is_empty():
		return String(poi.get("cursor", "pickup"))
	if not gate.is_empty():
		return "door"
	return "forbidden" if _is_blocked(at) else "default_hand"

func _unhandled_input(event: InputEvent) -> void:
	if dialogue.is_open() or hud.is_modal_open():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == Preferences.keys.map:
			AudioManager.play_sfx("click")
			set_overview_mode(not overview_mode)
			get_viewport().set_input_as_handled()
			return
		if overview_mode and event.keycode == KEY_ESCAPE:
			set_overview_mode(false)
			get_viewport().set_input_as_handled()
			return
		if not overview_mode and event.keycode == Preferences.keys.interact:
			get_viewport().set_input_as_handled()
			_interact_nearest_gate()
			return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if overview_mode:
			set_overview_mode(false)
		elif not _walk_path.is_empty():
			_stop_walk()
		else:
			AudioManager.play_sfx("click")
			hud.toggle_menu()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _cam_tween and _cam_tween.is_running():
			return
		var wp := make_canvas_position_local(event.position)
		if overview_mode:
			for pc in WorldRegistry.PLANNED_CITIES:
				if wp.distance_to(Vector2(pc["pos"])) <= 180.0:
					trigger_location(String(pc["id"]))
					return
			for an in WorldRegistry.ACCESSIBLE_NODES:
				if an.id != "runan_star_stele" and wp.distance_to(Vector2(an["gate_pos"])) <= 180.0:
					set_overview_mode(false)
					return
			return

		get_viewport().set_input_as_handled()
		_click_ring_pos = wp
		_click_ring_timer = 0.40
		queue_redraw()
		var gate := _gate_at(wp)
		if gate.is_empty():
			_walk_to(wp)
		elif _nearby_gate().get("id") == gate:
			trigger_location(gate)
		else:
			var poi := WorldRegistry.get_route_poi(gate)
			if not poi.is_empty():
				_walk_to(Vector2(poi["interact_pos"]), gate)
			else:
				_walk_to(WorldRegistry.get_accessible_node(gate).gate_pos, gate)

func _nearby_gate() -> Dictionary:
	var best := {}
	var best_d := 118.0
	for n in WorldRegistry.ACCESSIBLE_NODES:
		var d := player.position.distance_to(Vector2(n["gate_pos"]))
		if d < best_d and _clear_segment(player.position, n["gate_pos"]):
			best_d = d
			best = n
	for poi in WorldRegistry.ROUTE_POIS:
		if not bool(poi.get("interactive", false)):
			continue
		var target_pt: Vector2 = poi["interact_pos"]
		var d := player.position.distance_to(target_pt)
		if d < minf(best_d, 108.0) and _clear_segment(player.position, target_pt):
			best_d = d
			best = poi
	return best

func _interact_nearest_gate() -> void:
	var gate := _nearby_gate()
	if not gate.is_empty():
		trigger_location(gate.id)

func trigger_location(node_id: String) -> void:
	_stop_walk()
	AudioManager.play_sfx("click")
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	match node_id:
		"xuchang_main_street":
			SceneRouter.enter_subscene(node_id, WorldRegistry.get_accessible_node(node_id).spawn, "overworld_map", WorldRegistry.gate_return(node_id), "S", "xuchang_south_gate")
		"nanyang_main_street":
			SceneRouter.enter_subscene(node_id, WorldRegistry.get_accessible_node(node_id).spawn, "overworld_map", WorldRegistry.gate_return(node_id), "S", "nanyang_south_gate")
		"chaisang_main_street":
			SceneRouter.enter_subscene("chaisang_main_street", Vector2(930, 320), "overworld_map", Vector2(7295, 4585), "SW", "chaisang_north_gate")
		"cloud_valley_observatory":
			GameState.player_dir = "NW"
			SceneRouter.enter_subscene(node_id, WorldRegistry.get_accessible_node(node_id).spawn, "overworld_map", WorldRegistry.gate_return(node_id), "SE", "cloud_valley_gate")
		"huaiyin_town":
			SceneRouter.enter_subscene("huaiyin_town", Vector2(930, 650), "overworld_map", Vector2(6855, 3575), "SW", "huaiyin_gate")
		"runan_star_stele":
			_inspect_runan_star_stele()
		"huaixu_post_station":
			_interact_huaixu_post_station()
		"huaixu_ridge_peddler":
			_interact_huaixu_ridge_peddler()
		"gudu_battle":
			GameState.player_dir = "NE"
			SceneRouter.go_to("gudu_ford", Vector2(388,1346))
		_:
			for pc in WorldRegistry.PLANNED_CITIES:
				if String(pc["id"]) == node_id:
					dialogue.start_dialogue([{
						"speaker": "九州舆图", "title": "%s（%s）· 远道尚阻" % [String(pc["name"]), String(pc["province"])], "portrait": p_lin,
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
			"text": "拨开荒林藤蔓，石碑上赫然刻着「天玑」星图！拓下【星碑拓片·天玑】收入行囊，拓边还有两道残缺的星轨。"
		}])

func _interact_huaixu_post_station() -> void:
	var p_cur := "res://assets/art_han25d/portraits/huaixu_station_attendant.webp"
	var gold_now := int(GameState.gold)
	var rest_label := "【投宿歇脚 · 付 15 两】整队歇息，气血与内力回满（现有 %d 两）" % gold_now
	dialogue.start_dialogue([{
		"speaker": "十里驿亭 · 亭卒",
		"title": "许槐官道 · 十里驿亭",
		"portrait": p_cur,
		"text": "远客歇脚？此处正卡在槐荫与许昌官道中段，东边平阔、巡骑常过。要热茶粗饭打尖回气，十五两银子管够；也可打听西面槐岗野径的近况。",
		"choices": [
			{"id": "post_rest_15", "label": rest_label, "style": "jade"},
			{"id": "post_road_intel", "label": "【打听路况】问清官道与槐岗野径近况"},
			{"id": "post_leave", "label": "暂且赶路"}
		]
	}])

func _interact_huaixu_ridge_peddler() -> void:
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	var state := String(GameState.world_flags.get("huaixu_ridge_peddler", ""))
	if GameState.claimed_rewards.has("huaixu_ridge_peddler") or not state.is_empty():
		var msg := "塌坡旁只余深浅车辙。早先那位货郎绘下的暗哨草图依然管用，走槐岗野径已稳妥许多。"
		if state == "guided":
			msg = "塌坡旁的货车已经移往路侧。那日雇脚夫绕开游哨后，货郎一家也已平安下坡。"
		elif state == "ignored":
			msg = "乱石塌坡旁空荡荡的，只余几道仓促离去的车辙。"
		dialogue.start_dialogue([{
			"speaker": "{player_name}",
			"title": "槐岗塌坡",
			"portrait": p_lin,
			"text": msg
		}])
		return
	var balm_cnt := GameState.get_item_count("jinchuang_balm")
	var choices: Array = []
	if balm_cnt > 0:
		choices.append({"id": "peddler_give_balm", "label": "【赠金疮药救伤】匀 1 包金疮药止血（剩 %d）→ 获野径暗哨避险图（长久降险）" % balm_cnt, "style": "jade"})
	choices.append({"id": "peddler_hire_porter", "label": "【付 20 两请无伤脚夫引路】货郎留坡候救，脚夫带你绕开本趟游哨（28 步冷却，现有 %d 两）" % int(GameState.gold)})
	choices.append({"id": "peddler_ignore", "label": "【自顾赶路】眼下自顾不暇，绕坡而去"})
	choices.append({"id": "peddler_defer", "label": "【暂缓决定】先查点行囊再说"})
	dialogue.start_dialogue([{
		"speaker": "塌坡货郎",
		"title": "槐岗野径 · 翻车货郎",
		"portrait": "res://assets/art_han25d/portraits/huaixu_peddler.webp",
		"text": "哎哟……抄这条槐岗近道图省十来步，不想车轮压塌了乱石，腿骨擦破流血动弹不得。我这随行脚夫熟记坡上流寇暗哨，我自个儿走不了路，少侠若肯匀包金疮药，我把各处暗哨画给你往后长久避险；或者出二十两脚钱，让我家无伤的脚夫送你绕过眼下这片游哨！",
		"choices": choices
	}])

func _on_dialogue_choice(choice_id: String) -> void:
	match choice_id:
		"post_rest_15":
			if GameState.gold >= 15:
				GameState.gold -= 15
				GameState.heal_party_full()
				AudioManager.play_sfx("item")
				hud.show_toast("付 15 两在十里驿亭歇脚整顿，全队气血与内力已回满！（余 %d 两）" % int(GameState.gold))
			else:
				hud.show_toast("随身银两不足 15 两，驿亭不赊账。")
		"post_road_intel":
			var th := EncounterSystem.assess_threat(GameState, "huaixu_ridge")
			var cd_txt := "你身上尚余 %d 步避敌空当。" % GameState.encounter_cooldown if GameState.encounter_cooldown > 0 else "眼下沿途并无避敌空当，离了安全地界便可能撞见游哨。"
			var ridge_note := "西面槐岗野径经货郎点明暗哨后，游寇已少拦路，但仍有二阶伏兵。" if String(GameState.world_flags.get("huaixu_ridge_peddler", "")) == "scouted" else "西面槐岗野径直连两城、约少走十一二步，但乱石多伏哨（推荐 Lv.2–3），中段塌坡近来还有货郎翻车。"
			var advise := "看你们如今战力（均级 Lv.%.1f），贸然穿野径恐吃亏，走东边官道更稳妥。" % float(th["avg_lv"]) if bool(th["is_danger"]) else "以你们眼下的身手（均级 Lv.%.1f），两条路皆可量力择行。" % float(th["avg_lv"])
			dialogue.start_dialogue([{
				"speaker": "十里驿亭 · 亭卒",
				"title": "实况路报",
				"portrait": "res://assets/art_han25d/portraits/huaixu_station_attendant.webp",
				"text": "东边许槐官道全程约四十余步，巡骑常过、偶见散匪；%s\n%s %s" % [ridge_note, advise, cd_txt]
			}])
		"peddler_give_balm":
			if not GameState.claimed_rewards.has("huaixu_ridge_peddler") and GameState.remove_item("jinchuang_balm", 1):
				GameState.claim_reward_once("huaixu_ridge_peddler", {})
				GameState.world_flags["huaixu_ridge_peddler"] = "scouted"
				_refresh_peddler_visual("scouted")
				AudioManager.play_sfx("item")
				hud.show_toast("赠出金疮药一包，获绘明暗哨的野径避险图——此后走槐岗野径遇敌率长久降低！")
			else:
				hud.show_toast("行囊中并无金疮药，或此事已经了结。")
		"peddler_hire_porter":
			if GameState.claimed_rewards.has("huaixu_ridge_peddler"):
				return
			if GameState.gold >= 20:
				GameState.gold -= 20
				GameState.claim_reward_once("huaixu_ridge_peddler", {})
				GameState.world_flags["huaixu_ridge_peddler"] = "guided"
				_refresh_peddler_visual("guided")
				GameState.encounter_cooldown = maxi(GameState.encounter_cooldown, 28)
				AudioManager.play_sfx("click")
				hud.show_toast("付 20 两请同行无伤脚夫带你绕开本趟游哨（货郎留坡候救），获 28 步避敌冷却！")
			else:
				hud.show_toast("随身银两不足 20 两，可改日备药或绕东边官道。")
		"peddler_ignore":
			if not GameState.claimed_rewards.has("huaixu_ridge_peddler"):
				GameState.claim_reward_once("huaixu_ridge_peddler", {})
				GameState.world_flags["huaixu_ridge_peddler"] = "ignored"
				_refresh_peddler_visual("ignored")
				hud.show_toast("绕过槐岗塌坡继续赶路。")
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
