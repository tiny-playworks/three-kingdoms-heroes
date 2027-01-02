extends "res://scripts/world/xuchang_scene.gd"

const Rations := preload("res://scripts/world/xuchang_rations.gd")
const Origins := preload("res://scripts/world/hero_origins.gd")
const Paving := preload("res://scripts/world/xuchang_paving.gd")
const XuchangLamp := preload("res://scripts/world/xuchang_lamp.gd")
const ForgeQueue := preload("res://scripts/world/xuchang_forge_queue.gd")

# Core City (R65 First Playable Imperial District):
# Xuchang (许昌 / 许县) — South Gate -> Zhuque Avenue -> Prefectural Armory & Sub-Stations -> Wenyuan Bookshop -> Revisit
# Preserves all existing Guo Jia / Xun Yu recruitment quests, West Granary Yard, Wenyuan Bookshop,
# XuchangLamp civilian investigation, Sima Yi lead, and #25 contracts untouched.

const CLERK_APPROACH := Vector2(-42, 60)
const EAST_LANTERN_UV := Vector2(1230, 695)

var _npc_guojia: CharacterActor
var _npc_xunyu: CharacterActor
var _npc_cui: CharacterActor
var _npc_clerk: CharacterActor
var _npc_refugee: CharacterActor
var _npc_guard: CharacterActor

# R65 Xuchang district life & imperial-order actors (independent person IDs)
var _npc_gate_guard: CharacterActor
var _npc_cheng: CharacterActor
var _npc_aman: CharacterActor
var _npc_hauler: CharacterActor

var _tea_goods := {}
var _relief_cart_1: Sprite2D
var _relief_cart_2: Sprite2D
var _charcoal_cart_art: Sprite2D
var _coal_crate_art: Sprite2D
var _charcoal_sacks_art: Sprite2D
var _charcoal_empty_art: Sprite2D
var _charcoal_damp_fill: Sprite2D
var _charcoal_dry_fill: Sprite2D
var _aman_revisit_sacks: Sprite2D
var _reprimand_slip: Sprite2D
var _schedule_board: Node2D
var _schedule_lbl: Label
var _lamp_hint: Label
var _lamp_glow: Sprite2D

func _p(u: float, v: float) -> Vector2:
	return Paving.point(u, v)

func _get_default_spawn() -> Vector2:
	return Paving.south_gate_spawn()

func _spawn_player() -> void:
	# Migrate legacy pre-R65 1920x1080 saves and return-stack entries cleanly.
	if SceneRouter.pending_spawn.x >= 0.0 and SceneRouter.pending_spawn.x < 2000.0:
		SceneRouter.pending_spawn = Paving.migrate_legacy_pos(SceneRouter.pending_spawn)
		if GameState.player_dir == "":
			GameState.player_dir = "NE"
	super._spawn_player()

func _house(key: String, u: int, v: int, scale_v: float, centre: Vector2, a: int, b: int) -> Sprite2D:
	var origin := _p(u, v)
	var meta: Dictionary = DirectionalSprite2D.load_manifest().buildings[key]
	var offset := Vector2(meta.anchor_x, meta.anchor_y) - centre
	var footprint := make_iso_diamond(origin, a, b)
	var facade := add_iso_building(key, origin, scale_v, footprint, offset)
	if occlusion != null and facade != null:
		occlusion.register_building(facade)
	return facade

const TALL_XUCHANG_PROPS := ["xuchang_charcoal_cart", "grain_cart", "stone_railing"]

func _prop(key: String, u: int, v: int, scale_v: float, a: int, b: int) -> Sprite2D:
	var at := _p(u, v)
	var footprint := make_iso_diamond(at - Vector2(0, b * 0.42), a, b) if (a > 0 and b > 0) else PackedVector2Array()
	var sp := add_iso_prop(key, at, scale_v, footprint)
	if occlusion != null and sp != null and key in TALL_XUCHANG_PROPS:
		occlusion.register_tall_prop(sp)
	return sp

func _door(id: String, title: String, caption: String, at: Vector2, extent: Vector2, hit_expand: Vector2, sign_off: Vector2) -> void:
	add_portal(id, Rect2(at - extent * 0.5, extent), title)
	var door: Dictionary = portals.back()
	door.landing = at
	door.hit = Rect2(door.rect).expand(at + hit_expand)
	_mark_threshold(door, caption, sign_off)

func _build_scene() -> void:
	_street = true
	map_bounds = Rect2(2260, 340, 4880, 2440)
	walkable_polygons.append(make_iso_diamond(_p(1050, 960), 1240, 1180))
	hud.set_scene_title("豫州 · 许昌朱雀大街")

	ground_layer.add_child(Paving.new())
	_build_architecture()
	_build_landmarks_and_props()
	_build_npcs()
	_build_portals()
	_refresh_xuchang_visuals()

func _build_architecture() -> void:
	# --- 4 Signature Xuchang Imperial Buildings at Near-Camera Scale (7-8x character feel) ---
	# 1. NW Prefectural Yamen / Granary Bureau (司仓官署 — steps face SE / +u onto plaza)
	var yamen := _house("xuchang_yamen", 280, 290, 1.44, Vector2(290, 265), 175, 245)
	if yamen: yamen.modulate = Color(0.95, 0.93, 0.89)
	add_plaque_label("许昌司仓官署", _p(295, 290) + Vector2(0, -245), 17, Color(0.99, 0.91, 0.58))

	# 2. NE Wenyuan Bookshop (文渊书肆 — steps face SE / +u onto bookshop forecourt)
	var bookshop := _house("xuchang_bookshop", 1390, 340, 1.36, Vector2(295, 388), 178, 215)
	if bookshop: bookshop.modulate = Color(0.96, 0.94, 0.90)

	# 3. SW Tea Pavilion (官街茶亭 — steps face SE / +u onto Zhuque Avenue)
	var tea := _house("xuchang_tea", 490, 1140, 1.28, Vector2(268, 375), 148, 156)
	if tea: tea.modulate = Color(0.95, 0.93, 0.89)

	# 4. SE Prefectural Armory & Forge (百工甲兵铺 — steps face SW / +v onto armory apron; outdoor forge shed on east)
	var armory := _house("xuchang_weapons", 1560, 1040, 1.38, Vector2(280, 260), 238, 145)
	if armory: armory.modulate = Color(0.94, 0.93, 0.91)

	# --- Ordered Perimeter Ward Houses Framing the Imperial Avenue (no bare map void) ---
	var ward_tint := Color(0.88, 0.87, 0.85)
	for spec in [
		["residence", 300, 1740, 1.22, Vector2(279, 394), 162, 195],
		["nanyang_residence", 1560, 1780, 1.24, Vector2(280, 301), 178, 165],
		["nanyang_residence", 2090, 740, 1.18, Vector2(280, 301), 170, 160],
		["residence", 930, -170, 1.20, Vector2(279, 394), 160, 190],
		["nanyang_residence", -260, 1020, 1.18, Vector2(280, 301), 168, 162]
	]:
		var w := _house(String(spec[0]), int(spec[1]), int(spec[2]), float(spec[3]), Vector2(spec[4]), int(spec[5]), int(spec[6]))
		if w: w.modulate = ward_tint

	# Sparse trimmed imperial locust trees outside formal stone plazas (clear of NPCs & railings)
	for uv in [Vector2(760, 80), Vector2(1890, 260), Vector2(140, 1440), Vector2(2180, 1740), Vector2(540, 2030), Vector2(1440, 2030)]:
		var at := _p(uv.x, uv.y)
		var tree := add_iso_prop("ancient_locust_tree", at, 0.96, make_iso_diamond(at - Vector2(0, 22), 38, 40))
		tree.modulate = Color(0.86, 0.90, 0.84)
		if occlusion != null and tree != null:
			occlusion.register_tree(tree)

func _build_landmarks_and_props() -> void:
	# --- Ordered Axial Stone Lanterns (Imperial Avenue Symmetry) ---
	_prop("stone_lantern", 815, 1820, 0.62, 22, 22)
	_prop("stone_lantern", 1145, 1820, 0.62, 22, 22)
	_prop("stone_lantern", 815, 960, 0.58, 22, 22)
	_prop("stone_lantern", 1145, 960, 0.58, 22, 22)
	_prop("stone_lantern", 785, 360, 0.58, 22, 22)

	# East Lantern (Existing XuchangLamp civilian investigation spot — preserved intact!)
	var east_lantern_pos := _p(EAST_LANTERN_UV.x, EAST_LANTERN_UV.y)
	_prop("stone_lantern", int(EAST_LANTERN_UV.x), int(EAST_LANTERN_UV.y), 0.60, 22, 22)
	add_spot_interactable("lamp_lantern", east_lantern_pos, 58.0)
	interactables.back()["hint"] = "朱雀街东石灯"
	_lamp_hint = add_plaque_label("", east_lantern_pos + Vector2(0, 38), 14)
	_lamp_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lamp_glow = _make_lantern_glow(east_lantern_pos + Vector2(0, -56))

	# Stone Railings framing Yamen outer terrace and South Gate inspection passage
	# (Right South Gate rail offset clear of stone_lantern@(1145,1820) so posts never clip.)
	# The railing sprite is anchored at the far post, not the middle.
	# Keep the full length behind Cheng and align collision with its base.
	for u in [690, 934]:
		var post := _p(u, 65)
		var rail := add_iso_prop("stone_railing", post, 0.60, make_iso_diamond(post - Vector2(62, 38), 75, 14))
		occlusion.register_tall_prop(rail)
	_prop("stone_railing", 720, 1845, 0.58, 58, 20)
	_prop("stone_railing", 1375, 1845, 0.58, 58, 20)

	# --- Prefectural Notice Board (Existing Guo Jia clue + R65 tools_first Reprimand Notice) ---
	var board_pos := _p(660, 490)
	var board_art := _prop("xuchang_public_notice_board", 660, 490, 0.80, 22, 18)
	if board_art:
		_reprimand_slip = add_iso_prop("xuchang_reprimand_slip", Vector2(-5, -119), 1.0, PackedVector2Array(), board_art)
		if _reprimand_slip:
			_reprimand_slip.hide()
	add_spot_interactable("notice_board", board_pos, 72.0)
	interactables.back()["hint"] = "官府布告栏"

	# --- Yamen Outer Desk for Clerk Cheng Jian ---
	_prop("scroll_table", 560, 175, 0.64, 46, 38)

	# --- South Gate Signpost & Courier Post ---
	_prop("courier_signpost", 1140, 1685, 0.72, 20, 18)
	_prop("village_well", 1170, 1410, 0.62, 38, 30)

	# --- Post-Resolution Relief Grain Carts (Guo Jia / Xun Yu cases — preserved!) ---
	_relief_cart_1 = add_iso_prop("grain_cart", _p(905, 535), 0.68)
	_relief_cart_2 = add_iso_prop("grain_cart", _p(1005, 465), 0.64)
	if occlusion != null:
		if _relief_cart_1 != null:
			occlusion.register_tall_prop(_relief_cart_1)
		if _relief_cart_2 != null:
			occlusion.register_tall_prop(_relief_cart_2)

	# --- R65 Prefectural Armory Street-Front Schedule Board (Visible Revisit Anchor) ---
	var sched_pos := _p(1310, 1245)
	_schedule_board = _make_schedule_board_node(sched_pos)
	add_spot_interactable("forge_schedule_board", sched_pos, 66.0)
	interactables.back()["hint"] = "炉火排期牌"
	interactables.back()["approach"] = _p(1305, 1300)
	_schedule_lbl = add_plaque_label("", sched_pos + Vector2(0, -138), 13, Color("ebd29b"))
	_schedule_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# --- R65 Side-Lane Charcoal Cart Station (Physical Charcoal Inspection) ---
	var cart_pos := _p(1860, 1245)
	_charcoal_cart_art = _prop("xuchang_charcoal_cart", 1860, 1245, 0.72, 54, 42)
	# Empty dedicated cart with a separate charcoal crate loaded or removed.
	_coal_crate_art = add_iso_prop("xuchang_charcoal_crate", Vector2(76, -120), 0.49, PackedVector2Array(), _charcoal_cart_art)
	if occlusion != null and _coal_crate_art != null and _charcoal_cart_art != null:
		occlusion.register_tall_prop(_coal_crate_art, _charcoal_cart_art.position.y)
	# Keep the same basket vessel / footprint while swapping only the actual sample fill.
	_charcoal_sacks_art = _prop("xuchang_charcoal_empty", 1910, 1175, 0.66, 44, 34)
	if _charcoal_sacks_art:
		_charcoal_damp_fill = add_iso_prop("xuchang_charcoal_damp_fill", Vector2(0, -65), 1.0, PackedVector2Array(), _charcoal_sacks_art)
		_charcoal_dry_fill = add_iso_prop("xuchang_charcoal_dry_fill", Vector2(0, -65), 1.0, PackedVector2Array(), _charcoal_sacks_art)
	_charcoal_empty_art = add_iso_prop("xuchang_charcoal_empty", _p(1910, 1175), 0.66)
	_charcoal_empty_art.hide()
	add_spot_interactable("charcoal_cart", cart_pos, 72.0)
	interactables.back()["hint"] = "后巷炭车"
	interactables.back()["approach"] = _p(1805, 1315)

	# --- R65 Aman's Spring-Plowing Revisit Bundles (Visible only when plowshares delivered on time) ---
	_aman_revisit_sacks = add_iso_prop("grain_sacks", _p(700, 1410), 0.48)
	if _aman_revisit_sacks:
		_aman_revisit_sacks.visible = false

func _make_schedule_board_node(pos: Vector2) -> Node2D:
	# Reuse real hand-painted Han wooden board sprite and attach two crisp oblique tally slips
	# representing 甲字军械单 (left) and 乙字春耕农具单 (right).
	var board := add_iso_prop("xuchang_forge_queue_board", pos, 0.80, make_iso_diamond(pos - Vector2(0, 8), 24, 18))
	if board:
		board.modulate = Color(0.92, 0.90, 0.88)
	var army_tag := Polygon2D.new()
	army_tag.name = "ArmyTag"
	army_tag.polygon = PackedVector2Array([Vector2(33, -148), Vector2(43, -151), Vector2(43, -122), Vector2(33, -119)])
	army_tag.color = Color("c95742")
	board.add_child(army_tag)
	var tools_tag := Polygon2D.new()
	tools_tag.name = "ToolsTag"
	tools_tag.polygon = PackedVector2Array([Vector2(34, -111), Vector2(44, -114), Vector2(44, -85), Vector2(34, -82)])
	tools_tag.color = Color("d8a956")
	board.add_child(tools_tag)
	return board

func _build_npcs() -> void:
	# --- Existing Xuchang Story & Service NPCs (variable names & IDs preserved verbatim!) ---
	_npc_guojia = add_npc("guojia", "颍川谋士·郭嘉", "res://assets/art_han25d/chars/guojia/idle_SE.webp", _p(795, 435), "", "SE", 0.47)
	_npc_xunyu = add_npc("xunyu", "尚书郎·荀彧", "res://assets/art_han25d/chars/xunyu/idle_SE.webp", _p(850, 235), "", "SE", 0.47)
	_npc_cui = add_npc("cui_steward", "崔氏家宰", "res://assets/art_han25d/chars/cui_steward/idle_SE.webp", _p(720, 610), "", "SE", 0.46)
	_npc_clerk = add_npc("xuchang_clerk", "司仓吏王奎", "res://assets/art_han25d/chars/elder_zhou/idle_SW.webp", _p(560, 345), "", "SW", 0.46)
	_npc_refugee = add_npc("xuchang_refugee", "许昌灾民阿婶", "res://assets/art_han25d/chars/refugee_woman/idle_SE.webp", _p(740, 1170), "", "SE", 0.46)
	_npc_guard = _resident_actor("xuchang_courier", "许昌驿使", "courier_ashun", _p(1165, 540), "SE", Color.WHITE, 1.02)
	interactables.back().approach = _npc_guard.position + Vector2(-62, 35)

	# --- R65 Xuchang Imperial-Order & Forge-Queue Residents (independent person IDs, no same-screen duplicate base) ---
	_npc_gate_guard = _resident_actor("xuchang_gate_guard", "南门军吏", "xuchang_gate_guard", _p(860, 1745), "SE", Color.WHITE, 1.04)
	_npc_cheng = _resident_actor("xuchang_clerk_cheng", "书吏 · 程简", "xuchang_clerk_cheng", _p(620, 195), "SE", Color.WHITE, 0.98)
	interactables.back().approach = _npc_cheng.position + CLERK_APPROACH
	_npc_aman = _resident_actor("xuchang_farmer_aman", "屯田户 · 阿满", "xuchang_farmer_aman", _p(765, 1365), "NE", Color.WHITE, 0.94)
	_npc_hauler = _resident_actor("xuchang_charcoal_hauler", "炭脚 · 赵三", "xuchang_charcoal_hauler", _p(1755, 1320), "SW", Color.WHITE, 0.98)

	for it in interactables:
		if it.node != null:
			it.radius = 64.0

func _build_portals() -> void:
	# 1. Wenyuan Bookshop (NE, steps face SE / +u)
	_door("enter_bookshop", "文渊书肆", "文渊书肆", _p(1605, 400), Vector2(142, 82), Vector2(-110, -140), Vector2(12, 34))
	# 2. Prefectural Armory (SE, steps face SW / +v)
	_door("enter_armory", "百工甲兵铺", "百工甲兵铺", _p(1510, 1225), Vector2(148, 84), Vector2(10, -130), Vector2(0, 34))
	# 3. West Granary Courtyard (West alley off Yamen plaza)
	_door("enter_granary_yard", "城西官仓暗院", "官仓暗院", _p(115, 650), Vector2(148, 92), Vector2(-70, -110), Vector2(0, 36))
	# 4. South Gate Exit to Central Plains Overworld
	_door("exit_south_gate", "出许昌南门 · 中原大地图", "出南门 · 官道", _p(980, 1920), Vector2(180, 96), Vector2(0, -90), Vector2(0, 36))

func _make_lantern_glow(pos: Vector2) -> Sprite2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color(1.0, 0.90, 0.52, 0.62), Color(0.98, 0.72, 0.28, 0.24), Color(0.98, 0.65, 0.20, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 96
	tex.height = 96
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.position = pos
	sp.visible = false
	fg_layer.add_child(sp)
	return sp

func _process(delta: float) -> void:
	super._process(delta)
	if not is_inside_tree():
		return
	var exploring := not dialogue.is_open() and not hud.is_modal_open()
	if _lamp_hint and player:
		_lamp_hint.visible = player.position.distance_to(_p(EAST_LANTERN_UV.x, EAST_LANTERN_UV.y)) < 145.0 and exploring
	if _schedule_lbl and player:
		_schedule_lbl.visible = player.position.distance_to(_p(1310, 1245)) < 250.0 and exploring

func npc_quest_badge(id: String) -> String:
	var f := GameState.world_flags
	var resolved := bool(f.get("xuchang_case_resolved", false))
	var xy_resolved := bool(f.get("xunyu_tuntian_resolved", false))
	var xy_started := bool(f.get("xunyu_tuntian_started", false))
	if id == "guojia" and not GameState.has_hero("guojia"):
		return "main"
	if id == "xunyu" and not GameState.has_hero("xunyu") and Origins.shown("xunyu"):
		return "main"
	if id == "cui_steward" and xy_started and not xy_resolved:
		return "main"
	if id == "xuchang_clerk" and not resolved and (_count_clues() >= 2 or bool(f.get("xuchang_people_calmed", false))):
		return "main"
	if id == "xuchang_courier":
		var sima_ready := GameState.get_faction_hero_count("wei") >= GameState.STRATEGIST_THRESHOLD or bool(f.get("sima_yi_lead_unlocked", false))
		if sima_ready and not bool(f.get("sima_yi_note_received", false)):
			return "main"
	if id == "xuchang_refugee":
		if XuchangLamp.can_tell_auntie():
			return "side"
		if not resolved and not bool(f.get("xuchang_people_calmed", false)):
			return "main"
	if id == "xuchang_clerk_cheng":
		if ForgeQueue.has_xing_tally() and not ForgeQueue.voucher_stamped() and not ForgeQueue.is_finished():
			return "side"
		if ForgeQueue.outcome() == "tools_first" and not ForgeQueue.fine_settled():
			return "side"
	if id == "xuchang_charcoal_hauler" and ForgeQueue.is_known() and not ForgeQueue.charcoal_checked() and not ForgeQueue.is_finished():
		return "side"
	if id == "xuchang_farmer_aman" and not ForgeQueue.is_finished():
		return "side"
	return ""

func _count_clues() -> int:
	var c := 0
	if GameState.has_item("xuchang_clue_seal"): c += 1
	if GameState.has_item("xuchang_clue_ledger"): c += 1
	if GameState.has_item("xuchang_clue_luheng_letter"): c += 1
	return c

func _refresh_xuchang_visuals() -> void:
	var resolved := bool(GameState.world_flags.get("xuchang_case_resolved", false))
	var recruited := GameState.has_hero("guojia")
	var xy_resolved := bool(GameState.world_flags.get("xunyu_tuntian_resolved", false))
	var xy_recruited := GameState.has_hero("xunyu")
	for book in Rations.BOOKS:
		if Rations.delivered(book) and not _tea_goods.has(book):
			_place_tea_goods(book)
	if _relief_cart_1: _relief_cart_1.visible = resolved or xy_resolved
	if _relief_cart_2: _relief_cart_2.visible = resolved
	if _npc_clerk: _npc_clerk.visible = not resolved
	if _npc_guojia: _npc_guojia.visible = not recruited
	if _npc_xunyu: _npc_xunyu.visible = not xy_recruited and Origins.shown("xunyu")
	if _npc_cui: _npc_cui.visible = not xy_resolved

	if _lamp_hint:
		_lamp_hint.text = XuchangLamp.lantern_hint()
	if _lamp_glow:
		_lamp_glow.visible = XuchangLamp.route() != ""

	# R65 Visible Revisit Updates (Schedule Board, Charcoal Cart, Notice Board Reprimand, Aman's Bundles)
	var badge := ForgeQueue.schedule_board_badge()
	if _schedule_lbl:
		_schedule_lbl.text = String(badge.title)
		_schedule_lbl.add_theme_color_override("font_color", Color(badge.col))
	if _schedule_board:
		var army_tag := _schedule_board.get_node_or_null("ArmyTag") as Polygon2D
		var tools_tag := _schedule_board.get_node_or_null("ToolsTag") as Polygon2D
		var out := ForgeQueue.outcome()
		if army_tag and tools_tag:
			match out:
				"charcoal_paid", "reordered":
					army_tag.color = Color("6cc28e")
					tools_tag.color = Color("6cc28e")
				"army_first":
					army_tag.color = Color("6cc28e")
					tools_tag.color = Color("80786c")
				"tools_first":
					army_tag.color = Color("c9845b") if ForgeQueue.fine_settled() else Color("c94332")
					tools_tag.color = Color("6cc28e")
				_:
					army_tag.color = Color("d8a956") if ForgeQueue.voucher_stamped() else Color("c95742")
					tools_tag.color = Color("76b88e") if ForgeQueue.plan_reordered() else Color("d8a956")
	if _reprimand_slip:
		_reprimand_slip.visible = ForgeQueue.has_public_reprimand()
		_reprimand_slip.modulate = Color("a67c52") if ForgeQueue.fine_settled() else Color.WHITE
	var coal_used := ForgeQueue.outcome() in ["charcoal_paid", "reordered"]
	if _charcoal_sacks_art:
		_charcoal_sacks_art.visible = not coal_used
	if _charcoal_damp_fill:
		_charcoal_damp_fill.visible = not coal_used and not ForgeQueue.charcoal_checked()
	if _charcoal_dry_fill:
		_charcoal_dry_fill.visible = not coal_used and ForgeQueue.charcoal_checked()
	if _charcoal_empty_art:
		_charcoal_empty_art.visible = coal_used
	if _coal_crate_art:
		_coal_crate_art.visible = not coal_used
	if _aman_revisit_sacks:
		_aman_revisit_sacks.visible = ForgeQueue.outcome() in ["charcoal_paid", "reordered", "tools_first"]
	if is_inside_tree() and _grid_ready:
		_refresh_footprints()

func _on_portal_entered(portal_id: String) -> void:
	AudioManager.play_sfx("click")
	match portal_id:
		"enter_bookshop":
			SceneRouter.enter_subscene("xuchang_bookshop_interior", Vector2(585, 522), "xuchang_main_street", Paving.bookshop_return(), "SW", "xuchang_bookshop_door")
		"enter_armory":
			SceneRouter.enter_subscene("xuchang_forge_interior", Vector2(552, 524), "xuchang_main_street", Paving.armory_return(), "SW", "xuchang_armory_door")
		"enter_granary_yard":
			SceneRouter.enter_subscene("xuchang_granary_yard", Vector2(780, 620), "xuchang_main_street", Paving.granary_return(), "SE", "xuchang_west_alley")
		"exit_south_gate":
			SceneRouter.leave_subscene("overworld_map", WorldRegistry.gate_return("xuchang_main_street"), "S")

func _trigger_interact(id: String) -> void:
	AudioManager.play_sfx("click")
	match id:
		"guojia":
			_talk_guojia()
		"xunyu":
			_talk_xunyu()
		"cui_steward":
			if not Origins.recall(dialogue, "xunyu", _refresh_xuchang_visuals):
				_talk_cui_steward()
		"xuchang_clerk":
			_talk_clerk()
		"xuchang_refugee":
			_talk_refugee()
		"xuchang_courier":
			_talk_courier()
		"notice_board":
			_inspect_notice_board()
		"lamp_lantern":
			dialogue.start_dialogue(XuchangLamp.lantern())
		"xuchang_gate_guard":
			if not GameState.is_in_battle_squad("xu_chu"):
				_play_resident_action(_npc_gate_guard, "passcheck_SE", "SE", Vector2(80,245), [0.25, 0.25, 0.45, 0.30])
			var lines := ForgeQueue.talk_gate_guard()
			lines[0].choices = [
				{"id": "walk_south_intel", "label": "打听出南门往槐荫镇的路况"},
				{"id": "walk_clerk", "label": "问路 · 沿街走到程简的配给案前"},
				{"id": "walk_bookshop", "label": "问路 · 走到文渊书肆门前"},
				{"id": "walk_armory", "label": "问路 · 走到百工甲兵铺门前"},
				{"id": "xc_leave", "label": "我自己逛逛"}]
			dialogue.start_dialogue(lines)
		"xuchang_clerk_cheng":
			var lines := ForgeQueue.talk_cheng()
			lines[0].choices.push_front({"id": "check_register", "label": "请程简翻查口粮与籽种配给册"})
			dialogue.start_dialogue(lines)
		"tea_relief", "tea_seed":
			var book := id.trim_prefix("tea_")
			var action := "卸袋，留在茶亭分领" if Rations.loaded(book) else "装车，方便推到巷口"
			dialogue.start_dialogue([{"speaker": "{player_name}", "title": "茶亭 · " + Rations.BOOKS[book].name,
				"text": Rations.note(book) + " 这是乡亲们的份额。",
				"choices": [{"id": "load_" + book, "label": action}, {"id": "xc_leave", "label": "先不动它"}]}])
		"xuchang_farmer_aman":
			if ForgeQueue.outcome() in ["charcoal_paid", "reordered", "tools_first"]:
				_play_resident_action(_npc_aman, "plowcheck_NE", "NE", Vector2(80,226), [0.30, 0.25, 0.30, 0.35])
			dialogue.start_dialogue(ForgeQueue.talk_aman())
		"xuchang_charcoal_hauler":
			dialogue.start_dialogue(ForgeQueue.talk_hauler())
		"forge_schedule_board":
			dialogue.start_dialogue(ForgeQueue.inspect_schedule_board())
		"charcoal_cart":
			dialogue.start_dialogue(ForgeQueue.inspect_charcoal_cart())
	_refresh_xuchang_visuals()

# Keep both loading bays clear of the speaker and her approach ring. The
# physical stock, contact shadow and E/mouse target only exist after receipt.
func _place_tea_goods(book: String) -> void:
	var at := _npc_refugee.position + (Vector2(155, -25) if book == "relief" else Vector2(-53, 151))
	var foot := make_iso_diamond(at - Vector2(0, 10), 35, 28)
	obstacle_polygons.append(foot)
	var sacks := add_iso_prop("grain_sacks", at, 0.43)
	var cart := add_iso_prop("grain_cart", at, 0.48, PackedVector2Array(), null, Vector2(-34, 0))
	occlusion.register_tall_prop(cart)
	add_spot_interactable("tea_" + book, at, 58.0)
	var spot: Dictionary = interactables.back()
	spot.hint = Rations.BOOKS[book].name + " · 装卸"
	_tea_goods[book] = {
		"cart": cart, "sacks": sacks, "spot": spot,
		"cart_shadow": _add_soft_contact_shadow(cart, foot),
		"sacks_shadow": _add_soft_contact_shadow(sacks, foot)
	}
	_show_load(book)

func _show_load(book: String) -> void:
	var bay: Dictionary = _tea_goods[book]
	bay.cart.visible = Rations.loaded(book)
	bay.sacks.visible = not bay.cart.visible
	bay.cart_shadow.visible = bay.cart.visible
	bay.sacks_shadow.visible = bay.sacks.visible
	bay.spot.silhouette = bay.cart if bay.cart.visible else bay.sacks

func _check_register() -> void:
	_play_resident_action(_npc_cheng, "ledger_SE", "SE", Vector2(80,226), [0.30, 0.25, 0.30, 0.40])
	dialogue.start_dialogue([{"speaker": _npc_cheng.display_name, "title": "屯田司 · 常例配给册", "portrait": ForgeQueue.P_CHENG,
		"text": Rations.register_line("relief") + "\n" + Rations.register_line("seed"),
		"choices": Rations.register_choices()}])

func _transfer(book: String, handover: bool) -> void:
	if not Rations.record(book, handover):
		return
	_refresh_xuchang_visuals()
	GameState.save_story_checkpoint()
	var goods: String = Rations.BOOKS[book].name
	if handover:
		var call := "领口粮的，照户号来！米车停在石灯旁，腿脚不便的先来。" if book == "relief" else "领籽种的，到阿满身边来！一户一包，留到下种，可别倒进米锅里。"
		dialogue.start_dialogue([{"speaker": "许昌灾民阿婶", "title": "茶亭 · " + goods, "portrait": "res://assets/art_han25d/portraits/refugee_woman.webp",
			"text": call + " 回单捎给官署了。劳你搭把手，点旁边这批货就能装车、卸袋。"}])
	else:
		hud.show_toast("%s凭单已签。请送到茶亭，交给阿婶叫号。" % goods)

func _direct_walk(destination: Vector2) -> void:
	_clear_navigation()
	var path := _plan_route_to(destination)
	if path.is_empty():
		hud.show_toast("前路不通，换个落脚处再走。")
		return
	_route = path
	_next_corner()

func _quote_load(city: String) -> void:
	var lines := PackedStringArray()
	var here := 0
	var there := 0
	for item in TradeSystem.GOODS:
		var count := GameState.get_item_count(item)
		if count <= 0:
			continue
		var local_price := TradeSystem.get_sell_price(GameState, "xuchang", item)
		var away_price := TradeSystem.get_sell_price(GameState, city, item)
		here += count * local_price
		there += count * away_price
		lines.append("%s ×%d" % [TradeSystem.GOODS[item].name, count])
	var dest: String = TradeSystem.CITY_NAMES[city]
	var text := ""
	if lines.is_empty():
		var price := TradeSystem.get_buy_price("xuchang")
		var sale := TradeSystem.get_sell_price(GameState, city, TradeSystem.get_city_export_id("xuchang"))
		var stock := TradeSystem.get_city_stock(GameState, "xuchang")
		text = "没带商货？文渊书肆的兵书还余 %d 份。按一份算，买入 %d 两，运到%s可卖 %d 两，差价 %+d 两。" % [stock, price, dest, sale, sale - price]
	else:
		text = "%s。\n整担在许昌可卖 %d 两，运到%s可卖 %d 两，相差 %+d 两。" % ["、".join(lines), here, dest, there, there - here]
	dialogue.start_dialogue([{"speaker": "许昌驿使", "title": "驿亭 · 两地比价", "portrait": "res://assets/art_han25d/portraits/courier_ashun.webp", "text": text}])

func _inspect_notice_board() -> void:
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	var body := "告示贴着一份盖有朱印的《征调军粮令》，竟将拨给豫州灾民的三百石救荒粮改调城西偏仓。印泥色暗、刻边毛糙——东北「文渊书肆」的周掌柜熟谙印信文墨，城西暗巷则直通官仓暗院。"
	if bool(GameState.world_flags.get("xuchang_case_resolved", false)):
		body = "旧日伪造的《征调军粮令》已被撤下，换作新贴的《豫州救荒开仓安民榜》。"
	body += ForgeQueue.notice_board_extra_line()
	var scouted := String(GameState.world_flags.get("huaixu_ridge_peddler", "")) == "scouted"
	var ridge_status := "近日已有行客摸清野径暗哨，险情稍减但仍须戒备。" if scouted else "野径中段塌坡险峻、游哨频出（推荐 Lv.2–3），行旅量力择道。"
	body += "\n\n【南道驿况】出南门往槐荫镇分两路：东绕「许槐官道」经「十里驿亭」约四十余步，巡骑常过，驿亭付十五两可歇脚回气；直南「槐岗野径」约三十步，%s" % ridge_status
	dialogue.start_dialogue([{
		"speaker": "{player_name}", "title": "许昌官府布告栏", "portrait": p_lin,
		"text": body
	}])

func _talk_guojia() -> void:
	var p_gj := "res://assets/art_han25d/portraits/guojia.webp"
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	var granary_won := bool(GameState.world_flags.get("xuchang_granary_cleared", false))
	var resolved := bool(GameState.world_flags.get("xuchang_case_resolved", false))
	var clues := _count_clues()
	var calmed := bool(GameState.world_flags.get("xuchang_people_calmed", false))

	if granary_won and not resolved:
		_complete_xuchang_case("courage")
		return

	if resolved and not GameState.has_hero("guojia"):
		_recruit_guojia_sequence()
		return

	var choices: Array = []
	if clues >= 2:
		choices.append({"id": "xc_solve_wisdom", "label": "【智·查账对质】已集齐 %d 份铁证，当街揭穿王奎伪造军令！" % clues, "style": "jade"})
	if calmed:
		choices.append({"id": "xc_solve_benevolence", "label": "【仁·安民作证】已安抚饥民，邀百姓齐赴官署作证破局！", "style": "jade"})
	choices.append({"id": "xc_ask_hint", "label": "请教奉孝兄：眼下查案有哪些门路？"})
	choices.append({"id": "xc_leave", "label": "我再在许昌城里走访看看"})

	dialogue.start_dialogue([
		{"speaker": "郭嘉", "title": "颍川奇佐", "portrait": p_gj,
		 "text": "这位游侠目光笃定，想必也是冲着官署门口那道古怪的「调粮军令」而来？在下颍川郭嘉字奉孝。有人借假军令囤积救荒粮，又反诬我多管闲事、扣了我举荐文书。"},
		{"speaker": "{player_name}", "title": "浑仪游侠", "portrait": p_lin,
		 "text": "原来是郭奉孝先生！在下{player_name}。这起囤粮案背后恐怕牵连着扰乱时序的暗脉，不知先生打算如何破局？"},
		{"speaker": "郭嘉", "title": "颍川奇佐", "portrait": p_gj,
		 "text": "破局何必拘泥一格？【智】可去东北「文渊书肆」查验印泥底簿，凑齐两证当街戳穿王奎；【仁】可先济助城南乡亲、聚众作证；【勇】则可直入城西「官仓暗院」击破私兵夺回真账！",
		 "choices": choices}
	])

func _talk_clerk() -> void:
	var p_wk := "res://assets/art_han25d/portraits/elder_zhou.webp"
	var clues := _count_clues()
	var calmed := bool(GameState.world_flags.get("xuchang_people_calmed", false))
	var choices: Array = []
	if clues >= 2:
		choices.append({"id": "xc_solve_wisdom", "label": "【智·亮证对质】王奎！伪印朱砂与调粮底簿俱在，你还敢狡辩？！", "style": "jade"})
	if calmed:
		choices.append({"id": "xc_solve_benevolence", "label": "【仁·民心作证】城南乡亲已齐聚作证，立刻开仓还粮！", "style": "jade"})
	choices.append({"id": "xc_leave", "label": "冷哼一声，暂且退开另寻实证"})

	dialogue.start_dialogue([
		{"speaker": "司仓吏王奎", "title": "许昌司仓小吏", "portrait": p_wk,
		 "text": "闲杂人等滚远些！三百石官粮乃奉上峰急令封存，那穷酸书生郭嘉也敢质疑官印？没有铁证少在本吏面前胡言乱语！",
		 "choices": choices}
	])

func _talk_refugee() -> void:
	var entry := {"speaker": "许昌灾民阿婶", "title": "茶亭边的乡亲", "portrait": "res://assets/art_han25d/portraits/refugee_woman.webp"}
	var lines: Array = []
	var choices := Rations.aunt_choices()
	var body := ""
	if Rations.available("relief"):
		# The new notice is public. Do not turn hearsay into eyewitness testimony.
		body = "安民榜贴出来，司仓也换人了。"
		body += {"wisdom": "听说是从印信和账目里查出了假军令。", "benevolence": "那天乡亲们一道去作证，总算没白跑。", "courage": "听说城西私兵被打散，粮才追回来。"}.get(GameState.world_flags.get("xuchang_route", ""), "")
	elif GameState.world_flags.get("xuchang_people_calmed", false):
		body = "多亏少侠接济！目击王奎夜运官粮的乡亲都叫齐了，去找郭先生或王奎当众作证吧！"
	else:
		body = "王奎还扣着救荒口粮。我亲眼瞧见蒙面人把粮袋偷运进城西暗院！"
		choices.append({"id": "xc_help_silver", "label": "【仁】赠 60 两购粥，请乡亲联名作证（有 %d 两）" % GameState.gold, "style": "jade"})
		choices.append({"id": "xc_help_herbs", "label": "【仁】赠 1 份草药散或金疮药，请乡亲作证", "style": "jade"})
	if Rations.delivered("relief"):
		body += " 口粮已照号领到，米就在这儿。"
	if Rations.delivered("seed"):
		body += " 籽种已按七成田领到，秋后还得复核。" if GameState.world_flags.get("xunyu_route") == "compromise" else " 屯田的籽种也已领妥。"
	for book in Rations.BOOKS:
		if Rations.available(book) and not Rations.issued(book):
			body += " 领粮领种得凭单，劳你到官署找程简核册。"
			break
	lines.append(entry.merged({"text": body}))
	if Rations.available("relief") or Rations.available("seed"):
		var aside := ""
		if GameState.is_in_battle_squad("xunyu") and Rations.available("seed"):
			aside = "荀先生也来了！我记着呢，留着下种的可不能当口粮。"
		elif GameState.is_in_battle_squad("guanyu"):
			aside = "你身旁这位红脸长须的将军好生威风！"
		elif GameState.is_in_battle_squad("xu_chu"):
			aside = "你身旁这位壮士，进茶亭时可得留神，别叫大锤碰了门楣。"
		if aside != "":
			lines.append(entry.merged({"text": aside}))
	if GameState.claimed_rewards.has("xuchang_lamp_thanks") and XuchangLamp.auntie_revisit_line() != "":
		lines.append(entry.merged({"text": XuchangLamp.auntie_revisit_line()}))
	if XuchangLamp.can_tell_auntie():
		choices.append({"id": "lamp_tell_auntie", "label": "说起东石灯与西仓那捆红绳抄卷的事", "style": "jade"})
	if not choices.is_empty():
		choices.append({"id": "xc_leave", "label": "暂且告辞"})
		lines.back().choices = choices
	dialogue.start_dialogue(lines)

func _talk_courier() -> void:
	var p_cur := "res://assets/art_han25d/portraits/courier_ashun.webp"
	var p_xy := "res://assets/art_han25d/portraits/xunyu.webp"
	var p_gj := "res://assets/art_han25d/portraits/guojia.webp"
	var sima_ready := GameState.get_faction_hero_count("wei") >= GameState.STRATEGIST_THRESHOLD
	if sima_ready and not bool(GameState.world_flags.get("sima_yi_note_received", false)):
		GameState.world_flags["sima_yi_lead_unlocked"] = true
		GameState.world_flags["sima_yi_note_received"] = true
		if GameState.claim_reward_once("sima_yi_lead_note_grant", {"item": "sima_yi_sealed_note", "wisdom": 4}):
			AudioManager.play_sfx("fanfare")
		GameState.save_story_checkpoint()
		_refresh_xuchang_visuals()
		var s_lines: Array = [
			{"speaker": "许昌驿使", "title": "河内急件 · 司马氏密札", "portrait": p_cur,
			 "text": "{player_name}少侠留步！方才有一位不留姓名的河内快马驿客递来这封黑漆火封的密札，指名交予「令许褚、郭嘉、荀彧三英并聚豫州的浑仪游侠」！"},
			{"speaker": "河内司马懿（书札）", "title": "冢虎遥书 · 下一步线索", "portrait": p_cur,
			 "text": "「{player_name}足下：豫州三英（虎痴、奉孝、文若）竟能同襄一客，足见君非寻常江湖侠士。洛阳旧脉陆衡谋逆非止一城之乱，司马懿现正暗察邺城与洛阳太史废墟之变。待北方驿道贯通、足下整备妥当，不妨北上邺城一叙——切记，乱世观势，莫轻信表象。河内司马仲达谨启。」"}
		]
		var xun_present := GameState.is_in_battle_squad("xunyu")
		if xun_present:
			s_lines.append({"speaker": "荀彧", "title": "颍川王佐", "portrait": p_xy,
				"text": "……河内司马防次子司马仲达？此人深沉莫测、藏锋不露，能主动致书于你，可见你连平豫州两案已惊动北地名士。他日北赴邺城与他深谈，务须审慎观其志向。"})
		if GameState.is_in_battle_squad("guojia"):
			var reply := "哈哈，文若兄何必这般紧绷？" if xun_present else ""
			s_lines.append({"speaker": "郭嘉", "title": "颍川奇佐", "portrait": p_gj,
				"text": reply + "司马仲达既肯亮出洛阳废墟的暗脉线索，便说明他眼下与陆衡并非一路人！此事已记入「纪事」，待北道贯通再与他当面过招不迟！"})
		dialogue.start_dialogue(s_lines)
		return

	var resolved := bool(GameState.world_flags.get("xuchang_case_resolved", false))
	var xy_done := bool(GameState.world_flags.get("xunyu_tuntian_resolved", false))
	var ny_done := bool(GameState.world_flags.get("nanyang_guanyu_resolved", false))
	var txt := "许昌城虽暂未卷入大战，却已是中原四通八达的枢纽。"
	if bool(GameState.world_flags.get("sima_yi_note_received", false)):
		txt += "河内司马氏那封黑漆密札已转交少侠——如今许褚、郭嘉、荀彧三位豫州柱石皆已归心，待北往邺城与洛阳废墟的驿道开放，司马仲达自会现身相候！"
	elif resolved and xy_done:
		txt += "假军令囤粮案与屯田黄册错籍案双双平息，如今许昌城里人人称颂{player_name}少侠与荀、郭二位先生！若槐荫镇的许壮士也已同行，听闻河内司马氏近日正向许昌打听豫州三英动向呢。"
	elif resolved:
		txt += "假军令案破获后集市热闹不少，不过官署前那位崔家管事手里有张可疑的田契，先问问他吧。"
	elif xy_done:
		txt += "听说屯田那桩案子有了定论。城中司仓囤粮案若尚未查清，也可随时找郭先生或去东北文渊书肆打听。"
	else:
		txt += "最近官署前风声紧得很——一边是司仓囤粮风波，另一边崔家管事拿了张田契催人交地，东北「文渊书肆」掌柜见多识广，东南「百工甲兵铺」门前排期牌也正闹得火热。"
	if BehaviorLedger.npc_knows("xuchang_courier", ForgeQueue.EV_TOOLS_FIRST):
		txt += " 方才布告栏还新贴了百工甲兵铺军械延误的申饬通报，官城里果真是样样卡着限期。"
	if not ny_done and not bool(GameState.world_flags.get("sima_yi_note_received", false)):
		txt += " 另闻西南荆北「南阳宛城」急传河东海捕风声，少侠可自由安排行程。"
	dialogue.start_dialogue([{
		"speaker": "许昌驿使", "title": "豫州驿亭", "portrait": p_cur,
		"text": txt,
		"choices": [
			{"id": "quote_huaiyin", "label": "估一担货 · 比槐荫收价"},
			{"id": "quote_nanyang", "label": "估一担货 · 比南阳收价"},
			{"id": "quote_chaisang", "label": "估一担货 · 比柴桑收价"},
			{"id": "xc_leave", "label": "不劳估价了"}]
	}])

func _talk_xunyu() -> void:
	var p_xy := "res://assets/art_han25d/portraits/xunyu.webp"
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	var xy_resolved := bool(GameState.world_flags.get("xunyu_tuntian_resolved", false))
	var xy_won := bool(GameState.world_flags.get("xuchang_tuntian_won", false))
	var has_counterfoil := GameState.has_item("runan_land_counterfoil")
	var has_deed_flaw := GameState.has_item("cui_forged_deed_note")

	if xy_won and not xy_resolved:
		_complete_xunyu_tuntian("defense_battle")
		return

	if xy_resolved and not GameState.has_hero("xunyu"):
		_recruit_xunyu_sequence()
		return

	if not bool(GameState.world_flags.get("xunyu_tuntian_started", false)):
		GameState.world_flags["xunyu_tuntian_started"] = true
		_refresh_xuchang_visuals()
		dialogue.start_dialogue([
			{"speaker": "荀彧", "title": "尚书郎 · 颍川王佐", "portrait": p_xy,
			 "text": "阁下步履沉稳、目光清正，想必便是近来豫州乡野交口称赞的游侠{player_name}？在下颍川荀彧，字文若。眼下许昌屯田署正陷一桩棘手危局，非只凭刀剑可解。"},
			{"speaker": "{player_name}", "title": "浑仪游侠", "portrait": p_lin,
			 "text": "竟是王佐荀文若先生！方才见城南有崔氏家宰气焰嚣张，莫非与先生筹办的屯田有关？"},
			{"speaker": "荀彧", "title": "尚书郎 · 颍川王佐", "portrait": p_xy,
			 "text": "正是。去岁我募四十户汝南槐荫流民北迁垦荒，免赋三年以安生计。岂料今春《豫州屯田黄册》遭人暗改田界，豪强崔氏更持所谓「十年前祖契」强收官田、逐民出庄，反诬我侵占私产！"},
			{"speaker": "荀彧", "title": "尚书郎 · 颍川王佐", "portrait": p_xy,
			 "text": "无铁证而强压，世家必群起废屯田；若割田妥协，四十户老幼秋后便无处存身。欲破此局，须查两证：赴南面「槐荫镇」向周伯核取未改原册【汝南垦荒鱼鳞簿】，再当面勘验「崔氏家宰」的祖契破绽！",
			 "choices": [
				{"id": "xy_accept_audit", "label": "【法度清查】先生放心，我这便核取鱼鳞簿并勘验崔氏私契！", "style": "jade"},
				{"id": "xy_leave", "label": "我已知晓原委，先在城中走访"}
			 ]}
		])
		return

	var choices: Array = []
	if has_counterfoil and has_deed_flaw:
		choices.append({"id": "xy_resolve_lawful", "label": "【法度清查】两证俱全，当堂驳倒崔氏保住全部屯田！", "style": "jade"})
	if bool(GameState.world_flags.get("xunyu_compromise_ready", false)):
		choices.append({"id": "xy_resolve_compromise_test", "label": "【折中安民】已议定保住七成屯田并贴补籽种，请先生裁夺", "style": "crimson"})
	choices.append({"id": "xy_ask_progress", "label": "请教文若先生：核册查契尚缺哪一环？"})
	choices.append({"id": "xy_leave", "label": "容我继续走访查证"})

	var prog_hint := "鱼鳞簿（槐荫周伯处）：%s ｜ 崔氏私契勘伪：%s" % [
		"✓ 已取得" if has_counterfoil else "○ 待赴槐荫核取",
		"✓ 已识破" if has_deed_flaw else "○ 待查验崔氏家宰私契"
	]
	dialogue.start_dialogue([{
		"speaker": "荀彧", "title": "尚书郎 · 颍川王佐", "portrait": p_xy,
		"text": "{player_name}君辛苦了。法度之立，贵在证凭严密、不冤一人亦不纵豪强。眼下进展：%s。君有何决断？" % prog_hint,
		"choices": choices
	}])

func _talk_cui_steward() -> void:
	var p_cui := "res://assets/art_han25d/portraits/cui_steward.webp"
	if bool(GameState.world_flags.get("xuchang_tuntian_won", false)):
		dialogue.start_dialogue([{
			"speaker": "崔氏家宰", "title": "失势家宰", "portrait": p_cui,
			"text": "唔……你与荀彧竟连庄中护院都打散了！好、好，我立刻收起界桩，回官署听候发落便是！"
		}])
		return

	if not bool(GameState.world_flags.get("xunyu_tuntian_started", false)):
		dialogue.start_dialogue([{
			"speaker": "崔氏家宰", "title": "许昌豪强家宰", "portrait": p_cui,
			"text": "哼，官署前那位荀尚书真以为一纸屯田令就能把颍水西岸的沃土分给外乡流民？我家老爷手握十年前的祖传田契，闲人少管闲事！"
		}])
		return

	var choices: Array = []
	if not GameState.has_item("cui_forged_deed_note"):
		choices.append({"id": "cui_inspect_deed", "label": "【审验私契】把你所谓「十年前祖契」拿来细看！", "style": "jade"})
	if not bool(GameState.world_flags.get("xunyu_compromise_ready", false)):
		choices.append({"id": "cui_negotiate_compromise", "label": "【折中斡旋】保七成公田归民，出 120 两贴补量田（持 %d 两）" % GameState.gold, "style": "jade"})
	choices.append({"id": "cui_start_tuntian_battle", "label": "【雷霆护田】携荀彧当场驱逐拔桩豪奴！（允许撤退）", "style": "crimson"})
	choices.append({"id": "xy_leave", "label": "暂且冷眼退开"})

	dialogue.start_dialogue([
		{"speaker": "崔氏家宰", "title": "许昌豪强家宰", "portrait": p_cui,
		 "text": "又是替荀文若跑腿的游侠？笑话！我手里这份祖契白纸黑字写着『中平元年前立契，东抵许县屯田新界、西至颍水故道，税粮归崔氏私庄』！识相的就别拦着我们庄客去拔界桩，或者拿银钱体面了事！",
		 "choices": choices}
	])

func _complete_xunyu_tuntian(route: String) -> void:
	GameState.world_flags["xunyu_tuntian_resolved"] = true
	GameState.world_flags["xunyu_route"] = route
	var reward_payload: Dictionary = {}
	var banner := ""
	match route:
		"lawful_audit":
			reward_payload = {"gold": 150, "wisdom": 8, "benevolence": 6, "exp": 80, "jp": 90, "item": "wangzuo_tablet"}
			banner = "【法度清查 · 鱼鳞对勘】汝南原簿与伪契年代铁证如山，崔氏俯首，四十户流民安居屯田！获银 150 两、90 JP 与【王佐玉笏】！"
		"compromise":
			reward_payload = {"gold": 0, "wisdom": 4, "benevolence": 4, "exp": 75, "jp": 85, "item": "qingliu_seal_pouch"}
			banner = "【折中安民 · 立约存案】保住七成屯田并立下秋后复核之约，流民免于流离！获 85 JP 与【清流印囊】！"
		_:
			reward_payload = {"gold": 170, "courage": 8, "benevolence": 4, "exp": 85, "jp": 95, "item": "qingliu_seal_pouch"}
			banner = "【雷霆护田 · 驱逐豪奴】击溃崔氏豪奴并收回篡改田册，四十户屯田青苗尽数保全！获银 170 两、95 JP 与【清流印囊】！"

	if GameState.claim_reward_once("xunyu_tuntian_reward", reward_payload):
		AudioManager.play_sfx("fanfare")
		hud.show_toast(banner)
	_recruit_xunyu_sequence()

func _recruit_xunyu_sequence() -> void:
	var p_xy := "res://assets/art_han25d/portraits/xunyu.webp"
	var p_gj := "res://assets/art_han25d/portraits/guojia.webp"
	var p_xu := "res://assets/art_han25d/portraits/xu_chu.webp"
	var route := String(GameState.world_flags.get("xunyu_route", "lawful_audit"))
	var had_sima_before := bool(GameState.world_flags.get("sima_yi_lead_unlocked", false))
	GameState.recruit_hero("xunyu")
	GameState.save_autosave()
	_refresh_xuchang_visuals()

	var praise := "君不靠私斗、不屈权贵，竟跨城取回汝南鱼鳞原簿并当众勘破伪契年代，此乃真正安民立纲之风范！" if route == "lawful_audit" else ("君虽先以权宜保住流民过冬，仍知立约存案、秋后严核豪强，不失守法安民之本心。" if route == "compromise" else "豪强既敢纵奴拔桩，当以雷霆止暴；更难得君战后犹守法度、未伤无辜庄客。")
	var lines: Array = [
		{"speaker": "荀彧", "title": "颍川王佐", "portrait": p_xy,
		 "text": "%s {player_name}君，乱纪之下空坐官署难遏司天暗脉，荀彧愿携象牙朝笏与君同行——阵前我虽不擅冲锋，却能以「清议明心」「王佐策算」净除异常、稳固全军阵脚。" % praise}
	]
	if GameState.is_in_battle_squad("guojia"):
		lines.append({
			"speaker": "郭嘉", "title": "颍川奇佐", "portrait": p_gj,
			"text": "哈哈，文若兄肯出官署同行真是大喜事！往后你在后阵撑起「清议明辨」护住全队不受敌军暗算，我在旁放离火调顺位，许昌双士合璧岂不妙哉？"
		})
	elif GameState.is_in_battle_squad("xu_chu"):
		lines.append({
			"speaker": "许褚", "title": "谯郡虎痴", "portrait": p_xu,
			"text": "太好啦！荀先生懂法度又护着咱汝南乡亲，往后俺在前头砸敌，先生在后头给俺加防鼓舞，铁打的阵脚也撞不散！"
		})
	var wei_now := GameState.get_faction_hero_count("wei")
	if wei_now >= GameState.STRATEGIST_THRESHOLD and not had_sima_before:
		lines.append({
			"speaker": "旁白", "title": "曹魏三英归位 · 司马懿线索开启", "portrait": p_xy,
			"text": "【荀彧】已加入队伍！\n\n★ 许褚、郭嘉、荀彧三英并聚豫州！朱雀大街东侧的「许昌驿使」正急招手，似乎送来了一封来自河内司马氏的封缄密札。"
		})
	else:
		lines.append({
			"speaker": "旁白", "title": "名将归位 · 许昌常开", "portrait": p_xy,
			"text": "【荀彧】已加入队伍！（初始 110 JP，可在「技能」页研习王佐策术，在「队伍」页调整四人出战阵容。当前曹魏归位 %d/3）" % wei_now
		})
	dialogue.start_dialogue(lines)

func _complete_xuchang_case(route: String) -> void:
	GameState.world_flags["xuchang_case_resolved"] = true
	GameState.world_flags["xuchang_route"] = route
	var reward_payload: Dictionary = {}
	var route_banner := ""
	match route:
		"wisdom":
			reward_payload = {"gold": 160, "wisdom": 10, "benevolence": 4, "exp": 75, "jp": 85, "item": "yingchuan_satchel"}
			route_banner = "【智破假军令案】当街揭穿伪印破绽，王奎伏罪，三百石救荒粮安然归民！获银 160 两、85 JP 与【颍川策囊】！"
		"benevolence":
			reward_payload = {"gold": 140, "wisdom": 4, "benevolence": 12, "exp": 75, "jp": 85, "item": "jishi_pouch"}
			route_banner = "【仁安民心破局】百姓齐聚官署作证，不血刃逼退囤粮奸吏！获银 140 两、85 JP 与【济世药囊】！"
		_:
			reward_payload = {"gold": 180, "courage": 10, "exp": 85, "jp": 95, "item": "poan_token"}
			route_banner = "【勇捣城西暗仓】正面击破司天暗脉私兵，起获真账与屯粮！获银 180 两、95 JP 与【破暗令符】！"

	if GameState.claim_reward_once("xuchang_case_reward", reward_payload):
		AudioManager.play_sfx("fanfare")
		hud.show_toast(route_banner)

	_recruit_guojia_sequence()

func _recruit_guojia_sequence() -> void:
	var p_gj := "res://assets/art_han25d/portraits/guojia.webp"
	var p_xu := "res://assets/art_han25d/portraits/xu_chu.webp"
	var had_sima_before := bool(GameState.world_flags.get("sima_yi_lead_unlocked", false))
	GameState.recruit_hero("guojia")
	GameState.save_autosave()
	_refresh_xuchang_visuals()

	var lines: Array = [
		{"speaker": "郭嘉", "title": "颍川奇佐", "portrait": p_gj,
		 "text": "妙极！{player_name}兄处事进退有度，既替许昌百姓保住活命粮，又揪出了扰乱时序的洛阳旧脉尾巴。在下愿随兄台同行历练，以「离火奇策」与「兵贵神速」助阵！"}
	]
	if GameState.is_in_battle_squad("xu_chu"):
		lines.append({
			"speaker": "许褚", "title": "谯郡虎痴", "portrait": p_xu,
			"text": "哈哈！太好了，终于来位动脑子的先生！往后{player_name}兄弟居中策应、郭先生在后头用「兵贵神速」催我抡锤抢先手，管他什么暗脉伏兵都不够砸的！"
		})
	var wei_now := GameState.get_faction_hero_count("wei")
	if wei_now >= GameState.STRATEGIST_THRESHOLD and not had_sima_before:
		lines.append({
			"speaker": "旁白", "title": "曹魏三英归位 · 司马懿线索开启", "portrait": p_gj,
			"text": "【郭嘉】已加入队伍！许褚、郭嘉、荀彧三英并聚豫州，朱雀大街东侧的「许昌驿使」正急招手，似乎送来了一封来自河内司马氏的封缄密札。"
		})
	else:
		lines.append({
			"speaker": "旁白", "title": "名将归位 · 许昌常开", "portrait": p_gj,
			"text": "【郭嘉】已加入队伍！（初始 105 JP，可在「技能」页研习谋士策术；许昌城与文渊书肆将永久开放回访与补给。）"
		})
	dialogue.start_dialogue(lines)

func _on_dialogue_choice(choice_id: String) -> void:
	var was_checked := ForgeQueue.charcoal_checked()
	var was_stamped := ForgeQueue.voucher_stamped()
	if ForgeQueue.handle_choice(self, choice_id):
		if choice_id == "xfq_check_good" and not was_checked and ForgeQueue.charcoal_checked():
			_play_resident_action(_npc_hauler, "inspect_SW", "SW", Vector2(80,226), [0.25, 0.22, 0.15, 0.48])
		if choice_id == "xfq_submit_tally" and not was_stamped and ForgeQueue.voucher_stamped():
			_play_resident_action(_npc_cheng, "ledger_SE", "SE", Vector2(80,226), [0.30, 0.25, 0.30, 0.40])
		_refresh_xuchang_visuals()
		return
	if choice_id.begins_with("lamp_"):
		XuchangLamp.choose(self, choice_id)
		_refresh_xuchang_visuals()
		return
	match choice_id:
		"walk_south_intel":
			var th := EncounterSystem.assess_threat(GameState, "huaixu_ridge")
			var scouted := String(GameState.world_flags.get("huaixu_ridge_peddler", "")) == "scouted"
			var ridge_txt := "直南槐岗野径约三十步，暗哨虽被摸清了些，仍有二阶游哨出没。" if scouted else "直南槐岗野径约三十步，虽近十来步但多乱石伏哨（推荐 Lv.2–3），中段塌坡还有货郎受困。"
			var tip := "你眼下均级 Lv.%.1f，回槐荫建议绕东边官道。" % float(th["avg_lv"]) if bool(th["is_danger"]) else "你如今均级 Lv.%.1f，两条路可按盘缠与脚程自择。" % float(th["avg_lv"])
			dialogue.start_dialogue([{
				"speaker": "南门军吏", "title": "许昌南门 · 南道路况",
				"portrait": "res://assets/art_han25d/portraits/xuchang_gate_guard.webp",
				"text": "出南门往南去槐荫镇：东绕许槐官道经十里驿亭约四十余步，官军巡骑常过，驿亭十五两管歇脚回气；%s %s" % [ridge_txt, tip]
			}])
		"walk_clerk":
			_direct_walk(_npc_cheng.position + CLERK_APPROACH)
		"walk_bookshop":
			_direct_walk(Paving.bookshop_return())
		"walk_armory":
			_direct_walk(Paving.armory_return())
		"quote_huaiyin", "quote_nanyang", "quote_chaisang":
			_quote_load(choice_id.trim_prefix("quote_"))
		"check_register":
			_check_register()
		"issue_relief", "issue_seed":
			_transfer(choice_id.trim_prefix("issue_"), false)
		"deliver_relief", "deliver_seed":
			_transfer(choice_id.trim_prefix("deliver_"), true)
		"load_relief", "load_seed":
			var book := choice_id.trim_prefix("load_")
			if _tea_goods.has(book) and Rations.delivered(book):
				GameState.world_flags["xuchang_cart_" + book] = not Rations.loaded(book)
				_show_load(book)
				GameState.save_story_checkpoint()
		"xc_solve_wisdom":
			_complete_xuchang_case("wisdom")
		"xc_solve_benevolence":
			_complete_xuchang_case("benevolence")
		"xc_ask_hint":
			hud.show_toast("提示：东北「文渊书肆」查伪印底簿，城南助灾民，或城西暗巷入「城西官仓暗院」强突。")
		"xc_help_silver":
			if GameState.gold >= 60:
				GameState.gold -= 60
				GameState.world_flags["xuchang_people_calmed"] = true
				GameState.add_virtues(0, 6, 0)
				_refresh_xuchang_visuals()
				hud.show_toast("已赠 60 两安抚灾民（仁 +6），乡亲愿出面联名作证！")
			else:
				hud.show_toast("随身银两不足 60 两。")
		"xc_help_herbs":
			if GameState.remove_item("cloud_valley_herbs", 1) or GameState.remove_item("jinchuang_balm", 1):
				GameState.world_flags["xuchang_people_calmed"] = true
				GameState.add_virtues(0, 6, 0)
				_refresh_xuchang_visuals()
				hud.show_toast("已分赠伤药安抚乡亲（仁 +6），乡亲愿出面联名作证！")
			else:
				hud.show_toast("行囊中暂无草药散或金疮药。")
		"xy_accept_audit":
			hud.show_toast("提示：南返槐荫镇向镇长周伯核取【汝南垦荒鱼鳞簿】，并在许昌广场审验崔氏家宰私契！")
		"xy_ask_progress":
			hud.show_toast("法度清查需【汝南垦荒鱼鳞簿】（槐荫周伯）+【崔氏私契勘伪笺】（审验崔氏家宰）；亦可斡旋折中或护田驱奴。")
		"cui_inspect_deed":
			var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
			dialogue.start_dialogue([{
				"speaker": "{player_name}", "title": "勘验崔氏私契 · 历史辨伪", "portrait": p_lin,
				"text": "仔细端详这份泛黄纸契：纸墨虽经烟熏做旧，正文却赫然写着『中平元年前立契，东抵许县屯田新界、西至颍水故道』——其中最致命的破绽在哪里？",
				"choices": [
					{"id": "cui_flaw_correct", "label": "【指出年代破绽】『许县屯田新界』乃黄巾乱后方才改置，十年前的祖契绝不可能提前出现此名！", "style": "jade"},
					{"id": "cui_flaw_wrong", "label": "质疑纸张颜色偏黄、不像真纸"},
					{"id": "xy_leave", "label": "先去文渊书肆向周掌柜请教许县旧界沿革"}
				]
			}])
		"cui_flaw_correct":
			if GameState.claim_reward_once("xunyu_deed_flaw_clue", {"item": "cui_forged_deed_note", "wisdom": 4}):
				AudioManager.play_sfx("fanfare")
				_refresh_xuchang_visuals()
				dialogue.start_dialogue([
					{"speaker": "崔氏家宰", "title": "许昌豪强家宰", "portrait": "res://assets/art_han25d/portraits/cui_steward.webp",
					 "text": "你、你休要胡言！那不过是抄契书吏顺手改了新地名……呃！"},
					{"speaker": "{player_name}", "title": "私契勘伪入手", "portrait": "res://assets/art_han25d/portraits/lin_qingyun.webp",
					 "text": "已记下铁证【崔氏私契勘伪笺】（智 +4）！再携槐荫镇长周伯封存的【汝南垦荒鱼鳞簿】，便可在荀彧面前彻底驳倒崔氏！"}
				])
		"cui_flaw_wrong":
			hud.show_toast("崔氏家宰冷笑搪塞：「老契泛黄再正常不过！」不妨细看契文里的『地名与年份』矛盾，或问问文渊书肆周掌柜。")
		"cui_negotiate_compromise":
			if GameState.gold >= 120:
				GameState.gold -= 120
				GameState.world_flags["xunyu_compromise_ready"] = true
				_refresh_xuchang_visuals()
				hud.show_toast("已出 120 两贴补量田籽种并与崔氏暂定七成归民契约，速回官署向荀彧呈报！")
			else:
				hud.show_toast("银两不足（折中贴补需 120 两，也可跨城核册零花费破案）。")
		"xy_resolve_lawful":
			_complete_xunyu_tuntian("lawful_audit")
		"xy_resolve_compromise_test":
			var p_xy := "res://assets/art_han25d/portraits/xunyu.webp"
			dialogue.start_dialogue([{
				"speaker": "荀彧", "title": "法度与权宜之问", "portrait": p_xy,
				"text": "君肯自掏腰包保住流民七成屯田、免去动刀兵，仁心可嘉。但荀彧不得不问一句：今日权宜留给崔氏三成粮税代办之利，若来岁豪强借约蚕食公田、欺压佃户，君当如何处置？",
				"choices": [
					{"id": "xy_comp_pass", "label": "【立约严核】公私田界明刻鱼鳞册、秋后官府与里正共核，豪强敢逾半步即按汉法革契究办！", "style": "jade"},
					{"id": "xy_comp_fail", "label": "到时候再拿钱息事宁人便是，多一事不如少一事"}
				]
			}])
		"xy_comp_pass":
			_complete_xunyu_tuntian("compromise")
		"xy_comp_fail":
			hud.show_toast("荀彧微微蹙眉：「一味姑息豪强，屯田不出三年必成空文。还请君再思长治久安之道。」")
		"cui_start_tuntian_battle":
			EncounterSystem.snapshot_return_point("xuchang_main_street", Paving.yamen_return(), "SE")
			SceneRouter.start_battle({
				"mode": "xuchang_tuntian",
				"is_story_battle": false,
				"guest_allies": ["xunyu"],
				"enemies": ["cui_retainer_cap", "cui_shield_guard", "cui_bow_guard"],
				"return_scene": "xuchang_main_street",
				"return_pos": Paving.yamen_return(),
				"title": "许昌城郊屯田 · 驱逐崔氏豪奴战",
				"subtitle": "荀彧助阵 · 护阵净除异常（允许撤退）"
			})
