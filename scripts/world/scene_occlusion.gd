class_name SceneOcclusion
extends Node2D

# Shared pure-2D depth-aware occlusion, contour cutaway, and grounded silhouette controller.
# Used across Huaiyin, Xuchang, Gudu Ford, and their nested interiors so roofs, tree canopies,
# sheds, tall props, and cutaway doorways never ghost whole buildings, mix leaves with faces,
# flicker on leaf gaps, or permit click-through walls.

const OCCLUSION_SHADER := preload("res://scripts/world/world_occlusion.gdshader")
const SILHOUETTE_SHADER := preload("res://scripts/world/occlusion_silhouette.gdshader")

const KIND_BUILDING := 0
const KIND_TREE := 1
const KIND_PROP := 2

const MAX_SHADER_ACTORS := 8
const COMPANION_IDS := ["xu_chu", "guojia", "xunyu", "guanyu", "zhaoyun", "lusu", "ganning", "lumeng"]

var _scene: ExplorationScene
var _outdoors: bool = true

var _occluders: Array[Dictionary] = []  # {node, kind, pivot_y_override, material}
# Baked furniture is re-drawn over actors with a matching background polygon.
# It needs pointer depth only. A cutaway shader would expose the same furniture.
var _pointer_faces: Array[Polygon2D] = []
var _building_mat: ShaderMaterial
var _tree_mat: ShaderMaterial
var _prop_mat: ShaderMaterial
var _custom_mats: Array[ShaderMaterial] = []

var _silhouette_root: Node2D
var _silhouettes: Dictionary = {}  # actor_id -> {holder, body, ring, body_mat, ring_mat}
var _actor_states: Dictionary = {} # actor_id -> Dictionary (smooth weights + last audit state)

var _building_slots: Array[Dictionary] = []
var _tree_slots: Array[Dictionary] = []
var _prop_slots: Array[Dictionary] = []

var _foot_ring_tex: ImageTexture
var _blank_tex: ImageTexture

func _init(owner_scene: ExplorationScene, outdoors: bool = true) -> void:
	_scene = owner_scene
	_outdoors = outdoors
	name = "SceneOcclusion"
	z_index = 12

func _ready() -> void:
	_ensure_textures()
	_building_mat = _make_material(KIND_BUILDING, 0.78, 0.36, 0.74, 1.16)
	_tree_mat = _make_material(KIND_TREE, 0.68, 0.28, 0.78, 1.24)
	_prop_mat = _make_material(KIND_PROP, 0.80, 0.26, 0.74, 1.14)
	_silhouette_root = Node2D.new()
	_silhouette_root.name = "OccludedSilhouettes"
	add_child(_silhouette_root)

func _ensure_textures() -> void:
	if _blank_tex == null:
		var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		_blank_tex = ImageTexture.create_from_image(img)
	if _foot_ring_tex == null:
		# Crisp 2:1 isometric grounded foot ellipse: soft dark center + warm parchment ring.
		var w := 96
		var h := 48
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in h:
			for x in w:
				var nx := (float(x) + 0.5 - float(w) * 0.5) / (float(w) * 0.44)
				var ny := (float(y) + 0.5 - float(h) * 0.5) / (float(h) * 0.42)
				var r := sqrt(nx * nx + ny * ny)
				var col := Color(0, 0, 0, 0)
				if r < 1.15:
					var core := clampf(1.0 - smoothstep(0.0, 0.88, r), 0.0, 1.0)
					var ring := smoothstep(0.68, 0.84, r) * (1.0 - smoothstep(0.92, 1.08, r))
					var rgb := Color(0.07, 0.12, 0.15).lerp(Color(0.96, 0.88, 0.66), clampf(ring * 1.4, 0.0, 1.0))
					var a := clampf(core * 0.44 + ring * 0.86, 0.0, 0.92)
					col = Color(rgb.r, rgb.g, rgb.b, a)
				img.set_pixel(x, y, col)
		_foot_ring_tex = ImageTexture.create_from_image(img)

func _make_material(kind: int, base_uv: float, rim: float, fin: float, fout: float, pivot_override := -99999.0, room_light := 0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = OCCLUSION_SHADER
	mat.set_shader_parameter("actor_count", 0)
	mat.set_shader_parameter("occluder_kind", kind)
	mat.set_shader_parameter("base_protect_uv", base_uv)
	mat.set_shader_parameter("rim_shadow", rim)
	mat.set_shader_parameter("feather_inner", fin)
	mat.set_shader_parameter("feather_outer", fout)
	mat.set_shader_parameter("pivot_y_override", pivot_override)
	mat.set_shader_parameter("room_light_mode", room_light)
	return mat

func set_outdoors(outdoors: bool) -> void:
	_outdoors = outdoors

func register_building(sp: Sprite2D) -> void:
	_register_sprite(sp, KIND_BUILDING, _building_mat)

func register_tree(sp: Sprite2D) -> void:
	_register_sprite(sp, KIND_TREE, _tree_mat)

func register_shed(sp: Sprite2D) -> void:
	_register_sprite(sp, KIND_BUILDING, _building_mat)

func register_tall_prop(sp: Sprite2D, pivot_override := -99999.0) -> void:
	if sp == null:
		return
	var mat := _prop_mat
	if pivot_override > -90000.0:
		mat = _make_material(KIND_PROP, 0.80, 0.26, 0.74, 1.14, pivot_override, 0)
		_custom_mats.append(mat)
	_register_sprite(sp, KIND_PROP, mat, pivot_override)

func register_foreground_polygon(poly: Polygon2D, depth_y: float, room_light_mode := 0) -> void:
	if poly == null:
		return
	var mat := _make_material(KIND_PROP, 0.85, 0.22, 0.72, 1.14, depth_y, room_light_mode)
	poly.material = mat
	_custom_mats.append(mat)
	_occluders.append({
		"node": poly,
		"kind": KIND_PROP,
		"pivot_override": depth_y,
		"material": mat,
		"is_polygon": true
	})

func unregister(node: CanvasItem) -> void:
	for i in range(_occluders.size() - 1, -1, -1):
		if _occluders[i].node == node:
			_occluders.remove_at(i)

func _register_sprite(sp: Sprite2D, kind: int, mat: ShaderMaterial, pivot_override := -99999.0) -> void:
	if sp == null:
		return
	for entry in _occluders:
		if entry.node == sp:
			return
	sp.material = mat
	_occluders.append({
		"node": sp,
		"kind": kind,
		"pivot_override": pivot_override,
		"material": mat,
		"is_polygon": false
	})

func _occluder_pivot_y(entry: Dictionary) -> float:
	var ov := float(entry.pivot_override)
	if ov > -90000.0:
		return ov
	var node: Node2D = entry.node
	return node.global_position.y

func _sprite_opaque_at(sp: Sprite2D, world_pt: Vector2) -> bool:
	if not is_instance_valid(sp) or not sp.is_visible_in_tree() or sp.texture == null:
		return false
	var local := sp.to_local(world_pt)
	return sp.get_rect().has_point(local) and sp.is_pixel_opaque(local)

func _actor_height(actor: CharacterActor) -> float:
	if actor == null:
		return 100.0 if _outdoors else 68.0
	var id := actor.actor_id
	if id == "refugee_woman" or id == "writer":
		return actor.sprite_scale * 176.0
	return clampf(actor.sprite_scale * 224.0, 56.0, 128.0)

func _actor_world_samples(actor: CharacterActor, h: float) -> Array[Vector2]:
	var foot := actor.global_position
	var hw := h * 0.16
	return [
		foot + Vector2(0.0, -h * 0.84),   # head
		foot + Vector2(-hw, -h * 0.56),   # left shoulder
		foot + Vector2(0.0, -h * 0.50),   # chest
		foot + Vector2(hw, -h * 0.56),    # right shoulder
		foot + Vector2(0.0, -h * 0.18),   # shins/knees
		foot + Vector2(0.0, -3.0)         # soles / grounding point
	]

func _actor_is_occluded_by(entry: Dictionary, actor: CharacterActor, h: float, was_occluded: bool) -> Dictionary:
	var node: CanvasItem = entry.node
	if not is_instance_valid(node) or not node.is_visible_in_tree():
		return {"hit": false, "ratio": 0.0, "feet_hit": false, "chest_hit": false}
	var pivot_y := _occluder_pivot_y(entry)
	var foot := actor.global_position
	# Hysteresis on Y-sort depth prevents edge flicker when walking across pivot_y.
	var y_margin := -3.0 if was_occluded else 1.5
	if pivot_y - foot.y <= y_margin:
		return {"hit": false, "ratio": 0.0, "feet_hit": false, "chest_hit": false}

	var samples := _actor_world_samples(actor, h)
	var hits := 0
	var feet_hit := false
	var chest_hit := false

	if entry.is_polygon:
		var poly: Polygon2D = node
		var local_poly := poly.polygon
		for idx in samples.size():
			var lp := poly.to_local(samples[idx])
			if Geometry2D.is_point_in_polygon(lp, local_poly):
				hits += 1
				if idx == 5: feet_hit = true
				if idx == 2: chest_hit = true
		return {"hit": hits > 0, "ratio": float(hits) / float(samples.size()), "feet_hit": feet_hit, "chest_hit": chest_hit}

	var sp: Sprite2D = node
	if sp.texture == null:
		return {"hit": false, "ratio": 0.0, "feet_hit": false, "chest_hit": false}
	# Fast AABB reject with hysteresis pad so distant buildings/trees cost almost nothing.
	var pad := 16.0 if was_occluded else 4.0
	var rect := sp.get_rect().grow(pad / maxf(absf(sp.global_scale.x), 0.1))
	var local_mid := sp.to_local(foot + Vector2(0.0, -h * 0.45))
	if not rect.has_point(local_mid) and not rect.has_point(sp.to_local(foot)):
		return {"hit": false, "ratio": 0.0, "feet_hit": false, "chest_hit": false}

	for idx in samples.size():
		if _sprite_opaque_at(sp, samples[idx]):
			hits += 1
			if idx == 5: feet_hit = true
			if idx == 2: chest_hit = true
	# Hysteresis ring when already occluded: avoid flicker across tiny leaf gaps!
	if hits == 0 and was_occluded:
		var probe_r := 11.0 if _outdoors else 7.0
		var center := foot + Vector2(0.0, -h * 0.48)
		for off in [Vector2(probe_r, 0), Vector2(-probe_r, 0), Vector2(0, probe_r), Vector2(0, -probe_r)]:
			if _sprite_opaque_at(sp, center + off):
				hits = 1
				break
	return {"hit": hits > 0, "ratio": float(hits) / float(samples.size()), "feet_hit": feet_hit, "chest_hit": chest_hit}

func _process(delta: float) -> void:
	if _occluders.is_empty() or not is_instance_valid(_scene) or not is_instance_valid(_scene.player):
		return
	var step := clampf(delta, 0.0, 0.08)
	_update_all(step)

func force_refresh() -> void:
	# Snap transitions immediately (useful right after scene load or teleport in tests).
	if _occluders.is_empty() or not is_instance_valid(_scene) or not is_instance_valid(_scene.player):
		return
	_update_all(1.0)

func _collect_actors() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var player: CharacterActor = _scene.player
	if is_instance_valid(player) and player.is_visible_in_tree():
		out.append({"id": player.actor_id, "actor": player, "is_player": true, "is_companion": false})
	for it in _scene.interactables:
		var actor = it.get("node", null)
		if actor is CharacterActor and is_instance_valid(actor) and actor.is_visible_in_tree():
			var aid := String(it.get("id", actor.actor_id))
			var is_comp: bool = (aid in COMPANION_IDS) or (actor.actor_id in COMPANION_IDS)
			out.append({"id": aid, "actor": actor, "is_player": false, "is_companion": is_comp, "record": it})
	return out

func _hovered_actor_id() -> String:
	if _scene.dialogue.is_open() or _scene.hud.is_modal_open():
		return ""
	if _scene.markers_overlay != null:
		var name_id := _scene.markers_overlay.name_at(get_viewport().get_mouse_position())
		if not name_id.is_empty():
			return name_id
	return ""

func _active_speaker_id() -> String:
	if not _scene.dialogue.is_open():
		return ""
	if "_speaker" in _scene and is_instance_valid(_scene._speaker):
		return String(_scene._speaker.actor_id)
	return ""

func _is_onscreen(world_pt: Vector2) -> bool:
	var vp := get_viewport_rect().size
	var sp := _scene.get_canvas_transform() * world_pt
	return sp.x >= -140.0 and sp.x <= vp.x + 140.0 and sp.y >= -140.0 and sp.y <= vp.y + 140.0

func _update_all(delta: float) -> void:
	var actors := _collect_actors()
	var player_pos := _scene.player.global_position
	var near_dist := 230.0 if _outdoors else 118.0
	var hovered_id := _hovered_actor_id()
	var speaker_id := _active_speaker_id()
	var pending_id := String(_scene.pending_interact_id)

	var seen_ids := {}
	var b_candidates: Array[Dictionary] = []
	var t_candidates: Array[Dictionary] = []
	var p_candidates: Array[Dictionary] = []

	for item in actors:
		var aid: String = item.id
		var actor: CharacterActor = item.actor
		var is_player: bool = item.is_player
		var is_comp: bool = item.is_companion
		seen_ids[aid] = true

		var h := _actor_height(actor)
		var foot := actor.global_position
		var dist_to_player := 0.0 if is_player else player_pos.distance_to(foot)
		var onscreen := is_player or _is_onscreen(foot - Vector2(0.0, h * 0.45))

		var st: Dictionary = _actor_states.get(aid, {
			"b_weight": 0.0, "t_weight": 0.0, "p_weight": 0.0, "sil_weight": 0.0,
			"was_b": false, "was_t": false, "was_p": false
		})

		var b_occ: Array[Dictionary] = []
		var t_occ: Array[Dictionary] = []
		var p_occ: Array[Dictionary] = []
		var max_ratio := 0.0
		var primary_kind := -1
		var primary_name := ""

		if onscreen:
			for entry in _occluders:
				var was_hit: bool = st.was_b if entry.kind == KIND_BUILDING else (st.was_t if entry.kind == KIND_TREE else st.was_p)
				var res := _actor_is_occluded_by(entry, actor, h, was_hit)
				if res.hit:
					if res.ratio > max_ratio:
						max_ratio = res.ratio
						primary_kind = entry.kind
						primary_name = String(entry.node.name)
					match entry.kind:
						KIND_BUILDING:
							b_occ.append({"entry": entry, "res": res})
						KIND_TREE:
							t_occ.append({"entry": entry, "res": res})
						_:
							p_occ.append({"entry": entry, "res": res})

		var hit_b := not b_occ.is_empty()
		var hit_t := not t_occ.is_empty()
		var hit_p := not p_occ.is_empty()

		# Decide desired cutaway weights vs behind-building occluded silhouette weight:
		# - Player & active companions: ALWAYS cleanly open cutaway when occluded (never lost behind roof/tree/prop).
		# - Onscreen NPCs under TREE canopies (e.g., Jing Sao, Xing'er, He Ding): ALWAYS cleanly part canopy leaves
		#   so faces/clothes never mix with leaves or vanish behind bushes.
		# - Onscreen NPCs behind BUILDING roofs (e.g., Tao Qing, Du Heng):
		#     * Near / hovered / targeted / speaking -> cleanly open local roof cutaway (solid front wall, clear alley ground).
		#     * Far -> keep building roof 100% solid & architectural, render pixel-exact occluded silhouette + grounded foot ring!
		var focused := is_player or is_comp or aid == hovered_id or aid == speaker_id or aid == pending_id
		var near_actor := focused or dist_to_player <= near_dist

		var target_b := 1.0 if (hit_b and near_actor) else 0.0
		var target_t := (1.0 if near_actor else 0.96) if hit_t else 0.0
		var target_p := 1.0 if (hit_p and near_actor) else 0.0
		var target_sil := 1.0 if (hit_b and not near_actor) else 0.0

		var b_speed := 6.8 if target_b > st.b_weight else 4.8
		var t_speed := 7.2 if target_t > st.t_weight else 5.0
		var p_speed := 7.5 if target_p > st.p_weight else 5.2
		var s_speed := 6.5

		st.b_weight = move_toward(float(st.b_weight), target_b, delta * b_speed)
		st.t_weight = move_toward(float(st.t_weight), target_t, delta * t_speed)
		st.p_weight = move_toward(float(st.p_weight), target_p, delta * p_speed)
		st.sil_weight = move_toward(float(st.sil_weight), target_sil, delta * s_speed)
		st.was_b = hit_b
		st.was_t = hit_t
		st.was_p = hit_p
		st.occluded = hit_b or hit_t or hit_p
		st.occluder_kind = primary_kind
		st.occluder_name = primary_name
		st.occlusion_ratio = max_ratio
		st.foot = foot
		st.height = h
		st.near = near_actor
		_actor_states[aid] = st

		var prio := (0.0 if is_player else (10.0 if is_comp else (20.0 if focused else 100.0 + dist_to_player)))
		if st.b_weight > 0.005:
			b_candidates.append({
				"id": aid, "foot": foot, "weight": float(st.b_weight),
				"rscale": 1.06 if is_player or focused else 0.96,
				"h": h, "strength": 0.96, "foot_pad": 16.0 if _outdoors else 10.0, "prio": prio
			})
		if st.t_weight > 0.005:
			t_candidates.append({
				"id": aid, "foot": foot, "weight": float(st.t_weight),
				"rscale": 1.05 if near_actor else 0.92,
				"h": h, "strength": 0.97, "foot_pad": 18.0 if _outdoors else 10.0, "prio": prio
			})
		if st.p_weight > 0.005:
			p_candidates.append({
				"id": aid, "foot": foot, "weight": float(st.p_weight),
				"rscale": 0.96,
				"h": h, "strength": 0.94, "foot_pad": 14.0 if _outdoors else 8.0, "prio": prio
			})

		# Update pixel-exact behind-building silhouette + grounded foot ring
		var sil_alpha := float(st.sil_weight) * clampf(1.0 - float(st.b_weight), 0.0, 1.0)
		if sil_alpha > 0.01 and not b_occ.is_empty():
			_sync_silhouette(aid, actor, item.get("record", {}), b_occ, sil_alpha)
		else:
			_hide_silhouette(aid)

	# Hide silhouettes for actors no longer visible/present
	for old_id in _silhouettes.keys():
		if not seen_ids.has(old_id):
			_hide_silhouette(old_id)

	var sort_prio := func(a: Dictionary, b: Dictionary) -> bool: return float(a.prio) < float(b.prio)
	b_candidates.sort_custom(sort_prio)
	t_candidates.sort_custom(sort_prio)
	p_candidates.sort_custom(sort_prio)

	_building_slots = b_candidates.slice(0, MAX_SHADER_ACTORS)
	_tree_slots = t_candidates.slice(0, MAX_SHADER_ACTORS)
	_prop_slots = p_candidates.slice(0, MAX_SHADER_ACTORS)

	_apply_slots(_building_mat, _building_slots)
	_apply_slots(_tree_mat, _tree_slots)
	_apply_slots(_prop_mat, _prop_slots)
	for cm in _custom_mats:
		if is_instance_valid(cm):
			_apply_slots(cm, _prop_slots)

func _apply_slots(mat: ShaderMaterial, slots: Array[Dictionary]) -> void:
	var pos_arr := PackedVector4Array()
	var shp_arr := PackedVector4Array()
	pos_arr.resize(MAX_SHADER_ACTORS)
	shp_arr.resize(MAX_SHADER_ACTORS)
	var n := mini(slots.size(), MAX_SHADER_ACTORS)
	for i in MAX_SHADER_ACTORS:
		if i < n:
			var sl := slots[i]
			pos_arr[i] = Vector4(sl.foot.x, sl.foot.y, float(sl.weight), float(sl.rscale))
			shp_arr[i] = Vector4(float(sl.h), float(sl.strength), float(sl.foot_pad), 0.0)
		else:
			pos_arr[i] = Vector4(-99999.0, -99999.0, 0.0, 1.0)
			shp_arr[i] = Vector4(100.0, 0.0, 14.0, 0.0)
	mat.set_shader_parameter("actor_count", n)
	mat.set_shader_parameter("actor_pos", pos_arr)
	mat.set_shader_parameter("actor_shape", shp_arr)

func _get_or_create_silhouette(aid: String) -> Dictionary:
	if _silhouettes.has(aid):
		return _silhouettes[aid]
	var holder := Node2D.new()
	holder.name = "Sil_" + aid
	holder.visible = false
	_silhouette_root.add_child(holder)

	var ring_mat := ShaderMaterial.new()
	ring_mat.shader = SILHOUETTE_SHADER
	ring_mat.set_shader_parameter("is_ring", 1.0)
	ring_mat.set_shader_parameter("occ_tex_0", _blank_tex)
	ring_mat.set_shader_parameter("occ_tex_1", _blank_tex)

	var ring := Sprite2D.new()
	ring.texture = _foot_ring_tex
	ring.material = ring_mat
	ring.position = Vector2(0.0, 1.0)
	ring.z_index = -1
	holder.add_child(ring)

	var body_mat := ShaderMaterial.new()
	body_mat.shader = SILHOUETTE_SHADER
	body_mat.set_shader_parameter("is_ring", 0.0)
	body_mat.set_shader_parameter("occ_tex_0", _blank_tex)
	body_mat.set_shader_parameter("occ_tex_1", _blank_tex)

	var body := Sprite2D.new()
	body.centered = false
	body.material = body_mat
	holder.add_child(body)

	var rec := {"holder": holder, "body": body, "ring": ring, "body_mat": body_mat, "ring_mat": ring_mat}
	_silhouettes[aid] = rec
	return rec

func _sync_silhouette(aid: String, actor: CharacterActor, record: Dictionary, occ_hits: Array[Dictionary], alpha: float) -> void:
	var src_sp: Sprite2D = null
	if actor.visual != null and actor.visual.visible and actor.visual._sprite != null and actor.visual._sprite.visible:
		src_sp = actor.visual._sprite
	elif record.has("silhouette") and record.silhouette is Sprite2D and is_instance_valid(record.silhouette) and record.silhouette.visible:
		src_sp = record.silhouette
	if src_sp == null or src_sp.texture == null:
		_hide_silhouette(aid)
		return

	var rec := _get_or_create_silhouette(aid)
	var holder: Node2D = rec.holder
	var body: Sprite2D = rec.body
	var ring: Sprite2D = rec.ring
	holder.visible = true
	holder.global_position = actor.global_position

	body.texture = src_sp.texture
	body.centered = src_sp.centered
	body.offset = src_sp.offset
	body.scale = src_sp.scale
	body.position = src_sp.global_position - actor.global_position
	body.flip_h = src_sp.flip_h
	body.region_enabled = src_sp.region_enabled
	body.region_rect = src_sp.region_rect

	var ring_scale := clampf(actor.sprite_scale / 0.46, 0.58, 1.15) * 0.68
	ring.scale = Vector2.ONE * ring_scale

	for mat: ShaderMaterial in [rec.body_mat, rec.ring_mat]:
		mat.set_shader_parameter("silhouette_alpha", alpha)
		for idx in 2:
			if idx < occ_hits.size() and not occ_hits[idx].entry.is_polygon:
				var osp: Sprite2D = occ_hits[idx].entry.node
				if is_instance_valid(osp) and osp.texture != null:
					mat.set_shader_parameter("occ_tex_%d" % idx, osp.texture)
					mat.set_shader_parameter("occ_pos_%d" % idx, osp.global_position)
					mat.set_shader_parameter("occ_offset_%d" % idx, osp.offset)
					mat.set_shader_parameter("occ_scale_%d" % idx, osp.global_scale)
					mat.set_shader_parameter("occ_size_%d" % idx, osp.texture.get_size())
					mat.set_shader_parameter("occ_active_%d" % idx, 1.0)
					continue
			mat.set_shader_parameter("occ_tex_%d" % idx, _blank_tex)
			mat.set_shader_parameter("occ_active_%d" % idx, 0.0)

func _hide_silhouette(aid: String) -> void:
	if _silhouettes.has(aid):
		var holder: Node2D = _silhouettes[aid].holder
		if is_instance_valid(holder):
			holder.visible = false

# Mirror the exact shader capsule+foot-oval evaluation on CPU so mouse hit-testing
# and automated visual assertions agree 100% with the rendered pixels!
func _smin(a: float, b: float, k: float) -> float:
	var h := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, h) - k * h * (1.0 - h)

func _effective_occluder_alpha(entry: Dictionary, world_pt: Vector2) -> float:
	var node: CanvasItem = entry.node
	if not is_instance_valid(node) or not node.is_visible_in_tree():
		return 0.0
	var tex_a := 0.0
	var uv := Vector2(0.5, 0.5)
	if entry.is_polygon:
		var poly: Polygon2D = node
		if not Geometry2D.is_point_in_polygon(poly.to_local(world_pt), poly.polygon):
			return 0.0
		tex_a = 1.0
	else:
		var sp: Sprite2D = node
		if not _sprite_opaque_at(sp, world_pt):
			return 0.0
		tex_a = 1.0
		if sp.texture != null:
			var sz := sp.texture.get_size()
			if sz.x > 0.0 and sz.y > 0.0:
				uv = (sp.to_local(world_pt) - sp.offset) / sz

	var kind: int = entry.kind
	var slots := _building_slots if kind == KIND_BUILDING else (_tree_slots if kind == KIND_TREE else _prop_slots)
	var pivot_y := _occluder_pivot_y(entry)
	var base_uv := 0.78 if kind == KIND_BUILDING else (0.68 if kind == KIND_TREE else 0.80)
	var fin := 0.74 if kind == KIND_BUILDING else (0.78 if kind == KIND_TREE else 0.74)
	var fout := 1.16 if kind == KIND_BUILDING else (1.24 if kind == KIND_TREE else 1.14)

	var max_cut := 0.0
	for sl in slots:
		var weight := float(sl.weight)
		if weight <= 0.001:
			continue
		var foot: Vector2 = sl.foot
		var depth_gap := pivot_y - foot.y
		if depth_gap <= 0.5:
			continue
		var depth_fade := smoothstep(0.5, 10.0, depth_gap)
		var h := maxf(float(sl.h), 40.0)
		var strength := float(sl.strength)
		var foot_pad := float(sl.foot_pad)
		var rscale := maxf(float(sl.rscale), 0.5)

		var rx_body := h * 0.34 * rscale
		var seg_top := foot.y - h * 0.88
		var seg_bot := foot.y - h * 0.14
		var cap_pt := Vector2(foot.x, clampf(world_pt.y, seg_top, seg_bot))
		var dv_b := (world_pt - cap_pt) / Vector2(rx_body, rx_body * 1.06)
		var d_body := dv_b.length()

		var rx_foot := h * 0.48 * rscale
		var ry_foot := rx_foot * 0.48
		var dv_f := (world_pt - Vector2(foot.x, foot.y + 3.0)) / Vector2(rx_foot, ry_foot)
		var d_foot := dv_f.length()

		var d := _smin(d_body, d_foot, 0.22)
		if kind == KIND_TREE:
			d += 0.065 * sin(world_pt.x * 0.14 + world_pt.y * 0.08) * cos(world_pt.y * 0.16 - world_pt.x * 0.06)

		var protect := 1.0
		if kind == KIND_BUILDING:
			protect *= (1.0 - smoothstep(foot.y + foot_pad, foot.y + foot_pad + 18.0, world_pt.y))
			var plinth_guard := 1.0 - smoothstep(base_uv, minf(1.0, base_uv + 0.10), uv.y) * smoothstep(38.0, 95.0, depth_gap)
			protect *= lerpf(0.25, 1.0, plinth_guard)
		elif kind == KIND_TREE:
			var in_trunk_x := 1.0 - smoothstep(0.14, 0.26, absf(uv.x - 0.50))
			var in_trunk_y := smoothstep(base_uv - 0.06, base_uv + 0.06, uv.y)
			var trunk_mask := in_trunk_x * in_trunk_y * smoothstep(28.0, 72.0, depth_gap)
			protect *= (1.0 - trunk_mask)
		else:
			protect *= (1.0 - smoothstep(foot.y + foot_pad, foot.y + foot_pad + 16.0, world_pt.y))

		var hole := (1.0 - smoothstep(fin, fout, d)) * weight * depth_fade * protect
		max_cut = maxf(max_cut, hole * strength)

	return tex_a * clampf(1.0 - max_cut, 0.0, 1.0)

func register_pointer_face(face: Polygon2D) -> void:
	_pointer_faces.append(face)

func hides_actor(world_pt: Vector2, feet_y: float) -> bool:
	for face in _pointer_faces:
		if is_instance_valid(face) and face.is_visible_in_tree() and face.global_position.y > feet_y:
			if Geometry2D.is_point_in_polygon(face.to_local(world_pt), face.polygon):
				return true
	return is_point_occluded_by_solid(world_pt, feet_y)

# Returns true when a solid (un-cutaway) building/shed/prop genuinely hides world_pt
# in front of target_y — preventing click-through-walls on hidden NPC bodies or distant doorways.
func is_point_occluded_by_solid(world_pt: Vector2, target_y: float, min_depth_gap := 1.5, include_trees := false) -> bool:
	for entry in _occluders:
		if not include_trees and entry.kind == KIND_TREE:
			continue
		var pivot_y := _occluder_pivot_y(entry)
		if pivot_y <= target_y + min_depth_gap:
			continue
		if _effective_occluder_alpha(entry, world_pt) >= 0.55:
			return true
	return false

# Inspection helper for reproducible visual & behavioral assertions (unit tests & E2E).
func get_actor_occlusion_state(actor_id: String) -> Dictionary:
	var st: Dictionary = _actor_states.get(actor_id, {})
	if st.is_empty():
		return {"present": false, "occluded": false}
	var foot: Vector2 = st.get("foot", Vector2.ZERO)
	var h := float(st.get("height", 100.0))
	var chest_pt := foot + Vector2(0.0, -h * 0.50)
	var feet_pt := foot + Vector2(0.0, -2.0)
	var max_eff_chest := 0.0
	var max_eff_feet := 0.0
	var solid_front_wall_alpha := 1.0
	for entry in _occluders:
		var pivot_y := _occluder_pivot_y(entry)
		if pivot_y <= foot.y + 1.0:
			continue
		max_eff_chest = maxf(max_eff_chest, _effective_occluder_alpha(entry, chest_pt))
		max_eff_feet = maxf(max_eff_feet, _effective_occluder_alpha(entry, feet_pt))
		# Sample building front/base below actor's foot plane (should stay solid!)
		if entry.kind == KIND_BUILDING and not entry.is_polygon:
			var sp: Sprite2D = entry.node
			var front_pt := Vector2(foot.x, minf(pivot_y + 10.0, foot.y + 72.0))
			if _sprite_opaque_at(sp, front_pt):
				solid_front_wall_alpha = minf(solid_front_wall_alpha, _effective_occluder_alpha(entry, front_pt))
		elif entry.kind == KIND_TREE and not entry.is_polygon:
			var sp_t: Sprite2D = entry.node
			var trunk_pt := sp_t.global_position + Vector2(0.0, -34.0)
			if _sprite_opaque_at(sp_t, trunk_pt):
				solid_front_wall_alpha = minf(solid_front_wall_alpha, _effective_occluder_alpha(entry, trunk_pt))
	var sil_visible := false
	if _silhouettes.has(actor_id):
		var holder: Node2D = _silhouettes[actor_id].holder
		sil_visible = is_instance_valid(holder) and holder.visible
	return {
		"present": true,
		"occluded": bool(st.get("occluded", false)),
		"occluder_kind": int(st.get("occluder_kind", -1)),
		"occluder_name": String(st.get("occluder_name", "")),
		"building_cutaway": float(st.get("b_weight", 0.0)),
		"tree_cutaway": float(st.get("t_weight", 0.0)),
		"prop_cutaway": float(st.get("p_weight", 0.0)),
		"silhouette_weight": float(st.get("sil_weight", 0.0)),
		"silhouette_visible": sil_visible,
		"effective_alpha_chest": max_eff_chest,
		"effective_alpha_feet": max_eff_feet,
		"foreground_base_alpha": solid_front_wall_alpha
	}

func get_occluder_count() -> int:
	return _occluders.size()
