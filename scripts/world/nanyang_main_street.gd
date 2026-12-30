extends ExplorationScene

const Origins := preload("res://scripts/world/hero_origins.gd")

const BorrowedBowl := preload("res://scripts/world/borrowed_bowl.gd")
const NanyangScroll := preload("res://scripts/world/nanyang_scroll.gd")

# Second Faction Direction (蜀汉线首城): Nanyang / Wan City (荆州 · 南阳宛城)
# Historically positioned SW of Songshan/Xuchang/Runan along Guan Yu's southward flight from Hedong Xieliang (解良亡命).
# Open-world accessible with ZERO prerequisite lock!
# Stage 1 of Guan Yu's historical predicament (distinct from Guo Jia's 3-way clerk confrontation):
#   - Inspect Hedong Bounty Poster (河东解良海捕文书)
#   - Hear Xieliang Victim Elder's testimony & obtain blood-stained petition (解良苦主冤状)
#   - Proceed west through Wan West Gate into nanyang_west_post to meet fugitive Guan Yu!

var _npc_xieliang_elder: CharacterActor
var _npc_bailiff: CharacterActor
var _npc_tea_host: CharacterActor
var _bounty_label: Label

const WEST_GATE_RETURN := Vector2(323, 490)

func _spawn_player() -> void:
	# Old street saves and return stacks from the post put the feet inside the tea house.
	var old := SceneRouter.pending_spawn
	if old.distance_to(Vector2(360, 415)) < 64 and _is_blocked(old):
		SceneRouter.pending_spawn = WEST_GATE_RETURN
	super._spawn_player()
	GameState.player_pos = player.position

func _get_default_spawn() -> Vector2:
	return Vector2(930, 825)

func _build_scene() -> void:
	map_bounds = Rect2(140, 220, 1640, 860)
	hud.set_scene_title("荆州 · 南阳宛城街市")

	# Clean dry urban stone-plaza ground with subtle southern Jingzhou verdant tint
	var bg := Sprite2D.new()
	bg.texture = load("res://assets/art_han25d/scenes/xuchang_urban_ground.webp")
	bg.centered = false
	bg.modulate = Color(0.92, 0.96, 0.90)
	ground_layer.add_child(bg)

	# --- 4 Real @han_25d_town Modular Buildings in Nanyang Market Layout ---
	add_iso_building("nanyang_tea", Vector2(565, 485), 0.78, make_iso_diamond(Vector2(595, 405), 118.0, 140.0), Vector2(0, 16))
	add_plaque_label("宛城南街茶肆", Vector2(580, 322), 15, Color(0.99, 0.90, 0.58))

	add_iso_building("nanyang_residence", Vector2(1245, 435), 0.76, make_iso_diamond(Vector2(1265, 360), 115.0, 136.0), Vector2(0, 14))
	add_iso_building("nanyang_apothecary", Vector2(465, 735), 0.74, make_iso_diamond(Vector2(475, 662), 112.0, 132.0), Vector2(0, 14))
	add_iso_building("nanyang_weapons", Vector2(1375, 730), 0.75, make_iso_diamond(Vector2(1392, 650), 120.0, 118.0), Vector2(0, 14))

	# --- Real B3/B1 Modular Props ---
	add_iso_prop("ancient_locust_tree", Vector2(1085, 505), 0.70, make_iso_diamond(Vector2(1085, 486), 38.0, 28.0))
	add_iso_prop("ancient_locust_tree_upper", Vector2(1085, 505), 0.70, PackedVector2Array(), fg_layer)
	add_iso_prop("village_well", Vector2(1045, 650), 0.62, make_iso_diamond(Vector2(1045, 634), 40.0, 30.0))

	# Hedong Bounty Notice Signpost (Round 24: moved clear of apothecary eaves & zero overlap with Xieliang elder!)
	add_iso_prop("courier_signpost", Vector2(785, 675), 0.74, make_iso_diamond(Vector2(785, 665), 22.0, 18.0))
	_bounty_label = add_plaque_label("！河东解良海捕文书", Vector2(770, 550), 14, Color(1.0, 0.76, 0.44))
	add_spot_interactable("bounty_poster", Vector2(785, 675), 88.0)

	# Clear Exit Plaques (Round 24: west gate plaque cleanly positioned below HUD top bar & clearly visible!)
	add_plaque_label("↖ 出宛西门 · 往宛西古驿 / 博望坡道", Vector2(345, 405), 15, Color(0.99, 0.92, 0.62), ground_layer)
	add_plaque_label("▼ 出南阳南门 · 返回中原大地图", Vector2(930, 935), 18, Color(1.0, 0.94, 0.70), ground_layer)

	# --- NPCs (Round 24: Tea Host standing clearly outside Tea House porch; Elder cleanly spaced beside Bounty Signpost!) ---
	_npc_xieliang_elder = add_npc("xieliang_elder", "解良苦主阿伯", "res://assets/art_han25d/chars/elder_zhou/idle_SE.webp", Vector2(900, 665), "", "SW", 0.47)
	_npc_bailiff = add_npc("nanyang_bailiff", "南阳捕头赵虎", "res://assets/art_han25d/chars/tiezhua_xiong/idle_SW.webp", Vector2(955, 505), "", "SW", 0.46)
	_npc_tea_host = add_npc("nanyang_tea_host", "茶肆阿娘", "res://assets/art_han25d/chars/liu_erniang/idle_SE.webp", Vector2(775, 495), "", "SE", 0.47)

	# --- Multi-Scene City Portals (Return Stack!) ---
	add_portal("enter_west_post", Rect2(150, 345, 185, 95), "宛西古驿")
	add_portal("exit_south_gate", Rect2(835, 895, 190, 80), "中原大地图")

	_refresh_nanyang_visuals()

func _refresh_nanyang_visuals() -> void:
	var resolved := bool(GameState.world_flags.get("nanyang_guanyu_resolved", false))
	if _bounty_label:
		_bounty_label.text = "✓ 海捕文书已揭除" if resolved else "！河东解良海捕文书"
	if _npc_bailiff:
		_npc_bailiff.visible = not resolved
		if _npc_bailiff.visible:
			_npc_bailiff.set_bubble("搜捕西驿")
	if _npc_xieliang_elder:
		if resolved:
			_npc_xieliang_elder.set_bubble("终得公道")
		elif GameState.has_item("xieliang_petition"):
			_npc_xieliang_elder.set_bubble("冤状已托付")
		else:
			_npc_xieliang_elder.set_bubble("！解良实情")
	if _npc_tea_host:
		_npc_tea_host.set_bubble("免费热茶" if resolved else "西驿风声")

func _on_portal_entered(portal_id: String) -> void:
	AudioManager.play_sfx("click")
	if portal_id == "enter_west_post":
		SceneRouter.enter_subscene("nanyang_west_post", Vector2(965, 625), "nanyang_main_street", WEST_GATE_RETURN, "SE", "nanyang_west_gate")
	elif portal_id == "exit_south_gate":
		SceneRouter.leave_subscene("overworld_map", WorldRegistry.gate_return("nanyang_main_street"), "S")

func _trigger_interact(id: String) -> void:
	AudioManager.play_sfx("click")
	match id:
		"bounty_poster":
			_inspect_bounty_poster()
		"xieliang_elder":
			if not Origins.recall(dialogue,"guanyu",_refresh_nanyang_visuals):
				_talk_xieliang_elder()
		"nanyang_bailiff":
			_talk_bailiff()
		"nanyang_tea_host":
			_talk_tea_host()

func _inspect_bounty_poster() -> void:
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	GameState.world_flags["nanyang_saw_bounty"] = true
	if bool(GameState.world_flags.get("nanyang_guanyu_resolved", false)):
		dialogue.start_dialogue([{
			"speaker": "{player_name}", "title": "宛城木碑", "portrait": p_lin,
			"text": "先前那纸河东海捕文书已被揭去，南阳街市重归安宁。"
		}])
		return
	dialogue.start_dialogue([{
		"speaker": "{player_name}", "title": "河东解良海捕文书", "portrait": p_lin,
		"text": "木碑上钉着河东郡急发的海捕文书：『通缉解良亡命徒关某，身长九尺、面如重枣、持重刀，于本郡斩杀乡豪潜逃南下；传闻现匿于南阳西郊古驿，拿获者赏银五百两。』——一旁的白发老丈正红着眼眶盯着告示。"
	}])

func _talk_xieliang_elder() -> void:
	var p_el := "res://assets/art_han25d/portraits/elder_zhou.webp"
	if bool(GameState.world_flags.get("nanyang_guanyu_resolved", false)):
		var m_str := "以十余户苦主血书服众退兵、连本地差役也未枉死" if String(GameState.world_flags.get("nanyang_guanyu_method", "")) == "petition" else "与关壮士并肩杀退河东恶差、打得那些爪牙屁滚尿流"
		var lines: Array = [{
			"speaker": "解良苦主阿伯", "title": "河东流民", "portrait": p_el,
			"text": "多亏{player_name}少侠当日%s！关壮士既已平安脱困，老汉也总算能在南阳茶肆安稳过日子啦！" % m_str
		}]
		if GameState.has_hero("guojia"):
			lines.append({
				"speaker": "解良苦主阿伯", "title": "河东流民", "portrait": p_el,
				"text": "少侠身旁这位摇扇先生看着像许昌来的大才子！老汉不懂庙堂大事，只盼中原和荆州别再让贪官鱼肉百姓就好。"
			})
		var el_echo := NanyangScroll.elder_echo()
		if el_echo != "":
			lines.append({"speaker": "解良苦主阿伯", "title": "河东流民", "portrait": p_el, "text": el_echo})
		dialogue.start_dialogue(lines)
		return
	if GameState.has_item("xieliang_petition"):
		var p_lines: Array = [{
			"speaker": "解良苦主阿伯", "title": "河东流民", "portrait": p_el,
			"text": "那份【解良苦主冤状】已经交到少侠手里了。关云长壮士为人极重义气，绝不肯牵连无辜，听说此刻正在城西的「宛西古驿」独自候着追兵——求少侠快去帮他一把！"
		}]
		var el_echo2 := NanyangScroll.elder_echo()
		if el_echo2 != "":
			p_lines.append({"speaker": "解良苦主阿伯", "title": "河东流民", "portrait": p_el, "text": el_echo2})
		dialogue.start_dialogue(p_lines)
		return

	dialogue.start_dialogue([
		{"speaker": "解良苦主阿伯", "title": "河东流民", "portrait": p_el,
		 "text": "呸！什么『杀害乡绅』，全都是河东那帮贪官颠倒黑白！被斩的吕恶霸强占孤寡田产、逼死三条人命，满县没人敢管，只有关云长壮士路见不平拔刀除害！"},
		{"speaker": "解良苦主阿伯", "title": "河东流民", "portrait": p_el,
		 "text": "老汉一路南逃，怀里藏着解良十几户苦主按了手印的【解良苦主冤状】。少侠若去城西「宛西古驿」见关壮士，务必带上这份冤状——或许能叫南阳本地差役看清是非、免于自相残杀！",
		 "choices": [
			{"id": "take_xieliang_petition", "label": "【仁义】郑重收下「解良苦主冤状」，即刻前往宛西古驿寻访关云长！", "style": "jade"},
			{"id": "leave", "label": "我先再打听一下追兵虚实"}
		 ]}
	])

func _talk_bailiff() -> void:
	var p_b := "res://assets/art_han25d/portraits/tiezhua_xiong.webp"
	dialogue.start_dialogue([{
		"speaker": "南阳捕头赵虎", "title": "宛城巡捕", "portrait": p_b,
		"text": "河东郡派来的追捕校尉已经带人合围城西「宛西古驿」了！我虽是奉公协查，但听说那关姓大汉斩的是个欺男霸女的恶霸……哎，上峰有令，闲人莫去西驿凑热闹！"
	}])

func _talk_tea_host() -> void:
	var p_th := "res://assets/art_han25d/portraits/liu_erniang.webp"
	var t_choices: Array = [
		{"id": "open_trade_nanyang", "label": "【宛城茶市】买卖特产（南阳毛尖新茶 / 高价收许昌兵书）", "style": "crimson"}
	]
	if not GameState.claimed_rewards.has("collect_book_liutao"):
		var lm_tag := "（赠予吕蒙）" if bool(GameState.world_flags.get("chaisang_lumeng_rescued", false)) else ""
		t_choices.append({"id": "ask_liutao_scroll", "label": "【寻访兵书】打听茶肆老卒寄存的《六韬奇正抄本》" + lm_tag, "style": "jade"})
	if BorrowedBowl.can_ask():
		t_choices.append({"id": "bowl_ask", "label": "打听槐荫井边那只豁口碗，您可听过「借一碗」？"})
	t_choices.append({"id": "leave", "label": "多谢阿娘，改日再叙"})
	var bowang_hint := ""
	if not bool(GameState.world_flags.get("nanyang_zhaoyun_resolved", false)):
		bowang_hint = " 另外听往来挑夫说，城西古驿再往博望坡道口那边，有位白袍银枪的常山青年正孤身挡着游骑护难民与密使，少侠顺路不妨也去搭把手！"
	elif GameState.has_hero("zhaoyun"):
		bowang_hint = " 博望坡道平安的消息已经传回城里啦，街坊们都夸少侠与赵子龙壮士仁勇兼备！"
	var t_echo := NanyangScroll.tea_echo()
	if bool(GameState.world_flags.get("nanyang_guanyu_resolved", false)):
		GameState.heal_party_full()
		var extra := ""
		if GameState.has_hero("xu_chu") and GameState.has_hero("guanyu"):
			extra = "哎哟，许大侠和关壮士两位魁梧英雄一块坐进茶肆，可把咱小店照得亮堂堂的！"
		elif GameState.has_hero("guojia"):
			extra = "听许昌来的客商说郭先生破了大案，快坐下尝尝咱南阳新焙的毛尖！"
		dialogue.start_dialogue([{
			"speaker": "茶肆阿娘", "title": "宛城南街茶肆", "portrait": p_th,
			"text": "河东那伙嚣张追兵总算撤出南阳了！少侠辛苦，快喝碗南阳毛尖歇息歇息（全队气血与内力已回满）。" + extra + bowang_hint + t_echo,
			"choices": t_choices
		}])
	else:
		dialogue.start_dialogue([{
			"speaker": "茶肆阿娘", "title": "宛城南街茶肆", "portrait": p_th,
			"text": "昨日有位红脸长须的魁梧大汉在西驿喝了两碗粗茶，特意多留了半串铜钱让驿卒别被官差牵连，真是个顶天立地的汉子……" + bowang_hint + t_echo + "客官若顺道行商，咱南阳毛尖新茶正鲜着呢！",
			"choices": t_choices
		}])

func _on_dialogue_choice(choice_id: String) -> void:
	if choice_id == "bowl_ask":
		BorrowedBowl.choose(self, choice_id)
		return
	var p_th := "res://assets/art_han25d/portraits/liu_erniang.webp"
	if choice_id == "open_trade_nanyang":
		dialogue.start_dialogue([{
			"speaker": "茶肆阿娘", "title": "宛城茶市货栈", "portrait": p_th,
			"text": "咱南阳新焙【南阳毛尖新茶】（52两/份）北运许昌能卖 90 两以上！最近宛城武官四处托人寻【许昌精刻兵书】，少侠若带来，茶市愿出 110 两以上收下！（当前银两：%d 两）" % GameState.gold,
			"choices": TradeSystem.build_trade_choices(GameState, "nanyang")
		}])
		return
	var tres := TradeSystem.handle_trade_choice(GameState, choice_id)
	if bool(tres.get("handled", false)):
		var tk := String(tres.get("kind", ""))
		if tk == "rumor":
			dialogue.start_dialogue([{"speaker": "茶肆阿娘", "title": "南阳商旅风闻", "portrait": p_th, "text": String(tres["text"])}])
		elif tk == "toast":
			hud.show_toast(String(tres.get("toast", "")))
		return
	if choice_id == "ask_liutao_scroll":
		if GameState.claim_reward_once("collect_book_liutao", {"item": "book_liutao_notes", "wisdom": 2, "benevolence": 2}):
			AudioManager.play_sfx("fanfare")
			var knows_lm := bool(GameState.world_flags.get("chaisang_lumeng_rescued", false))
			hud.show_toast("获赠【六韬奇正抄本】（智 +2 · 仁 +2）！" + ("可带回柴桑赠予吕蒙。" if knows_lm else ""))
			var tail := "听说柴桑有位吕少将正发奋苦读，少侠快替咱捎去吧！" if knows_lm else "少侠走南闯北，先替咱收着，日后遇着这样的有心人便转赠于他！"
			dialogue.start_dialogue([{
				"speaker": "茶肆阿娘", "title": "宛城南街茶肆 · 老卒遗卷", "portrait": p_th,
				"text": "哎呀，少侠问得真巧！前月有位告老边军校尉将这捆批注过的【六韬奇正抄本】托付给我，说「若遇肯折节读书护民的年轻武将便转赠」。" + tail
			}])
		return
	if choice_id == "take_xieliang_petition":
		if GameState.claim_reward_once("collect_xieliang_petition", {"item": "xieliang_petition", "benevolence": 4}):
			AudioManager.play_sfx("fanfare")
			_refresh_nanyang_visuals()
			hud.show_toast("获得【解良苦主冤状】（仁 +4），可前往西北「宛西古驿」寻访关羽！")
