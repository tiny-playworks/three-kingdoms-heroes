class_name WorldMarkersOverlay
extends CanvasLayer

# Crisp screen-space overlay for:
# 1. Floating entrance/exit icons with concise labels (no permanent "按 E" text).
# 2. Readable NPC overhead nameplates with automatic overlap avoidance and optional
#    non-spoiler main/side quest badges.

var _scene: ExplorationScene
var _canvas: _MarkerCanvas

func _init(owner_scene: ExplorationScene) -> void:
	_scene = owner_scene
	layer = 10

func _ready() -> void:
	_canvas = _MarkerCanvas.new(_scene)
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)


func name_at(screen: Vector2) -> String:
	if _canvas.visible:
		for id in _canvas._name_rects:
			if _canvas._name_rects[id].has_point(screen):
				return id
	return ""

class _MarkerCanvas extends Control:
	var scene: ExplorationScene
	var _time: float = 0.0
	var _font: Font
	var _title_font: Font
	var _name_rects: Dictionary = {}
	var _portal_rects: Dictionary = {}

	func _init(owner_scene: ExplorationScene) -> void:
		scene = owner_scene
		_font = UITheme.get_body_font()
		_title_font = UITheme.get_title_font()

	func _process(delta: float) -> void:
		_time += delta
		var show_markers := is_instance_valid(scene) \
			and is_instance_valid(scene.player) \
			and not scene.dialogue.is_open() \
			and not scene.hud.is_modal_open()
		visible = show_markers
		if visible:
			queue_redraw()

	func _portal_kind(portal_id: String) -> String:
		if portal_id.begins_with("enter_"):
			return "enter"
		if portal_id in ["exit_to_overworld", "exit_south_gate", "exit_north_gate", "go_gudu_battle", "road"]:
			return "road"
		return "exit"

	func _clean_portal_caption(door: Dictionary) -> String:
		var raw := String(door.get("sign_caption", door.get("label", "")))
		for ch in ["↖", "↗", "↙", "↘", "↓", "↑", "←", "→"]:
			raw = raw.replace(ch, "")
		raw = raw.strip_edges()
		if raw.is_empty():
			raw = String(door.get("label", "出入口"))
		return raw

	func _npc_head_offset(actor: CharacterActor) -> float:
		var id := actor.actor_id
		if id == "refugee_woman" or id == "writer":
			return actor.sprite_scale * 176.0
		if id.begins_with("cartman_") and GameState.quest_stage < 3:
			return actor.sprite_scale * 170.0
		if id == "cartman_mancang" and GameState.world_flags.has("ford_west"):
			return actor.sprite_scale * 276.0
		# Indoor scaled actors (~0.31-0.33) sit slightly taller relative to foot pivot.
		return actor.sprite_scale * (258.0 if actor.sprite_scale < 0.38 else 234.0)

	func _draw() -> void:
		if not is_instance_valid(scene) or not is_instance_valid(scene.player):
			return
		var vp := get_viewport_rect().size
		var xform := scene.get_canvas_transform()
		var inv_xform := xform.affine_inverse()
		var mouse_world := scene.make_canvas_position_local(get_viewport().get_mouse_position())
		var hovered := scene._pointer_entity(mouse_world)
		var hovered_door_id := String(hovered.get("id", "")) if hovered.get("door", false) else ""
		var hovered_npc_id := String(hovered.get("id", "")) if (not hovered.get("door", false) and hovered.get("node", null) != null) else ""

		var occupied: Array[Rect2] = []
		_portal_rects.clear()
		_name_rects.clear()

		# 1. Floating entrance / exit icons (drawn first; nameplates avoid them).
		var door_idx := 0
		for door in scene.portals:
			var kind := _portal_kind(String(door.id))
			var base_world: Vector2 = door.get("sign_world_pos", door.get("landing", Rect2(door.rect).get_center()) + Vector2(door.get("sign_offset", Vector2.ZERO)))
			var sp := xform * base_world
			if sp.x < -80 or sp.x > vp.x + 80 or sp.y < -60 or sp.y > vp.y + 60:
				door.erase("marker_rect")
				door_idx += 1
				continue
			var bob := sin(_time * 2.4 + float(door_idx) * 1.15) * 2.4
			var caption := _clean_portal_caption(door)
			var text_sz := _font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
			var icon_w := 18.0
			var pad_x := 8.0
			var pill_w := pad_x * 2.0 + icon_w + 5.0 + text_sz.x
			var pill_h := 24.0
			var min_y := 10.0 if scene.hud.quiet_street else 58.0
			var base_rect := Rect2(Vector2(sp.x - pill_w * 0.5, sp.y - pill_h * 0.5), Vector2(pill_w, pill_h))
			base_rect.position.x = clampf(base_rect.position.x, 8.0, vp.x - pill_w - 8.0)
			base_rect.position.y = clampf(base_rect.position.y, min_y, vp.y - pill_h - 10.0)
			var rect := Rect2(Vector2(base_rect.position.x, clampf(base_rect.position.y + bob, min_y, vp.y - pill_h - 8.0)), Vector2(pill_w, pill_h))

			var active: bool = hovered_door_id == String(door.id) or scene._in_doorway(door, scene.player.position, 4.0)
			_draw_portal_badge(rect, kind, caption, active)
			occupied.append(base_rect.grow(3.0))
			_portal_rects[String(door.id)] = base_rect
			# Store stable (non-bobbing) world-space hit rect grown slightly so clicks never miss on bob oscillation.
			var hit_scr := base_rect.grow(4.0)
			var tl := inv_xform * hit_scr.position
			var br := inv_xform * hit_scr.end
			door["marker_rect"] = Rect2(tl, br - tl).abs()
			door_idx += 1

		# 2. NPC overhead nameplates with automatic overlap avoidance.
		var items: Array[Dictionary] = []
		for it in scene.interactables:
			var actor = it.get("node", null)
			# A plate clamped to the viewport edge can otherwise steal clicks
			# on an exposed work surface while its owner is still off screen.
			if GameState.current_scene == "huaiyin_town" and actor == null and it.has("silhouette"):
				var prop: Sprite2D = it.silhouette
				if prop.is_visible_in_tree():
					var area := (prop.get_global_transform_with_canvas() * prop.get_rect()).grow(3.0)
					if not occupied.has(area):
						occupied.append(area)
			if not is_instance_valid(actor) or not actor.is_visible_in_tree():
				continue
			var head_world: Vector2 = actor.position - Vector2(0.0, _npc_head_offset(actor))
			if it.has("silhouette") and not actor.visual.visible:
				var pose: Sprite2D = it.silhouette
				head_world.y = pose.global_position.y + pose.get_rect().position.y * pose.global_scale.y - 7.0
			var sp := xform * head_world
			if GameState.current_scene == "huaiyin_town" and (sp.x < -24 or sp.x > vp.x + 24):
				continue
			if sp.x < -90 or sp.x > vp.x + 90 or sp.y < -40 or sp.y > vp.y + 40:
				continue
			# On the ford the foreground driver can otherwise label the face of
			# a kneeling driver behind him. Reserve the visible head area first.
			if GameState.current_scene == "gudu_ford":
				occupied.append(Rect2(sp + Vector2(-22,5),Vector2(44,49)))
			var title := String(actor.display_name).strip_edges()
			if title.is_empty():
				continue
			var badge := ""
			if scene.has_method("npc_quest_badge"):
				badge = String(scene.call("npc_quest_badge", String(it.id)))
			items.append({
				"id": String(it.id),
				"title": title,
				"badge": badge,
				"sp": sp,
				"hovered": hovered_npc_id == String(it.id)
			})

		items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if absf(a.sp.y - b.sp.y) > 4.0:
				return a.sp.y > b.sp.y
			return a.sp.x < b.sp.x
		)

		for item in items:
			var title: String = item.title
			var badge: String = item.badge
			var font_size := 16 if GameState.current_scene.begins_with("xuchang_") else 13
			var text_sz := _font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
			var badge_w := 22.0 if not badge.is_empty() else 0.0
			var pad_x := 7.0
			var pill_w := pad_x * 2.0 + badge_w + text_sz.x
			var pill_h := font_size + 8.0
			var min_y := 10.0 if scene.hud.quiet_street else 58.0
			var rect := Rect2(Vector2(item.sp.x - pill_w * 0.5, item.sp.y - pill_h - 4.0), Vector2(pill_w, pill_h))
			rect.position.x = clampf(rect.position.x, 8.0, vp.x - pill_w - 8.0)
			rect.position.y = clampf(rect.position.y, min_y, vp.y - pill_h - 8.0)

			# Resolve overlaps with portals and previously placed nameplates.
			for _pass in 6:
				var bumped := false
				for used in occupied:
					if rect.intersects(used):
						var up_y := used.position.y - pill_h - 3.0
						if up_y >= min_y:
							rect.position.y = up_y
						else:
							var shift_x := used.end.x + 4.0 if rect.get_center().x >= used.get_center().x else used.position.x - pill_w - 4.0
							rect.position.x = clampf(shift_x, 8.0, vp.x - pill_w - 8.0)
						bumped = true
						break
				if not bumped:
					break

			_draw_npc_plate(rect, title, badge, bool(item.hovered), font_size)
			occupied.append(rect.grow(2.0))
			_name_rects[String(item.id)] = rect

	func _draw_portal_badge(rect: Rect2, kind: String, caption: String, active: bool) -> void:
		var bg := Color("1a2f38ee") if active else Color("14222ad6")
		var border := Color("ffe294") if active else (Color("d7b56d") if kind == "enter" else (Color("7fd9bd") if kind == "exit" else Color("ebb663")))
		var accent := Color("ffe59e") if kind == "enter" else (Color("8cf0cf") if kind == "exit" else Color("ffd27d"))
		# Subtle downward pointer tick anchored to the doorway/exit
		var tip := Vector2(rect.get_center().x, rect.end.y)
		draw_colored_polygon(PackedVector2Array([tip + Vector2(-4, -1), tip + Vector2(4, -1), tip + Vector2(0, 4)]), border)
		draw_rect(rect, bg, true)
		draw_rect(rect, border, false, 1.6 if active else 1.2)

		# Crisp classical vector icon on left
		var ic := Vector2(rect.position.x + 15.0, rect.get_center().y)
		if kind == "enter":
			# Miniature Han doorway / pitched eave + gate pillars
			draw_polyline(PackedVector2Array([ic + Vector2(-7, -2), ic + Vector2(0, -6.5), ic + Vector2(7, -2)]), accent, 1.7, true)
			draw_line(ic + Vector2(-4.5, -2.5), ic + Vector2(-4.5, 5.5), accent, 1.5)
			draw_line(ic + Vector2(4.5, -2.5), ic + Vector2(4.5, 5.5), accent, 1.5)
			draw_rect(Rect2(ic + Vector2(-2, 0), Vector2(4, 5.5)), Color(accent.r, accent.g, accent.b, 0.45), true)
		elif kind == "exit":
			# Clean step-out doorway + outward arrow
			draw_polyline(PackedVector2Array([ic + Vector2(-5.5, -5.5), ic + Vector2(1.5, -5.5), ic + Vector2(1.5, 5.5), ic + Vector2(-5.5, 5.5)]), accent, 1.5, true)
			draw_line(ic + Vector2(-2.0, 0.0), ic + Vector2(6.0, 0.0), accent, 1.6)
			draw_polyline(PackedVector2Array([ic + Vector2(3.0, -3.2), ic + Vector2(6.2, 0.0), ic + Vector2(3.0, 3.2)]), accent, 1.6, true)
		else:
			# Road / travel directional chevron badge
			draw_polyline(PackedVector2Array([ic + Vector2(-5.5, -4.5), ic + Vector2(0.0, 0.0), ic + Vector2(-5.5, 4.5)]), accent, 1.6, true)
			draw_polyline(PackedVector2Array([ic + Vector2(0.5, -4.5), ic + Vector2(6.0, 0.0), ic + Vector2(0.5, 4.5)]), accent, 1.6, true)

		var text_pos := Vector2(rect.position.x + 28.0, rect.position.y + 16.5)
		draw_string_outline(_font, text_pos, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, Color(0.07, 0.09, 0.11, 0.92))
		draw_string(_font, text_pos, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("fff4d6") if active else Color("f2e3c2"))

	func _draw_npc_plate(rect: Rect2, title: String, badge: String, hovered: bool, font_size: int) -> void:
		var bg := Color("20343ef0") if hovered else Color("131f27d2")
		var border := Color("f7d883") if hovered else Color("a68d64aa")
		draw_rect(rect, bg, true)
		draw_rect(rect, border, false, 1.4 if hovered else 1.0)
		var text_x := rect.position.x + 7.0
		if not badge.is_empty():
			var is_main := badge == "main"
			var b_rect := Rect2(rect.position + Vector2(4.0, 3.0), Vector2(16.0, rect.size.y - 6.0))
			draw_rect(b_rect, Color("8f291c") if is_main else Color("1f5d4e"), true)
			draw_rect(b_rect, Color("f6d482") if is_main else Color("9de3ca"), false, 1.0)
			var b_char := "主" if is_main else "支"
			draw_string(_font, Vector2(b_rect.position.x + 2.5, rect.position.y + rect.size.y * 0.5 + 4.0), b_char, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("fff2ca") if is_main else Color("e4fff4"))
			text_x += 20.0
		var text_pos := Vector2(text_x, rect.position.y + font_size + 2.0)
		draw_string_outline(_font, text_pos, title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color(0.06, 0.08, 0.10, 0.92))
		draw_string(_font, text_pos, title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("fff5d8") if hovered else Color("f0e2c4"))
