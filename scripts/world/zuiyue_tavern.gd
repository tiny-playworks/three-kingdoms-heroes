extends ExplorationScene

var _npc_liu: CharacterActor
var _npc_xuchu: CharacterActor

func _get_default_spawn() -> Vector2:
	return Vector2(640, 565)

func _build_scene() -> void:
	map_bounds = Rect2(140, 290, 1000, 340)
	hud.set_scene_title("醉月酒肆 · 室内")

	var bg := Sprite2D.new()
	bg.texture = load("res://assets/art_han25d/scenes/tavern_interior_han25d.webp")
	bg.centered = false
	ground_layer.add_child(bg)

	add_plaque_label("▼ 离开酒肆 · 回槐荫镇", Vector2(640, 628), 18, Color(0.98, 0.90, 0.64), ground_layer)

	# Y-Sorted Interior Furniture (placeholder SVG furniture tinted to match warm Han timber)
	for tp in [Vector2(360, 445), Vector2(650, 425)]:
		var tbl := add_prop("res://assets/art/props/tavern_table.svg", tp, 54, 0.94, ysort_world, Rect2(tp.x - 68, tp.y - 34, 136, 48))
		tbl.modulate = Color(0.88, 0.84, 0.78)
	for jp in [Vector2(215, 365), Vector2(1065, 480)]:
		var jar := add_prop("res://assets/art/props/wine_jars.svg", jp, 48, 0.92, ysort_world, Rect2(jp.x - 38, jp.y - 28, 76, 42))
		jar.modulate = Color(0.88, 0.84, 0.78)

	# NPCs: Liu Erniang (placeholder SVG) + REAL @han_25d_town Xu Chu!
	_npc_liu = add_npc("liu_erniang", "掌柜柳二娘", "res://assets/art/chars/liu_erniang.svg", Vector2(945, 395), "", "SW", 0.46)
	_npc_xuchu = add_npc("xu_chu", "壮士许褚", "res://assets/art/chars/xu_chu.svg", Vector2(450, 390), "", "SE", 0.50)

	# Exit Portal at bottom threshold
	add_portal("exit_to_town", Rect2(540, 608, 200, 44), "槐荫镇")

	_refresh_tavern_visuals()

func _refresh_tavern_visuals() -> void:
	if GameState.quest_stage >= 3:
		_npc_liu.set_bubble("免费歇息")
		_npc_xuchu.visible = false
	elif GameState.has_hero("xu_chu"):
		_npc_liu.set_bubble("")
		_npc_xuchu.visible = false
	else:
		_npc_liu.set_bubble("？打探消息" if not GameState.collected_spots.has("liu_herbal_wine") else "")
		_npc_xuchu.visible = true
		_npc_xuchu.set_bubble("！义士筹策")

func _on_portal_entered(portal_id: String) -> void:
	if portal_id == "exit_to_town":
		AudioManager.play_sfx("click")
		SceneRouter.go_to("huaiyin_town", Vector2(905, 575))

func _trigger_interact(id: String) -> void:
	AudioManager.play_sfx("click")
	match id:
		"liu_erniang":
			_talk_liu()
		"xu_chu":
			_talk_xuchu()

func _talk_liu() -> void:
	var p_liu := "res://assets/art/portraits/liu_erniang.svg"
	if GameState.quest_stage >= 3:
		GameState.heal_party_full()
		dialogue.start_dialogue([{
			"speaker": "掌柜柳二娘", "title": "醉月酒肆东家", "portrait": p_liu,
			"text": "少侠与许壮士大破黑风寨，今日小店酒茶一律免单！已替诸位备好热茶汤药，气血与内力全都补满啦！"
		}])
		return

	if not GameState.collected_spots.has("liu_herbal_wine"):
		dialogue.start_dialogue([
			{"speaker": "掌柜柳二娘", "title": "醉月酒肆东家", "portrait": p_liu,
			 "text": "客官也是来找那位抱锤壮士的？他叫许褚，虽生得虎背熊腰、气力惊人，心地却最是仁厚——昨夜一口气背出三名老弱，如今却因怕强攻伤了被押乡亲，正对着酒碗发愁呢。"},
			{"speaker": "掌柜柳二娘", "title": "醉月酒肆东家", "portrait": p_liu,
			 "text": "黑风寨头目铁爪熊最好贪杯，若少侠打算先礼后兵、智取瓦解贼众，我这坛【陈年药酒】带去兴许大有用处！",
			 "choices": [
				{"id": "take_herbal_wine", "label": "【智计】多谢二娘，收下「陈年药酒」以备古渡谈判！", "style": "jade"},
				{"id": "decline_wine", "label": "多谢美意，我先与许壮士商议再说"}
			 ]}
		])
	else:
		dialogue.start_dialogue([{
			"speaker": "掌柜柳二娘", "title": "醉月酒肆东家", "portrait": p_liu,
			"text": "那坛【陈年药酒】已交给你了，快去左桌与许褚壮士定下破敌之策吧！若体力不济，也可随时回我这儿歇脚。"
		}])

func _talk_xuchu() -> void:
	var p_xu := "res://assets/art_han25d/portraits/xu_chu.webp"
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	if GameState.quest_stage == 0:
		GameState.quest_stage = 1

	var has_intel := GameState.has_item("aged_herbal_wine") or GameState.has_item("salt_ledger")
	var diplo_hint := "（已握有谈判筹码，可大挫贼锋！）" if has_intel else "（凭辩才智计诱敌，也可先向柳二娘或陈货郎备筹码）"

	dialogue.start_dialogue([
		{"speaker": "许褚", "title": "谯郡虎痴", "portrait": p_xu,
		 "text": "嗯？这位小兄弟步履轻稳，眼神清亮，不像寻常过客。我乃谯郡许褚，为护乡亲粮车遭黑风寨暗算，如今粮与人都押在南郊古渡枯林。"},
		{"speaker": "{player_name}", "title": "浑仪游侠", "portrait": p_lin,
		 "text": "久仰仲康兄义勇！在下{player_name}，周伯已托我前来相助。眼下贼众凭渡口林木设伏，依兄之见，该如何破局？"},
		{"speaker": "许褚", "title": "谯郡虎痴", "portrait": p_xu,
		 "text": "我这双熟铜锤砸开寨门不在话下，唯恐强攻乱箭伤了被缚乡亲。小兄弟若愿同行，你我商定一条万全方略——你是主张先设智辩诱敌，还是与我一鼓作气正面破阵？",
		 "choices": [
			{"id": "route_diplomacy", "label": "【智计诱敌 · 谈判破局】先赴古渡智辩动摇匪军、削弱伏兵再战 " + diplo_hint, "style": "jade"},
			{"id": "route_assault", "label": "【侠勇突阵 · 正面强攻】绝不向匪寇低头，与许褚正面杀破满编敌阵！（重奖虎贲铁腕）", "style": "crimson"},
			{"id": "route_wait", "label": "稍待片刻，我先在镇中再探听些消息"}
		 ]}
	])

func _on_dialogue_choice(choice_id: String) -> void:
	var p_xu := "res://assets/art_han25d/portraits/xu_chu.webp"
	match choice_id:
		"take_herbal_wine":
			GameState.collected_spots["liu_herbal_wine"] = true
			GameState.add_item("aged_herbal_wine", 1)
			GameState.add_virtues(4, 0, 0)
			_refresh_tavern_visuals()
		"route_diplomacy":
			GameState.route_choice = "diplomacy"
			GameState.quest_stage = 2
			GameState.add_virtues(12, 8, 0)
			GameState.recruit_hero("xu_chu")
			AudioManager.play_sfx("fanfare")
			_refresh_tavern_visuals()
			dialogue.start_dialogue([
				{"speaker": "许褚", "title": "谯郡虎痴", "portrait": p_xu,
				 "text": "好计策！既顾全乡亲安危，又能不战先折贼势——{player_name}兄弟这份智仁兼修的气量，我许褚服了！今日起我便随你同行！"},
				{"speaker": "旁白", "title": "名将入队指引", "portrait": p_xu,
				 "text": "【许褚】已正式加入队伍！携招牌技「虎痴裂地」（重击并大幅推后敌人时序）与被动「裸衣奋威」。\n你现在可以点击右下角「队伍·技能」学习并调整两人的技能装备格，随后出酒肆沿东南石道前往「古渡枯林」迎战！"}
			])
		"route_assault":
			GameState.route_choice = "assault"
			GameState.quest_stage = 2
			GameState.add_virtues(0, 4, 14)
			GameState.recruit_hero("xu_chu")
			AudioManager.play_sfx("fanfare")
			_refresh_tavern_visuals()
			dialogue.start_dialogue([
				{"speaker": "许褚", "title": "谯郡虎痴", "portrait": p_xu,
				 "text": "哈哈哈！痛快！大丈夫行事就该堂堂正正，岂容毛贼嚣张！我许褚在前面开路护住乡亲，{player_name}兄弟侧翼策应，咱们直捣古渡枯林！"},
				{"speaker": "旁白", "title": "名将入队指引", "portrait": p_xu,
				 "text": "【许褚】已正式加入队伍！携招牌技「虎痴裂地」（重击并大幅推后敌人时序）与被动「裸衣奋威」。\n你现在可以点击右下角「队伍·技能」学习并调整两人的技能装备格，随后出酒肆沿东南石道前往「古渡枯林」迎战！"}
			])
