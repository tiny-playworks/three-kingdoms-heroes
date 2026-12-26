extends ExplorationScene

var _npc_zhou: CharacterActor
var _npc_chen: CharacterActor
var _npc_refugee: CharacterActor
var _npc_courier: CharacterActor
var _shrine_sparkle: Label
var _grain_cart_prop: Sprite2D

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
	add_iso_building(
		"tea_tavern",
		Vector2(760, 520),
		0.76,
		make_iso_diamond(Vector2(792, 442), 115.0, 140.0),
		Vector2(0, 18)
	)
	add_plaque_label("▲ 进醉月酒肆", Vector2(886, 522), 15, Color(1.0, 0.92, 0.62), ground_layer)

	# 2. Apothecary / Merchant Chen's Shop (SE-facing, NE along main stone avenue)
	add_iso_building(
		"apothecary",
		Vector2(1170, 355),
		0.72,
		make_iso_diamond(Vector2(1170, 285), 110.0, 130.0),
		Vector2(0, 14)
	)

	# 3. Residence / Elder Zhou's Hall (SE-facing, SW along main stone avenue)
	add_iso_building(
		"residence",
		Vector2(430, 710),
		0.72,
		make_iso_diamond(Vector2(458, 635), 110.0, 132.0),
		Vector2(0, 14)
	)

	# 4. Weapon Shop / Blacksmith (SW-facing, NE side of SE cross-street!)
	add_iso_building(
		"weapon_shop",
		Vector2(1305, 720),
		0.74,
		make_iso_diamond(Vector2(1322, 640), 120.0, 118.0),
		Vector2(0, 14)
	)
	add_spot_interactable("weapon_shop_rack", Vector2(1228, 720), 96.0)

	# --- Supporting Props (Explicitly muted SVG placeholders pending real @han_25d_town prop sheets) ---
	# Ancient Locust Tree placed cleanly in the south grassy courtyard (NOT blocking road or Elder Zhou!)
	var tree_trunk := add_prop("res://assets/art/props/ancient_tree_trunk.svg", Vector2(780, 905), 120, 0.86, ysort_world, Rect2(748, 868, 64, 36))
	tree_trunk.modulate = Color(0.90, 0.87, 0.78)
	var tree_canopy := add_prop("res://assets/art/props/ancient_tree_canopy.svg", Vector2(780, 770), 58, 0.94, fg_layer)
	tree_canopy.modulate = Color(0.86, 0.86, 0.76, 0.96)

	# Interactive Stone Shrine Niche beside Ancient Tree
	var shrine := add_prop("res://assets/art/props/shrine_niche.svg", Vector2(692, 912), 56, 0.82, ysort_world)
	shrine.modulate = Color(0.90, 0.88, 0.80)
	_shrine_sparkle = add_plaque_label("✦ 古槐石龛", Vector2(692, 826), 14, Color(1.0, 0.90, 0.44))
	add_spot_interactable("shrine_scroll", Vector2(692, 912), 78.0)

	# Village Well & Courier Signpost (NE road pointing to future regions)
	var well := add_prop("res://assets/art/props/village_well.svg", Vector2(1070, 745), 54, 0.84, ysort_world, Rect2(1035, 718, 72, 32))
	well.modulate = Color(0.90, 0.88, 0.80)

	var sign_sp := add_prop("res://assets/art/props/courier_signpost.svg", Vector2(1525, 435), 76, 0.88, ysort_world)
	sign_sp.modulate = Color(0.90, 0.88, 0.80)
	add_plaque_label("许昌 · 南阳 / 长沙 · 建业", Vector2(1525, 344), 13, Color(0.98, 0.90, 0.66))
	add_spot_interactable("east_signpost", Vector2(1525, 440), 92.0)

	# South-East Crossroad Exit label to Gudu Battlefield
	add_plaque_label("↘ 往南郊 · 古渡枯林", Vector2(1445, 920), 19, Color(0.99, 0.94, 0.76), ground_layer)

	# Post-Victory Grain Cart (appears in central stone plaza after winning battle!)
	_grain_cart_prop = add_prop("res://assets/art/props/grain_cart.svg", Vector2(920, 622), 68, 0.86, ysort_world)
	_grain_cart_prop.modulate = Color(0.93, 0.90, 0.82)

	# --- NPCs (Placeholder SVGs until real @han_25d_town NPC sprites are supplied) ---
	_npc_zhou = add_npc("elder_zhou", "镇长周伯", "res://assets/art/chars/elder_zhou.svg", Vector2(585, 725), "", "SE", 0.46)
	_npc_chen = add_npc("merchant_chen", "游商陈货郎", "res://assets/art/chars/merchant_chen.svg", Vector2(1175, 442), "", "SE", 0.46)
	_npc_refugee = add_npc("refugee_woman", "流民阿婆", "res://assets/art/chars/refugee_woman.svg", Vector2(1035, 675), "", "SW", 0.46)
	_npc_courier = add_npc("courier_ashun", "驿卒阿顺", "res://assets/art/chars/courier_ashun.svg", Vector2(1445, 505), "", "SW", 0.46)

	# --- Portals ---
	# Tavern front stone steps portal
	add_portal("enter_tavern", Rect2(842, 475, 92, 58), "醉月酒肆")
	# SE road exit to Gudu Battlefield
	add_portal("go_gudu_battle", Rect2(1380, 880, 180, 90), "古渡枯林")

	_refresh_world_visuals()

func _refresh_world_visuals() -> void:
	var post_victory := GameState.quest_stage >= 3
	if _grain_cart_prop:
		_grain_cart_prop.visible = post_victory
	if _shrine_sparkle:
		_shrine_sparkle.visible = not GameState.collected_spots.has("huaiyin_shrine_scroll")

	if GameState.quest_stage == 0:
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
		_npc_refugee.set_bubble("……")
	elif post_victory:
		_npc_refugee.set_bubble("喜极而泣")
	else:
		_npc_refugee.set_bubble("")

	_npc_courier.set_bubble("九州驿报")

func _on_portal_entered(portal_id: String) -> void:
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	if portal_id == "enter_tavern":
		AudioManager.play_sfx("click")
		SceneRouter.go_to("zuiyue_tavern", Vector2(640, 565))
	elif portal_id == "go_gudu_battle":
		if GameState.quest_stage >= 3:
			player.position = Vector2(1320, 845)
			dialogue.start_dialogue([{
				"speaker": "{player_name}",
				"title": "浑仪游侠",
				"portrait": p_lin,
				"text": "古渡枯林的黑风寨已被肃清，粮车也已平安运回槐荫镇。不妨先在镇中叙话整备，或待后续驿道开启再行远游。"
			}])
		elif not GameState.has_hero("xu_chu"):
			player.position = Vector2(1320, 845)
			dialogue.start_dialogue([{
				"speaker": "{player_name}",
				"title": "浑仪游侠",
				"portrait": p_lin,
				"text": "南郊古渡强寇盘踞，贸然孤身犯险恐伤及被劫乡亲。镇长说「醉月酒肆」里有一位义勇壮士正在筹谋救人，不如先入酒肆与他商议！"
			}])
		else:
			AudioManager.play_sfx("click")
			SceneRouter.go_to("gudu_battle")

func _trigger_interact(id: String) -> void:
	AudioManager.play_sfx("click")
	match id:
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
		"speaker": "{player_name}",
		"title": "槐荫兵器铺",
		"portrait": p_lin,
		"text": "炉火正旺，架上陈列着长枪与环首刀。铁匠师傅留了木牌：近日官道受阻、精铁紧缺，待古渡畅通后将开炉承接神兵锻造（后续开放打造系统）。"
	}])

func _talk_elder_zhou() -> void:
	var p_zhou := "res://assets/art/portraits/elder_zhou.svg"
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	var p_xu := "res://assets/art_han25d/portraits/xu_chu.webp"
	if GameState.quest_stage == 0:
		dialogue.start_dialogue([
			{"speaker": "镇长周伯", "title": "槐荫里正", "portrait": p_zhou,
			 "text": "这位少侠请留步！老朽见你气度非凡，佩剑悬仪，可是远道而来的游侠？槐荫镇今日遭逢大难，正愁无人相助啊！"},
			{"speaker": "{player_name}", "title": "浑仪游侠", "portrait": p_lin,
			 "text": "老丈莫急，在下{player_name}。不知镇上出了何事？"},
			{"speaker": "镇长周伯", "title": "槐荫里正", "portrait": p_zhou,
			 "text": "前日邻乡送来的救荒粮车，行至镇南「古渡枯林」竟被黑风寨匪首「铁爪熊」截了去，还扣押了数名乡亲！"},
			{"speaker": "镇长周伯", "title": "槐荫里正", "portrait": p_zhou,
			 "text": "好在昨夜有位姓许的豪壮大汉护送逃散乡民进镇，眼下就在十字街口的「醉月酒肆（茶肆）」独饮筹策。少侠若肯前去与他联手，不论智取还是强攻，只要救回粮车与乡亲，全镇必有厚报！",
			 "choices": [
				{"id": "zhou_accept_benevolent", "label": "【仁义】百姓生计为重，在下即刻前去醉月酒肆拜会许壮士！", "style": "jade"},
				{"id": "zhou_accept_courage", "label": "【侠勇】区区山匪竟敢劫粮？我去邀那位大汉一并踏平黑风寨！", "style": "crimson"}
			 ]}
		])
	elif GameState.quest_stage == 1:
		dialogue.start_dialogue([
			{"speaker": "镇长周伯", "title": "槐荫里正", "portrait": p_zhou,
			 "text": "那位姓许的壮士就在东北斜对面的「醉月酒肆」里。药铺外的游商陈货郎见多识广，若想智取破敌，也可以先向他打听黑风寨的底细。"}
		])
	elif GameState.quest_stage == 2:
		dialogue.start_dialogue([
			{"speaker": "镇长周伯", "title": "槐荫里正", "portrait": p_zhou,
			 "text": "原来那位壮士正是谯郡闻名的许褚许仲康！出镇前记得先按右下角「队伍·技能」整理好招式装备格，再沿东南石道前往古渡枯林！"}
		])
	elif GameState.quest_stage == 3:
		var route_line := "听说少侠先以密账与药酒巧舌瓦解了敌阵伏兵，少流了许多血，真乃智仁兼备！" if GameState.route_choice == "diplomacy" else "听说少侠与许壮士正面冲阵、力破满编匪巢，豪气干云，令人钦佩！"
		dialogue.start_dialogue([
			{"speaker": "镇长周伯", "title": "槐荫里正", "portrait": p_zhou,
			 "text": "少侠、许壮士，你们平安归来了！看那停在十字广场上的救荒粮车，乡亲们也都毫发无伤地回了家！"},
			{"speaker": "镇长周伯", "title": "槐荫里正", "portrait": p_zhou,
			 "text": route_line + "这是全镇乡亲凑出的谢礼——纹银 220 两与一枚祖传【轻身竹符】，务请收下！"},
			{"speaker": "许褚", "title": "谯郡虎痴", "portrait": p_xu,
			 "text": "哈哈，老丈不必多礼！经此一役，我许褚算看清了——乱世之中单凭匹夫之勇护不住天下苍生。{player_name}兄弟，今后你去哪寻访英杰，我许褚陪你闯上一闯！"}
		])
		if GameState.claim_reward_once("zhou_victory_reward", {"gold": 220, "benevolence": 8, "item": "qingshen_talisman"}):
			AudioManager.play_sfx("fanfare")
		GameState.quest_stage = 4
		GameState.heal_party_full()
		_refresh_world_visuals()
	else:
		dialogue.start_dialogue([
			{"speaker": "镇长周伯", "title": "槐荫里正", "portrait": p_zhou,
			 "text": "托少侠与许壮士的福，槐荫镇炊烟再起，粮仓充盈。若今后往许昌、南阳或江东游历，记得常回槐荫镇歇脚！（谢礼先前已奉上，乡亲们永铭大恩。）"}
		])

func _talk_merchant_chen() -> void:
	var p_chen := "res://assets/art/portraits/merchant_chen.svg"
	if GameState.quest_stage >= 3:
		dialogue.start_dialogue([
			{"speaker": "游商陈货郎", "title": "药铺行商", "portrait": p_chen,
			 "text": "南郊官道总算重开了！许仲康威名震慑四邻，连过往商队都在传诵少侠的义举。临行前可要备些金疮药防身？",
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
	var p_ref := "res://assets/art/portraits/refugee_woman.svg"
	if GameState.quest_stage >= 3:
		dialogue.start_dialogue([
			{"speaker": "流民阿婆", "title": "获救乡民", "portrait": p_ref,
			 "text": "恩公！我家娃儿跟着粮车平平安安回来啦！全镇老小都在古槐树下给少侠和许大侠祈福呢！"}
		])
	elif GameState.claimed_rewards.has("comfort_refugee"):
		dialogue.start_dialogue([
			{"speaker": "流民阿婆", "title": "受困乡民", "portrait": p_ref,
			 "text": "多亏少侠赠的干粮银钱，老婆子心里踏实多了。听说那位许壮士就在醉月酒肆里，求少侠帮帮我们吧……"}
		])
	else:
		dialogue.start_dialogue([
			{"speaker": "流民阿婆", "title": "受困乡民", "portrait": p_ref,
			 "text": "呜呜……我家独子押运粮车被黑风寨扣在古渡口了，老婆子身无分文，真不知如何是好……",
			 "choices": [
				{"id": "refugee_give_silver", "label": "【仁义】赠予 30 两银钱宽慰阿婆，许诺必救回其子", "style": "jade"},
				{"id": "refugee_encourage", "label": "温言安抚几句，转身先查探贼情"}
			 ]}
		])

func _talk_courier() -> void:
	var p_cur := "res://assets/art/portraits/courier_ashun.svg"
	dialogue.start_dialogue([
		{"speaker": "驿卒阿顺", "title": "官道驿使", "portrait": p_cur,
		 "text": "这面木碑标着四方官道：北上百里通「许昌」、西行入「南阳」、渡江南下抵「长沙」与江东「建业」。"},
		{"speaker": "驿卒阿顺", "title": "官道驿使", "portrait": p_cur,
		 "text": "如今各地官道尚待重开（后续章节区域）。少侠先在槐荫镇站稳脚跟、结交许褚壮士，日后天下群英正待你一一寻访！"}
	])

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
		"text": "咦，古槐根下的石龛缝里竟藏着一卷油纸包好的《疾行步要诀》！细细翻阅后，已习得主动技「疾风连刺」与被动技「疾风步」——快去「队伍·技能」界面将它们装配到技能格里试试吧！"
	}])

func _on_dialogue_choice(choice_id: String) -> void:
	match choice_id:
		"zhou_accept_benevolent":
			GameState.quest_stage = 1
			GameState.add_virtues(2, 6, 0)
			_refresh_world_visuals()
		"zhou_accept_courage":
			GameState.quest_stage = 1
			GameState.add_virtues(0, 2, 6)
			_refresh_world_visuals()
		"chen_ask_intel":
			GameState.collected_spots["chen_salt_ledger"] = true
			GameState.add_item("salt_ledger", 1)
			GameState.add_virtues(5, 0, 0)
			_refresh_world_visuals()
			dialogue.start_dialogue([{
				"speaker": "游商陈货郎", "title": "药铺行商", "portrait": "res://assets/art/portraits/merchant_chen.svg",
				"text": "嘘——小声些！铁爪熊那伙匪徒私下勾结劣吏倒卖官盐，这份【盐铁密账】残页是我无意捡到的。若去古渡口与他们谈判对质，亮出此账定能叫外围喽啰军心大乱！"
			}])
		"chen_buy_balm":
			if GameState.gold >= 50:
				GameState.gold -= 50
				GameState.add_item("jinchuang_balm", 1)
				hud.show_toast("购得「金疮药」×1（银两 -50）")
			else:
				hud.show_toast("银两不足（需 50 两）。")
		"refugee_give_silver":
			if GameState.gold >= 30:
				GameState.gold -= 30
				GameState.claim_reward_once("comfort_refugee", {"benevolence": 6})
				_refresh_world_visuals()
			else:
				hud.show_toast("随身银两不足 30 两。")
		"refugee_encourage":
			GameState.claim_reward_once("comfort_refugee", {"benevolence": 2})
			_refresh_world_visuals()
