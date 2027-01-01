extends "res://scripts/world/xuchang_scene.gd"

# Xuchang Sub-Scene #4 (R65): Prefectural Armory & Forge (许昌 · 百工甲兵铺)
# Dedicated Xuchang armory cutaway, independent order-ledger / workbench stations,
# modular racks and visible post-quest state props.

const Paving := preload("res://scripts/world/xuchang_paving.gd")
const ForgeQueue := preload("res://scripts/world/xuchang_forge_queue.gd")

const GOODS := {
	"armory_buy_saber": "forge_saber",
	"armory_buy_spear": "forge_spear",
	"armory_buy_bow": "forge_bow",
	"armory_buy_hammer": "forge_hammer",
	"armory_buy_charm": "iron_guard_charm"
}

const FLOOR := [
	Vector2(402, 430), Vector2(672, 306), Vector2(939, 423),
	Vector2(918, 465), Vector2(640, 600), Vector2(548, 554), Vector2(493, 519)
]

var _npc_xing: CharacterActor
var _bench_tag: Node2D
var _ledger_tag: Node2D

func _get_default_spawn() -> Vector2:
	return Vector2(552, 524)

func _spawn_player() -> void:
	super._spawn_player()
	# Keep the smith's face below his plate on entry, with the sill in view.
	camera.offset.y = -36.0
	camera.reset_smoothing()

func _build_scene() -> void:
	_street = false
	map_bounds = Rect2(395, 305, 555, 315)
	hud.set_scene_title("许昌 · 百工甲兵铺")

	var bg := Sprite2D.new()
	bg.texture = preload("res://assets/art_han25d/scenes/xuchang_forge_interior.webp")
	bg.centered = false
	bg.scale = Vector2.ONE * 0.625
	ground_layer.add_child(bg)

	walkable_polygons.append(PackedVector2Array(FLOOR))
	walkable_polygons.append(PackedVector2Array([Vector2(499, 481), Vector2(557, 515), Vector2(534, 603), Vector2(467, 572)]))

	# Solid footprints of the baked anvil, hearth, water barrel and bellows. Props stay modular.
	obstacle_polygons.append(make_iso_diamond(Vector2(623, 450), 24, 22))
	obstacle_polygons.append(make_iso_diamond(Vector2(535, 397), 43, 31))
	obstacle_polygons.append(make_iso_diamond(Vector2(478, 420), 15, 14))
	obstacle_polygons.append(make_iso_diamond(Vector2(637, 342), 43, 28))
	# Both racks flank the work area, leaving a clear circulation aisle.
	add_iso_prop("xuchang_military_blanks_rack", Vector2(811, 393), 0.34, make_iso_diamond(Vector2(811, 385), 24, 18))
	add_iso_prop("xuchang_farm_tools_rack", Vector2(876, 450), 0.34, make_iso_diamond(Vector2(876, 442), 24, 18))
	add_iso_prop("scroll_table", Vector2(752, 505), 0.32, make_iso_diamond(Vector2(752, 501), 25, 18))
	# Occlude the anvil and front wall/door edge using the same texture coordinates.
	# Trace the horn and stump rather than copying a rectangle of floor over
	# the smith's apron, hammer and boots. Drawing and hit testing share it.
	_foreground(bg, 464, PackedVector2Array([
		Vector2(593,419), Vector2(605,412), Vector2(605,408), Vector2(622,398),
		Vector2(644,394), Vector2(645,396), Vector2(632,414), Vector2(644,420),
		Vector2(646,427), Vector2(647,440), Vector2(650,453), Vector2(632,465),
		Vector2(613,466), Vector2(595,458), Vector2(598,428), Vector2(603,422),
		Vector2(594,421)
	]))
	_foreground(bg, 617, PackedVector2Array([Vector2(550, 548), Vector2(641, 604), Vector2(641, 660), Vector2(550, 611)]))
	_foreground(bg, 570, PackedVector2Array([Vector2(303, 373), Vector2(450, 465), Vector2(450, 569), Vector2(303, 479)]))
	_foreground(bg, 620, PackedVector2Array([
		Vector2(462, 444), Vector2(552, 496), Vector2(552, 515),
		Vector2(548, 517), Vector2(548, 616), Vector2(534, 622),
		Vector2(534, 507), Vector2(462, 469)
	]))
	_apply_imperial_forge_light(bg)

	# Independent native SE/SW static portrait and sprite, no borrowed tint.
	_npc_xing = _resident_actor("xuchang_smith_xing", "炉头 · 老邢", "xuchang_smith_xing", Vector2(660, 436), "SW", Color.WHITE, 1.04)
	interactables.back().approach = Vector2(695, 474)

	# Station 1: Sequence Reordering Workbench (Anvil / Tempering Bench)
	add_spot_interactable("xuchang_work_bench", Vector2(623, 450), 50.0)
	var bench: Dictionary = interactables.back()
	bench.hint = "工序台 · 排炉火"
	bench.approach = Vector2(650, 492)

	# Station 2: Official Order Ledger Desk (East Bench)
	add_spot_interactable("xuchang_order_ledger", Vector2(752, 505), 50.0)
	var ledger_spot: Dictionary = interactables.back()
	ledger_spot.hint = "官坊炉册"
	ledger_spot.approach = Vector2(704, 526)

	# Subtle wooden tally tags on workbench table & rack edge
	_bench_tag = _make_station_marker(Vector2(621, 448), 464)
	_ledger_tag = _make_station_marker(Vector2(741, 482), 505)

	# Clean doorway portal returning to Zhuque Avenue Armory threshold
	var exit_at := Vector2(508, 574)
	add_portal("exit_armory", Rect2(exit_at - Vector2(33, 30), Vector2(66, 60)), "返回朱雀大街")
	var door: Dictionary = portals.back()
	door.landing = exit_at
	door.hit = Rect2(434, 494, 118, 148)
	_mark_threshold(door, "返回朱雀大街", Vector2(-14, 34))

	_refresh_armory_visuals()

func _apply_imperial_forge_light(bg: Sprite2D) -> void:
	# Distinct cooler slate-blue imperial armory lighting contrasted with warm hearth glow.
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
void fragment() {
	vec2 p = UV * vec2(1280.0, 720.0);
	float edge = smoothstep(0.48, 1.0, length((p - vec2(638.0, 414.0)) / vec2(298.0, 280.0)));
	float door_light = 1.0 - smoothstep(0.0, 1.0, length((p - vec2(518.0, 549.0)) / vec2(138.0, 126.0)));
	float hearth = 1.0 - smoothstep(0.0, 1.0, length((p - vec2(548.0, 382.0)) / vec2(148.0, 118.0)));
	vec3 tint = vec3(0.93, 0.96, 1.01) - edge * vec3(0.32, 0.30, 0.27);
	tint += door_light * vec3(0.14, 0.15, 0.16) + hearth * vec3(0.24, 0.11, 0.03);
	COLOR.rgb *= tint;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	bg.material = mat
	for node in ysort_world.get_children():
		if node is Polygon2D and node.texture == bg.texture and node.material == null:
			node.material = mat

func _make_station_marker(pos: Vector2, depth: float) -> Node2D:
	var n := Node2D.new()
	n.position = Vector2(pos.x, depth)
	ysort_world.add_child(n)
	# Match the two orders on the street board. Keep the marks on the
	# wood beneath passing characters, without a floating coloured panel.
	for i in 2:
		var mark := Label.new()
		mark.text = "甲" if i == 0 else "乙"
		mark.add_theme_font_override("font", UITheme.get_body_font())
		mark.add_theme_font_size_override("font_size", 24)
		mark.add_theme_constant_override("outline_size", 5)
		mark.add_theme_color_override("font_outline_color", Color("2f201a"))
		mark.scale = Vector2.ONE / 3.0
		mark.position = Vector2(-9 + 9 * i, pos.y - depth - 6 + 2 * i)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n.add_child(mark)
	return n

func _draw_station_tally(root: Node2D, left_col: Color, right_col: Color) -> void:
	root.get_child(0).modulate = left_col
	root.get_child(1).modulate = right_col

func _refresh_armory_visuals() -> void:
	var out := ForgeQueue.outcome()
	match out:
		"charcoal_paid", "reordered":
			_draw_station_tally(_bench_tag, Color("6cc28e"), Color("6cc28e"))
			_draw_station_tally(_ledger_tag, Color("6cc28e"), Color("d8b464"))
		"army_first":
			_draw_station_tally(_bench_tag, Color("6cc28e"), Color("8d8376"))
			_draw_station_tally(_ledger_tag, Color("6cc28e"), Color("b89254"))
		"tools_first":
			var army_c := Color("c9845b") if ForgeQueue.fine_settled() else Color("c94f3d")
			_draw_station_tally(_bench_tag, army_c, Color("6cc28e"))
			_draw_station_tally(_ledger_tag, army_c, Color("6cc28e"))
		_:
			var left_c := Color("d69d46") if ForgeQueue.voucher_stamped() else Color("c95742")
			var right_c := Color("76b88e") if ForgeQueue.plan_reordered() else Color("d6a44b")
			_draw_station_tally(_bench_tag, left_c, right_c)
			_draw_station_tally(_ledger_tag, Color("cbb382"), Color("cbb382"))

func npc_quest_badge(id: String) -> String:
	if id == "xuchang_smith_xing":
		if not ForgeQueue.is_finished():
			return "side"
		if ForgeQueue.outcome() == "tools_first" and not ForgeQueue.fine_settled():
			return "side"
	return ""

func _on_portal_entered(portal_id: String) -> void:
	if portal_id == "exit_armory":
		SceneRouter.leave_subscene("xuchang_main_street", Paving.armory_return(), "SW")

func _trigger_interact(id: String) -> void:
	AudioManager.play_sfx("click")
	match id:
		"xuchang_smith_xing":
			dialogue.start_dialogue(ForgeQueue.talk_xing())
		"xuchang_work_bench":
			dialogue.start_dialogue(ForgeQueue.inspect_workbench())
		"xuchang_order_ledger":
			dialogue.start_dialogue(ForgeQueue.inspect_order_ledger())
	_refresh_armory_visuals()

func _on_dialogue_choice(choice_id: String) -> void:
	var was_reordered := ForgeQueue.plan_reordered()
	var before_outcome := ForgeQueue.outcome()
	if ForgeQueue.handle_choice(self, choice_id):
		# Demonstrate a tap only when the work sequence/order really changes.
		if (choice_id == "xfq_reorder_plan" and not was_reordered and ForgeQueue.plan_reordered()) or (before_outcome == "" and ForgeQueue.outcome() != ""):
			_play_resident_action(_npc_xing, "forge_SW", "SW", Vector2(80,226), [0.26, 0.22, 0.16, 0.28])
		_refresh_armory_visuals()
		return
	match choice_id:
		"armory_goods":
			var stock: Array = []
			for action in GOODS:
				var iid: String = GOODS[action]
				var item := DataRegistry.get_item(iid)
				var owner_tag := "主角专用" if item.get("owner") == "lin_qingyun" else "通用饰品"
				stock.append({"id": action, "label": "%s · %d 两 · %s" % [item.name, int(item.price), owner_tag]})
			stock.append({"id": "armory_back", "label": "再聊聊炉期"})
			stock.append({"id": "xfq_leave", "label": "暂不购置"})
			var slot_note := "（已留优先炉期，但官坊兵甲照正价明码标价。）" if ForgeQueue.has_priority_slot() else "（官坊制式兵甲，明码实价。）"
			dialogue.start_dialogue([{
				"speaker": "炉头老邢", "title": "许昌百工甲兵铺 · 制式兵甲", "portrait": ForgeQueue.P_XING,
				"text": "手头有 %d 两。%s" % [GameState.gold, slot_note],
				"choices": stock
			}])
		"armory_back":
			dialogue.start_dialogue(ForgeQueue.talk_xing())
		_:
			if GOODS.has(choice_id):
				_buy_armory_item(GOODS[choice_id])

func _buy_armory_item(iid: String) -> void:
	var item := DataRegistry.get_item(iid)
	var price := int(item.price)
	if GameState.gold < price:
		hud.show_toast("银两不足，购置【%s】还差 %d 两。" % [item.name, price - GameState.gold])
		return
	GameState.gold -= price
	GameState.add_item(iid, 1)
	AudioManager.play_sfx("loot")
	GameState.save_story_checkpoint()
	hud.show_toast("购得【%s】×1（-%d 两，余 %d 两）。可在「装备」页穿戴。" % [item.name, price, GameState.gold])
