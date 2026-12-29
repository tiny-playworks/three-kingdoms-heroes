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
var hud: HudOverlay
var dialogue: DialogueBox

var interaction_range := 140.0
var approach_distance := 62.0
var arrival_tolerance := 14.0
var move_speed: float = 250.0
var click_target: Vector2 = Vector2(-1, -1)
var pending_interact_id: String = ""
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

	fg_layer = Node2D.new()
	fg_layer.name = "ForegroundOverlay"
	fg_layer.z_index = 15
	add_child(fg_layer)

	hud = HudOverlay.new()
	add_child(hud)
	hud.banter_requested.connect(trigger_party_banter)
	hud.mentor_requested.connect(trigger_mentor_event)

	dialogue = DialogueBox.new()
	add_child(dialogue)
	dialogue.dialogue_opened.connect(func(): hud.set_toolbar_visible(false))
	dialogue.choice_selected.connect(func(cid: String):
		hud.set_toolbar_visible(true)
		if _handle_mentor_choice(cid):
			return
		if not _handle_banter_choice(cid):
			_on_dialogue_choice(cid)
	)
	dialogue.dialogue_finished.connect(func():
		hud.set_toolbar_visible(true)
		_on_dialogue_finished()
	)

	GameState.discover("place."+GameState.current_scene)
	_build_scene()
	_spawn_player()
	AudioManager.play_bgm("town_bgm")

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
# the steps lead to the same walkable landing, and only E crosses the door.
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
		pending_interact_id = ""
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
		var diff := click_target - player.position
		if diff.length() <= arrival_tolerance:
			click_target = Vector2(-1, -1)
			player.set_moving(false)
		else:
			_move_player(diff.limit_length(move_speed * delta))
	else:
		_cardinal_hold_timer = 0.0
		player.set_moving(false)

	GameState.player_pos = player.position
	if player.visual:
		GameState.player_dir = player.visual.logical_dir


func _move_player(step: Vector2, forced_dir: String = "") -> void:
	if forced_dir != "":
		player.set_facing_dir(forced_dir)
	else:
		player.set_facing_vec(step)
	var prev_pos := player.position
	var next_x := Vector2(clampf(player.position.x + step.x, map_bounds.position.x, map_bounds.position.x + map_bounds.size.x), player.position.y)
	if not _is_blocked(next_x):
		player.position.x = next_x.x
	var next_y := Vector2(player.position.x, clampf(player.position.y + step.y, map_bounds.position.y, map_bounds.position.y + map_bounds.size.y))
	if not _is_blocked(next_y):
		player.position.y = next_y.y
	# Prevent moonwalking in place when fully blocked by a building/obstacle wall!
	var moved_dist := prev_pos.distance_to(player.position)
	player.set_moving(moved_dist > 0.25)
	var surface := "wood" if GameState.current_scene == "zuiyue_tavern" else "dirt"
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
	if target.get("door",false):
		return "door"
	if target.node != null:
		return "grab_hand"
	if _hidden_unclaimed(target.id):
		return "pickup" if player.position.distance_to(target.pos) < interaction_range else "treasure"
	return "inspect"

func _pointer_entity(at: Vector2) -> Dictionary:
	var facade := {}
	for door in portals:
		if Rect2(door.rect).has_point(at) or (door.has("sign") and door.sign.visible and door.sign.get_rect().has_point(at)):
			return {"door": true, "id": door.id}
		if door.has("hit") and Rect2(door.hit).has_point(at):
			facade = {"door": true, "id": door.id}
	var closest := INF
	var picked := {}
	var prop := {}
	for it in interactables:
		if is_instance_valid(it.node) and not it.node.visible:
			continue
		if it.id == "shrine_scroll" or HIDDEN_REWARDS.has(it.id):
			if _hidden_unclaimed(it.id) and _object_hit(it,at):
				return it
			continue
		if it.has("silhouette"):
			if _object_hit(it,at):
				prop = it
			continue
		var pos: Vector2 = it.pos
		var aim: Vector2 = it.get("aim", pos if it.node == null else pos - Vector2(0, 35))
		var d := at.distance_to(aim)
		if d <= float(it.radius) and d < closest:
			closest = d
			picked = it
	return picked if not picked.is_empty() else (prop if not prop.is_empty() else facade)

func _unhandled_input(event: InputEvent) -> void:
	if dialogue.is_open() or hud.is_modal_open():
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		AudioManager.play_sfx("click")
		hud.toggle_menu()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var world_pt := make_canvas_position_local(event.position)
		_click_ring_pos = world_pt
		_click_ring_timer = 0.45
		queue_redraw()
		pending_interact_id = ""
		click_target = world_pt
		var picked := _pointer_entity(world_pt)
		if picked.get("door",false):
			for portal in portals:
				if portal.id == picked.id:
					if portal.has("landing"):
						pending_interact_id = portal.id
					click_target = portal.get("landing", Rect2(portal.rect).get_center())
					return
		elif not picked.is_empty():
			pending_interact_id = picked.id
			if _hidden_unclaimed(picked.id) and player.position.distance_to(picked.pos) < interaction_range:
				_interact_nearest()
				get_viewport().set_input_as_handled()
				return
			click_target = _approach_point(picked)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == Preferences.keys.interact:
			get_viewport().set_input_as_handled()
			_interact_nearest()

func _approach_point(it: Dictionary) -> Vector2:
	var p: Vector2 = it.pos
	return it.get("approach", p + p.direction_to(player.position) * approach_distance)

func _in_doorway(portal: Dictionary, pt: Vector2, margin := 0.0) -> bool:
	return Rect2(portal.rect).grow(5.0 + margin).has_point(pt) or (
		portal.has("landing") and pt.distance_to(portal.landing) < 22.0 + margin)

func _nearby_action() -> Dictionary:
	if not pending_interact_id.is_empty():
		var target := _find_action(pending_interact_id)
		if not target.is_empty() or click_target.x >= 0:
			return target
	return _find_action("")

func _find_action(focus: String) -> Dictionary:
	if _portal_grace_timer <= 0:
		for portal in portals:
			if (focus.is_empty() or focus == portal.id) and _in_doorway(portal, player.position):
				return {"id": portal.id, "hint": portal.label, "door": true, "anchor": portal.get("anchor", Rect2(portal.rect).get_center() - Vector2(0, 25))}
	var best := {}
	var best_dist := interaction_range
	for it in interactables:
		if not focus.is_empty() and focus != it.id:
			continue
		if it.node != null and (not is_instance_valid(it.node) or not it.node.visible):
			continue
		var d := player.position.distance_to(Vector2(it.pos))
		var preferred: bool = it.id == pending_interact_id and d < interaction_range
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
	click_target = Vector2(-1, -1)
	player.set_moving(false)
	if action.get("door", false):
		var portal_id := String(action.id)
		if portal_id.begins_with("enter_"):
			AudioManager.play_sfx("door_open")
		elif portal_id in ["exit_shop", "exit_forge", "exit_to_town", "exit_to_yard"]:
			AudioManager.play_sfx("door_close")
		_on_portal_entered(action.id)
	else:
		for candidate in interactables:
			if candidate.id == action.id and candidate.node != null:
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
		hud.show_toast("目前独自游历，结交名将同行后可随时开启【同行闲谈】。")
		return false
	_active_banter_id = String(b.get("id", ""))
	PartyBanter.mark_banter_seen(GameState, _active_banter_id)
	var lines: Array = PartyBanter.build_banter_lines(GameState, b)
	if lines.is_empty():
		return false
	AudioManager.play_sfx("click")
	dialogue.start_dialogue(lines)
	return true

func _handle_banter_choice(cid: String) -> bool:
	if not cid.begins_with("banter_med_"):
		return false
	var reward_key := "banter_reward_" + (_active_banter_id if _active_banter_id != "" else cid)
	var delta: Dictionary = {}
	var msg := ""
	if cid == "banter_med_wisdom":
		delta = {"wisdom": 2}
		msg = "同袍畅谈各有启发（智 +2，各阵营路线保持自由开放）"
	elif cid == "banter_med_benevolence":
		delta = {"benevolence": 2}
		msg = "同袍以民心为念达成默契（仁 +2，各阵营路线保持自由开放）"
	else:
		delta = {"courage": 2}
		msg = "同袍并肩破局意气风发（勇 +2，各阵营路线保持自由开放）"
	if GameState.claim_reward_once(reward_key, delta):
		AudioManager.play_sfx("fanfare")
		hud.show_toast(msg)
	else:
		hud.show_toast("同袍再度论道，彼此心意愈发相通。")
	return true

func _on_dialogue_finished() -> void:
	pass
