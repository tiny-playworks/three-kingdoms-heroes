extends "res://scripts/world/huaiyin_scene.gd"

const KNOCK := "huaiyin_tavern_knock"
const Ledger := preload("res://scripts/systems/behavior_ledger.gd")
const OccupationArt := preload("res://scripts/world/huaiyin_occupation_art.gd")
var _beats: Array[String] = []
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
	add_spot_interactable("wagon_table", Vector2(618, 396), 32.0)
	var table: Dictionary = interactables.back()
	table.hint = "桌上那双筷子"
	table.aim = Vector2(625, 390)
	table.approach = Vector2(626, 437)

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
	# Serving practice at the existing workstation: keep the tray in hand,
	# do not imply a meal has been delivered or change the night-soup quest.
	var runner := _worker("tea_runner", "跑堂 · 喜子", "courier_ashun", Vector2(687, 478), "SE", Color("8d5331"))
	OccupationArt.apply_work(runner.node)
	_resident("brewer", "酿酒人 · 顾翁", "elder_zhou", Vector2(586, 365), "SE", Color("515878"),
		"坛口为什么封着两层泥？", "里头是酒，外头这一层是防我那馋嘴的小徒弟。你瞧，指头印还在。",
		"五个人回来那晚，掌柜开了两坛陈酿。这会儿新曲刚压上，又得等上两个月。")

	_street_exit("exit_to_town", bg)

	_refresh_tavern_visuals()

func _scene_music() -> String:
	return "tavern_bgm"

func _scene_soundscape() -> String:
	return "tavern"

func _refresh_tavern_visuals() -> void:
	var was_visible := _npc_xuchu.visible
	if GameState.quest_stage >= 3:
		_npc_liu.set_bubble("客房歇息")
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
	if id == "wagon_table":
		_beats.clear()
		_knock_table()
		return
	if id == "tea_runner":
		var line := "许壮士一手摁住碗，拿筷子比着古渡的两条路，连汤凉了也不知。"
		if GameState.quest_stage >= 3:
			GameState.world_flags["night_soup_heard"] = true
			line = "听！前桌敲两短一长，后厨就知道还有人没吃上。借那双筷子试试？"
			if GameState.world_flags.get(KNOCK, false):
				line = "你帮我报了最后一碗。连赶夜车的都没落下，这才好收桌。"
		elif GameState.has_hero("xu_chu"):
			line = "许壮士把筷子摆成个八字就走了。谁要动这张桌，他说等五个人都回来再动。"
		dialogue.start_dialogue([DialogueBox.player_line("怎么还留着这张桌？"), {"speaker": "跑堂 · 喜子", "text": line}])
		return
	if id == "brewer":
		var b_extra := ""
		if Ledger.npc_knows("brewer", "huaiyin.ford_resolution.peace"):
			b_extra = "听说二娘那坛陈年药酒在渡口换回了五条人命，空坛里还捎回一把干菊花。好酒碰上正经事，比留在缸里体面。"
		_talk_neighbor("brewer", b_extra)
		return
	if _talk_neighbor(id):
		return
	match id:
		"liu_erniang":
			_talk_liu()
		"xu_chu":
			_talk_xuchu()

func _knock_table() -> void:
	if GameState.quest_stage < 3:
		if not GameState.has_hero("xu_chu"):
			var model := {"speaker":"前桌","text":"一根长筷搭在碗沿，稍一抬，另一端的短筷就往下落，筷尖正对着一只酒盏。","choices":[
				{"id":"model_pull","label":"先抽长筷，腾出车底"},
				{"id":"model_hold","label":"按稳短筷，再把长筷推开"},
				{"id":"model_leave","label":"不动，先想想"}]}
			dialogue.start_dialogue([model])
			return
		var clue := "碗旁一双筷子斜指渡口。许褚已经带着主意上路了。"
		dialogue.start_dialogue([DialogueBox.player_line(clue)])
		return
	if GameState.world_flags.get(KNOCK, false):
		dialogue.start_dialogue([DialogueBox.player_line("碗底留了半圈锅巴。筷子已洗净，搁在碗上，筷头朝里。")])
		return
	GameState.world_flags["night_soup_heard"] = true
	var line := DialogueBox.player_line("隔壁还有个等汤的夜车夫。后厨太吵，试试赶车人敲车帮的暗号。")
	if not _beats.is_empty():
		line.text = "筷子敲在碗沿上。　" + "　".join(_beats)
	line.choices = [
		{"id": "tap_short", "label": "轻点一下 · 短"},
		{"id": "tap_long", "label": "拖过碗沿 · 长"},
		{"id": "tap_leave", "label": "放下筷子，先问问喜子"}
	]
	dialogue.start_dialogue([line])

func _tap(short_beat: bool) -> void:
	if GameState.quest_stage < 3 or GameState.world_flags.get(KNOCK, false):
		return
	_beats.append("笃" if short_beat else "咚——")
	AudioManager.play_sfx("bowl_tap" if short_beat else "bowl_ring")
	if _beats.size() < 3:
		_knock_table()
		return
	var pattern := "　".join(_beats)
	var matched := _beats == ["笃", "笃", "咚——"]
	_beats.clear()
	if matched:
		GameState.world_flags[KNOCK] = true
		GameState.save_story_checkpoint()
	var answer := "后厨传来一声「添一碗！」喜子端着热汤，从人缝里挤了过去。" if matched else "后厨只当是客人搁筷。喜子伸出两根指头，又在空中慢慢划了一道。"
	dialogue.start_dialogue([DialogueBox.player_line(pattern + "。　" + answer)])

func _room_fee() -> int:
	if GameState.world_flags.get("bowl_route", "") == "pot":
		return 0
	var base := 10 if (GameState.world_flags.get("ford_peace", false) or Ledger.npc_knows("liu_erniang", "huaiyin.ford_resolution.peace")) else 20
	if GameState.gold < base:
		return 0
	return base

func _talk_liu() -> void:
	var fee := _room_fee()
	var peace_discount: bool = bool(GameState.world_flags.get("ford_peace", false)) or Ledger.npc_knows("liu_erniang", "huaiyin.ford_resolution.peace")
	var offer := "后院还空着几间房。住一晚，全队气血和内力都能养足。"
	if fee == 0:
		offer += "你帮井边支起了粥锅，往后住店免钱。" if GameState.world_flags.get("bowl_route", "") == "pot" else "手头紧？柴房有铺盖，我不收钱。"
	elif peace_discount:
		offer += "古渡那回没见血便救回五人，我的药酒也算没白送，房钱只收你十两。"
	var choices := [
		{"id":"liu_talk","label":"问问镇里的事和药酒"},
		{"id":"liu_rest","label":"留宿一晚 · 全队 %d 两（身上 %d 两）" % [fee, GameState.gold]},
		{"id":"liu_room","label":"去楼上看看客房"},
		{"id":"liu_leave","label":"告辞"}
	]
	if GameState.quest_stage < 3 and GameState.world_flags.has("ford_terms") and not GameState.has_item("aged_herbal_wine") and not GameState.collected_spots.has("liu_herbal_wine"):
		choices.push_front({"id":"take_herbal_wine","label":"【古渡议和】讨那坛陈年药酒（拿去换五人脱险）","style":"jade"})
	dialogue.start_dialogue([{"speaker":"掌柜柳二娘", "text":offer, "choices":choices}])

func _rest() -> void:
	var injured := false
	for cid in GameState.party_order:
		var m: Dictionary = GameState.party[cid]
		var stats := GameState.get_effective_stats(cid)
		if m.hp < stats.max_hp or m.mp < stats.max_mp:
			injured = true
	if not injured:
		hud.show_toast("全队气血内力已满，无需住店，未收银两。")
		return
	var fee := _room_fee()
	GameState.gold -= fee
	GameState.heal_party_full()
	GameState.save_story_checkpoint()
	dialogue.start_dialogue([{"speaker":"掌柜柳二娘", "text":"楼梯在柜后。灶上还有热水，伤口洗干净些。"},
		{"speaker":"次日清晨", "text":"全队气血、内力恢复。房钱 %d 两，余 %d 两。" % [fee, GameState.gold]}])
	var night := ColorRect.new()
	night.set_anchors_preset(Control.PRESET_FULL_RECT)
	night.mouse_filter = Control.MOUSE_FILTER_IGNORE
	night.color = Color(0.02, 0.03, 0.06, 0)
	hud.add_child(night)
	var fade := create_tween()
	fade.tween_property(night, "color:a", 0.95, 0.45)
	fade.tween_interval(0.35)
	fade.tween_property(night, "color:a", 0.0, 0.6)
	fade.tween_callback(night.queue_free)

func _liu_news() -> void:
	var p_liu := "res://assets/art_han25d/portraits/liu_erniang.webp"
	if GameState.quest_stage >= 3:
		var lines := DataRegistry.huaiyin_lines("pot_liu") if GameState.world_flags.get("huaiyin_cart") == "pot" else [{"speaker": "掌柜柳二娘", "portrait": p_liu, "text": "如今谁推门进来，我都先数人头。今儿五口大碗，一口也没白摆。"}]
		var news := "抱锤那位还在等你呢。他把跟你一道上路的话，在我这儿练了三遍。"
		if GameState.has_hero("xu_chu"):
			news = "许壮士回来把那条险路又摆了一遍。这回酒碗从头到尾没倒。" if GameState.world_flags.get("gudu_xu_fought", false) else "许壮士托我留句话。日后要赶远路，他愿替你们扛最重的包袱。"
		if GameState.world_flags.get("ford_peace",false):
			news = "那弓手用空坛给我捎了一把干菊花。连个落款都没敢留。"
			if not GameState.has_hero("xu_chu"):
				news += " 抱锤那位还在等你。"
			if GameState.claim_reward_once("liu_peace_chrysanthemum", {"item": "huiqi_pill", "item_count": 1}):
				AudioManager.play_sfx("loot")
				GameState.save_story_checkpoint()
				news += " 我拿这把干菊配了一颗回气丸，收着赶路用；往后住店也只收你十两。"
				hud.show_toast("柳二娘以空坛干菊赠【回气丸】×1，醉月住店减至 10 两。")
		lines.append({"speaker": "掌柜柳二娘", "text": news})
		dialogue.start_dialogue(lines)
		return

	if GameState.has_hero("xu_chu") and GameState.collected_spots.has("liu_herbal_wine"):
		dialogue.start_dialogue([{"speaker": "掌柜柳二娘", "text": "那坛药酒可别颠碎了。许壮士结了账，说是要跟你去救人。"}])
		return
	if not GameState.collected_spots.has("liu_herbal_wine"):
		dialogue.start_dialogue([
			{"speaker": "掌柜柳二娘", "title": "醉月酒肆东家", "portrait": p_liu,
			 "text": "许壮士临走还惦记着车旁那五个人。你们带上这坛酒吧。" if GameState.has_hero("xu_chu") else "客官也是来找那位抱锤壮士的？他叫许褚，虽生得虎背熊腰、气力惊人，心地却最是仁厚——昨夜一口气背出三名老弱，如今却因怕强攻伤了被押乡亲，正对着酒碗发愁呢。"},
			{"speaker": "掌柜柳二娘", "title": "醉月酒肆东家", "portrait": p_liu,
			 "text": "铁爪熊爱喝这口。树上那弓手手掌也伤了，一直托人讨药酒。我这坛陈年药酒，你看着给。",
			 "choices": [
				{"id": "take_herbal_wine", "label": "【智计】多谢二娘，收下「陈年药酒」以备古渡谈判！", "style": "jade"},
				{"id": "decline_wine", "label": "多谢二娘，先替我留着"}
			 ]}
		])
	else:
		dialogue.start_dialogue([{
			"speaker": "掌柜柳二娘", "title": "醉月酒肆东家", "portrait": p_liu,
			"text": "那坛【陈年药酒】已交给你了，快去左桌与许褚壮士定下破敌之策吧！若要住店，再来找我。"
		}])

func _talk_xuchu() -> void:
	if GameState.has_hero("xu_chu"):
		return
	if GameState.quest_stage >= 3:
		dialogue.start_dialogue(DataRegistry.huaiyin_lines("late_invite"))
		return
	var lines := DataRegistry.huaiyin_lines("xuchu_tavern_dual_route")
	if not GameState.world_flags.has("xu_model"):
		lines.back().choices[0] = {"id":"model_try","label":"我去前桌试试这双筷子，再定智计"}
	else:
		lines = [{"speaker":"许褚","text":"短的按住，长的推开……酒盏一声没响。成！到渡口，我这双手听你的。","choices":lines.back().choices}]
	dialogue.start_dialogue(lines)

func _on_dialogue_choice(choice_id: String) -> void:
	match choice_id:
		"model_try","model_pull","model_hold":
			if GameState.quest_stage >= 3 or GameState.has_hero("xu_chu"):
				return
			if choice_id == "model_try":
				GameState.world_flags.xu_table = true
				dialogue.start_dialogue([{"speaker":"许褚","text":"就我身后，倒扣着碗那张桌。替我试试，别叫那酒盏响。"}])
			elif choice_id == "model_pull":
				AudioManager.play_sfx("bowl_ring")
				GameState.world_flags.xu_table = true
				dialogue.start_dialogue([DialogueBox.player_line("当啷！碗翻了。长筷一离开，短筷便敲在盏上。把它们摆回去，再试一次。")])
			else:
				GameState.world_flags.xu_model = true
				dialogue.start_dialogue([DialogueBox.player_line("短筷稳稳压在指下，碗挪开了，酒盏一声没响。抱锤的汉子把身旁的凳子往外挪了挪。")])
			GameState.save_story_checkpoint()
		"liu_talk":
			_liu_news()
		"liu_rest":
			_rest()
		"liu_room":
			AudioManager.play_sfx("door_open")
			SceneRouter.enter_subscene("zuiyue_guestroom", Vector2(578, 523), "zuiyue_tavern", Vector2(687, 452), "SW", "guestroom_stairs")
		"tap_short", "tap_long":
			_tap(choice_id == "tap_short")
		"tap_leave":
			_beats.clear()
		"take_herbal_wine":
			if GameState.collected_spots.has("liu_herbal_wine"):
				return
			GameState.collected_spots["liu_herbal_wine"] = true
			GameState.add_item("aged_herbal_wine", 1)
			_refresh_tavern_visuals()
			GameState.save_story_checkpoint()
			hud.show_toast("陈年药酒已入行囊，可与许褚商量智取。")
		"route_diplomacy", "route_assault", "invite_after_gudu":
			if choice_id == "route_diplomacy" and not GameState.world_flags.has("xu_model"):
				return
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
