extends Control

signal selected(sid: String)
signal zoom_changed(level: float)

const SKY_PATH := "res://assets/art_han25d/ui/p0/star_chart.webp"
const SKY_FALLBACK := "res://assets/art_han25d/opening/s03_star_sky.webp"
var _bg_tex: Texture2D
const COLORS := {
	"learned": "e8c776",
	"learnable": "6bc2a9",
	"locked": "98aba8",
	"restricted": "c46d5b"
}
const STATES := {
	"learned": "已学",
	"learnable": "可学",
	"locked": "未足",
	"restricted": "受限"
}

var nodes := {}
var titles := {}
var statuses := {}
var branches := {}
var focus := ""
var route := {}
var current := ""
var hover := ""
var zoom := 1.0
var offset := Vector2.ZERO
var dragging := false
var start := Vector2.ZERO
var previous := Vector2.ZERO

func setup(member: Dictionary, sid: String, show_overview := true) -> void:
	current = sid
	nodes.clear()
	titles.clear()
	statuses.clear()
	branches.clear()
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	clip_contents = true
	if not mouse_exited.is_connected(_on_mouse_exited):
		mouse_exited.connect(_on_mouse_exited)
	var step := TAU / float(SkillTree.BRANCHES.size())
	var angle := -PI * 0.50
	for branch in SkillTree.BRANCHES:
		var rings: Array = SkillTree.BRANCHES[branch]
		titles[branch] = Vector2.from_angle(angle) * 0.355
		for n in rings.size():
			var ring: Array = rings[n]
			for j in ring.size():
				var shift := step * ((j + 0.5) / float(ring.size()) - 0.5) * 0.90
				var id: String = ring[j]
				branches[id] = branch
				nodes[id] = Vector2.from_angle(angle + shift) * (0.515 + n * 0.148)
				statuses[id] = SkillTree.evaluate_node(member, id, GameState.world_flags, GameState.inventory).status
		angle += step
	if show_overview:
		overview()
	elif nodes.has(sid):
		focus_node(sid)

func _on_mouse_exited() -> void:
	hover = ""
	queue_redraw()

func refresh_statuses(member: Dictionary) -> void:
	for id in nodes:
		statuses[id] = SkillTree.evaluate_node(member, id, GameState.world_flags, GameState.inventory).status
	queue_redraw()

func overview() -> void:
	focus = ""
	route.clear()
	_reset_view()

func reset_view() -> void:
	_reset_view()

func set_zoom_level(target_zoom: float) -> void:
	var next := clampf(target_zoom, 1.0, 3.5)
	if is_equal_approx(next, zoom):
		return
	var before := zoom
	zoom = next
	if zoom <= 1.001:
		offset = Vector2.ZERO
	else:
		offset = (offset * (zoom / maxf(before, 0.01))).clamp(-_scale_xy(), _scale_xy())
	zoom_changed.emit(zoom)
	queue_redraw()

func _reset_view() -> void:
	zoom = 1.0
	offset = Vector2.ZERO
	hover = ""
	dragging = false
	zoom_changed.emit(zoom)
	queue_redraw()

func select_node_only(id: String) -> void:
	if not nodes.has(id):
		return
	current = id
	if focus != "" and not route.has(id):
		focus = branches[id]
		_layout_route()
	elif focus != "" and size.x > 184 and size.y > 64 and not Rect2(Vector2.ZERO, size).grow_individual(-92, -32, -92, -32).has_point(position_of(id)):
		offset = -Vector2(route[id]) * _scale_xy()
	queue_redraw()

# A branch includes its immediate cross-school prerequisites. Their own
# ancestry is available by clicking through to their native branch.
func _depth(id: String) -> int:
	var n := 0
	if branches.get(id, "") == focus:
		for prev in DataRegistry.get_skill(id).get("prereqs", []):
			n = maxi(n, _depth(prev) + 1)
	return n

func _layout_route() -> void:
	route.clear()
	var levels: Array[Array] = []
	for id in nodes:
		if branches[id] != focus:
			continue
		var depth := _depth(id)
		while levels.size() <= depth:
			levels.append([])
		levels[depth].append(id)
		for prev in DataRegistry.get_skill(id).get("prereqs", []):
			if branches.get(prev, "") != focus and prev not in levels[0]:
				levels[0].append(prev)
	for col in levels.size():
		var ids := levels[col]
		for i in ids.size():
			var x := 0.0 if levels.size() == 1 else lerpf(-0.70, 0.70, float(col) / float(levels.size() - 1))
			var y := (i - (ids.size() - 1) * 0.5) * minf(0.76, 1.82 / float(maxi(1, ids.size())))
			route[ids[i]] = Vector2(x, y)
	_reset_view()

func _scale_xy() -> Vector2:
	var pad := Vector2(36, 32)
	var half := (size * 0.5 - pad).max(Vector2(60, 60))
	if focus.is_empty():
		var r := minf(half.x, half.y)
		return Vector2(r, r) * zoom
	return half * zoom

func position_of(id: String) -> Vector2:
	if focus != "" and route.has(id):
		return size * 0.5 + offset + Vector2(route[id]) * _scale_xy()
	return size * 0.5 + offset + Vector2(nodes.get(id, titles.get(id, Vector2.ZERO))) * _scale_xy()

func focus_branch(branch: String) -> void:
	if not SkillTree.BRANCHES.has(branch):
		return
	focus = branch
	_layout_route()
	queue_redraw()

func focus_node(id: String) -> void:
	if not nodes.has(id):
		return
	current = id
	if focus != branches[id]:
		focus = branches[id]
		_layout_route()
	elif size.x > 184 and size.y > 64 and not Rect2(Vector2.ZERO, size).grow_individual(-92, -32, -92, -32).has_point(position_of(id)):
		offset = -Vector2(route[id]) * _scale_xy()
	queue_redraw()

func _hit(p: Vector2) -> String:
	if focus != "":
		for id in route:
			if _route_rect(id).has_point(p):
				return id
		return ""
	var best := ""
	var distance := clampf(16.0 * zoom, 15.0, 30.0)
	for id in nodes:
		var d := p.distance_to(position_of(id))
		if d < distance:
			distance = d
			best = id
	return best

func _hit_branch_title(p: Vector2) -> String:
	if not focus.is_empty():
		return ""
	for branch in titles:
		if position_of(branch).distance_to(p) < 24.0:
			return branch
	return ""

func pointer_kind() -> String:
	return "pickup" if dragging else ("grab_hand" if hover != "" else "default_hand")

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if dragging:
			offset = (offset + event.position - previous).clamp(-_scale_xy() * 1.15, _scale_xy() * 1.15)
			previous = event.position
		hover = _hit(event.position)
		queue_redraw()
		return
	if not (event is InputEventMouseButton):
		return
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
		var before := zoom
		zoom = clampf(zoom * (1.20 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.20), 1.0, 3.5)
		var aim: Vector2 = event.position - size * 0.5
		offset = Vector2.ZERO if zoom <= 1.001 else (aim + (offset - aim) * zoom / before).clamp(-_scale_xy() * 1.15, _scale_xy() * 1.15)
		hover = _hit(event.position)
		zoom_changed.emit(zoom)
		queue_redraw()
		accept_event()
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			dragging = true
			start = event.position
			previous = start
		else:
			if dragging and start.distance_to(event.position) < 6.0:
				var id := _hit(event.position)
				if id != "":
					selected.emit(id)
				else:
					var br := _hit_branch_title(event.position)
					if br != "":
						focus_branch(br)
						selected.emit(SkillTree.BRANCHES[br][0][0])
			dragging = false
		accept_event()

func _caption(words: String, p: Vector2, px: int, color: Color, use_body: bool = false) -> void:
	var f := UITheme.get_body_font() if use_body else UITheme.get_title_font()
	var w := f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at := (p + Vector2(-w * 0.5, px * 0.34)).round()
	draw_string_outline(f, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color("0c1312eb"))
	draw_string(f, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

func _route_rect(id: String) -> Rect2:
	var half := Vector2(88, 24) * minf(1.16, zoom)
	return Rect2(position_of(id) - half, half * 2.0)

func _draw_state_emblem(point: Vector2, r: float, st: String, col: Color, marked: bool) -> void:
	if marked:
		draw_circle(point, r + 5.5, Color("d4ba7e48"))
		draw_arc(point, r + 4.5, 0.0, TAU, 28, Color("f6ebd2"), 2.0, true)
	match st:
		"learned":
			draw_circle(point, r, col, true, -1, true)
			draw_circle(point, r * 0.44, Color("3c2d13"), true, -1, true)
			draw_arc(point, r, 0.0, TAU, 24, Color("fff3cf"), 1.6, true)
		"learnable":
			draw_circle(point, r, Color("1a3630"), true, -1, true)
			draw_circle(point, r * 0.72, col, true, -1, true)
			draw_arc(point, r, 0.0, TAU, 24, Color("b4f5df"), 1.8, true)
		"restricted":
			draw_circle(point, r, Color("241918"), true, -1, true)
			draw_arc(point, r, 0.0, TAU, 24, col, 1.8, true)
			var d := r * 0.58
			draw_line(point + Vector2(-d, d), point + Vector2(d, -d), col, 2.0, true)
		_:
			draw_circle(point, r, Color("16201f"), true, -1, true)
			draw_arc(point, r, 0.0, TAU, 24, col, 1.5, true)
			draw_circle(point, r * 0.25, Color(col, 0.68), true, -1, true)

func _draw_armillary_core(center: Vector2, base_r: float) -> void:
	var bronze := Color("c9ae72")
	var soft := Color("a88e5a55")
	draw_circle(center, base_r * 1.12, Color("101b19c4"))
	draw_arc(center, base_r * 1.06, 0.0, TAU, 48, Color(bronze, 0.85), 2.0, true)
	draw_arc(center, base_r * 0.84, 0.0, TAU, 40, Color(bronze, 0.55), 1.3, true)
	draw_arc(center, base_r * 0.56, 0.0, TAU, 32, Color("e9dec444"), 1.1, true)
	# Subtle tilted meridian ellipses for armillary sphere feel
	for tilt in [-0.48, 0.48]:
		var pts := PackedVector2Array()
		for i in 49:
			var a := float(i) * TAU / 48.0
			var v := Vector2(cos(a) * base_r * 0.86, sin(a) * base_r * 0.36).rotated(tilt)
			pts.append(center + v)
		draw_polyline(pts, soft, 1.2, true)
	# 12 compass tick marks
	for k in 12:
		var ang := float(k) * TAU / 12.0
		var a := center + Vector2.from_angle(ang) * base_r * 0.90
		var b := center + Vector2.from_angle(ang) * base_r * 1.08
		draw_line(a, b, Color(bronze, 0.68), 1.4, true)
	_caption("武", center, roundi(clampf(base_r * 0.62, 20.0, 34.0)), Color("f5e5ba"))

func _draw_route(highlight: String) -> void:
	var gold := Color("f2d794")
	_caption("·  " + focus + "一脉  ·", Vector2(size.x * 0.5, 28), 22, gold)
	for bright in [false, true]:
		for id in route:
			for prev in DataRegistry.get_skill(id).get("prereqs", []):
				if not route.has(prev) or ((highlight == id or highlight == prev) != bright):
					continue
				var from := _route_rect(prev)
				var to := _route_rect(id)
				var a := Vector2(from.end.x, from.get_center().y)
				var b := Vector2(to.position.x - 4, to.get_center().y)
				var col := gold if bright else (Color("7ec9b599") if statuses.get(prev, "") == "learned" else Color("8ea6a266"))
				var curve := PackedVector2Array()
				var bend := Vector2((b.x - a.x) * 0.55, 0)
				for i in 25:
					curve.append(a.bezier_interpolate(a + bend, b - bend, b, float(i) / 24.0))
				draw_polyline(curve, col, 3.0 if bright else 1.5, true)
				draw_colored_polygon(PackedVector2Array([b, b - Vector2(9, 5), b - Vector2(9, -5)]), col)
	for id in route:
		var box := _route_rect(id)
		var st: String = statuses.get(id, "locked")
		var col := Color(COLORS[st])
		var marked: bool = id in [current, hover]
		var external: bool = branches.get(id, "") != focus
		if marked:
			draw_rect(box.grow(4), Color("d4ba7e3d"))
		draw_rect(box, Color("2a3a35") if marked else Color("162220eb"))
		draw_rect(box, gold if marked else Color(col, 0.72), false, 2.0 if marked else 1.2)
		var center := box.get_center()
		var point := Vector2(box.position.x + 20, center.y)
		_draw_state_emblem(point, 9.5, st, col, false)
		var name_at := center + Vector2(14, -7 if external else 0)
		_caption(DataRegistry.get_skill(id).name, name_at, roundi(18 * minf(zoom, 1.15)), Color("f7ecd2") if marked else col, true)
		if external:
			_caption("转至" + branches[id], center + Vector2(14, 12), 13, gold, true)

func _draw() -> void:
	if _bg_tex == null:
		_bg_tex = load(SKY_PATH) if ResourceLoader.exists(SKY_PATH) else load(SKY_FALLBACK)
	if _bg_tex != null:
		draw_texture_rect(_bg_tex, Rect2(Vector2.ZERO, size), false, Color("dfe8e4"))
	draw_rect(Rect2(Vector2.ZERO, size), Color("0d161542"))
	var center := position_of("")
	var axes := _scale_xy()
	var metal := Color("a88e5a")
	var highlight := hover if hover != "" else current

	if not focus.is_empty():
		_draw_route(highlight)
		draw_rect(Rect2(Vector2.ZERO, size), Color(metal, 0.78), false, 2.0)
		return

	# Concentric celestial orbital rings
	for ring in [0.355, 0.515, 0.663, 0.811, 0.959, 1.03]:
		var orbit := PackedVector2Array()
		for i in 129:
			orbit.append(center + Vector2.from_angle(float(i) * TAU / 128.0) * axes * ring)
		var rcol := Color("a88e5a5c") if ring > 1.0 or is_equal_approx(ring, 0.355) else Color("d9ceb424")
		draw_polyline(orbit, rcol, 1.2 if ring > 1.0 else 1.0, true)

	# Radial branch spokes from armillary hub
	for branch in titles:
		var origin := position_of(branch)
		var anchor := center + Vector2(titles[branch]) * axes * 0.52
		draw_line(anchor, origin, Color("c9ae7270"), 1.3, true)
		for ring in SkillTree.BRANCHES[branch]:
			for id in ring:
				if DataRegistry.get_skill(id).get("prereqs", []).is_empty():
					draw_dashed_line(origin, position_of(id), Color("a89c7e52"), 1.0, 4.0)

	# Draw non-highlighted prerequisite edges, then highlighted incoming/outgoing edges with arrows
	for bright in [false, true]:
		for id in nodes:
			for prev in DataRegistry.get_skill(id).get("prereqs", []):
				if not nodes.has(prev):
					continue
				if (highlight == id or highlight == prev) != bright:
					continue
				if not bright and branches[prev] != branches[id]:
					continue
				var end := position_of(id)
				var a := position_of(prev)
				var dir := a.direction_to(end)
				var ink := Color("f6e3a8") if bright else (Color("7ccdb78c") if statuses[prev] == "learned" else Color("89a39f52"))
				draw_line(a, end, ink, 2.6 if bright else 1.2, true)
				if bright:
					var tip := end - dir * (minf(18.0, 11.0 * zoom) + 4.0)
					for side in [-1, 1]:
						draw_line(tip, tip - dir.rotated(side * 0.48) * 8.5, ink, 2.0, true)

	# Central armillary core
	_draw_armillary_core(center, axes.x * 0.155)

	# Branch seals
	for branch in titles:
		var bp := position_of(branch)
		var br_box := Rect2(bp - Vector2(20, 10), Vector2(40, 20))
		draw_rect(br_box, Color("15201ee8"))
		draw_rect(br_box, Color("a88e5a92"), false, 1.0)
		_caption(branch, bp, 13, Color("ebd6a2"), true)

	# Star nodes
	var radius := clampf(11.5 * zoom, 10.5, 22.0)
	for id in nodes:
		var p := position_of(id)
		var st: String = statuses[id]
		var col := Color(COLORS[st])
		var marked: bool = id in [current, hover]
		_draw_state_emblem(p, radius, st, col, marked)
		var sk := DataRegistry.get_skill(id)
		if zoom >= 1.35 or marked:
			var glyph: String = str(int(sk.rank)) if int(sk.get("rank", 1)) > 1 else String(sk.name).left(1)
			if st == "learned":
				var font := UITheme.get_title_font()
				var px := int(radius * 1.25)
				var width := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
				draw_string(font, p + Vector2(-width * 0.5, px * 0.35), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("1f180b"))
			elif st == "learnable":
				_caption(glyph, p, int(radius * 1.2), Color("102621"))
			else:
				_caption(glyph, p, int(radius * 1.15), col)

	# Floating hover tooltip (never clipped)
	if hover != "":
		var sk_h := DataRegistry.get_skill(hover)
		var label_txt := "%s · %s" % [String(sk_h.get("name", hover)), STATES[statuses[hover]]]
		var f := UITheme.get_body_font()
		var tw := f.get_string_size(label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 24.0
		var half_w := maxf(88.0, tw * 0.5)
		var at := (position_of(hover) - Vector2(0, radius + 24)).clamp(Vector2(half_w + 6, 22), size - Vector2(half_w + 6, 22))
		var tip_rect := Rect2(at - Vector2(half_w, 16), Vector2(half_w * 2.0, 32))
		draw_rect(tip_rect, Color("121c1af2"))
		draw_rect(tip_rect, Color("a88e5a"), false, 1.2)
		_caption(label_txt, at, 15, Color("f6ebd2"), true)

	draw_rect(Rect2(Vector2.ZERO, size), Color(metal, 0.78), false, 2.0)
