extends "res://scripts/world/huaiyin_scene.gd"

var _npc_liu: CharacterActor
var _npc_xuchu: CharacterActor
var _room_floor_poly := PackedVector2Array([
	Vector2(640, 312),
	Vector2(835, 418),
	Vector2(616, 566),
	Vector2(455, 472)
])

func _get_default_spawn() -> Vector2:
	return Vector2(565, 490)

func _build_scene() -> void:
	map_bounds = Rect2(445, 305, 405, 295)
	walkable_polygons.append(_room_floor_poly)
	hud.set_scene_title("醉月酒肆 · 室内")

	var bg := Sprite2D.new()
	bg.texture = load("res://assets/art_han25d/scenes/tavern_interior_han25d.webp")
	bg.centered = false
	_use_hd(bg, "tavern_interior_han25d")
	ground_layer.add_child(bg)
	# Cover the painted rice bowl on the upper table and follow its long edge.
	var bowl := add_prop("res://assets/art_han25d/props/xuchu_bowl.webp", Vector2(614, 391), 30, 0.19, ground_layer)
	var sticks := add_prop("res://assets/art_han25d/props/xuchu_sticks.webp", Vector2(625, 397), 31, 0.2, ground_layer)
	bowl.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sticks.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sticks.modulate = Color(0.72, 0.67, 0.62)

	# Isometric collision diamonds matched to the real cutaway tables & NE counter!
	obstacle_polygons.append(make_iso_diamond(Vector2(618, 396), 44.0, 26.0)) # Upper-center table
	obstacle_polygons.append(make_iso_diamond(Vector2(768, 496), 44.0, 26.0)) # Lower-right table
	obstacle_polygons.append(make_iso_diamond(Vector2(666, 558), 44.0, 24.0)) # South table
	obstacle_polygons.append(make_iso_diamond(Vector2(795, 395), 54.0, 26.0)) # NE bar counter

	# Real B2 @han_25d_town Liu Erniang + Real 8-dir Xu Chu proportioned cleanly to cutaway room!
	_npc_liu = add_npc("liu_erniang", "掌柜柳二娘", "res://assets/art_han25d/chars/liu_erniang/idle_SW.webp", Vector2(730, 417), "", "SW", 0.31)
	_npc_xuchu = add_npc("xu_chu", "壮士许褚", "res://assets/art_han25d/chars/xu_chu/idle_SE.webp", Vector2(558, 431), "", "SE", 0.33)

	# South aisle between the bench, tables and street door.
	obstacle_polygons.append(make_iso_diamond(Vector2(498, 467), 36, 39))
	_foreground(bg, 400, PackedVector2Array([Vector2(552, 390), Vector2(646, 348), Vector2(683, 373), Vector2(693, 406), Vector2(634, 448), Vector2(554, 410)]))
	_foreground(bg, 490, PackedVector2Array([Vector2(714, 498), Vector2(785, 444), Vector2(855, 476), Vector2(775, 542)]))
	_foreground(bg, 551, PackedVector2Array([Vector2(604, 566), Vector2(661, 509), Vector2(745, 549), Vector2(672, 599)]))
	_resident("tea_runner", "跑堂 · 喜子", "courier_ashun", Vector2(687, 478), "SE", Color("8d5331"),
		"怎么这桌没人，还摆了碗筷？", "留给赶车的。许壮士拿筷子在桌上摆来摆去，连汤都凉了。", "赶车的那桌一开席，二娘把压箱的好酒也拿出来了。")
	_resident("brewer", "酿酒人 · 顾翁", "elder_zhou", Vector2(586, 365), "SE", Color("515878"),
		"坛口为什么封着两层泥？", "里头是酒，外头这一层是防我那馋嘴的小徒弟。你瞧，指头印还在。")

	_street_exit("exit_to_town", bg)

	_refresh_tavern_visuals()
	AudioManager.play_bgm.call_deferred("tavern_bgm")

func _refresh_tavern_visuals() -> void:
	var was_visible := _npc_xuchu.visible
	if GameState.quest_stage >= 3:
		_npc_liu.set_bubble("免费歇息")
		_npc_xuchu.visible = not GameState.has_hero("xu_chu")
		_npc_xuchu.set_bubble("！候你多时")
	elif GameState.has_hero("xu_chu"):
		_npc_liu.set_bubble("")
		_npc_xuchu.visible = false
	else:
		_npc_liu.set_bubble("？打探消息" if not GameState.collected_spots.has("liu_herbal_wine") else "")
		_npc_xuchu.visible = true
		_npc_xuchu.set_bubble("！义士筹策")
	if is_node_ready() and was_visible != _npc_xuchu.visible:
		_refresh_footprints()

func _on_portal_entered(portal_id: String) -> void:
	if portal_id == "exit_to_town":
		SceneRouter.leave_subscene("huaiyin_town", Vector2(905, 575), "SE")

func _trigger_interact(id: String) -> void:
	AudioManager.play_sfx("click")
	if _talk_neighbor(id):
		return
	match id:
		"liu_erniang":
			_talk_liu()
		"xu_chu":
			_talk_xuchu()

func _talk_liu() -> void:
	var p_liu := "res://assets/art_han25d/portraits/liu_erniang.webp"
	if GameState.quest_stage >= 3:
		GameState.heal_party_full()
		if GameState.world_flags.get("huaiyin_cart") == "pot":
			dialogue.start_dialogue(DataRegistry.huaiyin_lines("pot_liu"))
			return
		dialogue.start_dialogue([{
			"speaker": "掌柜柳二娘", "title": "醉月酒肆东家", "portrait": p_liu,
			"text": "古渡粮车平安回镇，今日小店酒茶一律免单！已替诸位备好热茶汤药，气血与内力全都补满啦！"
		}])
		return

	if GameState.has_hero("xu_chu") and GameState.collected_spots.has("liu_herbal_wine"):
		dialogue.start_dialogue([{"speaker": "掌柜柳二娘", "text": "那坛药酒可别颠碎了。许壮士结了账，说是要跟你去救人。"}])
		return
	if not GameState.collected_spots.has("liu_herbal_wine"):
		dialogue.start_dialogue([
			{"speaker": "掌柜柳二娘", "title": "醉月酒肆东家", "portrait": p_liu,
			 "text": "许壮士临走还惦记着车旁那五个人。你们带上这坛酒吧。" if GameState.has_hero("xu_chu") else "客官也是来找那位抱锤壮士的？他叫许褚，虽生得虎背熊腰、气力惊人，心地却最是仁厚——昨夜一口气背出三名老弱，如今却因怕强攻伤了被押乡亲，正对着酒碗发愁呢。"},
			{"speaker": "掌柜柳二娘", "title": "醉月酒肆东家", "portrait": p_liu,
			 "text": "黑风寨头目铁爪熊最好贪杯，若少侠打算先礼后兵、智取瓦解贼众，我这坛【陈年药酒】带去兴许大有用处！",
			 "choices": [
				{"id": "take_herbal_wine", "label": "【智计】多谢二娘，收下「陈年药酒」以备古渡谈判！", "style": "jade"},
				{"id": "decline_wine", "label": "多谢二娘，先替我留着"}
			 ]}
		])
	else:
		dialogue.start_dialogue([{
			"speaker": "掌柜柳二娘", "title": "醉月酒肆东家", "portrait": p_liu,
			"text": "那坛【陈年药酒】已交给你了，快去左桌与许褚壮士定下破敌之策吧！若体力不济，也可随时回我这儿歇脚。"
		}])

func _talk_xuchu() -> void:
	if GameState.has_hero("xu_chu"):
		return
	if GameState.quest_stage >= 3:
		dialogue.start_dialogue(DataRegistry.huaiyin_lines("late_invite"))
		return
	GameState.quest_stage = maxi(GameState.quest_stage, 1)
	dialogue.start_dialogue(DataRegistry.huaiyin_lines("xuchu_tavern_dual_route"))

func _on_dialogue_choice(choice_id: String) -> void:
	match choice_id:
		"take_herbal_wine":
			if GameState.collected_spots.has("liu_herbal_wine"):
				return
			GameState.collected_spots["liu_herbal_wine"] = true
			GameState.add_item("aged_herbal_wine", 1)
			GameState.add_virtues(4, 0, 0)
			_refresh_tavern_visuals()
		"route_diplomacy", "route_assault", "invite_after_gudu":
			var late := GameState.quest_stage >= 3
			if late != (choice_id == "invite_after_gudu") or GameState.has_hero("xu_chu"):
				return
			if not GameState.recruit_hero("xu_chu"):
				return
			AudioManager.play_sfx("fanfare")
			_refresh_tavern_visuals()
			var reply: Array
			if late:
				reply = DataRegistry.huaiyin_lines("late_join")
			else:
				GameState.route_choice = choice_id.trim_prefix("route_")
				GameState.quest_stage = 2
				var delta := DataRegistry.huaiyin_virtues("xuchu_tavern_dual_route", choice_id)
				GameState.add_virtues(delta.x, delta.y, delta.z)
				reply = DataRegistry.huaiyin_lines("join_" + GameState.route_choice)
				reply.append_array(DataRegistry.huaiyin_lines("join_hint"))
			if not GameState.is_in_battle_squad("xu_chu"):
				reply.append({"speaker": "许褚", "text": "出战的四个位置都满了，我先待命。要我上阵，在「队伍」里换个人歇歇就成。"})
			GameState.save_story_checkpoint()
			dialogue.start_dialogue(reply)
