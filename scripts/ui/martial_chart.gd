extends Control

signal selected(sid: String)
const SKY := preload("res://assets/art_han25d/opening/s03_star_sky.webp")
const COLORS := {"learned":"ffe39c","learnable":"6df3ce","locked":"a2b5cf","restricted":"956b68"}
const STATES := {"learned":"已学","learnable":"可学","locked":"未足","restricted":"受限"}
var nodes := {}
var titles := {}
var statuses := {}
var current := ""
var hover := ""
var zoom := 1.0
var offset := Vector2.ZERO
var dragging := false
var start := Vector2.ZERO
var previous := Vector2.ZERO

func setup(member: Dictionary, sid: String) -> void:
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
				nodes[id] = Vector2.from_angle(angle+shift)*(0.48+n*0.164)
				statuses[id] = SkillTree.evaluate_node(member,id,GameState.world_flags,GameState.inventory).status
		angle += step

func _scale_xy() -> Vector2:
	return (size*0.5 - Vector2(31,29))*zoom

func position_of(id: String) -> Vector2:
	return size*0.5 + offset + Vector2(nodes.get(id,titles.get(id,Vector2.ZERO)))*_scale_xy()

func focus_node(id: String) -> void:
	current = id
	if not Rect2(Vector2.ZERO,size).grow(-26).has_point(position_of(id)):
		offset = -Vector2(nodes[id])*_scale_xy()
	queue_redraw()

func _hit(p: Vector2) -> String:
	var best := ""
	var distance := minf(28,16*zoom)
	for id in nodes:
		var d := p.distance_to(position_of(id))
		if d < distance:
			distance = d
			best = id
	return best

func pointer_kind() -> String:
	return "grab_hand" if dragging or hover != "" else "default_hand"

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
				else:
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

func _draw() -> void:
	draw_texture_rect(SKY,Rect2(Vector2.ZERO,size),false,Color("77899b"))
	draw_rect(Rect2(Vector2.ZERO,size),Color("07172980"))
	var center := position_of("")
	var axes := _scale_xy()
	var metal := Color("cba66d")
	var highlight := hover if hover != "" else current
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
	var radius := minf(17,10*zoom)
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
