extends ExplorationScene

# Shared by the Huaiyin street, shops and residential courtyard.
const BowlRack := preload("res://scripts/world/huaiyin_bowl_rack.gd")
const HUAIYIN_ART := "res://assets/art_han25d/huaiyin_hd/"
const ResidentArt := preload("res://scripts/world/huaiyin_resident_art.gd")
# Dedicated street assets are local to this vertical slice.
const LOCAL_IDLE := {
	"potter": "SW", "potter_daughter": "SW", "drug_porter": "SW",
	"rope": "SW", "porter": "NE", "forge_master": "SW",
	"mill": "SW", "heer": "SW", "writer": "SW", "watch_west": "NE", "axle": "SW", "loom": "SW"
}
var _facades: Array[Sprite2D] = []
var _locals: Dictionary = {}
var _street := false
var _dye: Shader
const DistrictMap := preload("res://scripts/world/huaiyin_map.gd")
var _map: DistrictMap
var _speaker: CharacterActor
const STREET_ZOOM := 1.55
func _zoom() -> float:
	return STREET_ZOOM if _street else 2.32

func _path_pitch() -> int:
	return 20 if _street else 8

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
	hud.menu_modal.map_button.show()
	hud.menu_modal.map_button.pressed.connect(func():
		hud.close_modals()
		_map.enabled = true
	)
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

func _speaker_position(speaker: String) -> Vector2:
	var actor := player
	if speaker != player.display_name and is_instance_valid(_speaker) and _speaker.visible:
		if speaker.is_empty() or speaker.contains(_speaker.display_name) or _speaker.display_name.contains(speaker):
			actor = _speaker
	return get_canvas_transform() * (actor.position - Vector2(0, actor.sprite_scale * 219))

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
	door.sign_caption = words
	door.sign_offset = offset
	door.sign_world_pos = center
	door.anchor = center + Vector2(0, 15.0 / _zoom())

func npc_quest_badge(id: String) -> String:
	var f := GameState.world_flags
	var stage := GameState.quest_stage
	# Main quest indicators (only for current visible main steps; never spoil unrevealed roles)
	if id == "elder_zhou" and (stage == 0 or stage == 3):
		return "main"
	if id == "xu_chu" and stage == 1 and not GameState.has_hero("xu_chu"):
		return "main"
	if id == "tiezhua_xiong" and stage == 2 and GameState.current_scene == "gudu_ford":
		return "main"
	if id == "heer" and f.get("ford_rescue_pending", false):
		return "main"
	# Side quest indicators (only open town errands or already-discovered side chains)
	var stamp: String = f.get("potter_stamp", "")
	if id == "potter_daughter" and (stamp in ["heard", "sample"] or f.get("huaiyin_potter_guest", "") == "noticed"):
		return "side"
	if id == "potter" and stamp == "sample":
		return "side"
	if not GameState.claimed_rewards.has("huaiyin_perilla"):
		var has_seed := GameState.has_item("perilla_seed")
		var seed_ok := bool(f.get("seed_checked", false))
		if id == "seeds" and not has_seed:
			return "side"
		if id == "apprentice" and has_seed and not seed_ok:
			return "side"
		if id == "weigher" and has_seed and seed_ok:
			return "side"
	var axle_state: String = f.get("axle_return", "")
	if stage >= 4 and GameState.is_in_battle_squad("xu_chu"):
		if id == "axle" and axle_state in ["", "measured"]:
			return "side"
		if id == "forge_master" and axle_state == "asked":
			return "side"
	var ls: Dictionary = f.get("huaiyin_home_letter", {})
	if stage >= 3 and not ls.is_empty() and not ls.has("delivered"):
		if id == "heer" and (not ls.has("asked") or (ls.has("folded") and not ls.has("route"))):
			return "side"
		if id == "writer" and not ls.has("paper"):
			return "side"
		if id == "loom" and not ls.has("thread"):
			return "side"
		if id == "refugee_woman" and ls.has("route"):
			return "side"
	if id == "tea_runner" and f.get("night_soup_heard", false) and not f.get("huaiyin_tavern_knock", false):
		return "side"
	if id == "liu_erniang" and stage < 3 and f.has("ford_terms") and not GameState.has_item("aged_herbal_wine") and not GameState.collected_spots.has("liu_herbal_wine"):
		return "side"
	var hm: Dictionary = f.get("huaiyin_herb_market", {}) if typeof(f.get("huaiyin_herb_market", null)) == TYPE_DICTIONARY else {}
	if not hm.is_empty() and bool(hm.get("known", false)) and String(hm.get("status", "")) == "":
		var spots: Dictionary = hm.get("spots", {}) if typeof(hm.get("spots", null)) == TYPE_DICTIONARY else {}
		var clean_n := 0
		var damp_n := 0
		for q in spots.values():
			if String(q) == "clean": clean_n += 1
			elif String(q) == "damp": damp_n += 1
		if id == "weigher" and (clean_n >= 2 or clean_n + damp_n == 0):
			return "side"
		if id == "apprentice" and damp_n > 0:
			return "side"
	var la: Dictionary = f.get("huaiyin_ledger_audit", {}) if typeof(f.get("huaiyin_ledger_audit", null)) == TYPE_DICTIONARY else {}
	if not la.is_empty() and bool(la.get("started", false)) and String(la.get("status", "")) == "":
		var clues: Dictionary = la.get("clues", {}) if typeof(la.get("clues", null)) == TYPE_DICTIONARY else {}
		if id == "writer" and (clues.size() >= 3 or int(la.get("step", 0)) >= 1):
			return "side"
		if id in ["mill", "porter", "axle"] and not bool(clues.get(id, false)):
			return "side"
	return ""

func _street_exit(id: String, bg: Sprite2D) -> void:
	# All three cutaways share the same sill. Join the main floor to the door.
	walkable_polygons.append(PackedVector2Array([Vector2(499,481), Vector2(567,505), Vector2(526,594), Vector2(485,572)]))
	var at := Vector2(508, 574)
	add_portal(id, Rect2(at - Vector2(33, 30), Vector2(66, 60)), "返回镇街")
	var door: Dictionary = portals.back()
	door.landing = at
	door.hit = Rect2(434, 494, 118, 148)
	_mark_threshold(door, "返回镇街", Vector2(-19, 37))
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

func _unhandled_input(event: InputEvent) -> void:
	if dialogue.is_open() or hud.is_modal_open():
		return
	var back: bool = _map.enabled and ((event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT) or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE))
	if back or (event is InputEventKey and event.pressed and not event.echo and event.keycode == Preferences.keys.map):
		_clear_navigation()
		_map.enabled = not _map.enabled
		get_viewport().set_input_as_handled()
		return
	super._unhandled_input(event)

func _process(delta: float) -> void:
	super._process(delta)
	if not is_inside_tree():
		return
	var exploring := not dialogue.is_open() and not hud.is_modal_open()
	for door in portals:
		if door.has("sign") and is_instance_valid(door.sign):
			door.sign.visible = exploring

	if not _facades.is_empty():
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
	var dedicated := LOCAL_IDLE.has(id) or ResidentArt.has_actor(id)
	if dedicated:
		# Only use the real directions in the asset manifest; no fake SE or mirroring.
		if ResidentArt.has_actor(id):
			skin = ResidentArt.skin_id(id)
			dir = ResidentArt.native_direction(id)
			# Preserve each encounter's established apparent scale; the new
			# full-body frames have a comparable visible height and true footpoint.
		else:
			skin = "huaiyin_axle_labor" if id == "axle" and _street else "huaiyin_" + id
			dir = LOCAL_IDLE[id]
			scale_v = 0.45 if _street else 0.31
		var frames: Dictionary = DirectionalSprite2D.load_manifest().characters[skin].idle
		path = frames[dir].path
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
