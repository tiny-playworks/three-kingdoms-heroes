extends Control

signal selected(sid: String)
const SKY := preload("res://assets/art_han25d/opening/s03_star_sky.webp")
const COLORS := {"learned":"ffe39c","learnable":"6df3ce","locked":"c1d2e6","restricted":"e39b91"}
const STATES := {"learned":"已学","learnable":"可学","locked":"未足","restricted":"受限"}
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

func setup(member: Dictionary, sid: String, overview := false) -> void:
	current = sid
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	clip_contents = true
	mouse_exited.connect(func():
		hover = ""
		queue_redraw()
	)
	var step := TAU/SkillTree.BRANCHES.size()
	var angle := -PI*0.50
	for branch in SkillTree.BRANCHES:
		var rings: Array = SkillTree.BRANCHES[branch]
		titles[branch] = Vector2.from_angle(angle)*0.30
		for n in rings.size():
			var ring: Array = rings[n]
			for j in ring.size():
				var shift := step*((j+0.5)/ring.size()-0.5)*0.94
				var id: String = ring[j]
				branches[id] = branch
				nodes[id] = Vector2.from_angle(angle+shift)*(0.48+n*0.164)
				statuses[id] = SkillTree.evaluate_node(member,id,GameState.world_flags,GameState.inventory).status
		angle += step
	if not overview:
		focus_node(sid)

func overview() -> void:
	focus = ""
	route.clear()
	_reset_view()

func _reset_view() -> void:
	zoom = 1.0
	offset = Vector2.ZERO
	hover = ""
	dragging = false
	queue_redraw()

# A branch includes its immediate cross-school prerequisites. Their own
# ancestry is available by clicking through to their native branch.
func _depth(id: String) -> int:
	var n := 0
	if branches[id] == focus:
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
			if branches[prev] != focus and prev not in levels[0]:
				levels[0].append(prev)
	for col in levels.size():
		var ids := levels[col]
		for i in ids.size():
			var x := 0.0 if levels.size() == 1 else lerpf(-0.69,0.69,float(col)/(levels.size()-1))
			var y := (i - (ids.size()-1)*0.5) * minf(0.80,1.90/ids.size())
			route[ids[i]] = Vector2(x,y)
	_reset_view()

func _scale_xy() -> Vector2:
	return (size*0.5 - Vector2(31,29))*zoom

func position_of(id: String) -> Vector2:
	if focus != "" and route.has(id):
		return size*0.5 + offset + Vector2(route[id])*_scale_xy()
	return size*0.5 + offset + Vector2(nodes.get(id,titles.get(id,Vector2.ZERO)))*_scale_xy()

func focus_node(id: String) -> void:
	current = id
	if focus != branches[id]:
		focus = branches[id]
		_layout_route()
	elif size.x > 184 and size.y > 64 and not Rect2(Vector2.ZERO,size).grow_individual(-92,-32,-92,-32).has_point(position_of(id)):
		offset = -Vector2(route[id])*_scale_xy()
	queue_redraw()

func _hit(p: Vector2) -> String:
	if focus != "":
		for id in route:
			if _route_rect(id).has_point(p):
				return id
		return ""
	var best := ""
	var distance := minf(28,16*zoom)
	for id in nodes:
		var d := p.distance_to(position_of(id))
		if d < distance:
			distance = d
			best = id
	return best

func pointer_kind() -> String:
	return "pickup" if dragging else ("grab_hand" if hover != "" else "default_hand")

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if dragging:
			offset = (offset+event.position-previous).clamp(-_scale_xy(),_scale_xy())
			previous = event.position
		hover = _hit(event.position)
		queue_redraw()
	if not event is InputEventMouseButton:
		return
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
		var before := zoom
		zoom = clampf(zoom*(1.22 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0/1.22),1.0,3.5)
		var aim: Vector2 = event.position - size*0.5
		offset = Vector2.ZERO if zoom <= 1.001 else (aim+(offset-aim)*zoom/before).clamp(-_scale_xy(),_scale_xy())
		hover = _hit(event.position)
		queue_redraw()
	if event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			dragging = true
			start = event.position
			previous = start
		else:
			if dragging and start.distance_to(event.position) < 5:
				var id := _hit(event.position)
				if id != "":
					selected.emit(id)
				elif focus == "":
					for branch in titles:
						if position_of(branch).distance_to(event.position) < 21:
							selected.emit(SkillTree.BRANCHES[branch][0][0])
			dragging = false
	accept_event()

func _caption(words: String, p: Vector2, px: int, color: Color) -> void:
	var f := UITheme.get_title_font()
	var w := f.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var at := (p + Vector2(-w*0.5,px*0.33)).round()
	draw_string_outline(f,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,4,Color("101925"))
	draw_string(f,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _route_rect(id: String) -> Rect2:
	var half := Vector2(88,23) * minf(1.18, zoom)
	return Rect2(position_of(id)-half, half*2)

func _draw_route(highlight: String) -> void:
	var gold := Color("ffe5a3")
	_caption("·  "+focus+"  ·",Vector2(size.x/2,26),23,gold)
	for bright in [false,true]:
		for id in route:
			for prev in DataRegistry.get_skill(id).get("prereqs",[]):
				if not route.has(prev) or ((highlight == id or highlight == prev) != bright):
					continue
				var from := _route_rect(prev)
				var to := _route_rect(id)
				var a := Vector2(from.end.x,from.get_center().y)
				var b := Vector2(to.position.x-4,to.get_center().y)
				var col := gold if bright else Color("80c5bf99") if statuses[prev]=="learned" else Color("9eb5c877")
				var curve := PackedVector2Array()
				var bend := Vector2((b.x-a.x)*0.55,0)
				for i in 25:
					curve.append(a.bezier_interpolate(a+bend,b-bend,b,i/24.0))
				draw_polyline(curve,col,3.2 if bright else 1.6,true)
				draw_colored_polygon(PackedVector2Array([b,b-Vector2(9,5),b-Vector2(9,-5)]),col)
	for id in route:
		var box := _route_rect(id)
		var col := Color(COLORS[statuses[id]])
		var marked: bool = id in [current,hover]
		var external: bool = branches[id] != focus
		if marked:
			draw_rect(box.grow(5),Color("e9b25a52"))
		draw_rect(box,Color("3c3026") if marked else Color("102236"))
		draw_rect(box,gold if marked else Color(col,0.68),false,2 if marked else 1)
		var center := box.get_center()
		var point := Vector2(box.position.x+20,center.y)
		var filled: bool = statuses[id] in ["learned","learnable"]
		draw_circle(point,10,col,filled,-1 if filled else 2,true)
		if statuses[id] == "restricted":
			draw_line(point+Vector2(-6,6),point+Vector2(6,-6),col,2,true)
		if statuses[id] == "learned":
			draw_circle(point,5,Color("604519"))
		var name_at := center+Vector2(14,-8 if external else 0)
		_caption(DataRegistry.get_skill(id).name,name_at,roundi(20*minf(zoom,1.18)),col)
		if external:
			_caption("转至"+branches[id],center+Vector2(14,12),15,gold)

func _draw() -> void:
	draw_texture_rect(SKY,Rect2(Vector2.ZERO,size),false,Color("77899b"))
	draw_rect(Rect2(Vector2.ZERO,size),Color("07172980"))
	var center := position_of("")
	var axes := _scale_xy()
	var metal := Color("cba66d")
	var highlight := hover if hover != "" else current
	if not focus.is_empty():
		_draw_route(highlight)
		draw_rect(Rect2(Vector2.ZERO,size),metal,false,2)
		return
	for ring in [0.17,0.20,0.30,0.48,0.644,0.808,0.972,1.04]:
		var orbit := PackedVector2Array()
		for i in 129:
			orbit.append(center+Vector2.from_angle(i*TAU/128.0)*axes*ring)
		draw_polyline(orbit,Color("cea65e66") if ring < 0.21 or ring > 1 else Color("d5c7a429"),1.1,true)
	for branch in titles:
		var origin := position_of(branch)
		var anchor := center + Vector2(titles[branch])*axes*0.65
		draw_line(anchor, origin, Color("e7c88491"),1.4,true)
		for ring in SkillTree.BRANCHES[branch]:
			for id in ring:
				if DataRegistry.get_skill(id).get("prereqs",[]).is_empty():
					draw_dashed_line(origin,position_of(id),Color("b8af9064"),1,4)
	# Highlight incoming and outgoing edges last. Arrowheads point to the successor.
	for bright in [false,true]:
		for id in nodes:
			for prev in DataRegistry.get_skill(id).get("prereqs",[]):
				if (highlight == id or highlight == prev) != bright:
					continue
				if not bright and branches[prev] != branches[id]:
					continue
				var end := position_of(id)
				var a := position_of(prev)
				var dir := a.direction_to(end)
				var ink := Color("fff2ac") if bright else Color("a3e8e8a1") if statuses[prev] == "learned" else Color("92b3c961")
				draw_line(a,end,ink,2.8 if bright else 1.2,true)
				if bright:
					var tip := end-dir*(minf(17,10*zoom)+4)
					for side in [-1,1]:
						draw_line(tip,tip-dir.rotated(side*0.5)*8,ink,2,true)
	for branch in titles:
		_caption(branch,position_of(branch),18,metal)
	_caption("武",center,30,Color("ffe8aa"))
	var radius := minf(22,12*zoom)
	for id in nodes:
		var p := position_of(id)
		var col := Color(COLORS[statuses[id]])
		var marked: bool = id in [current,hover]
		if marked:
			draw_circle(p,radius+5,Color("d39e4766"))
			draw_arc(p,radius+4,0,TAU,28,Color("fff5c4"),2,true)
		var ready: bool = statuses[id] in ["learned","learnable"]
		draw_circle(p,radius, col if ready else Color("1b2232"),true,-1,true)
		draw_circle(p,radius,col,false,1.45,true)
		var sk := DataRegistry.get_skill(id)
		if zoom < 1.32 and not marked:
			continue
		var glyph: String = str(int(sk.rank)) if sk.get("rank",1) > 1 else sk.name.left(1)
		if ready:
			var font := UITheme.get_title_font()
			var px := int(radius*1.42)
			var width := font.get_string_size(glyph,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
			draw_string(font,p+Vector2(-width*0.5,px*0.35),glyph,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color("13272a"))
		else:
			_caption(glyph,p,int(radius*1.4),col)
	if hover != "":
		var at := (position_of(hover)-Vector2(0,radius+22)).clamp(Vector2(92,19),size-Vector2(92,19))
		draw_rect(Rect2(at-Vector2(91,16),Vector2(182,32)),Color("091420ef"))
		_caption(DataRegistry.get_skill(hover).name+" · "+STATES[statuses[hover]],at,17,Color("fff1ce"))
	draw_rect(Rect2(Vector2.ZERO,size),metal,false,2)
