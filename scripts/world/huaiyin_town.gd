extends ExplorationScene

const BorrowedBowl := preload("res://scripts/world/borrowed_bowl.gd")
const WELL := Vector2(1092, 760)
var _well_hint: Label
var _well_bowls: Array[Sprite2D] = []
var _well_footprint: PackedVector2Array
const SHOP_DOOR := Rect2(1196, 695, 92, 60)

var _facades: Array[Sprite2D] = []
var _npc_zhou: CharacterActor
var _npc_chen: CharacterActor
var _npc_refugee: CharacterActor
var _npc_courier: CharacterActor
var _shrine_sparkle: Label
var _grain_cart_prop: Sprite2D
var _cart_bowls: Array[Sprite2D] = []

func _get_default_spawn() -> Vector2:
	return Vector2(930, 650)

func _build_scene() -> void:
	map_bounds = Rect2(140, 220, 1640, 880)
	hud.set_scene_title("汝南 · 槐荫镇")

	# Painterly @han_25d_town 2:1 isometric flagstone crossroads ground
	var bg := Sprite2D.new()
	bg.texture = load("res://assets/art_han25d/scenes/huaiyin_iso_ground.webp")
	bg.centered = false
	ground_layer.add_child(bg)

	# --- 4 REAL SLICED @han_25d_town ISOMETRIC BUILDINGS (True 2:1 Diamond Footprints + Y-Sort) ---
	# 1. Zuiyue Tavern / Tea House (SE-facing, NW side of central plaza)
	_facades.append(add_iso_building(
		"tea_tavern",
		Vector2(760, 520),
		0.76,
		make_iso_diamond(Vector2(792, 442), 115.0, 140.0),
		Vector2(0, 18)
	))
	add_plaque_label("▲ 进醉月酒肆", Vector2(886, 522), 15, Color(1.0, 0.92, 0.62), ground_layer)

	# 2. Apothecary / Merchant Chen's Shop (SE-facing, NE along main stone avenue)
	_facades.append(add_iso_building(
		"apothecary",
		Vector2(1170, 355),
		0.72,
		make_iso_diamond(Vector2(1170, 285), 110.0, 130.0),
		Vector2(0, 14)
	))

	# 3. Residence / Elder Zhou's Hall (SE-facing, SW along main stone avenue)
	_facades.append(add_iso_building(
		"residence",
		Vector2(430, 710),
		0.72,
		make_iso_diamond(Vector2(458, 635), 110.0, 132.0),
		Vector2(0, 14)
	))

	# 4. Weapon Shop / Apothecary & Smithy (SW-facing, NE side of SE cross-street -> REAL ENTERABLE SUBSCENE!)
	_facades.append(add_iso_building(
		"weapon_shop",
		Vector2(1305, 720),
		0.74,
		make_iso_diamond(Vector2(1322, 640), 120.0, 118.0),
		Vector2(0, 14)
	))
	add_plaque_label("▲ 进百工药肆", Vector2(1242, 745), 15, Color(1.0, 0.92, 0.62), ground_layer)

	# --- REAL B3 Magenta-Keyed Huaiyin Props (ZERO cartoon SVGs left in Huaiyin Town!) ---
	# Ancient Locust Tree: full tree in Y-Sort + pixel-exact upper canopy split in foreground layer!
	add_iso_prop("ancient_locust_tree", Vector2(780, 920), 0.78, make_iso_diamond(Vector2(780, 898), 44.0, 32.0))
	add_iso_prop("ancient_locust_tree_upper", Vector2(780, 920), 0.78, PackedVector2Array(), fg_layer)

	# Interactive Stone Shrine Niche beside Ancient Tree
	add_iso_prop("shrine_niche", Vector2(675, 922), 0.64, make_iso_diamond(Vector2(675, 906), 34.0, 28.0))
	_shrine_sparkle = add_plaque_label("✦ 古槐石龛", Vector2(675, 792), 14, Color(1.0, 0.90, 0.44))
	add_spot_interactable("shrine_scroll", Vector2(675, 922), 82.0)

	# Village Well & Courier Signpost (NE road pointing to future regions)
	_well_footprint = make_iso_diamond(Vector2(1090, 737), 29.0, 26.0)
	add_iso_prop("village_well", Vector2(1070, 760), 0.64, _well_footprint)
	for i in 2:
		var cup := add_prop("res://assets/art_han25d/props/zhou_empty.webp", Vector2(1089 + i * 21, 761), 180 + i * 9, 0.23)
		cup.region_enabled = true
		cup.region_rect = Rect2(i * 96, 0, 96, 80)
		cup.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_well_bowls.append(cup)
	add_spot_interactable("well_bowl", WELL, 54.0)
	_well_hint = add_plaque_label("", WELL + Vector2(0, 42), 14)
	_well_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE

	add_iso_prop("courier_signpost", Vector2(1525, 455), 0.70, make_iso_diamond(Vector2(1525, 446), 22.0, 18.0))
	add_plaque_label("许昌 · 南阳 / 长沙 · 建业", Vector2(1525, 322), 13, Color(0.98, 0.90, 0.66))
	add_spot_interactable("east_signpost", Vector2(1525, 455), 92.0)

	# NW Road Exit label back to Local Overworld Map (Cloud Valley / Four Directions)
	add_plaque_label("↖ 出镇上官道 · 返回中原大地图", Vector2(280, 315), 16, Color(0.99, 0.93, 0.70), ground_layer)

	# South-East Crossroad Exit label to Gudu Battlefield
	add_plaque_label("↘ 往南郊 · 古渡枯林", Vector2(1445, 920), 19, Color(0.99, 0.94, 0.76), ground_layer)

	# Post-Victory Grain Cart (real B3 prop, appears in central stone plaza after winning battle!)
	_grain_cart_prop = add_iso_prop("grain_cart", Vector2(920, 642), 0.68)
	# Five reserved portions along the stone seam. Both rows share the same feet.
	for i in 5:
		var bowl := add_prop("res://assets/art_han25d/props/zhou_empty.webp", Vector2(544, 782) + Vector2(22, -11) * i, 34, 0.246)
		bowl.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		bowl.region_enabled = true
		bowl.region_rect = Rect2(96 * i, 0, 96, 80)
		_cart_bowls.append(bowl)

	# --- REAL B2 @han_25d_town Town Residents (keyed from huaiyin_town_npc_sheet.webp; ashun fixed to SE top row!) ---
	_npc_zhou = add_npc("elder_zhou", "镇长周伯", "res://assets/art_han25d/chars/elder_zhou/idle_SE.webp", Vector2(585, 725), "", "SE", 0.47)
	_npc_chen = add_npc("merchant_chen", "游商陈货郎", "res://assets/art_han25d/chars/merchant_chen/idle_SE.webp", Vector2(1175, 442), "", "SE", 0.47)
	_npc_refugee = add_npc("refugee_woman", "流民阿婆", "res://assets/art_han25d/chars/refugee_woman/idle_SW.webp", Vector2(1035, 675), "", "SW", 0.47)
	_npc_courier = add_npc("courier_ashun", "驿卒阿顺", "res://assets/art_han25d/chars/courier_ashun/idle_SE.webp", Vector2(1445, 505), "", "SE", 0.47)

	# --- Portals (Multi-Scene City Network with Return Stack!) ---
	# NW road exit to Unified Overworld Map
	add_portal("exit_to_overworld", Rect2(140, 250, 170, 95), "中原大地图")
	# Tavern front stone steps portal
	add_portal("enter_tavern", Rect2(842, 475, 92, 58), "醉月酒肆")
	# Apothecary / Smithy Shop doorway portal
	add_portal("enter_shop", SHOP_DOOR, "百工药肆")
	# SE road exit to Gudu Battlefield
	add_portal("go_gudu_battle", Rect2(1380, 880, 180, 90), "古渡枯林")

	_refresh_world_visuals()

func _process(delta: float) -> void:
	super._process(delta)
	# A roof can cover the player while talking to the courier behind the shop.
	# Only fade an opaque foreground pixel, leaving collision and Y-sort intact.
	for facade in _facades:
		if not facade:
			continue
		var behind := player.position.y < facade.position.y
		var chest := facade.to_local(player.global_position - Vector2(0, 44))
		var covered := behind and facade.get_rect().has_point(chest) and facade.is_pixel_opaque(chest)
		facade.self_modulate.a = move_toward(facade.self_modulate.a, 0.32 if covered else 1.0, delta * 5.0)
	_well_hint.visible = player.position.distance_to(WELL) < 130 and not dialogue.is_open() and not hud.is_modal_open()

func _crosses_well(target: Vector2) -> bool:
	for i in _well_footprint.size():
		if Geometry2D.segment_intersects_segment(player.position, target, _well_footprint[i - 1], _well_footprint[i]) != null:
			return true
	return false

func _unhandled_input(event: InputEvent) -> void:
	super._unhandled_input(event)
	# Stand beside the rim, clear of the woman behind it. From the shop,
	# approach her on the street side instead of walking into the well.
	if pending_interact_id == "well_bowl" and player.position.x < 1035:
		click_target = Vector2(1026, 775)
	elif pending_interact_id == "refugee_woman" and _crosses_well(click_target):
		click_target = _npc_refugee.position + Vector2(64, -8)

func _move_player(step: Vector2, forced_dir: String = "") -> void:
	if forced_dir == "" and SHOP_DOOR.has_point(click_target) and player.position.x < WELL.x and _crosses_well(click_target):
		var around := Vector2(WELL.x, 790 if player.position.y > 737 else 685)
		step = player.position.direction_to(around) * step.length()
	super._move_player(step, forced_dir)

func _refresh_well() -> void:
	var returned := GameState.claimed_rewards.has("bowl_return")
	_well_bowls[1].visible = returned
	if BorrowedBowl.route() == "pot":
		for cup in _well_bowls:
			cup.texture = preload("res://assets/art_han25d/props/zhou_millet.webp")
	_well_hint.text = "井沿上有两只碗" if returned else "井沿上搁着一只碗"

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
	if _shrine_sparkle:
		_shrine_sparkle.visible = not GameState.collected_spots.has("huaiyin_shrine_scroll")

	if bool(GameState.world_flags.get("xunyu_tuntian_started", false)) and not GameState.has_item("runan_land_counterfoil") and not bool(GameState.world_flags.get("xunyu_tuntian_resolved", false)):
		_npc_zhou.set_bubble("！鱼鳞原簿")
	elif GameState.quest_stage == 0:
		_npc_zhou.set_bubble("！粮车失事")
	elif GameState.quest_stage == 3:
		_npc_zhou.set_bubble("！凯旋复命")
	else:
		_npc_zhou.set_bubble("")

	if not GameState.collected_spots.has("chen_salt_ledger") and GameState.quest_stage <= 2:
		_npc_chen.set_bubble("？黑风线索")
	else:
		_npc_chen.set_bubble("")

	if not GameState.claimed_rewards.has("comfort_refugee") and not post_victory:
		_npc_refugee.set_bubble("？押粮车夫")
	elif post_victory:
		_npc_refugee.set_bubble("喜极而泣")
	else:
		_npc_refugee.set_bubble("")

	_npc_courier.set_bubble("九州驿报")

func _on_portal_entered(portal_id: String) -> void:
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	if portal_id == "exit_to_overworld":
		AudioManager.play_sfx("click")
		SceneRouter.leave_subscene("overworld_map", Vector2(6855, 3575), "SW")
	elif portal_id == "enter_tavern":
		AudioManager.play_sfx("click")
		SceneRouter.enter_subscene("zuiyue_tavern", Vector2(565, 490), "huaiyin_town", Vector2(905, 575), "SE", "tavern_door")
	elif portal_id == "enter_shop":
		AudioManager.play_sfx("click")
		SceneRouter.enter_subscene("huaiyin_shop_interior", Vector2(548, 502), "huaiyin_town", Vector2(1175, 760), "SW", "shop_door")
	elif portal_id == "go_gudu_battle":
		if GameState.quest_stage >= 3:
			player.position = Vector2(1320, 845)
			dialogue.start_dialogue([{
				"speaker": "{player_name}",
				"title": "浑仪游侠",
				"portrait": p_lin,
				"text": "古渡枯林的黑风寨已被肃清，粮车也已平安运回槐荫镇。不妨先在镇中叙话整备，或从西北官道返回大地图重访云谷。"
			}])
		elif not GameState.has_hero("xu_chu"):
			player.position = Vector2(1320, 845)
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
			SceneRouter.start_battle({"return_scene": "huaiyin_town", "return_pos": Vector2(1260, 815)})

func _trigger_interact(id: String) -> void:
	AudioManager.play_sfx("click")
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
		"weapon_shop_rack":
			_inspect_weapon_shop()

func _inspect_weapon_shop() -> void:
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	dialogue.start_dialogue([{
		"speaker": "槐荫铁匠师傅", "title": "槐荫兵器铺", "portrait": p_lin,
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
			EncounterSystem.snapshot_return_point("huaiyin_town", Vector2(1260, 815), GameState.player_dir)
			SceneRouter.start_battle({
				"mode": "story",
				"is_story_battle": false,
				"return_scene": "huaiyin_town",
				"return_pos": Vector2(1260, 815)
			})
