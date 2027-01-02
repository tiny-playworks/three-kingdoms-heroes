extends "res://scripts/world/huaiyin_scene.gd"

const Stamp := preload("res://scripts/world/potter_stamp.gd")
const Letter := preload("res://scripts/world/huaiyin_letter.gd")
const PotterYard := preload("res://scripts/world/huaiyin_potter_yard.gd")
const BorrowedBowl := preload("res://scripts/world/borrowed_bowl.gd")
const HerbMarket := preload("res://scripts/world/huaiyin_herb_market.gd")
const LedgerAudit := preload("res://scripts/world/huaiyin_ledger_audit.gd")
const Paving := preload("res://scripts/world/huaiyin_paving.gd")
const Ledger := preload("res://scripts/systems/behavior_ledger.gd")

const Cargo := preload("res://scripts/world/huaiyin_cargo.gd")
const OccupationArt := preload("res://scripts/world/huaiyin_occupation_art.gd")
var _cargo: Sprite2D
var _bindings: Node2D
var _grain_cart_prop: Sprite2D
var _cart_bowls: Array[Sprite2D] = []
var _well_bowls: Array[Sprite2D] = []
var _well_record: Dictionary
var _heer: CharacterActor
var _mother: CharacterActor
var _handovers := {}
var _herbs := {}
const LETTER_FRAMES := {
	"heer": [
		preload("res://assets/art_han25d/huaiyin_hd/letter_event/heer-deliver-letter-sw_0.webp"),
		preload("res://assets/art_han25d/huaiyin_hd/letter_event/heer-deliver-letter-sw_1.webp"),
		preload("res://assets/art_han25d/huaiyin_hd/letter_event/heer-deliver-letter-sw_2.webp")],
	"refugee_woman": [
		preload("res://assets/art_han25d/huaiyin_hd/letter_event/apo-receive-letter-ne_0.webp"),
		preload("res://assets/art_han25d/huaiyin_hd/letter_event/apo-receive-letter-ne_1.webp"),
		preload("res://assets/art_han25d/huaiyin_hd/letter_event/apo-receive-letter-ne_2.webp")]
}
var _letter_prop: Sprite2D
var _letter_record: Dictionary
var _herb_spot_records: Dictionary = {}

func _p(u: float, v: float) -> Vector2:
	return Paving.point(u, v)

func _get_default_spawn() -> Vector2:
	return _p(120, 800)

func _spawn_player() -> void:
	# R42 street saves and old return-stack entries use x <= 1780. The new
	# street occupies a disjoint range, so an updated position never remaps.
	var old := SceneRouter.pending_spawn
	if old == _p(2195, 440):
		SceneRouter.pending_spawn = _p(1850, 727)
	if old.x >= 0 and old.x < 1900:
		var anchors := {
			Vector2(930, 650): _get_default_spawn(), Vector2(905, 575): _p(396, 338),
			Vector2(1175, 760): _p(1370, 274), Vector2(1215, 748): _p(1370, 274),
			Vector2(1180, 770): _p(1980, 805), Vector2(1260, 815): _p(2185, 805),
			Vector2(585, 725): _p(445, 919), Vector2(1035, 675): _p(1430, 1050),
			Vector2(1092, 760): _p(1420, 1220), Vector2(675, 922): _p(1530, 1285),
			Vector2(1445, 505): _p(1480, 60), Vector2(1175, 442): _p(1360, 480),
			Vector2(225, 298): _p(-166, 800), Vector2(1460, 930): _p(2270, 800)
		}
		var nearest := INF
		for before: Vector2 in anchors:
			var d := old.distance_squared_to(before)
			if d < nearest:
				nearest = d
				SceneRouter.pending_spawn = anchors[before]
	super._spawn_player()

func _build_scene() -> void:
	_street = true
	map_bounds = Rect2(1940, 210, 5240, 2790)
	walkable_polygons.append(make_iso_diamond(_p(1075, 825), 1405, 1105))
	hud.set_scene_title("汝南 · 槐荫镇")
	ground_layer.add_child(Paving.new())
	_ground_details()
	_build_blocks()
	_build_yards()
	_people()
	_neighbors()

	_door("enter_tavern", "醉月酒肆", _p(328, 318), Vector2(136, 76))
	_door("enter_potter", "缪家陶院", _p(292, 1232), Vector2(128, 72))
	_door("enter_shop", "百工药肆", _p(1278, 274), Vector2(156, 82))
	_door("enter_forge", "鲁记铁铺", _p(1850, 638), Vector2(148, 88))
	_door("exit_to_overworld", "出镇上官道", _p(-256, 800), Vector2(154, 100))
	_door("go_gudu_battle", "南郊古渡", _p(2400, 800), Vector2(154, 106))
	_refresh_world_visuals()

func _door(id: String, title: String, at: Vector2, extent: Vector2) -> void:
	add_portal(id, Rect2(at - extent * 0.5, extent), title)
	var door: Dictionary = portals.back()
	door.landing = at
	door.hit = Rect2(door.rect).expand(at - Vector2(0, 114))
	if id == "enter_potter":
		# The open leaf is uphill and left of the accessible stair landing.
		door.hit = Rect2(door.hit).expand(at - Vector2(130, 226))
	if id in ["exit_to_overworld", "go_gudu_battle"]:
		# Include the adjacent timber guidepost in the mouse approach area only.
		door.hit = Rect2(door.hit).expand(at + Vector2(90, -193))
	var caption := title
	if id == "exit_to_overworld":
		caption = "出镇 · 官道"
	elif id == "go_gudu_battle":
		caption = "南郊古渡"
	_mark_threshold(door, caption, Vector2(0, 35))

# Pivot at the footprint centre. Source pixels for the footprint are
# independent of the roof height and the buildings' different art anchors.
func _house(key: String, u: int, v: int, scale_v: float, centre: Vector2, a: int, b: int) -> Sprite2D:
	var origin := _p(u, v)
	var meta: Dictionary = DirectionalSprite2D.load_manifest().buildings[key]
	var offset := Vector2(meta.anchor_x, meta.anchor_y) - centre
	var footprint := make_iso_diamond(origin, a, b)
	var facade := add_iso_building(key, origin, scale_v, footprint, offset)
	_use_hd(facade, key)
	if occlusion != null and facade != null:
		occlusion.register_building(facade)
	return facade

func _build_blocks() -> void:
	# The tavern fronts the west alley. Across it, the drying yard leads
	# through to the apothecary. The forge opens directly on the old road.
	var tavern := _house("tea_tavern", 75, 315, 1.38, Vector2(260, 345), 174, 213)
	_hang_wine_banner(tavern)
	_house("apothecary", 1050, 280, 1.36, Vector2(265, 400), 183, 218)
	_house("weapon_shop", 1870, 430, 1.34, Vector2(270, 364), 182, 175)
	var home := _house("residence", 80, 1230, 1.27, Vector2(279, 394), 168, 205)
	# The candidate retains the original 2x canvas and footprint;
	# replace only these pixels, not the door or collision coordinates.
	home.texture = preload("res://assets/art_han25d/huaiyin_hd/residence_half_open_muse.webp")
	_house("nanyang_residence", 1000, 1210, 1.28, Vector2(280, 301), 190, 178)
	_house("chaisang_residence", 1940, 1200, 1.24, Vector2(196, 406), 139, 139)
	_house("residence", 1870, -104, 1.17, Vector2(279, 394), 158, 190)
	_house("nanyang_residence", 2350, 244, 1.12, Vector2(280, 301), 171, 152)
	_house("residence", 645, 1878, 1.17, Vector2(279, 394), 158, 188)
	_house("chaisang_residence", -237, 1585, 1.1, Vector2(196, 406), 125, 122)
	_house("nanyang_residence", 1610, 1930, 1.2, Vector2(280, 301), 173, 162)
	# The outer row sits beyond the east work area. Keep its contact shadow,
	# wall and roof together, clear of the tree, ground herbs and cargo.
	_house("residence", 2780, 1815, 1.26, Vector2(279, 394), 170, 197)
	_house("nanyang_residence", -95, -208, 1.16, Vector2(280, 301), 168, 168)
	# Roofs on the far side of the lanes continue past the camera limits.
	for u in [402, 1020, 1510, 2240]:
		_house("residence", u, -558, 1.16, Vector2(279, 394), 158, 188)
	for v in [194, 723, 1240, 1860]:
		_house("nanyang_residence", -645, v, 1.24, Vector2(280, 301), 180, 174)
	for pt in [Vector2(610, 75), Vector2(2150, 1100), Vector2(1308, 1038), Vector2(149, 1668),
			Vector2(280, 1885), Vector2(2100, 1940), Vector2(1760, 1580), Vector2(-180, 486),
			Vector2(-230, 1035), Vector2(735, -243), Vector2(2210, 581), Vector2(1200, 1770)]:
		_tree(_p(pt.x, pt.y))
	for u in range(-324, 3000, 284):
		_tree(_p(u, 2170 + 43 * sin(u)))
	for v in range(-440, 2200, 310):
		_tree(_p(2710 + 57 * cos(v), v))

func _tree(at: Vector2) -> void:
	var scale_v := 1.02 + sin(at.x) * 0.17
	var tree := add_iso_prop("ancient_locust_tree", at, scale_v, make_iso_diamond(at - Vector2(0, 23), 42, 44))
	tree.modulate = Color(0.92 + 0.07 * sin(at.y), 0.97, 0.89)
	_use_hd(tree, "ancient_locust_tree")
	if occlusion != null and tree != null:
		occlusion.register_tree(tree)

# Calibrate independent street props against the adult character (~106 world
# pixels tall). Actual architecture, door landings, trees and camera stay fixed.
const PROP_SCALE_TUNING := {
	"oil_barrel": 0.66, "stone_lantern": 0.66,
	"grain_sacks": 0.76, "dock_cargo": 0.78, "grain_cart": 0.70,
	"training_dummy": 0.63
}
const TALL_OCCLUDER_PROPS := ["grain_cart", "dock_cargo", "shrine_niche"]

func _object(key: String, u: int, v: int, factor: float, a: int, b: int) -> Sprite2D:
	var at := _p(u, v)
	var size_ratio: float = PROP_SCALE_TUNING.get(key, 1.0)
	# Shrink the footprint with the object, rather than leaving invisible bulk.
	var sp := add_iso_prop(key, at, factor * size_ratio,
		make_iso_diamond(at - Vector2(0, b * 0.46 * size_ratio), a * size_ratio, b * size_ratio))
	if occlusion != null and sp != null and key in TALL_OCCLUDER_PROPS:
		occlusion.register_tall_prop(sp)
	return sp

func _spot(id: String, title: String, at: Vector2, radius: float) -> void:
	add_spot_interactable(id, at, radius)
	var record: Dictionary = interactables.back()
	record.hint = title

func _build_yards() -> void:
	# From the road the player sees the bowls before seeing the missing cart.
	if GameState.quest_stage >= 3 and not GameState.world_flags.get("ford_rescue_pending", false):
		_grain_cart_prop = _object("grain_cart", 150, 1015, 0.88, 52, 70)
	_object("grain_sacks", 238, 977, 0.55, 42, 42)
	# Keep the west lane clear. On the return trip the grain is being
	# unloaded by Zhou instead of sitting at the depot.
	if GameState.quest_stage >= 3:
		_object("grain_sacks", 166, 865, 0.48, 34, 30)
	else:
		_object("grain_sacks", 636, 606, 0.59, 38, 48)
	_object("dock_cargo", 1294, 510, 0.59, 39, 42)
	# The server stands behind a low table. Group the bowls under one depth pivot.
	var centre := _p(360,1008)
	var table := add_prop("res://assets/art_han25d/props/zhou_supper_board.svg",centre+Vector2(0,26),32)
	var footprint := make_iso_diamond(centre,19,69)
	obstacle_polygons.append(footprint)
	# The board is centred, unlike the top-left-anchored props in add_iso_prop.
	_shade(centre, Vector2(196, 54), Vector2(2, -1).angle())
	for i in 5:
		var bowl := add_prop("res://assets/art_han25d/props/zhou_empty.webp", Vector2(26,-13)*(i-2)-Vector2(0,45),34,0.292,table)
		bowl.region_enabled = true
		bowl.region_rect = Rect2(96 * i, 0, 96, 80)
		_cart_bowls.append(bowl)
	# At street zoom the high pennant can leave the frame near the steps.
	# A low paper seal on a cloth-covered cask repeats the sign at eye level.
	_object("oil_barrel", 274, 136, 0.52, 22, 21)
	var cask := _object("oil_barrel", 287, 197, 0.67, 27, 26)
	var seal := Node2D.new()
	seal.position = Vector2(0, -53)
	cask.add_child(seal)
	_spot("wine_seal", "酒坛封泥", cask.position, 55)
	var paper := Polygon2D.new()
	paper.polygon = PackedVector2Array([Vector2(0,-26),Vector2(27,0),Vector2(0,26),Vector2(-27,0)])
	paper.color = Color("a7301b")
	seal.add_child(paper)
	_wine_character(seal, Vector2(-15.5, -27))
	_spot("five_bowls", "周伯的五只碗", centre, 50)
	interactables.back().silhouette = table
	interactables.back().approach = centre + Vector2(84,32)
	var well := _p(1325, 1270)
	_object("village_well", 1325, 1270, 0.91, 50, 55)
	for i in 2:
		var cup := add_prop("res://assets/art_han25d/props/zhou_empty.webp", well + Vector2(25 + i * 27, 4), 180 + i * 9, 0.29)
		cup.region_enabled = true
		cup.region_rect = Rect2(i * 96, 0, 96, 80)
		_well_bowls.append(cup)
	_spot("well_bowl", "井沿的瓷碗", well + Vector2(26, -9), 69)
	_well_record = interactables.back()
	var shrine_scroll_art := _object("shrine_niche", 1600, 1305, 0.87, 29, 39)
	_spot("shrine_scroll", "古槐石龛", _p(1600, 1305), 59)
	interactables.back().silhouette = shrine_scroll_art
	for herb_def in [
		["herb_spot_well", _p(1340, 1132)],
		["herb_spot_south", _p(1626, 1567)],
		["herb_spot_east", _p(2126, 1181)]
	]:
		var hid: String = herb_def[0]
		_spot(hid, HerbMarket.spot_hint(hid), herb_def[1], 44)
		var patch := Sprite2D.new()
		patch.position = herb_def[1]
		patch.scale = Vector2.ONE * 0.5
		patch.offset = Vector2(0,-22)
		ysort_world.add_child(patch)
		_herbs[hid] = patch
		_herb_spot_records[hid] = interactables.back()
		interactables.back().silhouette = patch
		interactables.back().approach = patch.position + Vector2(-72,12)
	_object("courier_signpost", 1550, 62, 0.75, 19, 22)
	_spot("east_signpost", "读路牌", _p(1550, 62), 42)
	# The wine-shop landing lies just behind the tall grain shed. Keep the
	# posts and sacks solid while parting only the roof patch covering actors.
	var shed := _object("chaisang_grain_shed", 666, 494, 1.04, 107, 123)
	if occlusion != null and shed != null:
		occlusion.register_shed(shed)
	_object("dock_cargo", 799, 550, 0.69, 41, 51)
	_object("grain_cart", 652, 1430, 0.93, 58, 72)
	_object("grain_sacks", 700, 1320, 0.55, 39, 41)
	_cargo = _object("dock_cargo", 1972, 1497, 0.65, 46, 54)
	_bindings = Node2D.new()
	_bindings.position = _cargo.offset
	_cargo.add_child(_bindings)
	for side in [-1, 1]:
		var lid: bool = side < 0
		_spot("cargo_lid" if lid else "cargo_coil", "茯苓箱盖" if lid else "桩脚的绳盘",
			_cargo.position + Vector2(side * 26, 0), 38)
		interactables.back().silhouette = _cargo
		interactables.back().approach = _cargo.position + Vector2(-32 if lid else 74, 62)
	var desk_at := _p(645, 982)
	var desk := _local_prop("zhao_writing_desk_muse", desk_at, 0.38, Vector2(180, 191),
		make_iso_diamond(desk_at - Vector2(0, 40 * 0.38), 48, 33))
	_spot("letters", "案头的家书", desk.position - Vector2(0, 52), 58)
	_letter_record = interactables.back()
	if GameState.quest_stage >= 3:
		desk.texture = preload("res://assets/art_han25d/huaiyin_hd/letter_event/zhao_empty_desk.webp")
		_letter_prop = Sprite2D.new()
		# Original letter's center on the source 360x220 tabletop.
		_letter_prop.position = desk.offset + Vector2(217, 134)
		_letter_prop.scale = Vector2.ONE * 0.79
		desk.add_child(_letter_prop)
		# Additional red ties appear on the tabletop after the caravan returns.
		for at in [Vector2(185, 114), Vector2(201, 122), Vector2(217, 130)]:
			var cord := Line2D.new()
			cord.position = desk.offset + at
			cord.points = PackedVector2Array([Vector2.ZERO, Vector2(8, 1), Vector2(15, 8)])
			cord.width = 3.0
			cord.default_color = Color("a23122")
			desk.add_child(cord)
	# Place the repair items behind the cart, off the walking lane.
	var wheel_at := _p(760, 1452)
	_local_prop("cart_wheel_repair_muse", wheel_at, 0.30, Vector2(128, 299),
		make_iso_diamond(wheel_at - Vector2(0, 7), 19, 15))
	var tools_at := _p(846, 1451)
	_local_prop("cart_repair_toolbox_muse", tools_at, 0.38, Vector2(128, 206),
		make_iso_diamond(tools_at - Vector2(0, 7), 25, 17))
	# A clothline backs the weaving station, rather than filling the roadway.
	var line_at := _p(915, 1788)
	_local_prop("sangniang_clothesline_muse", line_at, 0.33, Vector2(240, 290),
		make_iso_diamond(line_at - Vector2(0, 7), 58, 10), SceneOcclusion.KIND_PROP)
	_object("training_dummy", 2090, 450, 0.72, 27, 34)
	_object("stone_lantern", 298, 520, 0.54, 22, 24)
	_object("stone_lantern", 1324, 646, 0.52, 24, 22)
	for u in [-256, 2400]:
		_object("stone_lantern", u, 930, 0.73, 30, 28)
		_object("courier_signpost", u - 30, 707, 0.72, 22, 22)
	# The anchor is the near post, not the middle of a rail.
	for u in [822, 961, 1100]:
		var rail := add_iso_prop("stone_railing", _p(u, 1510), 0.55, make_iso_diamond(_p(u - 65, 1498), 70, 15))
		if u == 961:
			_drape_yarn(rail)

# Sparse, deterministic local ground overlays; these never affect navigation.
func _ground_details() -> void:
	for pt in [Vector2(600, 1540), Vector2(1455, 1155), Vector2(1530, 1610), Vector2(2090, 1240)]:
		_ground_detail("ground_weeds_leaves_muse", _p(pt.x, pt.y), 0.25, 0.62)
	for pt in [Vector2(530, 1050), Vector2(1560, 657)]:
		_ground_detail("ground_wet_puddle_muse", _p(pt.x, pt.y), 0.28, 0.52)

func _drape_yarn(rail: Sprite2D) -> void:
	# Short loops of dyed yarn over the stone beam, behind the weaver.
	for i in 3:
		if i == 1 and GameState.quest_stage >= 3:
			continue  # Zhao has taken the red skein to tie the letters.
		var dye: Color = [Color("3a576e"), Color("aa5035"), Color("cca65e")][i]
		var length := 70 + i * 11
		for j in 6:
			var strand := Line2D.new()
			var x := 74 + 41 * i + 3 * j
			strand.position = rail.offset + Vector2(x, 51 + x * 0.5)
			strand.points = PackedVector2Array([Vector2(9, -4), Vector2(1, 1), Vector2(-4, 12),
				Vector2(-5, length), Vector2(0, length + 8), Vector2(8, length + 10), Vector2(12, length - 2), Vector2(12, 9)])
			strand.width = 4
			strand.default_color = dye.lightened(0.06 * (j % 3))
			rail.add_child(strand)

func _people() -> void:
	add_npc("elder_zhou", "镇长周伯", "res://assets/art_han25d/chars/elder_zhou/idle_SE.webp", _p(357, 901), "", "SE", 0.47)
	_worker("drug_porter", "药行脚夫 · 陆九", "sandbar_oarsman", _p(1335, 433), "SW", Color("436851"))
	if GameState.quest_stage >= 3:
		_heer = _worker("heer", "赶车人 · 禾儿", "courier_ashun", _p(671, 1525), "SE", Color("a45338")).node
	var apo := add_npc("huaiyin_refugee_rest", "流民阿婆", HUAIYIN_ART + "r57_gemini/apo_rest_SW_candidate.webp", _p(1198, 1462), "", "SW", 0.47)
	_mother = apo
	apo.actor_id = "refugee_woman"
	interactables.back().id = "refugee_woman"
	if is_instance_valid(_heer):
		_seat_family()
		dialogue.line_shown.connect(_show_letter_beat)
	add_npc("courier_ashun", "驿卒阿顺", "res://assets/art_han25d/chars/courier_ashun/idle_SE.webp", _p(1360, 56), "", "SE", 0.47)
	for it in interactables:
		if it.node != null:
			it.radius = 60.0

func _neighbors() -> void:
	# Use the available idle poses at work stations. Keep the road and steps clear.
	_worker("watch_west", "守更人 · 杜衡", "hedong_spearman", _p(-90, 885), "NE", Color("526b77"))
	var basket_at := _p(395, 448) if GameState.quest_stage >= 4 else _p(359, 491)
	_resident("basket", "送菜的阿绫", "courier_ashun", basket_at, "SE", Color("6e925e"),
		"菜篮里盖着湿布，怕晒吗？", "井水洒过的菘菜，送进酒肆才脆。劳驾，给我让一让。", "二娘要了双份菜，说今儿灶上得给赶车的五个多留一锅汤。")
	var marked := PotterYard.turned()
	_resident("potter", "陶匠 · 缪伯", "elder_zhou", _p(293, 1110), "SE", Color("9b633b"),
		"缪伯，您家的月牙怎么有大有小？" if marked else "那五只碗，是你烧的？",
		"小的那弯是我闺女按的。井边那只豁口碗可没这印子，比我这窑还老呢。" if marked else "我家碗底都有个歪月牙。进院瞧瞧？井边那只缺口的，可比我这窑还老。",
		"小的那弯是我闺女按的。那五个孩子见了，一个个都要来学！" if marked else "粮车一回来，我就想添几只大碗。进院瞧瞧，小满在晾碗呢。")
	_resident("loom", "织户 · 桑娘", "liu_erniang", _p(975, 1748), "SW", Color("465d91"),
		"怎么把线挂得这样低？", "昨夜风大，满街追我的线团。借车棚边这道矮栏搭一搭，吹干了就收。", "给写家书的裁了四段线，禾儿那段还得再搓粗些。")
	_worker("axle", "修车的阎五", "sandbar_oarsman", _p(785, 1397), "SW", Color("a55b36"))
	var unloading := GameState.quest_stage >= 3
	_worker("mill", "粮行伙计 · 满斗", "courier_ashun", _p(254, 904) if unloading else _p(567, 647), "SE", Color("ba8a30"))
	_worker("rope", "结绳人 · 阿榆", "sandbar_oarsman", _p(883, 543), "SW", Color("446659"))
	var writer := _worker("writer", "代笔人 · 赵翁", "elder_zhou", _p(645, 982) - Vector2(62,42), "SE", Color("364d63"))
	var writing_paths: Array[String] = []
	for beat in 4:
		writing_paths.append(HUAIYIN_ART + "r57_gemini/zhao_writing_SE_%d_candidate.webp" % beat)
	writer.node.visual.use_stationary_work(writing_paths, "SE", Vector2(80,215))
	var seeds_settled := GameState.claimed_rewards.has("huaiyin_perilla") or HerbMarket.status() != ""
	var seeds_at := _p(1126, 1018) if GameState.quest_stage >= 4 and seeds_settled else _p(1084, 900)
	_resident("seeds", "卖种的荆嫂", "refugee_woman", seeds_at, "SE", Color("86713a"),
		"这小包是药种？", "紫苏。你捎去的那包已经卖完，剩下这些留着自家播种。")
	_resident("apprentice", "采药人 · 陶青", "liu_erniang", _p(1600, 207), "SE", Color("337167"),
		"手里怎么净是些碎叶？", "大的交铺里，小的带回去给我娘泡脚。她总说我把山里的春天捎回来了。")
	var weigher_at := _p(1215, 495) if GameState.quest_stage >= 3 else _p(1184, 553)
	_resident("weigher", "收药的罗婆婆", "refugee_woman", weigher_at, "SW", Color("834c47"),
		"这药袋上绣了几个小疙瘩？", "孙儿缝的。阴天眼神不好，摸一摸就知道是哪味药。")
	_resident("smith", "铁铺伙计 · 小石", "courier_ashun", _p(2048, 675), "SE", Color("663b2f"),
		"这铁铺可修兵刃？", "阎五要了五枚车钉。师傅在屋里守炉，沿石阶进去就成。", "阎五惦记着旧车辕上的五道痕，嘱咐我们别磨掉。你带回的饰物，也能拿到铺里铁砧上比比。")
	_resident("watch_east", "巡卒 · 何定", "hedong_spearman", _p(2136, 918), "NE", Color("843c30"),
		"前头那条路通哪里？", "过了石灯就是南郊。古渡那群人手里有弓，别在空地上久站。", "渡口的烟散尽了，晚间总算听得见摇橹声。")
	var porter_at := _p(1962, 1596) if unloading else _p(2066, 1475)
	_worker("porter", "脚夫 · 庄七", "sandbar_oarsman", porter_at, "NE", Color("525b7c"))
	_resident("wash", "浣衣人 · 杏儿", "liu_erniang", _p(1490, 1454), "SE", Color("418477"),
		"这块布洗过还留着一角墨？", "那是孩子写的头一个字，哪舍得搓掉呀。")
	_resident("ferryman", "老船户 · 申叔", "elder_zhou", _p(2087, 1445) if unloading else _p(2295, 1154), "SW", Color("6f5248"),
		"今日还有船吗？", "船在，人不敢去。想听渡上的动静，问那边守石灯的。", "赶得巧，傍晚我就去撑第一班。")
	# Ordinary coiling of a boat rope, unrelated to the rescue flags.
	OccupationArt.apply_work(_locals["ferryman"].record.node)

func _refresh_well() -> void:
	var returned := GameState.claimed_rewards.has("bowl_return")
	_well_bowls[1].visible = returned
	if BorrowedBowl.route() == "pot":
		for cup in _well_bowls:
			cup.texture = preload("res://assets/art_han25d/props/zhou_millet.webp")
	_well_record.hint = "井沿上有两只碗" if returned else "井沿上搁着一只碗"

# Only change workstations between conversations. No synthetic walking frames.
func _seat_family() -> void:
	if Letter.state().get("route","") != "own":
		return
	var at := _mother.position + Vector2(72,-14)
	if _heer.position == at:
		return
	_heer.position = at
	for it in interactables:
		if it.node == _heer:
			it.pos = at
	if is_instance_valid(player):
		_refresh_footprints()

func _letter_pose(actor: CharacterActor, frame: int) -> void:
	var id := actor.actor_id
	if not _handovers.has(id):
		var pose := Sprite2D.new()
		pose.centered = false
		pose.offset = Vector2(-120,-226)
		pose.scale = Vector2.ONE * actor.sprite_scale
		actor.add_child(pose)
		_handovers[id] = pose
	var sp: Sprite2D = _handovers[id]
	actor.visual._sprite.visible = frame < 0
	sp.visible = frame >= 0
	if frame >= 0:
		sp.texture = LETTER_FRAMES[id][frame]

func _show_letter_beat(entry: Dictionary) -> void:
	if not entry.has("letter_beat"):
		return
	var beat: int = entry.letter_beat
	# Each drawing includes the letter. Switch ownership on the same beat.
	if Letter.state().route == "own":
		_letter_pose(_heer, mini(beat,2))
		_letter_pose(_mother, clampi(beat-2,-1,2))
	else:
		_letter_pose(_mother, mini(beat,2))
	if beat == 2:
		AudioManager.play_sfx("page")

func _finish_letter() -> void:
	_letter_pose(_heer,-1)
	_letter_pose(_mother,-1)

func _refresh_letter() -> void:
	if _letter_prop != null:
		var folded := Letter.on_desk()
		_letter_prop.visible = not Letter.state().has("route")
		_letter_prop.texture = preload("res://assets/art_han25d/huaiyin_hd/letter_event/letter_folded_redcord.webp") if folded else preload("res://assets/art_han25d/huaiyin_hd/letter_event/letter_unfolded_redcord.webp")
		_letter_record.hint = "案上旧账" if not _letter_prop.visible else ("系好红线的信" if folded else "案头的家书")
		_letter_record.aim = _letter_prop.global_position

# Paths are in the source pixels of dock_cargo, parented to its sort pivot.
func _strand(points: PackedVector2Array, width: float, color: Color) -> void:
	var line := Line2D.new()
	line.points = points
	line.width = width
	line.default_color = color
	line.antialiased = true
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	_bindings.add_child(line)

func _cord(points: PackedVector2Array) -> void:
	_strand(points, 8, Color("462c1c"))
	_strand(points, 4, Color("d5a361"))

func _refresh_cargo() -> void:
	for child in _bindings.get_children():
		child.queue_free()
	if GameState.quest_stage < 4:
		return
	var cross := PackedVector2Array([Vector2(36,176),Vector2(36,95),Vector2(112,60)])
	if Ledger.has_event(Cargo.SHIP):
		_cord(cross)
		_cord(PackedVector2Array([Vector2(38,62),Vector2(111,94),Vector2(111,176)]))
	elif Ledger.has_event(Cargo.AIR):
		_cord(PackedVector2Array([Vector2(110,175),Vector2(108,188),Vector2(120,198),Vector2(135,198)]))
	else:
		if Ledger.has_event(Cargo.BRACE):
			_strand(PackedVector2Array([Vector2(16,94),Vector2(57,73)]), 14, Color("49271b"))
			_strand(PackedVector2Array([Vector2(16,92),Vector2(57,71)]), 9, Color("edbb74"))
			cross[1] = Vector2(33, 83)
			_cord(PackedVector2Array([Vector2(136,177),Vector2(118,153),Vector2(121,134),Vector2(137,139),Vector2(144,166)]))
		_cord(cross)

func _refresh_world_visuals() -> void:
	_refresh_cargo()
	_refresh_letter()
	_refresh_well()
	for hid in _herb_spot_records:
		_herb_spot_records[hid].hint = HerbMarket.spot_hint(hid)
		var suffix := "_cut" if HerbMarket.spot_harvested(hid) != "" else ""
		_herbs[hid].texture = load("res://assets/art_han25d/props/" + hid + suffix + ".svg")
	var cart_home: bool = GameState.quest_stage >= 3 and not bool(GameState.world_flags.get("ford_rescue_pending", false))
	# At stage 3 the cart has just returned and awaits Zhou's roll call; bowls fill at stage 4.
	var filled := GameState.quest_stage >= 4
	var bowls := preload("res://assets/art_han25d/props/zhou_empty.webp")
	if filled:
		bowls = preload("res://assets/art_han25d/props/zhou_millet.webp")
	for bowl in _cart_bowls:
		bowl.texture = bowls
	if _grain_cart_prop:
		_grain_cart_prop.visible = cart_home

func _object_hit(it: Dictionary, at: Vector2) -> bool:
	if it.id in ["cargo_lid", "cargo_coil"]:
		if not super._object_hit(it, at):
			return false
		var pixel := _cargo.to_local(to_global(at)) - _cargo.offset
		var coil := pixel.x > 145 or (pixel.y > 150 and pixel.x > 118) or pixel.y > 205
		return coil == (it.id == "cargo_coil")
	if it.id == "five_bowls":
		for bowl in _cart_bowls:
			if bowl.is_visible_in_tree() and bowl.is_pixel_opaque(bowl.to_local(to_global(at))):
				return true
	return super._object_hit(it, at)

func _on_portal_entered(portal_id: String) -> void:
	if portal_id == "exit_to_overworld":
		SceneRouter.leave_subscene("overworld_map", Vector2(6855, 3575), "SW")
	elif portal_id == "enter_tavern":
		SceneRouter.enter_subscene("zuiyue_tavern", Vector2(565, 490), "huaiyin_town", _p(422, 336), "SE", "tavern_door")
	elif portal_id == "enter_potter":
		GameState.player_dir = "NW"
		SceneRouter.enter_subscene("huaiyin_potter_yard", PotterYard.SPAWN, "huaiyin_town", PotterYard.street_return(), "SE", "potter_door")
		# Checkpoint only after the router has pushed the street and set the yard spawn.
		PotterYard.House.revisit_from_street()
	elif portal_id == "enter_forge":
		SceneRouter.enter_subscene("huaiyin_forge_interior", Vector2(543, 520), "huaiyin_town", _p(1850, 727), "SW", "forge_door")
	elif portal_id == "enter_shop":
		SceneRouter.enter_subscene("huaiyin_shop_interior", Vector2(548, 502), "huaiyin_town", _p(1404, 280), "SW", "shop_door")
	elif portal_id == "go_gudu_battle":
		GameState.player_dir = "SE"
		SceneRouter.go_to("gudu_ford")

func _speaker_position(speaker: String) -> Vector2:
	if speaker == "赶车人 · 禾儿" and is_instance_valid(_heer) and _heer.position.distance_to(player.position) < 290:
		return get_canvas_transform() * (_heer.position - Vector2(0, _heer.sprite_scale * 219))
	return super._speaker_position(speaker)

func _trigger_interact(id: String) -> void:
	AudioManager.play_sfx("click")
	if id in ["herb_spot_well", "herb_spot_south", "herb_spot_east"]:
		dialogue.start_dialogue(HerbMarket.examine_spot(id))
		return
	if id in ["cargo_lid", "cargo_coil"]:
		dialogue.start_dialogue(Cargo.inspect(id == "cargo_coil"))
		return
	if id == "rope":
		dialogue.start_dialogue(Cargo.teach())
		return
	if id == "writer":
		_talk_writer()
		return
	if GameState.quest_stage >= 3 and id in ["heer", "loom", "letters"]:
		dialogue.start_dialogue(Letter.talk(id))
		return
	if id == "seeds":
		dialogue.start_dialogue(HerbMarket.talk_seeds())
		return
	if id == "apprentice":
		dialogue.start_dialogue(HerbMarket.talk_apprentice())
		return
	if id == "weigher":
		dialogue.start_dialogue(HerbMarket.talk_weigher())
		return
	if id == "porter":
		_talk_porter()
		return
	if id == "mill":
		_talk_mill()
		return
	var follow_up := ""
	match id:
		"potter":
			follow_up = PotterYard.House.father_reply()
			if Stamp.state() != "":
				dialogue.start_dialogue(Stamp.father(follow_up))
				return
		"basket":
			if GameState.quest_stage >= 3:
				follow_up = "喜子总算把最后那碗汤端出去了。" if GameState.world_flags.get("huaiyin_tavern_knock", false) else "倒还有个送夜车的等汤。喜子在里头忙，连声招呼也听不清。"
			if Ledger.npc_knows_any("basket", ["huaiyin.potter_stamp.shared_silver", "huaiyin.potter_stamp.shared_favor"]):
				follow_up = (follow_up + " " if follow_up != "" else "") + "西巷街坊都在说缪家新窑的双月牙碗抢手得很，连陈掌柜都夸小满的封药罐严实。"
			elif Ledger.npc_knows("basket", "huaiyin.potter_stamp.single_sealed"):
				follow_up = (follow_up + " " if follow_up != "" else "") + "刚才路过陶院，见小满一声不吭把架上的湿坯全刮了，怪叫人心疼的。"
		"watch_east":
			if Ledger.npc_knows("watch_east", "huaiyin.ford_resolution.peace"):
				follow_up = "听周伯说渡口没动刀兵便换回了五人。铁爪熊走山路溜了，我夜里还得替东头多留一双眼睛。"
			elif Ledger.npc_knows("watch_east", "huaiyin.ford_resolution.battle"):
				follow_up = "听回来的车夫说你们在古渡正面打散了黑风寨，这回南郊官道才算真正清净。"
		"ferryman":
			if Ledger.npc_knows("ferryman", "huaiyin.ford_resolution.peace"):
				follow_up = "旧渡的船锁断了，匪首倒肯弃船步行。这河面总算没沾血腥气。"
			elif Ledger.npc_knows("ferryman", "huaiyin.ford_resolution.battle"):
				follow_up = "听说渡口那一仗打得干脆，船帮总算能重开南渡。"
			if GameState.quest_stage >= 4:
				dialogue.start_dialogue(Cargo.boatman(follow_up))
				return
		"smith":
			if Ledger.npc_knows("smith", "huaiyin.axle_wedge.crafted"):
				follow_up = "阎五把旧辕截成的车楔擦得油亮，师傅还夸你们没把老赶车人的五道痕磨掉。"
	if id == "wine_seal":
		dialogue.start_dialogue([DialogueBox.player_line("封泥上印着一轮弯月。酒香从台阶上飘来，柳二娘的客房也该在这家。")])
		return
	if id == "axle":
		_talk_axle()
		return
	if _talk_neighbor(id, follow_up):
		return
	match id:
		"five_bowls":
			_inspect_five_bowls()
		"well_bowl":
			var was_returned := GameState.claimed_rewards.has("bowl_return")
			dialogue.start_dialogue(BorrowedBowl.well())
			_refresh_well()
			if not was_returned and GameState.claimed_rewards.has("bowl_return"):
				hud.show_toast("借一碗，还两碗。获回气丸一颗，全队基础 JP +30。")
		"elder_zhou":
			_talk_elder_zhou()
		"drug_porter":
			_talk_drug_porter()
		"watch_west", "letters", "heer":
			var suffix := "_home" if GameState.quest_stage >= 3 else ""
			dialogue.start_dialogue(DataRegistry.huaiyin_lines("street_" + id + suffix))
		"refugee_woman":
			_talk_refugee()
		"courier_ashun":
			_talk_courier()
		"east_signpost":
			var notice := "新钉了一张驿告，南渡复行。" if GameState.quest_stage >= 3 else "南渡一行蒙着层旧布，上头写着「暂缓发信」。"
			dialogue.start_dialogue([DialogueBox.player_line("北往许昌分两路：直北槐岗野径较近而多寇，东北许槐官道绕经十里驿亭较稳；西南到宛城，东南通柴桑。" + notice)])
		"shrine_scroll":
			_inspect_shrine()

func _talk_writer() -> void:
	var lines: Array = Letter.talk("writer") if GameState.quest_stage >= 3 else DataRegistry.huaiyin_lines("street_writer")
	if not lines.is_empty():
		var head: Dictionary = lines[0]
		if not head.has("choices"):
			head["choices"] = [{"id": "neighbor_leave", "label": "告辞"}]
		LedgerAudit.append_writer_choices(head["choices"])
	dialogue.start_dialogue(lines)

func _talk_porter() -> void:
	var home := GameState.quest_stage >= 4
	var base := "往柴桑去的药。渡口不通，先晾着，可别捂坏了。"
	if home:
		base = Cargo.porter_line()
	elif GameState.quest_stage == 3:
		base = "粮车回来了，等周伯点完名再动这批货。"
	var fb := LedgerAudit.porter_feedback()
	var text := base + (" " + fb if not fb.is_empty() else "")
	var choices: Array = []
	var audit_ch := LedgerAudit.testimony_choice("porter")
	if not audit_ch.is_empty():
		choices.append(audit_ch)
	if Cargo.trusted():
		if home and Ledger.npc_knows("porter", Cargo.AIR):
			var stock := TradeSystem.get_city_stock(GameState, "huaiyin")
			choices.append({"id":"cargo_buy","label":"买一份汝南茯苓 · %d 两（药铺共余 %d 份）" % [TradeSystem.get_buy_price("huaiyin"),stock] if stock > 0 else "问问何时补货（茯苓售罄）"})
		choices.append({
			"id": "porter_rumor",
			"label": "打听南路槐荫与柴桑的货价行情"
		})
	choices.append({"id": "porter_leave", "label": "不耽搁你捆货，告辞"})
	dialogue.start_dialogue([{"speaker": "脚夫 · 庄七", "text": text, "choices": choices}])

func _talk_mill() -> void:
	var suffix := "_home" if GameState.quest_stage >= 3 else ""
	var lines := DataRegistry.huaiyin_lines("street_mill" + suffix)
	var head: Dictionary = lines[0]
	var fb := LedgerAudit.mill_feedback()
	if not fb.is_empty():
		head.text += " " + fb
	if GameState.quest_stage >= 3:
		var delegated := Ledger.npc_knows("mill", "huaiyin.ford_rescue.delegated")
		if delegated and not GameState.world_flags.has("ford_west"):
			for ch in head.choices:
				if String(ch.get("id", "")) == "roll":
					ch.reply = "石生一路搀着满仓进的镇，他脚踝肿得老高，歇在车头还惦记着数少没少袋呢。"
		if Ledger.npc_knows("mill", "huaiyin.ford_tags.saved") and GameState.world_flags.get("bowl_tags", "") == "home":
			head.text += " 五枚木签也对齐了，粮行账目干干净净。"
		elif Ledger.npc_knows("mill", "huaiyin.ford_tags.lost"):
			head.text += " 木签虽叫河水冲走了，有周伯替他们作证，粮行照样销账。"
	var audit_ch := LedgerAudit.testimony_choice("mill")
	if not audit_ch.is_empty():
		head.choices.insert(maxi(0, head.choices.size() - 1), audit_ch)
	dialogue.start_dialogue(lines)

func _talk_axle() -> void:
	var audit_ch := LedgerAudit.testimony_choice("axle")
	if GameState.quest_stage >= 4:
		var state: String = GameState.world_flags.get("axle_return", "")
		if state == "measured":
			var chs: Array = [{"id": "axle_finish", "label": "【支线完结】截成车楔，下回歇脚垫住轮子（留痕成楔 · 获全队基础 JP +25）"}]
			if not audit_ch.is_empty():
				chs.append(audit_ch)
			chs.append({"id": "leave", "label": "先收着"})
			dialogue.start_dialogue([{"speaker": "修车的阎五", "text": "拓样带回来了？我拿它往新辕上一贴，五道刻痕就能原样留下。旧木头也舍不得扔……", "choices": chs}])
			return
		if state == "home" or state == "asked":
			var ax_text := "现在每回停车，石生都拿旧辕做的楔子垫在轮下。" if state == "home" else "许褚能扛得动旧辕。你们一起去趟铁铺，请鲁师傅拓下刻痕吧。"
			var fb := LedgerAudit.axle_feedback()
			if not fb.is_empty():
				ax_text += " " + fb
			if not audit_ch.is_empty():
				dialogue.start_dialogue([{"speaker": "修车的阎五", "text": ax_text, "choices": [audit_ch, {"id": "leave", "label": "告辞"}]}])
			else:
				dialogue.start_dialogue([{"speaker": "修车的阎五", "text": ax_text}])
			return
		if GameState.is_in_battle_squad("xu_chu"):
			var chs2: Array = [{"id": "axle_take", "label": "【支线】请许褚扛去铁铺，留个拓样（成楔可得全队基础 JP +25）"}]
			if not audit_ch.is_empty():
				chs2.append(audit_ch)
			chs2.append({"id": "leave", "label": "改日再来"})
			dialogue.start_dialogue([{"speaker": "修车的阎五", "text": "车辕裂了，得换。你看这五道痕，第一回赶这条路时，他们一人刻了一道。", "choices": chs2}])
			return
	var suffix := "_home" if GameState.quest_stage >= 3 else ""
	var lines := DataRegistry.huaiyin_lines("street_axle" + suffix)
	var head: Dictionary = lines[0]
	var fb2 := LedgerAudit.axle_feedback()
	if not fb2.is_empty():
		head.text += " " + fb2
	if not audit_ch.is_empty():
		head.choices.insert(maxi(0, head.choices.size() - 1), audit_ch)
	dialogue.start_dialogue(lines)

func _inspect_five_bowls() -> void:
	var f := GameState.world_flags
	var stage := GameState.quest_stage
	if stage < 3:
		if not f.has("bowl_tags"):
			dialogue.start_dialogue([{"speaker": "周伯", "text": "这五只碗，碗底都有记号。领粮的木签也刻着同样的记号。听说木签还落在渡口木棚里，水一涨就冲走了。", "choices": [
				{"id": "tags_accept", "label": "我去木棚找找，替他们保住木签"},
				{"id": "leave", "label": "人要紧，木签随缘吧"}
			]}])
			return
		var pre_msg := "五只空碗朝天排在案上，等着古渡失踪的石生、满仓、田七、阿禄和禾儿。"
		if f.get("bowl_tags", "") == "asked":
			pre_msg += " 周伯托我趁河水没涨，先去渡口木棚收好五枚刻着对应记号的木签。"
		elif f.get("bowl_tags", "") == "taken":
			pre_msg += " 行囊里的五枚木签正与碗底刻痕一一吻合，只等五人平安归镇便能销账开饭。"
		dialogue.start_dialogue([DialogueBox.player_line(pre_msg)])
		return
	if stage == 3:
		dialogue.start_dialogue([DialogueBox.player_line("粮车已经驶回街口，五只粗碗刷洗干净排成一列，正等着同周伯一道点名盛饭。")])
		return
	# Stage >= 4: Roll call completed and bowls are filled — show grounded per-carter & town continuity!
	var west_note := "满仓扭了脚，石生一路照看着把他扶上车头坐稳。" if f.get("ford_west", "") == "seat" else ("拿断桨和旧布替满仓绑了夹板，石生背着他平安回镇。" if f.get("ford_west", "") == "splint" else "急着离渡托付禾儿带人回来，满仓脚踝又肿了一圈，幸亏石生一路搀着。")
	var east_note := "拿楔木稳住车轮后，阿禄扣牢车套、田七牵稳马匹一路平安进镇。" if f.get("ford_east", "") == "wedge" else ("许褚托起车辕帮阿禄扣紧车套，田七牵马稳稳驶回街口。" if f.get("ford_east", "") == "lift" else "虽未亲手照看东头车套，田七与阿禄还是齐心把粮车赶回了镇。")
	var heer_note := "禾儿这回随车平安回来" + ("（药酒换得无伤脱险）。" if f.get("ford_peace", false) else "（渡口激战突围脱险）。")
	var lstate: Dictionary = f.get("huaiyin_home_letter", {})
	if lstate.has("delivered"):
		heer_note += " 他亲手把「归」递给了娘。母子俩还在石栏尽头。" if lstate.route == "own" else " 我代送的家书换来一个「去」字，禾儿把它收在车把里。"
	elif lstate.get("route","") == "own":
		heer_note += " 他拿着自己写的信，已到石栏尽头的阿婆身边。"
	elif lstate.get("route","") == "carry":
		heer_note += " 他还在粮车旁等着。系红线的信在我身上，得送到石栏尽头的阿婆手里。"
	else:
		heer_note += " 他正躲在车棚旁琢磨给娘送一封家书，赵翁书案和桑娘晾线处都还忙着。"
	var tags_note := "五枚木签与碗底刻痕一一核销，粮行旧账已经两清。" if f.get("bowl_tags", "") == "home" else ("木签虽被涨水冲走，周伯已答应亲自去粮行替五人作证。" if f.get("bowl_tags", "") == "lost" else "五只碗盛满热粟饭，周伯把新粮袋都码在摊边。")
	var town_note := "渡口通了，镇上的生计也跟着活络起来："
	var alive_leads: Array[String] = []
	if not Cargo.finished():
		alive_leads.append("东巷桩脚堆着待装船的药箱，庄七和申叔各有主意")
	if HerbMarket.status() == "":
		alive_leads.append("药肆前罗婆婆仍在收镇上新采的净药")
	if LedgerAudit.status() == "":
		alive_leads.append("西巷赵翁案头还有页淋湿的南路车脚回单待核")
	if not f.get("huaiyin_tavern_knock", false):
		alive_leads.append("醉月酒肆喜子忙着给夜车夫报最后一碗热汤")
	if f.get("axle_return", "") != "home":
		alive_leads.append("车棚阎五正守着带五道刻痕的旧车辕")
	if alive_leads.is_empty():
		town_note += "药秤、账案、陶窑与酒肆各归常序，随时可回访旧识或出镇游历。"
	else:
		town_note += "、".join(alive_leads) + "。"
	dialogue.start_dialogue([{
		"speaker": "{player_name}",
		"title": "五只热粟碗",
		"portrait": "res://assets/art_han25d/portraits/lin_qingyun.webp",
		"text": "五只碗都盛上了热饭。石生、满仓、田七、阿禄、禾儿，一个不少。",
		"choices": [
			{"id": "bowl_detail_carters", "label": "细看五位赶车人的去向", "ask": "五人如今各自安顿得怎样？", "reply": west_note + "\n" + east_note + "\n" + heer_note},
			{"id": "bowl_detail_tags", "label": "核对碗底刻痕与镇上近况", "ask": "粮行旧账与镇上各处如今如何？", "reply": tags_note + "\n" + town_note},
			{"id": "bowls_leave", "label": "把碗边拂净，继续逛逛"}
		]
	}])

func _report_gudu() -> void:
	var home := DataRegistry.huaiyin_lines("gudu_roll_call")
	GameState.discover("ford_memory")
	var f := GameState.world_flags
	if f.get("bowl_tags","") == "taken":
		f.bowl_tags = "home"
		home.append({"speaker":"周伯","text":"五枚木签，五只碗。瞧，刻痕全对得上。凭这几块木头，就能替他们销了粮行的旧账。"})
	elif f.get("bowl_tags","") == "lost":
		home.append({"speaker":"周伯","text":"木签冲走了就冲走了。我陪他们去粮行作证。饭得趁热吃！"})
	if f.get("ford_counted",false) or f.has("ford_west"):
		home.append({"speaker":"赶车人 · 禾儿","text":"满仓没再下地走一步。到了镇口，还是石生把他背过门槛的。"})
	elif Ledger.npc_knows("elder_zhou", "huaiyin.ford_rescue.delegated"):
		home.append({"speaker":"镇长周伯","text":"满仓一瘸一拐走回来时脚踝又肿了一圈，幸好石生一路搀着。下回遇着伤员，能亲手照看便多看顾一眼。"})
	Ledger.propagate("huaiyin.ford_resolution.peace", ["elder_zhou"], ["huaiyin_grain_depot", "huaiyin_east_gate"])
	Ledger.propagate("huaiyin.ford_resolution.battle", ["elder_zhou"], ["huaiyin_grain_depot", "huaiyin_east_gate"])
	if f.get("ford_peace",false):
		home.append({"speaker":"周伯","text":"你肯把药留给张弓的人，我这五碗饭才没凉。那头领跑了，以后这趟车，我多派两个人跟着。"})
		if f.get("ford_xu_witness",false) and GameState.is_in_battle_squad("xu_chu"):
			home.append({"speaker":"许褚","text":"周伯，再添双筷子吧。我想教禾儿拆那个套，往后他也能教别人。"})
	if not GameState.has_hero("xu_chu"):
		if GameState.has_met("xu_chu"):
			home.append_array(DataRegistry.huaiyin_lines("alone"))
	elif not f.get("ford_peace",false) and GameState.is_in_battle_squad("xu_chu"):
		if f.get("gudu_xu_fought", false):
			home.append_array(DataRegistry.huaiyin_lines("xuchu_post_victory_banter"))
		else:
			# A late recruit, a reserve or an older save without a battle record.
			home.append_array(DataRegistry.huaiyin_lines("xuchu_at_home"))
	var silver := GameState.gold
	var virtue := GameState.benevolence
	if GameState.claim_reward_once("zhou_victory_reward", {"gold": 220, "benevolence": 8, "item": "qingshen_talisman"}):
		AudioManager.play_sfx("fanfare")
		home.append_array(DataRegistry.huaiyin_lines("thanks"))
		var token := DataRegistry.get_item("qingshen_talisman")
		home.append({"speaker": "护粮谢礼", "text": "银两 +%d　仁 +%d　%s ×1 已入行囊。%s" % [
			GameState.gold - silver, GameState.benevolence - virtue, token.name, token.description]})
	GameState.quest_stage = 4
	GameState.save_story_checkpoint()
	_refresh_world_visuals()
	dialogue.start_dialogue(home)

func _talk_elder_zhou() -> void:
	# Report the rescue first. A pending cross-city errand remains on Zhou.
	if GameState.quest_stage == 3:
		_report_gudu()
		return
	var p_zhou := "res://assets/art_han25d/portraits/elder_zhou.webp"
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	if bool(GameState.world_flags.get("xunyu_tuntian_started", false)) and not GameState.has_item("runan_land_counterfoil") and not bool(GameState.world_flags.get("xunyu_tuntian_resolved", false)):
		dialogue.start_dialogue([
			{"speaker": "{player_name}", "title": "跨城核册 · 槐荫镇", "portrait": p_lin,
			 "text": "周伯！许昌尚书郎荀彧托我紧急核查一桩屯田错籍案——去岁从咱汝南槐荫北迁许昌垦荒的那四十户乡亲，眼下正被崔氏豪强拿假田契强占耕地，您手头可还留着当年的垦荒底册？"},
			{"speaker": "镇长周伯", "title": "槐荫里正", "portrait": p_zhou,
			 "text": "岂有此理！那四十户乡亲当初离乡北上垦荒，老朽一户户画押留了副册封在祠堂木箱里！这份【汝南垦荒鱼鳞簿】墨迹印信俱全，少侠快带回许昌交给荀大人，绝不能叫乡亲们白费心血！",
			 "choices": [
				{"id": "zhou_give_counterfoil", "label": "【郑重收册】多谢周伯！我定将此鱼鳞原簿完好呈交荀彧，替乡亲守住官田！", "style": "jade"}
			 ]}
		])
		return
	if GameState.quest_stage == 0:
		dialogue.start_dialogue(DataRegistry.huaiyin_lines("zhou_quest_start"))
	elif GameState.quest_stage == 1:
		dialogue.start_dialogue([
			{"speaker": "镇长周伯", "title": "槐荫里正", "portrait": p_zhou,
			 "text": "找许壮士，认准醉月酒肆的红酒幌。要打听黑风寨的私盐，问百工药肆里的陈货郎，门外卸货的陆九也知情。"}
		])
	elif GameState.quest_stage == 2:
		dialogue.start_dialogue([
			{"speaker": "镇长周伯", "title": "槐荫里正", "portrait": p_zhou,
			 "text": "东南石道通古渡。许壮士已与你结伴，行前记得看看「队伍」，挑好一道出战的人。"}
		])
	else:
		var lines: Array = [{
			"speaker": "镇长周伯", "title": "槐荫里正", "portrait": p_zhou,
			"text": "这回五个人都坐在桌前，碗里盛的是干饭了。乡亲们永铭大恩，今后往许昌、南阳或江东游历，记得常回槐荫镇歇脚！"
		}]
		if GameState.is_in_battle_squad("xunyu"):
			var xr := String(GameState.world_flags.get("xunyu_route", "lawful_audit"))
			var x_how := "拿咱槐荫的鱼鳞原簿当堂驳得豪强哑口无言" if xr == "lawful_audit" else ("立下公私分明的契约替乡亲保住七成好田" if xr == "compromise" else "带着荀大人亲手赶跑了拔界桩的崔氏豪奴")
			lines.append({
				"speaker": "镇长周伯", "title": "槐荫里正", "portrait": p_zhou,
				"text": "哈哈，这位气度清雅的先生便是许昌荀尚书罢！听北边捎信回来的老乡说，少侠%s，咱们汝南迁去的那四十户如今全都踏实种上冬麦啦！" % x_how
			})
		elif GameState.has_hero("xunyu"):
			var xr := String(GameState.world_flags.get("xunyu_route", "lawful_audit"))
			var x_how := "拿咱槐荫的鱼鳞原簿当堂驳得豪强哑口无言" if xr == "lawful_audit" else ("立下公私分明的契约替乡亲保住七成好田" if xr == "compromise" else "亲手赶跑了拔界桩的崔氏豪奴")
			lines.append({
				"speaker": "镇长周伯", "title": "槐荫里正", "portrait": p_zhou,
				"text": "听北边捎信回来的老乡说，少侠与许昌荀尚书%s，咱们汝南迁去的那四十户如今全都踏实种上冬麦啦！改日荀先生若同来槐荫，老朽定要当面奉茶致谢。" % x_how
			})
		if GameState.is_in_battle_squad("guojia"):
			lines.append({
				"speaker": "镇长周伯", "title": "槐荫里正", "portrait": p_zhou,
				"text": "哎呀，这位青衫摇扇的先生莫非是颍川闻名的郭奉孝先生？听过往商旅说许昌假军令案破得极漂亮，连小老儿这槐荫镇都沾光安稳不少！"
			})
		elif GameState.has_hero("guojia"):
			lines.append({
				"speaker": "镇长周伯", "title": "槐荫里正", "portrait": p_zhou,
				"text": "听过往商旅说，少侠与颍川郭奉孝先生在许昌破了假军令案，连小老儿这槐荫镇都沾光安稳不少！下回郭先生若一道过来，请务必来喝碗粗茶。"
			})
		if GameState.is_in_battle_squad("guanyu"):
			lines.append({
				"speaker": "镇长周伯", "title": "槐荫里正", "portrait": p_zhou,
				"text": "这位红面长须、气度凛然的壮士，想必就是南阳传诵的河东关云长义士罢！老朽备了新炒的粗茶，请各位英杰随意歇脚！"
			})
		elif GameState.has_hero("guanyu"):
			lines.append({
				"speaker": "镇长周伯", "title": "槐荫里正", "portrait": p_zhou,
				"text": "听说少侠在南阳结识了河东关云长义士，一路侠名传回槐荫啦！改日若携关壮士同来，老朽这儿新炒的粗茶管够。"
			})
		dialogue.start_dialogue(lines)

func _talk_drug_porter() -> void:
	var home := GameState.quest_stage >= 3
	var lines := DataRegistry.huaiyin_lines("street_drug_porter_home" if home else "street_drug_porter")
	var choices: Array = lines[0].choices
	choices.append({"id": "road_pack", "quote":"huaiyin", "label": "问问药车的存货", "ask": "我也想随车带点货，还有多少？",
		"reply": "坡上晒干的茯苓还有 %d 份，一份 %d 两。进铺找掌柜买卖，缺随身的药就请兰姑点点药囊。" % [
			TradeSystem.get_city_stock(GameState, "huaiyin"), TradeSystem.get_buy_price("huaiyin")]})
	if _ledger_available():
		choices.append({"id": "chen_ask_intel", "label": "打听黑风寨私盐的事"})
	choices.append({"id": "chen_buy_balm", "label": "买一包金疮药 · 50 两（现有 %d 两）" % GameState.gold})
	choices.append({"id": "chen_leave", "label": "你先忙，告辞"})
	dialogue.start_dialogue(lines)

func _talk_refugee() -> void:
	var plan := String(GameState.world_flags.get("huaiyin_cart", ""))
	if GameState.quest_stage >= 3:
		dialogue.start_dialogue(Letter.mother(DataRegistry.huaiyin_lines(plan + "_home" if plan in ["pot", "knock"] else "home")))
	elif plan in ["pot", "knock"]:
		dialogue.start_dialogue(DataRegistry.huaiyin_lines(plan))
	elif GameState.claimed_rewards.has("comfort_refugee"):
		dialogue.start_dialogue([{"speaker": "流民阿婆", "text": "前些日子承你照应。我儿禾儿还在古渡，劳你替我带他回家。"}])
	else:
		dialogue.start_dialogue(DataRegistry.huaiyin_lines("cart_mother"))

func _talk_courier() -> void:
	var p_cur := "res://assets/art_han25d/portraits/courier_ashun.webp"
	var xc_done := bool(GameState.world_flags.get("xuchang_case_resolved", false))
	var ny_done := bool(GameState.world_flags.get("nanyang_guanyu_resolved", false))
	var cs_done := bool(GameState.world_flags.get("chaisang_ganning_resolved", false))
	var road_news := "眼下北去「许昌」、西南往「南阳宛城」、东南抵「柴桑江口」几条官道皆已畅通！"
	if xc_done and ny_done and cs_done:
		road_news += "听闻许昌、南阳与柴桑三地风波皆已平息，商旅们处处都在传诵{player_name}少侠的威名！"
	elif xc_done and ny_done:
		road_news += "听闻许昌囤粮案与南阳解良海捕案俱已平息，眼下东吴江口柴桑也渐渐起风声啦！"
	elif xc_done:
		road_news += "许昌假军令案既已破获，少侠不妨顺着西路去荆北「南阳宛城」打听河东义士的风闻！"
	elif ny_done:
		road_news += "南阳解良义士既已平安脱困，北边豫州核心大城「许昌」的囤粮疑案正缺少侠这样的明白人！"
	else:
		road_news += "北边「许昌」传出假军令封仓风波，西边「南阳宛城」贴出了河东解良海捕文书——少侠随时可出镇自由游历！"
	var ferry := "渡口通了，压在镇上的信总算能往南送了。" if GameState.quest_stage >= 3 else "往南的信还压在驿袋里。镇长周伯正为古渡的事发愁，你去听听他的说法吧。"
	if GameState.quest_stage >= 3:
		ferry += " 有一封比我送过的都短，连驿袋也没进。你去问代笔的赵翁。" if not Letter.state().has("delivered") else " 禾儿那封倒快，一来一回连匹马都没用上。"
	var th := EncounterSystem.assess_threat(GameState, "huaixu_ridge")
	var ped_state := String(GameState.world_flags.get("huaixu_ridge_peddler", ""))
	var ridge_extra := "听闻坡上暗哨已被好心人摸清，如今略好走些，但仍有二阶游哨。" if ped_state == "scouted" else "近来中段塌坡还有货郎翻车困在路上，若备着金疮药或盘缠兴许能解围。"
	var caution := "看你眼下人手尚单薄（当前均级 Lv.%.1f），头一趟北上走东边官道更稳当。" % float(th["avg_lv"]) if bool(th["is_danger"]) else "以你如今身手（均级 Lv.%.1f），两路皆可量力而行。" % float(th["avg_lv"])
	var huaixu_intel := "出镇北往许昌有两条走法：东绕「许槐官道」沿路标经「十里驿亭」，全程约四十余步，巡骑常过、鲜遇贼寇，驿亭花十五两便能歇脚回满气力；直北「槐岗野径」穿乱石坡，约三十步能省十来步脚程，但坡险多游哨（推荐 Lv.2–3）。%s %s" % [ridge_extra, caution]
	dialogue.start_dialogue([{
		"speaker": "驿卒阿顺", "title": "官道驿使", "portrait": p_cur,
		"text": "借过，借过……咦，你也要赶路？",
		"choices": [
			{"id": "huaixu_road", "label": "打听北往许昌的两条路况", "ask": "北上去许昌该怎么走？官道和野径有什么区别？", "reply": huaixu_intel},
			{"id": "road", "label": "问一问各城方向", "ask": "这碑上的字磨得厉害，几条路都通往哪儿？", "reply": "往北是许昌，西南去南阳，东南那条通柴桑江口。"},
			{"id": "news", "label": "打听各地见闻", "ask": "你走南闯北，最近捎来什么消息？", "reply": road_news},
			{"id": "ferry", "label": "问起古渡的驿信", "ask": "去古渡那头的信，如今送得过去吗？", "reply": ferry},
			{"id": "courier_leave", "label": "不耽搁你了，告辞"}
		]
	}])

func _inspect_shrine() -> void:
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	if GameState.collected_spots.has("huaiyin_shrine_scroll"):
		dialogue.start_dialogue([{
			"speaker": "旁白", "title": "古槐石龛", "portrait": p_lin,
			"text": "石龛内只余陈旧香灰，那卷《疾行步要诀》已被你收入行囊。"
		}])
		return
	if not GameState.claim_huaiyin_scroll():
		return
	GameState.save_story_checkpoint()
	AudioManager.play_sfx("fanfare")
	_refresh_world_visuals()
	dialogue.start_dialogue([{
		"speaker": "{player_name}", "title": "隐藏发现", "portrait": p_lin,
		"text": "《疾行步要诀》！朱点画的是脚印，先把流云身法练熟，才看得懂这两路变化。往后我研习疾风连刺、疾风步，各能省下 40 JP。"
	}])

func _on_dialogue_choice(choice_id: String) -> void:
	if choice_id.begins_with("cargo_"):
		var response := Cargo.choose(choice_id)
		if not response.is_empty():
			_refresh_cargo()
			dialogue.start_dialogue(response)
		return
	if choice_id.begins_with("stamp_"):
		var answer := Stamp.choose(choice_id)
		if not answer.is_empty():
			dialogue.start_dialogue(answer)
		return
	if choice_id.begins_with("letter_"):
		var reply := Letter.choose(choice_id)
		if not reply.is_empty():
			_refresh_letter()
			if choice_id == "letter_thread":
				# Only the accepted, first red-thread offer shows the actual preparation.
				# Letter.choose already guards stage and duplicate thread flags.
				OccupationArt.play_event(_locals["loom"].record.node, "letter_thread_SW")
			if choice_id == "letter_own":
				dialogue.dialogue_finished.connect(_seat_family, CONNECT_ONE_SHOT)
			elif choice_id == "letter_deliver":
				for i in reply.size():
					reply[i].letter_beat = i
				dialogue.dialogue_finished.connect(_finish_letter, CONNECT_ONE_SHOT)
			elif choice_id == "letter_tie":
				AudioManager.play_sfx("item")
			dialogue.start_dialogue(reply)
		return
	if choice_id.begins_with("bowl_"):
		BorrowedBowl.choose(self, choice_id)
		return
	if choice_id.begins_with("herb_"):
		var hreply := HerbMarket.choose(choice_id, hud)
		_refresh_world_visuals()
		if not hreply.is_empty():
			dialogue.start_dialogue(hreply)
		return
	if choice_id.begins_with("audit_"):
		var areply := LedgerAudit.choose(choice_id, hud)
		_refresh_world_visuals()
		if not areply.is_empty():
			dialogue.start_dialogue(areply)
		return
	match choice_id:
		"porter_rumor":
			if Ledger.npc_knows("porter", "huaiyin.ledger_audit.sloppy") and not Ledger.npc_knows("porter", "huaiyin.ledger_audit.mended"):
				return
			var rumor := TradeSystem.get_city_rumor_text(GameState, "huaiyin")
			GameState.save_story_checkpoint()
			dialogue.start_dialogue([
				DialogueBox.player_line("这趟走柴桑，南路两头什么货色最俏？"),
				{"speaker": "脚夫 · 庄七", "text": rumor}
			])
		"tags_accept":
			if GameState.quest_stage < 3 and not GameState.world_flags.has("bowl_tags"):
				GameState.world_flags.bowl_tags = "asked"
				GameState.save_story_checkpoint()
				hud.show_toast("受托 · 救人前去古渡木棚找木签。")
		"axle_take","axle_finish":
			var stage: String = GameState.world_flags.get("axle_return","")
			if GameState.quest_stage < 4:
				return
			if choice_id == "axle_take" and stage == "" and GameState.is_in_battle_squad("xu_chu"):
				GameState.world_flags.axle_return = "asked"
				dialogue.start_dialogue([{"speaker":"许褚","text":"这点分量还用两个人？我来扛，你领我去见鲁师傅。"}])
			elif choice_id == "axle_finish" and stage == "measured":
				GameState.world_flags.axle_return = "home"
				Ledger.record({
					"event_id": "huaiyin.axle_wedge.crafted",
					"quest_id": "axle",
					"actor": "axle",
					"place": "huaiyin_town",
					"outcome": "crafted",
					"polarity": "positive",
					"cost": "",
					"witnesses": ["axle", "forge_master", "xu_chu"],
					"spread": ["huaiyin_cart_shed", "huaiyin_forge_interior"],
					"summary": "与许褚同赴鲁记铁铺拓下五道旧痕，请阎五将旧辕截成车楔留作车队护具。",
					"feedback_ref": "journal:axle"
				})
				var extra_note := ""
				if GameState.claim_reward_once("huaiyin_axle_craft", {"jp": 25}):
					AudioManager.play_sfx("loot")
					extra_note = "（工艺留痕 · 全队基础 JP +25）"
					hud.show_toast("新辕旧痕成楔，全队基础 JP +25。")
				dialogue.start_dialogue([{"speaker":"修车的阎五","text":"好主意！新辕留了记号，旧辕还能保他们一路平安。" + extra_note}])
			GameState.save_story_checkpoint()
		"seed_buy":
			if GameState.has_item("perilla_seed") or GameState.claimed_rewards.has("huaiyin_perilla"):
				return
			var sprice := HerbMarket.seed_price()
			if GameState.gold < sprice:
				hud.show_toast("买种还差 %d 两，未扣款。" % (sprice - GameState.gold))
				return
			GameState.gold -= sprice
			GameState.world_flags["perilla_cost"] = sprice
			GameState.add_item("perilla_seed")
			GameState.save_story_checkpoint()
			hud.show_toast("花 %d 两买下紫苏子 · 去东头路牌旁找陶青验种。" % sprice)
		"seed_test":
			if GameState.has_item("perilla_seed"):
				GameState.world_flags["seed_checked"] = true
				GameState.save_story_checkpoint()
				dialogue.start_dialogue([{"speaker":"采药人 · 陶青","text":"闻到了么？捻开油润带香，没掺陈货。带给药肆前的罗婆婆吧。"}])
		"seed_old":
			dialogue.start_dialogue([{"speaker":"收药的罗婆婆","text":"放久了才干涩呢。先别急着交货，再问问陶青。"}])
		"seed_sell":
			if not GameState.claimed_rewards.has("huaiyin_perilla") and GameState.world_flags.get("seed_checked", false) and GameState.remove_item("perilla_seed"):
				var paid := int(GameState.world_flags.get("perilla_cost", 6))
				var net := 16 - paid
				GameState.claim_reward_once("huaiyin_perilla", {"gold":16})
				Ledger.record({
					"event_id": "huaiyin.perilla_seed.verified",
					"quest_id": "seed",
					"actor": "weigher",
					"place": "huaiyin_town",
					"outcome": "verified",
					"polarity": "positive",
					"cost": "垫付种钱 %d 两" % paid,
					"witnesses": ["seeds", "apprentice", "weigher"],
					"spread": ["huaiyin_market"],
					"summary": "向陶青验明新紫苏子后交与罗婆婆，实得十六两（净利 %d 两）。" % net,
					"feedback_ref": "journal:seed"
				})
				GameState.save_story_checkpoint()
				dialogue.start_dialogue([{"speaker":"收药的罗婆婆","text":"这股香气对了。十六两，收好！这包正够我用到秋天。"}])
		"zhou_give_counterfoil":
			if GameState.claim_reward_once("huaiyin_runan_counterfoil", {"item": "runan_land_counterfoil", "benevolence": 3}):
				AudioManager.play_sfx("fanfare")
				_refresh_world_visuals()
				hud.show_toast("自周伯处取得【汝南垦荒鱼鳞簿】（仁 +3）！速返许昌助荀彧对勘！")
		"zhou_accept_benevolent", "zhou_accept_courage":
			if GameState.quest_stage != 0:
				return
			GameState.quest_stage = 1
			var delta := DataRegistry.huaiyin_virtues("zhou_quest_start", choice_id)
			GameState.add_virtues(delta.x, delta.y, delta.z)
			GameState.save_story_checkpoint()
			_refresh_world_visuals()
		"chen_ask_intel":
			_give_ledger("药行脚夫 · 陆九", "卸药时从夹层里掉出这页盐铁密账。陈掌柜让我交给去救人的。铁爪熊领了三份钱，画押的却全是树上放哨的弓手。")
		"chen_buy_balm":
			if GameState.gold >= 50:
				GameState.gold -= 50
				GameState.add_item("jinchuang_balm", 1)
				hud.show_toast("购得「金疮药」×1（银两 -50）")
			else:
				hud.show_toast("银两不足（需 50 两）。")
		"refugee_give_silver", "refugee_encourage":
			if GameState.quest_stage >= 3 or GameState.claimed_rewards.has("comfort_refugee"):
				return
			var pot := choice_id == "refugee_give_silver"
			if pot and GameState.gold < 30:
				hud.show_toast("随身银两不足 30 两。")
				return
			GameState.world_flags["huaiyin_cart"] = "pot" if pot else "knock"
			var reward := {"gold": -30, "benevolence": 6, "item": "cloud_valley_herbs", "item_count": 2} if pot else {"benevolence": 2}
			GameState.claim_reward_once("comfort_refugee", reward)
			_refresh_world_visuals()
			_talk_refugee()


func _hang_wine_banner(tavern: Sprite2D) -> void:
	# Original painted tea flag occupies only this isolated right strip.
	# Hide that flag non-destructively; leave roof and wall pixels unchanged.
	var mask := Shader.new()
	mask.code = """
shader_type canvas_item;
void fragment() {
	if (UV.x > 0.902 && UV.y > 0.330 && UV.y < 0.600) {
		COLOR.a = 0.0;
	}
}
"""
	var material := ShaderMaterial.new()
	material.shader = mask
	tavern.material = material
	var ratio := tavern.texture.get_width() / 560.0
	var flag := Sprite2D.new()
	flag.texture = preload("res://assets/art_han25d/huaiyin_hd/wine_banner_gemini.webp")
	flag.centered = false
	flag.position = tavern.offset + Vector2(500, 151) * ratio
	flag.scale = Vector2.ONE * 0.35 * ratio
	tavern.add_child(flag)

func _wine_character(parent: Node2D, offset: Vector2) -> void:
	var ink := Label.new()
	ink.position = offset
	ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ink.text = "酒"
	ink.size = Vector2(31, 54)
	ink.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ink.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ink.add_theme_font_override("font", UITheme.get_title_font())
	ink.add_theme_font_size_override("font_size", 26)
	ink.add_theme_color_override("font_color", Color("ffedbc"))
	ink.add_theme_color_override("font_outline_color", Color("5f2119"))
	ink.add_theme_constant_override("outline_size", 2)
	parent.add_child(ink)
