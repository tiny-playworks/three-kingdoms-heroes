extends "res://scripts/world/huaiyin_scene.gd"

const PotterYard := preload("res://scripts/world/huaiyin_potter_yard.gd")
const BorrowedBowl := preload("res://scripts/world/borrowed_bowl.gd")
const Paving := preload("res://scripts/world/huaiyin_paving.gd")

var _npc_zhou: CharacterActor
var _npc_chen: CharacterActor
var _npc_refugee: CharacterActor
var _npc_courier: CharacterActor
var _grain_cart_prop: Sprite2D
var _cart_bowls: Array[Sprite2D] = []
var _well_bowls: Array[Sprite2D] = []
var _well_record: Dictionary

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
		caption = "↖ 官道"
	elif id == "go_gudu_battle":
		caption = "古渡 ↘"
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
	_facades.append(facade)
	return facade

func _build_blocks() -> void:
	# The tavern fronts the west alley. Across it, the drying yard leads
	# through to the apothecary. The forge opens directly on the old road.
	var tavern := _house("tea_tavern", 75, 315, 1.38, Vector2(260, 345), 174, 213)
	_hang_wine_banner(tavern)
	_house("apothecary", 1050, 280, 1.36, Vector2(265, 400), 183, 218)
	_house("weapon_shop", 1870, 430, 1.34, Vector2(270, 364), 182, 175)
	var home := _house("residence", 80, 1230, 1.27, Vector2(279, 394), 168, 205)
	_open_courtyard_gate(home)
	_house("nanyang_residence", 1000, 1210, 1.28, Vector2(280, 301), 190, 178)
	_house("chaisang_residence", 1940, 1200, 1.24, Vector2(196, 406), 139, 139)
	_house("residence", 1870, -104, 1.17, Vector2(279, 394), 158, 190)
	_house("nanyang_residence", 2350, 244, 1.12, Vector2(280, 301), 171, 152)
	_house("residence", 645, 1878, 1.17, Vector2(279, 394), 158, 188)
	_house("chaisang_residence", -237, 1585, 1.1, Vector2(196, 406), 125, 122)
	_house("nanyang_residence", 1610, 1930, 1.2, Vector2(280, 301), 173, 162)
	_house("residence", 2395, 1430, 1.26, Vector2(279, 394), 170, 197)
	_house("nanyang_residence", -95, -208, 1.16, Vector2(280, 301), 168, 168)
	# Roofs on the far side of the lanes continue past the camera limits.
	for u in [402, 1020, 1510, 2240]:
		_house("residence", u, -558, 1.16, Vector2(279, 394), 158, 188)
	for v in [194, 723, 1240, 1860]:
		_house("nanyang_residence", -645, v, 1.24, Vector2(280, 301), 180, 174)
	for pt in [Vector2(610, 75), Vector2(2150, 1100), Vector2(1308, 1038), Vector2(149, 1668),
			Vector2(280, 1885), Vector2(2170, 1780), Vector2(1760, 1580), Vector2(-180, 486),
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
	_facades.append(tree)

func _object(key: String, u: int, v: int, factor: float, a: int, b: int) -> Sprite2D:
	var at := _p(u, v)
	var sp := add_iso_prop(key, at, factor, make_iso_diamond(at - Vector2(0, b * 0.46), a, b))
	_facades.append(sp)
	return sp

func _spot(id: String, title: String, at: Vector2, radius: float) -> void:
	add_spot_interactable(id, at, radius)
	var record: Dictionary = interactables.back()
	record.hint = title

func _build_yards() -> void:
	# From the road the player sees the bowls before seeing the missing cart.
	if GameState.quest_stage >= 3:
		_grain_cart_prop = _object("grain_cart", 150, 1015, 0.88, 52, 70)
	_object("grain_sacks", 238, 977, 0.55, 42, 42)
	for i in 5:
		var bowl := add_prop("res://assets/art_han25d/props/zhou_empty.webp", _p(360, 1060 - 26 * i), 34, 0.292)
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
	var paper := Polygon2D.new()
	paper.polygon = PackedVector2Array([Vector2(0,-26),Vector2(27,0),Vector2(0,26),Vector2(-27,0)])
	paper.color = Color("a7301b")
	seal.add_child(paper)
	_wine_character(seal, Vector2(-15.5, -27))
	_bowl_rack(_p(319, 1360), 1.34)
	var well := _p(1325, 1270)
	_object("village_well", 1325, 1270, 0.91, 50, 55)
	for i in 2:
		var cup := add_prop("res://assets/art_han25d/props/zhou_empty.webp", well + Vector2(25 + i * 27, 4), 180 + i * 9, 0.29)
		cup.region_enabled = true
		cup.region_rect = Rect2(i * 96, 0, 96, 80)
		_well_bowls.append(cup)
	_spot("well_bowl", "井沿的瓷碗", well + Vector2(26, -9), 69)
	_well_record = interactables.back()
	_object("shrine_niche", 1600, 1305, 0.87, 29, 39)
	_spot("shrine_scroll", "古槐石龛", _p(1600, 1305), 59)
	_object("courier_signpost", 1550, 62, 0.75, 19, 22)
	_spot("east_signpost", "读路牌", _p(1550, 62), 42)
	_object("chaisang_grain_shed", 666, 494, 1.04, 107, 123)
	_object("grain_sacks", 636, 606, 0.59, 38, 48)
	_object("dock_cargo", 799, 550, 0.69, 41, 51)
	_object("grain_cart", 652, 1430, 0.93, 58, 72)
	_object("grain_sacks", 700, 1320, 0.55, 39, 41)
	_object("dock_cargo", 1972, 1497, 0.65, 46, 54)
	_object("scroll_table", 645, 982, 0.66, 58, 40)
	_object("training_dummy", 2090, 450, 0.72, 27, 34)
	_object("stone_lantern", 298, 520, 0.54, 22, 24)
	_object("stone_lantern", 1324, 646, 0.52, 24, 22)
	for u in [-256, 2400]:
		_object("stone_lantern", u, 930, 0.73, 30, 28)
		_object("courier_signpost", u - 30, 707, 0.72, 22, 22)
	for u in [822, 961, 1100]:
		_object("stone_railing", u, 1510, 0.55, 70, 15)

func _people() -> void:
	_npc_zhou = add_npc("elder_zhou", "镇长周伯", "res://assets/art_han25d/chars/elder_zhou/idle_SE.webp", _p(357, 901), "", "SE", 0.47)
	_npc_chen = add_npc("merchant_chen", "游商陈货郎", "res://assets/art_han25d/chars/merchant_chen/idle_SW.webp", _p(1335, 433), "", "SW", 0.47)
	_npc_refugee = add_npc("refugee_woman", "流民阿婆", "res://assets/art_han25d/chars/refugee_woman/idle_SW.webp", _p(1400, 1090), "", "SW", 0.47)
	_npc_courier = add_npc("courier_ashun", "驿卒阿顺", "res://assets/art_han25d/chars/courier_ashun/idle_SE.webp", _p(1360, 56), "", "SE", 0.47)
	for it in interactables:
		if it.node != null:
			it.radius = 60.0

func _neighbors() -> void:
	# Use the available idle poses at work stations. Keep the road and steps clear.
	_resident("watch_west", "守更人 · 杜衡", "hedong_spearman", _p(-90, 885), "NE", Color("526b77"),
		"进镇可有歇脚的地方？", "顺着这条石板路，见五只碗就往右上手看。挑着红酒幌、檐下挂灯的，便是醉月酒肆。", "那五个孩子都回来了。周伯还留着一排碗，谁路过都能讨口热的。")
	_resident("basket", "送菜的阿绫", "courier_ashun", _p(359, 491), "SE", Color("6e925e"),
		"菜篮里盖着湿布，怕晒吗？", "井水洒过的菘菜，送进酒肆才脆。劳驾，给我让一让。")
	var marked := PotterYard.turned()
	_resident("potter", "陶匠 · 缪伯", "elder_zhou", _p(293, 1110), "SE", Color("9b633b"),
		"缪伯，您家的月牙怎么有大有小？" if marked else "那五只碗，是你烧的？",
		"小的那弯是我闺女按的。井边那只豁口碗可没这印子，比我这窑还老呢。" if marked else "我家碗底都有个歪月牙。进院瞧瞧？井边那只缺口的，可比我这窑还老。",
		"小的那弯是我闺女按的。那五个孩子见了，一个个都要来学！" if marked else "五只碗都盛上饭了！这回该我添几只大的。进院瞧瞧，小满在晾碗呢。")
	_resident("loom", "织户 · 桑娘", "liu_erniang", _p(493, 1492), "SW", Color("465d91"),
		"怎么把线挂得这样低？", "昨夜风大，满街追我的线团。绕过车棚那道矮栏就是我家。")
	_resident("axle", "修车的阎五", "sandbar_oarsman", _p(728, 1498), "NE", Color("a55b36"),
		"这根木料要做什么？", "车辕。去古渡那辆旧的裂了道缝，等它回来，正好换上。", "你瞧，新辕上这五道浅印，是他们一人凿了一刀。")
	_resident("mill", "粮行伙计 · 满斗", "merchant_chen", _p(567, 647), "SE", Color("b59342"),
		"你在袋口数什么？", "绳结。单扣是粟，双扣是黍。井边的粥得两样掺着，才香。", "今儿不用数了，先搬去周伯那儿，灶上正缺米。")
	_resident("rope", "结绳人 · 阿榆", "sandbar_oarsman", _p(883, 543), "SW", Color("446659"),
		"这种结，打湿了松得开么？", "扯短的那头。替人捆货，最忌把两头留得一般长。")
	_resident("writer", "代笔人 · 赵翁", "elder_zhou", _p(630, 907), "SW", Color("364d63"),
		"写封家书收多少？", "平安两字，不收。要是开了头又舍不得搁笔，替我研一砚墨就成。", "今早一连写了五封报平安的信。手都酸了，还想再写。")
	_resident("seeds", "卖种的荆嫂", "refugee_woman", _p(1165, 636), "SE", Color("86713a"),
		"这小包是药种？", "紫苏。上头晒药的铺子也收。循着檐下那串干叶子去找。")
	_resident("apprentice", "采药人 · 陶青", "merchant_chen", _p(932, -23), "SE", Color("337167"),
		"篮底怎么尽是碎叶？", "大的交铺里，小的带回去给我娘泡脚。她总说我把山里的春天捎回来了。")
	_resident("weigher", "收药的罗婆婆", "refugee_woman", _p(1040, -42), "SW", Color("834c47"),
		"这秤杆上为何拴块布？", "孙儿做的记号。阴天眼神不好，摸一摸也不会短人家的斤两。")
	_resident("smith", "铁铺伙计 · 小石", "courier_ashun", _p(2048, 675), "SE", Color("663b2f"),
		"这铁铺可修兵刃？", "师傅在屋里守炉呢。沿这条巷子进门就成，别碰门旁的炭篓。")
	_resident("watch_east", "巡卒 · 何定", "hedong_spearman", _p(2136, 918), "NE", Color("843c30"),
		"前头那条路通哪里？", "过了石灯就是南郊。古渡那群人手里有弓，别在空地上久站。", "渡口的烟散尽了，晚间总算听得见摇橹声。")
	_resident("porter", "脚夫 · 庄七", "sandbar_oarsman", _p(1938, 1570), "NE", Color("525b7c"),
		"这批货是往哪儿送？", "柴桑。扁担一头挑盐鱼，另一头可得离药材远些。")
	_resident("wash", "浣衣人 · 杏儿", "liu_erniang", _p(1490, 1454), "SE", Color("418477"),
		"这块布洗过还留着一角墨？", "那是孩子写的头一个字，哪舍得搓掉呀。")
	_resident("ferryman", "老船户 · 申叔", "elder_zhou", _p(2295, 1154), "SW", Color("6f5248"),
		"今日还有船吗？", "船在，人不敢去。想听渡上的动静，问那边守石灯的。", "赶得巧，傍晚我就去撑第一班。")

func _refresh_well() -> void:
	var returned := GameState.claimed_rewards.has("bowl_return")
	_well_bowls[1].visible = returned
	if BorrowedBowl.route() == "pot":
		for cup in _well_bowls:
			cup.texture = preload("res://assets/art_han25d/props/zhou_millet.webp")
	_well_record.hint = "井沿上有两只碗" if returned else "井沿上搁着一只碗"

func _refresh_world_visuals() -> void:
	_refresh_well()
	var post_victory := GameState.quest_stage >= 3
	var filled: bool = post_victory or GameState.world_flags.get("huaiyin_cart") == "pot"
	var bowls := preload("res://assets/art_han25d/props/zhou_empty.webp")
	if filled:
		bowls = preload("res://assets/art_han25d/props/zhou_millet.webp")
	for bowl in _cart_bowls:
		bowl.texture = bowls
	if _grain_cart_prop:
		_grain_cart_prop.visible = post_victory

func _on_portal_entered(portal_id: String) -> void:
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	if portal_id == "exit_to_overworld":
		SceneRouter.leave_subscene("overworld_map", Vector2(6855, 3575), "SW")
	elif portal_id == "enter_tavern":
		SceneRouter.enter_subscene("zuiyue_tavern", Vector2(565, 490), "huaiyin_town", _p(422, 336), "SE", "tavern_door")
	elif portal_id == "enter_potter":
		GameState.player_dir = "NW"
		SceneRouter.enter_subscene("huaiyin_potter_yard", PotterYard.SPAWN, "huaiyin_town", PotterYard.street_return(), "SE", "potter_door")
	elif portal_id == "enter_forge":
		SceneRouter.enter_subscene("huaiyin_forge_interior", Vector2(543, 520), "huaiyin_town", _p(1850, 727), "SW", "forge_door")
	elif portal_id == "enter_shop":
		SceneRouter.enter_subscene("huaiyin_shop_interior", Vector2(548, 502), "huaiyin_town", _p(1404, 280), "SW", "shop_door")
	elif portal_id == "go_gudu_battle":
		if GameState.quest_stage >= 3:
			player.position = _p(2270, 800)
			dialogue.start_dialogue([{
				"speaker": "{player_name}",
				"title": "浑仪游侠",
				"portrait": p_lin,
				"text": "古渡枯林的黑风寨已被肃清，粮车也已平安运回槐荫镇。不妨先在镇中叙话整备，或从西北官道返回大地图重访云谷。"
			}])
		elif not GameState.has_hero("xu_chu"):
			player.position = _p(2270, 800)
			dialogue.start_dialogue([{
				"speaker": "{player_name}",
				"title": "强敌预警 · 南郊古渡",
				"portrait": p_lin,
				"text": "南郊古渡强寇盘踞，孤身犯险颇有风险；镇长提过「醉月酒肆」里有一位豪壮侠士正筹谋救人。要直接孤身闯阵试探（可撤退），还是先入酒肆结伴？",
				"choices": [
					{"id": "town_gudu_solo", "label": "【自由挑战】孤身先赴古渡枯林（允许撤退）", "style": "crimson"},
					{"id": "town_gudu_back", "label": "暂且折返，先逛集镇或入醉月酒肆", "style": "jade"}
				]
			}])
		else:
			AudioManager.play_sfx("click")
			SceneRouter.start_battle({"return_scene": "huaiyin_town", "return_pos": _p(2210, 800)})

func _trigger_interact(id: String) -> void:
	AudioManager.play_sfx("click")
	if _talk_neighbor(id):
		return
	match id:
		"well_bowl":
			var was_returned := GameState.claimed_rewards.has("bowl_return")
			dialogue.start_dialogue(BorrowedBowl.well())
			_refresh_well()
			if not was_returned and GameState.claimed_rewards.has("bowl_return"):
				hud.show_toast("借一碗，还两碗。获回气丸一颗，全队基础 JP +30。")
		"elder_zhou":
			_talk_elder_zhou()
		"merchant_chen":
			_talk_merchant_chen()
		"refugee_woman":
			_talk_refugee()
		"courier_ashun", "east_signpost":
			_talk_courier()
		"shrine_scroll":
			_inspect_shrine()
		"smith", "weapon_shop_rack":
			_inspect_weapon_shop()

func _inspect_weapon_shop() -> void:
	dialogue.start_dialogue([DialogueBox.player_line("师傅，可有趁手的兵器和护身衣？"), {
		"speaker": "鲁师傅", "title": "槐荫兵器铺",
		"text": "炉火正旺，少侠瞧瞧新打好的兵甲！购置后记得在「装备」页穿戴，临阵属性即刻生效！（当前银两：%d 两）" % GameState.gold,
		"choices": [
			{"id": "buy_jinggang_sword", "label": "购「精钢游侠剑」（150两，兵器：攻+9、速+5，主角用）", "style": "crimson"},
			{"id": "buy_cloth_robe", "label": "购「青布护身侠衣」（80两，护甲：防+5、气血+18，通用）", "style": "jade"},
			{"id": "shop_leave", "label": "多谢师傅，我先看看"}
		]
	}])

func _talk_elder_zhou() -> void:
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
			 "text": "那位姓许的壮士就在东北斜对面的「醉月酒肆」里。药铺外的游商陈货郎见多识广，若想智取破敌，也可以先向他打听黑风寨的底细。"}
		])
	elif GameState.quest_stage == 2:
		dialogue.start_dialogue([
			{"speaker": "镇长周伯", "title": "槐荫里正", "portrait": p_zhou,
			 "text": "原来那位壮士正是谯郡闻名的许褚许仲康！东南石道通古渡。临行记得看看「队伍」，挑好一道出战的人。"}
		])
	elif GameState.quest_stage == 3:
		var home := DataRegistry.huaiyin_lines("xuchu_post_victory_banter")
		if not GameState.has_hero("xu_chu"):
			home.pop_back()
			home.append_array(DataRegistry.huaiyin_lines("alone"))
		home.append_array(DataRegistry.huaiyin_lines("thanks"))
		dialogue.start_dialogue(home)
		if GameState.claim_reward_once("zhou_victory_reward", {"gold": 220, "benevolence": 8, "item": "qingshen_talisman"}):
			AudioManager.play_sfx("fanfare")
		GameState.quest_stage = 4
		GameState.heal_party_full()
		GameState.save_autosave()
		_refresh_world_visuals()
	else:
		var lines: Array = [{
			"speaker": "镇长周伯", "title": "槐荫里正", "portrait": p_zhou,
			"text": "这回五个人都坐在桌前，碗里盛的是干饭了。乡亲们永铭大恩，今后往许昌、南阳或江东游历，记得常回槐荫镇歇脚！"
		}]
		if GameState.has_hero("xunyu"):
			var xr := String(GameState.world_flags.get("xunyu_route", "lawful_audit"))
			var x_how := "拿咱槐荫的鱼鳞原簿当堂驳得豪强哑口无言" if xr == "lawful_audit" else ("立下公私分明的契约替乡亲保住七成好田" if xr == "compromise" else "带着荀大人亲手赶跑了拔界桩的崔氏豪奴")
			lines.append({
				"speaker": "镇长周伯", "title": "槐荫里正", "portrait": p_zhou,
				"text": "哈哈，这位气度清雅的先生便是许昌荀尚书罢！听北边捎信回来的老乡说，少侠%s，咱们汝南迁去的那四十户如今全都踏实种上冬麦啦！" % x_how
			})
		if GameState.has_hero("guojia"):
			lines.append({
				"speaker": "镇长周伯", "title": "槐荫里正", "portrait": p_zhou,
				"text": "哎呀，这位青衫摇扇的先生莫非是颍川闻名的郭奉孝先生？听过往商旅说许昌假军令案破得极漂亮，连小老儿这槐荫镇都沾光安稳不少！"
			})
		if GameState.has_hero("guanyu"):
			lines.append({
				"speaker": "镇长周伯", "title": "槐荫里正", "portrait": p_zhou,
				"text": "这位红面长须、气度凛然的壮士，想必就是南阳传诵的河东关云长义士罢！老朽备了新炒的粗茶，请各位英杰随意歇脚！"
			})
		dialogue.start_dialogue(lines)

func _talk_merchant_chen() -> void:
	var p_chen := "res://assets/art_han25d/portraits/merchant_chen.webp"
	if GameState.quest_stage >= 3:
		dialogue.start_dialogue([
			{"speaker": "游商陈货郎", "title": "药铺行商", "portrait": p_chen,
			 "text": "南郊官道总算重开了！连过往商队都在传诵少侠的义举。临行前可要备些金疮药防身？",
			 "choices": [
				{"id": "chen_buy_balm", "label": "购买「金疮药」（50两，当前银两 %d）" % GameState.gold, "style": "jade"},
				{"id": "chen_leave", "label": "多谢货郎，我再逛逛"}
			 ]}
		])
		return

	var choices: Array = []
	if not GameState.collected_spots.has("chen_salt_ledger"):
		choices.append({"id": "chen_ask_intel", "label": "【智计】打听黑风寨私贩盐铁的把柄", "style": "jade"})
	choices.append({"id": "chen_buy_balm", "label": "购买「金疮药」（50两，当前银两 %d）" % GameState.gold})
	choices.append({"id": "chen_leave", "label": "暂且告辞"})

	dialogue.start_dialogue([
		{"speaker": "游商陈货郎", "title": "药铺行商", "portrait": p_chen,
		 "text": "上好药材、南北杂货，客官瞧瞧！这几日黑风寨封了南渡口，害我半车草药都压在药铺里啦。",
		 "choices": choices}
	])

func _talk_refugee() -> void:
	var plan := String(GameState.world_flags.get("huaiyin_cart", ""))
	if GameState.quest_stage >= 3:
		dialogue.start_dialogue(DataRegistry.huaiyin_lines(plan + "_home" if plan in ["pot", "knock"] else "home"))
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
	dialogue.start_dialogue([{
		"speaker": "驿卒阿顺", "title": "官道驿使", "portrait": p_cur,
		"text": "借过，借过……咦，你也要赶路？",
		"choices": [
			{"id": "road", "label": "问一问路", "ask": "这碑上的字磨得厉害，几条路都通往哪儿？", "reply": "往北是许昌，西南去南阳，东南那条通柴桑江口。"},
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
			"text": "石龛内只余陈旧香灰，那卷《疾行步要诀》已被你妥善收入行囊并领悟。"
		}])
		return
	GameState.collected_spots["huaiyin_shrine_scroll"] = true
	GameState.add_item("jixing_scroll", 1)
	GameState.learn_skill("lin_qingyun", "jifeng_combo")
	GameState.learn_skill("lin_qingyun", "passive_jifeng")
	GameState.add_virtues(4, 0, 0)
	AudioManager.play_sfx("fanfare")
	_refresh_world_visuals()
	dialogue.start_dialogue([{
		"speaker": "{player_name}", "title": "隐藏发现", "portrait": p_lin,
		"text": "咦，古槐根下的石龛缝里竟藏着一卷油纸包好的《疾行步要诀》！细细翻阅后，已习得主动技「疾风连刺」与被动技「疾风步」——快去「技能」页装配试试吧！"
	}])

func _on_dialogue_choice(choice_id: String) -> void:
	if choice_id.begins_with("bowl_"):
		BorrowedBowl.choose(self, choice_id)
		return
	match choice_id:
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
			_refresh_world_visuals()
		"chen_ask_intel":
			GameState.collected_spots["chen_salt_ledger"] = true
			GameState.add_item("salt_ledger", 1)
			GameState.add_virtues(5, 0, 0)
			_refresh_world_visuals()
			dialogue.start_dialogue([DialogueBox.player_line("你常走南渡口，可听过黑风寨私运盐铁的事？"), {
				"speaker": "游商陈货郎", "title": "药铺行商", "portrait": "res://assets/art_han25d/portraits/merchant_chen.webp",
				"text": "嘘——小声些！铁爪熊那伙匪徒私下勾结劣吏倒卖官盐，这份【盐铁密账】残页是我无意捡到的。若去古渡口与他们谈判对质，亮出此账定能叫外围喽啰军心大乱！"
			}])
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
		"buy_jinggang_sword":
			if GameState.gold >= 150:
				GameState.gold -= 150
				GameState.add_item("jinggang_sword", 1)
				hud.show_toast("购得【精钢游侠剑】×1（可在「装备」页换装！）")
			else:
				hud.show_toast("银两不足（需 150 两）。")
		"buy_cloth_robe":
			if GameState.gold >= 80:
				GameState.gold -= 80
				GameState.add_item("cloth_ranger_robe", 1)
				hud.show_toast("购得【青布护身侠衣】×1（可在「装备」页穿戴！）")
			else:
				hud.show_toast("银两不足（需 80 两）。")
		"town_gudu_solo":
			GameState.route_choice = "assault"
			EncounterSystem.snapshot_return_point("huaiyin_town", _p(2210, 800), GameState.player_dir)
			SceneRouter.start_battle({
				"mode": "story",
				"is_story_battle": false,
				"return_scene": "huaiyin_town",
				"return_pos": _p(2210, 800)
			})

# Work in the original 560 px facade coordinates, including on the 2x art.
# These details inherit the building's depth and fade when it hides the player.
func _front(sp: Sprite2D, origin: Vector2, slope: float) -> Node2D:
	var front := Node2D.new()
	var ratio := sp.texture.get_width() / 560.0
	front.transform = Transform2D(Vector2(1, slope) * ratio, Vector2.DOWN * ratio, sp.offset + origin * ratio)
	sp.add_child(front)
	return front

func _panel(parent: Node2D, rect: Rect2, tint: Color) -> void:
	var piece := Polygon2D.new()
	piece.polygon = PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	piece.color = tint
	parent.add_child(piece)

func _hang_wine_banner(tavern: Sprite2D) -> void:
	# Retain the original pole, piping and tassels. Replace the tea lettering.
	var cloth := _front(tavern, Vector2(513, 184), 0.41)
	_panel(cloth, Rect2(0, 0, 31, 56), Color("77241b"))
	_panel(cloth, Rect2(1, 1, 29, 53), Color("af3925"))
	for y in [4, 49]:
		_panel(cloth, Rect2(2, y, 27, 1), Color("e3b365"))
	_wine_character(cloth, Vector2.ZERO)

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

func _open_courtyard_gate(home: Sprite2D) -> void:
	# Open just the left leaf. Leave the original lintel, right ring and sill.
	var jamb := _front(home, Vector2(346, 318), -0.5)
	_panel(jamb, Rect2(0, 0, 30, 101), Color("221914"))
	_panel(jamb, Rect2(1, 8, 25, 87), Color("342920"))
	_panel(jamb, Rect2(1, 10, 5, 85), Color("503524"))
	_panel(jamb, Rect2(0, 95, 30, 5), Color("766049"))
	_panel(jamb, Rect2(0, 99, 30, 1), Color("bc9569"))
