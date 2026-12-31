extends ExplorationScene

# Nanyang Sub-Scene #2: Wan West Post Station (南阳 · 宛西古驿)
# Distinct 2-path historical dilemma for Fugitive Guan Yu (关羽 · 解良亡命):
#   Path A — 【义护破围】: Fight shoulder-to-shoulder with Guest Ally Guan Yu in a brand-new tactical battle
#            ("nanyang_pursuit") against 3 Hedong pursuers on the un-gridded dusk post-road!
#   Path B — 【冤状昭雪】: Present the Xieliang victim's petition (xieliang_petition) + Virtue guarantee
#            (仁 >= 14 or 智 >= 16) to confront the pursuing squad peacefully without slaying local bailiffs!
# Post-resolution: Guan Yu joins as Shu's first vanguard hero (without triggering Zhuge Liang senior stage!),
# and West Post Innkeeper opens free rest + Shu-themed supply shop (selling 【春秋竹简】)!

const Origins := preload("res://scripts/world/hero_origins.gd")
const NanyangScroll := preload("res://scripts/world/nanyang_scroll.gd")
const SCROLL_DESK := Vector2(1255, 566)

var _npc_guanyu: CharacterActor
var _npc_pursuer: CharacterActor
var _npc_innkeeper: CharacterActor
var _npc_zhaoyun: CharacterActor
var _npc_bowang_refugee: CharacterActor
var _bowang_sign_lbl: Label
var _stele_label: Label
var _scroll_hint: Label

func _get_default_spawn() -> Vector2:
	return Vector2(965, 625)

func _build_scene() -> void:
	map_bounds = Rect2(260, 290, 1080, 500)
	hud.set_scene_title("南阳 · 宛西古驿")

	# Clean un-gridded dusk post-road ground (ZERO double grid!)
	var bg := Sprite2D.new()
	bg.texture = load("res://assets/art_han25d/scenes/granary_battle_ground.webp")
	bg.centered = false
	bg.scale = Vector2(1.25, 1.38)
	ground_layer.add_child(bg)

	# R28 Formal Nanyang West Courier Station (gray-tile post house + attached left thatch hitching shed)
	add_iso_building(
		"nanyang_west_post_station",
		Vector2(1075, 445),
		0.76,
		make_iso_diamond(Vector2(1065, 365), 162.0, 122.0)
	)
	add_plaque_label("宛西古驿", Vector2(1110, 205), 16, Color(0.99, 0.90, 0.58))

	# Modular B3/B1 Post Station Props (aligned cleanly around the new station & hitching shed)
	add_iso_prop("ancient_locust_tree", Vector2(465, 455), 0.74, make_iso_diamond(Vector2(465, 435), 42.0, 30.0))
	add_iso_prop("ancient_locust_tree_upper", Vector2(465, 455), 0.74, PackedVector2Array(), fg_layer)
	add_iso_prop("stone_lantern", Vector2(560, 395), 0.60, make_iso_diamond(Vector2(560, 387), 24.0, 24.0))
	add_iso_prop("scroll_table", Vector2(1245, 550), 0.64, make_iso_diamond(Vector2(1245, 536), 52.0, 42.0))
	add_spot_interactable("post_scroll_desk", SCROLL_DESK, 50.0)
	_scroll_hint = add_plaque_label("", SCROLL_DESK + Vector2(0, 34), 14)
	_scroll_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_iso_prop("stone_railing", Vector2(675, 385), 0.62, make_iso_diamond(Vector2(640, 365), 62.0, 24.0))
	_stele_label = add_plaque_label("✦ 汉代天璇残碑（试锋/通铭）", Vector2(675, 290), 14, Color(1.0, 0.88, 0.44))
	add_spot_interactable("nanyang_star_stele", Vector2(675, 415), 95.0)
	add_iso_prop("grain_cart", Vector2(495, 665), 0.64, make_iso_diamond(Vector2(495, 646), 62.0, 38.0))
	# Bowang Slope Road Signpost (Independent Shu #2 Zhao Yun Refuge/Dispatch Dilemma!)
	add_iso_prop("courier_signpost", Vector2(315, 470), 0.72, make_iso_diamond(Vector2(315, 460), 20.0, 16.0))
	_bowang_sign_lbl = add_plaque_label("↖ 博望坡道 · 难民与密函之危", Vector2(355, 392), 14, Color(0.98, 0.86, 0.44))

	add_plaque_label("↘ 离开宛西古驿 · 返回南阳宛城", Vector2(1095, 720), 16, Color(1.0, 0.94, 0.70), ground_layer)
	add_portal("exit_to_nanyang", Rect2(1005, 645, 175, 95), "南阳宛城")

	# NPCs arranged cleanly in front of the new courier station steps, hitching shed & Bowang road
	_npc_guanyu = add_npc("guanyu", "河东义士·关羽", "res://assets/art_han25d/chars/guanyu/idle_SE.webp", Vector2(615, 535), "", "SE", 0.50)
	_npc_pursuer = add_npc("hedong_pursuer_cap", "河东追捕校尉", "res://assets/art_han25d/chars/hedong_pursuer_cap/idle_SW.webp", Vector2(805, 550), "", "SW", 0.48)
	_npc_innkeeper = add_npc("west_post_keeper", "古驿老掌柜", "res://assets/art_han25d/chars/merchant_chen/idle_SW.webp", Vector2(1155, 515), "", "SW", 0.47)
	_npc_zhaoyun = add_npc("zhaoyun", "常山侠士·赵云", "res://assets/art_han25d/chars/zhaoyun/idle_SE.webp", Vector2(375, 555), "", "SE", 0.48)
	_npc_bowang_refugee = add_npc("bowang_refugee", "博望流民阿嫂", "res://assets/art_han25d/chars/refugee_woman/idle_SE.webp", Vector2(305, 615), "", "SE", 0.46)

	_refresh_post_visuals()
	call_deferred("_check_post_battle_oath")

func _process(delta: float) -> void:
	super._process(delta)
	if not is_inside_tree():
		return
	if _scroll_hint and player:
		_scroll_hint.visible = player.position.distance_to(SCROLL_DESK) < 135.0 and not dialogue.is_open() and not hud.is_modal_open()

func _check_post_battle_oath() -> void:
	if bool(GameState.world_flags.get("bowang_rescue_cleared", false)) and not bool(GameState.world_flags.get("nanyang_zhaoyun_resolved", false)):
		var intent := String(GameState.world_flags.get("bowang_assault_intent", "assault_benevolence"))
		_complete_zhaoyun_oath(intent)
	elif bool(GameState.world_flags.get("nanyang_pursuit_cleared", false)) and not bool(GameState.world_flags.get("nanyang_guanyu_resolved", false)):
		_complete_guanyu_oath("fight")
	elif bool(GameState.world_flags.get("nanyang_stele_trial_won", false)) and not GameState.has_star_trial(2):
		_grant_tianxuan_stele_reward("combat")

func _refresh_post_visuals() -> void:
	var resolved := bool(GameState.world_flags.get("nanyang_guanyu_resolved", false))
	var recruited := GameState.has_hero("guanyu")
	var zy_resolved := bool(GameState.world_flags.get("nanyang_zhaoyun_resolved", false))
	var zy_recruited := GameState.has_hero("zhaoyun")
	if _stele_label:
		_stele_label.text = "✓ 天璇残碑（已获拓片）" if GameState.has_star_trial(2) else "✦ 汉代天璇残碑（试锋/通铭）"
	if _bowang_sign_lbl:
		_bowang_sign_lbl.text = "✓ 博望坡道安稳（难民密使俱全）" if zy_resolved else "↖ 博望坡道 · 难民与密函之危"
	if _scroll_hint:
		_scroll_hint.text = NanyangScroll.desk_hint()
	if _npc_guanyu:
		_npc_guanyu.visible = not recruited and Origins.shown("guanyu")
		if _npc_guanyu.visible:
			_npc_guanyu.set_bubble("！解良亡命")
	if _npc_pursuer:
		_npc_pursuer.visible = not resolved and not bool(GameState.world_flags.get("nanyang_pursuit_cleared", false))
		if _npc_pursuer.visible:
			_npc_pursuer.set_bubble("合围拿人" if Origins.shown("guanyu") else "解良追令")
	if _npc_zhaoyun:
		_npc_zhaoyun.visible = not zy_recruited and Origins.shown("zhaoyun")
		if _npc_zhaoyun.visible:
			_npc_zhaoyun.set_bubble("！博望两难")
	if _npc_bowang_refugee:
		_npc_bowang_refugee.set_bubble("合家平安" if zy_resolved else "救命·东岭密使")
	if _npc_innkeeper:
		if not zy_resolved and not GameState.has_item("bowang_smoke_bundle"):
			_npc_innkeeper.set_bubble("春秋竹简·干艾烟束" if resolved else "备有干艾烟束")
		else:
			_npc_innkeeper.set_bubble("春秋竹简·补给" if resolved else "忧心忡忡")

func _on_portal_entered(portal_id: String) -> void:
	if portal_id == "exit_to_nanyang":
		AudioManager.play_sfx("click")
		SceneRouter.leave_subscene("nanyang_main_street", preload("res://scripts/world/nanyang_main_street.gd").WEST_GATE_RETURN, "SE")

func _trigger_interact(id: String) -> void:
	AudioManager.play_sfx("click")
	match id:
		"post_scroll_desk":
			dialogue.start_dialogue(NanyangScroll.desk())
			_refresh_post_visuals()
		"nanyang_star_stele":
			_inspect_nanyang_stele()
		"guanyu":
			_talk_guanyu()
		"hedong_pursuer_cap":
			if not Origins.recall(dialogue,"guanyu",_refresh_post_visuals):
				_talk_pursuer()
		"west_post_keeper":
			_talk_innkeeper()
		"zhaoyun":
			_talk_zhaoyun()
		"bowang_refugee":
			if not Origins.recall(dialogue,"zhaoyun",_refresh_post_visuals):
				_talk_bowang_refugee()

func _can_resolve_by_petition() -> bool:
	return GameState.has_item("xieliang_petition") and (GameState.benevolence >= 14 or GameState.wisdom >= 16)

func _talk_guanyu() -> void:
	var p_gy := "res://assets/art_han25d/portraits/guanyu.webp"
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	if bool(GameState.world_flags.get("nanyang_pursuit_cleared", false)) and not GameState.has_hero("guanyu"):
		_complete_guanyu_oath("fight")
		return

	var choices: Array = [
		{"id": "gy_path_fight", "label": "【义护破围】与关羽并肩迎击河东追兵杀出重围！（关羽助阵）", "style": "crimson"}
	]
	if _can_resolve_by_petition():
		choices.append({"id": "gy_path_petition", "label": "【冤状昭雪】呈上【解良苦主冤状】逼退追捕、免伤无辜！", "style": "jade"})
	elif GameState.has_item("xieliang_petition"):
		choices.append({"id": "gy_need_virtue", "label": "（已持冤状，需仁 ≥14 或智 ≥16 方可服众退兵）"})
	else:
		choices.append({"id": "gy_hint_petition", "label": "先回南阳街市寻访解良苦主再定夺"})
	choices.append({"id": "gy_leave", "label": "容我先整备片刻"})

	dialogue.start_dialogue([
		{"speaker": "关羽", "title": "河东义士", "portrait": p_gy,
		 "text": "止步！某乃河东解良关羽字云长。前头河东追捕校尉已封住驿口，阁下乃局外之人，切莫因某一人身负海捕之罪而遭官府牵连！"},
		{"speaker": "{player_name}", "title": "浑仪游侠", "portrait": p_lin,
		 "text": "云长兄为民除害何罪之有？在下{player_name}，绝不忍见义士孤身陷围！"},
		{"speaker": "关羽", "title": "河东义士", "portrait": p_gy,
		 "text": "哈哈，乱世之中竟有阁下这般直肠侠客！河东贪官爪牙穷追不舍，某本拟孤身杀出一条血路南赴荆襄寻访仁主——阁下既愿相助，不知欲如何破此危局？",
		 "choices": choices}
	])

func _talk_pursuer() -> void:
	var p_p := "res://assets/art_han25d/portraits/hedong_pursuer_cap.webp"
	var choices: Array = [
		{"id": "gy_path_fight", "label": "拔剑护住关羽，与河东追兵正面交锋！", "style": "crimson"}
	]
	if _can_resolve_by_petition():
		choices.append({"id": "gy_path_petition", "label": "【亮出解良苦主冤状】念出十余户苦主血书，令本地南阳差役拒助纣为虐！", "style": "jade"})
	choices.append({"id": "gy_leave", "label": "暂且退开，先与关羽商议"})
	dialogue.start_dialogue([
		{"speaker": "河东追捕校尉", "title": "解良海捕领队", "portrait": p_p,
		 "text": "奉河东太守急令缉拿斩杀乡绅的逃犯关羽！前面那个青衣小子，敢挡官差拿人，便以同党论处！",
		 "choices": choices}
	])

func _talk_innkeeper() -> void:
	var p_k := "res://assets/art_han25d/portraits/merchant_chen.webp"
	var need_smoke := not bool(GameState.world_flags.get("nanyang_zhaoyun_resolved", false)) and not GameState.has_item("bowang_smoke_bundle")
	var k_echo := NanyangScroll.keeper_echo()
	if not bool(GameState.world_flags.get("nanyang_guanyu_resolved", false)):
		var pre_choices: Array = []
		if need_smoke:
			pre_choices.append({"id": "take_bowang_smoke", "label": "【筹备智计】讨一束「干艾烟束」（博望道上可用来引开追兵）", "style": "jade"})
		pre_choices.append({"id": "gy_leave", "label": "多谢掌柜提醒，我去瞧瞧"})
		dialogue.start_dialogue([{
			"speaker": "古驿老掌柜", "title": "宛西古驿", "portrait": p_k,
			"text": "唉呀，问海捕令，去问河东校尉。打听博望道的兵祸，就问西边的流民阿嫂。小店柴房里倒存着防潮熏蚊的【干艾烟束】，若要施计引敌尽管拿去！" + k_echo,
			"choices": pre_choices
		}])
		return
	var choices: Array = []
	if need_smoke:
		choices.append({"id": "take_bowang_smoke", "label": "【筹备智计】讨一束「干艾烟束」（博望坡道声东击西之用）", "style": "jade"})
	choices.append({"id": "buy_chunqiu", "label": "购「春秋竹简」（130两，饰品：攻+6、JP获取+15%）", "style": "crimson"})
	choices.append({"id": "buy_balm", "label": "购「金疮药」（50两，战中回65血）", "style": "jade"})
	choices.append({"id": "free_rest", "label": "【免费歇脚】在古驿休整片刻（补满气血内力）", "style": "jade"})
	choices.append({"id": "gy_leave", "label": "多谢掌柜，告辞"})
	dialogue.start_dialogue([
		{"speaker": "古驿老掌柜", "title": "宛西古驿", "portrait": p_k,
		 "text": "关壮士平安脱险，古驿总算安稳一半！只是西北博望坡道仍有游骑流窜，少侠随时回来歇脚补给！%s（当前银两：%d 两）" % [k_echo, GameState.gold],
		 "choices": choices}
	])

func _can_resolve_bowang_decoy() -> bool:
	var has_smoke := GameState.has_item("bowang_smoke_bundle") or GameState.has_item("smoke_bomb")
	var has_tactician := GameState.has_hero("guojia") or GameState.has_hero("xunyu") or GameState.has_hero("lusu")
	return has_smoke or (GameState.wisdom >= 16 and GameState.benevolence >= 14) or has_tactician

func _talk_bowang_refugee() -> void:
	var p_ref := "res://assets/art_han25d/portraits/refugee_woman.webp"
	if bool(GameState.world_flags.get("nanyang_zhaoyun_resolved", false)):
		var zm := String(GameState.world_flags.get("nanyang_zhaoyun_method", "decoy"))
		var desc := "在东岭燃起艾草浓烟声东击西、一兵未伤便把咱老小和密使全带出来了" if zm == "decoy" else ("亲自断后护着咱老小先撤进古驿、再杀散了那些截道游骑" if zm == "assault_benevolence" else "跟着赵壮士单骑冲阵把黑衣游骑将打得落荒而逃")
		var r_lines: Array = [{
			"speaker": "博望流民阿嫂", "title": "博望逃难乡亲", "portrait": p_ref,
			"text": "恩公{player_name}回来啦！大伙儿都念着您和赵子龙壮士当日%s的大恩——东岭那位受伤密使养好伤后也托咱转告，他已平安把博望军情送往新野方向啦！" % desc
		}]
		var r_echo := NanyangScroll.refugee_echo()
		if r_echo != "":
			r_lines.append({"speaker": "博望流民阿嫂", "title": "博望逃难乡亲", "portrait": p_ref, "text": r_echo})
		dialogue.start_dialogue(r_lines)
		return
	dialogue.start_dialogue([{
		"speaker": "博望流民阿嫂", "title": "博望逃难乡亲", "portrait": p_ref,
		"text": "侠士快救救大伙儿！西边山坳里躲着十几口老幼妇孺，东岭上还有个身中流矢、怀揣急报密函的信使被黑衣游骑围住了！那位常山赵壮士一个人守两头实在顾不过来，听说古驿老掌柜柴房里还有能起浓烟的【干艾烟束】……"
	}])

func _talk_zhaoyun() -> void:
	var p_zy := "res://assets/art_han25d/portraits/zhaoyun.webp"
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	GameState.world_flags["nanyang_zhaoyun_started"] = true
	if bool(GameState.world_flags.get("bowang_rescue_cleared", false)) and not GameState.has_hero("zhaoyun"):
		var intent := String(GameState.world_flags.get("bowang_assault_intent", "assault_benevolence"))
		_complete_zhaoyun_oath(intent)
		return

	var choices: Array = []
	if _can_resolve_bowang_decoy():
		var src_tag := "干艾烟束/烟雾弹" if (GameState.has_item("bowang_smoke_bundle") or GameState.has_item("smoke_bomb")) else "谋士协策"
		choices.append({
			"id": "zy_path_decoy",
			"label": "【智·仁｜声东击西】借%s逆风举烟调走游骑，无血全救！" % src_tag,
			"style": "jade"
		})
	else:
		choices.append({
			"id": "zy_hint_decoy",
			"label": "（声东击西需干艾烟束 / 避敌烟雾弹 / 谋士 / 智≥16且仁≥14）"
		})
	choices.append({
		"id": "zy_path_assault_ben",
		"label": "【仁·勇｜分兵护民】先护西谷老幼撤入古驿再回身破敌！（赵云助阵）",
		"style": "jade"
	})
	choices.append({
		"id": "zy_path_assault_cou",
		"label": "【勇｜单骑破阵】迎头直取博望游骑将、一战定局！（赵云助阵）",
		"style": "crimson"
	})
	choices.append({"id": "gy_leave", "label": "容我先巡查古驿筹备片刻"})

	dialogue.start_dialogue([
		{"speaker": "赵云", "title": "常山侠士", "portrait": p_zy,
		 "text": "来者留步！在下常山真定赵云字子龙。前头博望坡道突发异变：一队来历不明的黑衣游骑分兵两路，西谷困着十余口博望老幼，东岭则堵死了一名怀揣荆北急报密函的伤重信使！"},
		{"speaker": "{player_name}", "title": "浑仪游侠", "portrait": p_lin,
		 "text": "又是司天暗脉暗中作祟！子龙兄一人如何同时顾全东西两道？在下{player_name}愿助一臂之力！"},
		{"speaker": "赵云", "title": "常山侠士", "portrait": p_zy,
		 "text": "多谢兄台高义！若弃密函则荆北沿途不知暗脉诡计、必有更多百姓遭殃；若舍难民，赵某宁折此枪亦绝不为之！眼下两难夹击，不知兄台决意以何策破局？",
		 "choices": choices}
	])

func _complete_zhaoyun_oath(method: String) -> void:
	GameState.world_flags["nanyang_zhaoyun_resolved"] = true
	GameState.world_flags["nanyang_zhaoyun_method"] = method
	var reward_data: Dictionary = {}
	var toast_msg := ""
	if method == "decoy":
		if GameState.has_item("bowang_smoke_bundle"):
			GameState.remove_item("bowang_smoke_bundle", 1)
		reward_data = {"gold": 150, "wisdom": 6, "benevolence": 8, "exp": 85, "jp": 90, "items": {"changshan_longdan_jade": 1, "bowang_dispatch_letter": 1}}
		toast_msg = "【博望声东击西】全救难民与急报密使！获【常山龙胆佩】【博望急报密函】与 90 JP！"
	elif method == "assault_courage":
		reward_data = {"gold": 180, "courage": 10, "benevolence": 4, "exp": 80, "jp": 85, "items": {"longdan_silver_ring": 1, "bowang_dispatch_letter": 1}}
		toast_msg = "【博望单骑破阵】杀溃截道游骑！获【龙胆银甲环】【博望急报密函】与 85 JP！"
	else:
		reward_data = {"gold": 160, "benevolence": 8, "courage": 4, "exp": 80, "jp": 85, "items": {"changshan_longdan_jade": 1, "bowang_dispatch_letter": 1}}
		toast_msg = "【博望分兵护民】护全老幼并夺回密函！获【常山龙胆佩】【博望急报密函】与 85 JP！"

	if GameState.claim_reward_once("nanyang_zhaoyun_oath_reward", reward_data):
		AudioManager.play_sfx("fanfare")
		hud.show_toast(toast_msg)

	GameState.recruit_hero("zhaoyun")
	GameState.save_autosave()
	_refresh_post_visuals()

	var p_zy := "res://assets/art_han25d/portraits/zhaoyun.webp"
	var p_gy := "res://assets/art_han25d/portraits/guanyu.webp"
	var lines: Array = []
	if method == "decoy":
		lines.append({
			"speaker": "赵云", "title": "常山侠士", "portrait": p_zy,
			"text": "好一招逆风举烟、声东击西！{player_name}兄既保住了西谷老幼毫发无损，又安然救出东岭信使与【博望急报密函】——智计之中更见仁心，云佩服得紧！"
		})
	elif method == "assault_courage":
		lines.append({
			"speaker": "赵云", "title": "常山侠士", "portrait": p_zy,
			"text": "痛快！{player_name}兄敢随我单骑直捣游骑中军，一战杀散敌将，既保百姓又夺密函——这份胆魄正合我常山枪道！"
		})
	else:
		lines.append({
			"speaker": "赵云", "title": "常山侠士", "portrait": p_zy,
			"text": "难得{player_name}兄临危不忘苍生！你我分兵先护老幼入驿、再回身击退截道游骑，密函与百姓两全其美，实乃真侠士作为！"
		})
	lines.append({
		"speaker": "赵云", "title": "蜀汉名将", "portrait": p_zy,
		"text": "密函中写明司天暗脉正于荆北与中原交界截断音讯、令仁主贤才彼此失联。赵云愿执亮银涯角枪与{player_name}兄结伴同行，以机动长枪护民破敌！"
	})
	if GameState.has_hero("guanyu"):
		lines.append({
			"speaker": "关羽", "title": "蜀汉名将", "portrait": p_gy,
			"text": "哈哈，常山赵子龙义胆过人！你我皆欲寻访护民仁主，如今在南阳博望并肩同行，某以青龙重刀镇正面、子龙兄以疾枪游翼，天下宵小何足道哉！"
		})
	var shu_cnt := GameState.get_faction_hero_count("shu")
	lines.append({
		"speaker": "旁白", "title": "名将归位 · 博望坡安", "portrait": p_zy,
		"text": "【赵云】已加入队伍！（初始 115 JP，擅高机动长枪「七探盘蛇枪」「七进七出」与「浑身是胆」；当前蜀汉归位 %d/3，可在「纪事」查看各线进展。）" % shu_cnt
	})
	dialogue.start_dialogue(lines)

func _complete_guanyu_oath(method: String) -> void:
	GameState.world_flags["nanyang_guanyu_resolved"] = true
	GameState.world_flags["nanyang_guanyu_method"] = method
	var reward_data: Dictionary = {}
	var toast_msg := ""
	if method == "petition":
		reward_data = {"gold": 150, "wisdom": 6, "benevolence": 10, "exp": 85, "jp": 90, "item": "yidan_jade_pendant"}
		toast_msg = "【冤状昭雪】逼退河东追捕且未伤本地差役！获【义胆玉环】与 90 JP！"
	else:
		reward_data = {"gold": 170, "courage": 10, "benevolence": 4, "exp": 75, "jp": 80, "item": "yidan_jade_pendant"}
		toast_msg = "【义护破围】并肩击溃河东追捕骑卒！获【义胆玉环】与 80 JP！"

	if GameState.claim_reward_once("nanyang_guanyu_oath_reward", reward_data):
		AudioManager.play_sfx("fanfare")
		hud.show_toast(toast_msg)

	GameState.recruit_hero("guanyu")
	GameState.save_autosave()
	_refresh_post_visuals()

	var p_gy := "res://assets/art_han25d/portraits/guanyu.webp"
	var p_gj := "res://assets/art_han25d/portraits/guojia.webp"
	var lines: Array = []
	if method == "petition":
		lines.append({
			"speaker": "关羽", "title": "河东义士", "portrait": p_gy,
			"text": "好个不战而屈人之兵！{player_name}兄以解良苦主血书震慑群吏，既护某周全，又免令无辜南阳差役徒丧性命——这份仁智气度，关某深服！"
		})
	else:
		lines.append({
			"speaker": "关羽", "title": "河东义士", "portrait": p_gy,
			"text": "痛快！{player_name}兄明知某身负海捕仍毅然并肩破围，这份生死相托的义气，关某铭记在心！"
		})
	lines.append({
		"speaker": "关羽", "title": "蜀汉名将", "portrait": p_gy,
		"text": "某正欲南下荆襄寻访志同道合之仁主，如今时序错乱、英杰散落四方。愿暂与{player_name}兄结伴同行，以手中青铜长刀共平乱纪！"
	})
	if GameState.has_hero("guojia"):
		lines.append({
			"speaker": "郭嘉", "title": "颍川奇佐", "portrait": p_gj,
			"text": "呵呵，早闻河东关云长义烈无双，今日一见果然名不虚传。有云长兄在前锋横刀破阵、在下后排运策调度，天下大势越发有意思了！"
		})
	lines.append({
		"speaker": "旁白", "title": "蜀汉名将归位 · 宛城常开", "portrait": p_gy,
		"text": "【关羽】已加入队伍！（初始 110 JP，擅「青龙横月斩」「单骑破阵」等刀法；可在「纪事」查看三阵营进展，南阳宛城与宛西古驿将永久开放回访。）"
	})
	dialogue.start_dialogue(lines)

func _inspect_nanyang_stele() -> void:
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	if GameState.has_star_trial(2):
		dialogue.start_dialogue([{
			"speaker": "{player_name}", "title": "汉代天璇残碑", "portrait": p_lin,
			"text": "古驿石栏旁的汉代残碑铭文已被拓印清晰，【星碑拓片·天璇】与【青霜星纹剑】皆已妥善收妥。"
		}])
		return
	var choices: Array = [
		{"id": "ny_stele_combat", "label": "【以武拭碑】应古驿守碑武人之约切磋过招，赢取星纹古剑！（可选战棋）", "style": "crimson"}
	]
	if GameState.benevolence >= 14 or GameState.has_hero("guanyu"):
		choices.append({"id": "ny_stele_virtue", "label": "【以义通铭】答出北斗承枢启机之「天璇」星铭，以仁义心境不战启碑！", "style": "jade"})
	else:
		choices.append({"id": "ny_stele_need_ben", "label": "（以义通铭需仁≥14或关羽同行；亦可直接选择以武拭碑）"})
	choices.append({"id": "gy_leave", "label": "暂且退开，稍后再来"})
	dialogue.start_dialogue([
		{"speaker": "{player_name}", "title": "汉代天璇残碑 · 义碑之试", "portrait": p_lin,
		 "text": "石栏后立着半截风化的汉代星碑，碑阴刻着『天枢居首、天玑居三，居中承枢启机、如人守信义不偏者何星？』——旁侧还压着一柄剑脊隐现星纹的古剑，似待有缘武人以锋试心或以义通铭！",
		 "choices": choices}
	])

func _grant_tianxuan_stele_reward(mode_tag: String) -> void:
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	var rw := {}
	if mode_tag == "combat":
		rw["courage"] = 3
	else:
		rw["benevolence"] = 3
	var rubbing := "" if GameState.has_item("star_rubbing_2") else "【星碑拓片·天璇】、"
	if GameState.complete_star_trial(2, rw):
		AudioManager.play_sfx("fanfare")
		_refresh_post_visuals()
		var desc := "碑前试锋大胜！守碑老卒慨然赠出" if mode_tag == "combat" else "以「天璇」义铭叩动碑槽，暗匣应声而开！取出"
		dialogue.start_dialogue([{
			"speaker": "{player_name}", "title": "天璇义碑 · 试炼完成", "portrait": p_lin,
			"text": desc + rubbing + "【青霜星纹剑】（攻+12、速+8、内力+10，可在「装备」页换装！）与 30 JP！"
		}])

func _on_dialogue_choice(choice_id: String) -> void:
	if choice_id.begins_with("ny_scroll_"):
		NanyangScroll.choose(self, choice_id)
		_refresh_post_visuals()
		return
	match choice_id:
		"ny_stele_combat":
			if GameState.has_star_trial(2):
				return
			EncounterSystem.snapshot_return_point("nanyang_west_post", Vector2(780, 480), "N")
			SceneRouter.start_battle({
				"mode": "stele_trial",
				"is_story_battle": false,
				"enemies": ["hedong_spearman", "hedong_scout"],
				"return_scene": "nanyang_west_post",
				"return_pos": Vector2(780, 480),
				"title": "宛西残碑 · 天璇试锋切磋",
				"subtitle": "胜后获【青霜星纹剑】（允许撤退）"
			})
		"ny_stele_virtue":
			_grant_tianxuan_stele_reward("virtue")
		"ny_stele_need_ben":
			hud.show_toast("需 仁≥14 或关羽同行方可不战通铭，亦可直接点击「以武拭碑」试锋赢取！")
		"gy_path_fight":
			EncounterSystem.snapshot_return_point("nanyang_west_post", Vector2(720, 560), "NE")
			SceneRouter.start_battle({
				"mode": "nanyang_pursuit",
				"is_story_battle": false,
				"guest_allies": ["guanyu"],
				"enemies": ["hedong_pursuer_cap", "hedong_spearman", "hedong_scout"],
				"return_scene": "nanyang_west_post",
				"return_pos": Vector2(720, 560),
				"title": "宛西古驿 · 义护关羽破围战",
				"subtitle": "关羽助阵参战！击退河东追兵（可撤退，胜后结算EXP/JP）"
			})
		"gy_path_petition":
			_complete_guanyu_oath("petition")
		"gy_hint_petition":
			hud.show_toast("提示：返回南阳宛城街市查看木碑海捕文书，向解良苦主阿伯取得【解良苦主冤状】。")
		"gy_need_virtue":
			hud.show_toast("当前 仁 %d / 智 %d，需 仁≥14 或 智≥16 方可凭冤状服众退兵，亦可直接选择义护破围。" % [GameState.benevolence, GameState.wisdom])
		"buy_chunqiu":
			if GameState.gold >= 130:
				GameState.gold -= 130
				GameState.add_item("chunqiu_scroll_charm", 1)
				hud.show_toast("购得【春秋竹简】×1（银两 -130，攻+6 · JP+15%）")
			else:
				hud.show_toast("银两不足（需 130 两）。")
		"buy_balm":
			if GameState.gold >= 50:
				GameState.gold -= 50
				GameState.add_item("jinchuang_balm", 1)
				hud.show_toast("购得「金疮药」×1（银两 -50）")
			else:
				hud.show_toast("银两不足（需 50 两）。")
		"free_rest":
			GameState.heal_party_full()
			hud.show_toast("在宛西古驿安稳歇息，全队气血与内力已回满！")
		"take_bowang_smoke":
			if GameState.claim_reward_once("collect_bowang_smoke_bundle", {"item": "bowang_smoke_bundle", "wisdom": 2}):
				AudioManager.play_sfx("click")
				_refresh_post_visuals()
				hud.show_toast("自古驿柴房取得【干艾烟束】（智 +2），可在博望坡道助赵云声东击西！")
		"zy_path_decoy":
			_complete_zhaoyun_oath("decoy")
		"zy_hint_decoy":
			hud.show_toast("提示：向古驿老掌柜讨取【干艾烟束】，或备齐避敌烟雾弹 / 智≥16且仁≥14 / 携谋士同袍即可声东击西。")
		"zy_path_assault_ben":
			GameState.world_flags["bowang_assault_intent"] = "assault_benevolence"
			EncounterSystem.snapshot_return_point("nanyang_west_post", Vector2(455, 560), "NW")
			SceneRouter.start_battle({
				"mode": "bowang_rescue",
				"is_story_battle": false,
				"guest_allies": ["zhaoyun"],
				"enemies": ["bowang_rider_cap", "bowang_spear_rider", "bowang_archer_rider"],
				"return_scene": "nanyang_west_post",
				"return_pos": Vector2(455, 560),
				"title": "博望坡道 · 分兵护民突围战",
				"subtitle": "赵云助阵！先护西谷难民再破游骑（允许撤退，胜后结算EXP/JP）"
			})
		"zy_path_assault_cou":
			GameState.world_flags["bowang_assault_intent"] = "assault_courage"
			EncounterSystem.snapshot_return_point("nanyang_west_post", Vector2(455, 560), "NW")
			SceneRouter.start_battle({
				"mode": "bowang_rescue",
				"is_story_battle": false,
				"guest_allies": ["zhaoyun"],
				"enemies": ["bowang_rider_cap", "bowang_spear_rider", "bowang_archer_rider"],
				"return_scene": "nanyang_west_post",
				"return_pos": Vector2(455, 560),
				"title": "博望坡道 · 单骑破围夺函战",
				"subtitle": "赵云助阵！直捣博望截道游骑将（允许撤退，胜后结算EXP/JP）"
			})
