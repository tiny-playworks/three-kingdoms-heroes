extends ExplorationScene

const Origins := preload("res://scripts/world/hero_origins.gd")

# First Core City: Xuchang (许昌 / 许县) — Zhuque Avenue (朱雀大街)
# Open-world accessible immediately (NO prerequisite lock!).
# Features 3-scene city network (Zhuque Avenue <-> Wenyuan Bookshop Interior <-> West Granary Courtyard),
# 3-route historical crisis ("许昌假军令囤粮案": Wisdom Investigation / Benevolence Relief / Courage Granary Raid),
# and recruitment of tactical strategist Guo Jia (郭嘉 · 颍川奇佐) WITHOUT prematurely triggering senior chief-strategist stage!

const XuchangLamp := preload("res://scripts/world/xuchang_lamp.gd")
const EAST_LANTERN := Vector2(1075, 485)

var _npc_guojia: CharacterActor
var _npc_xunyu: CharacterActor
var _npc_cui: CharacterActor
var _npc_clerk: CharacterActor
var _npc_refugee: CharacterActor
var _npc_guard: CharacterActor
var _relief_cart_1: Sprite2D
var _relief_cart_2: Sprite2D
var _lamp_hint: Label
var _lamp_glow: Sprite2D

func _get_default_spawn() -> Vector2:
	return Vector2(930, 835)

func _build_scene() -> void:
	map_bounds = Rect2(140, 220, 1640, 860)
	hud.set_scene_title("豫州 · 许昌朱雀大街")

	# Dry Han urban stone-plaza ground (fixes misplaced river canal from Round 9 audit!)
	var bg := Sprite2D.new()
	bg.texture = load("res://assets/art_han25d/scenes/xuchang_urban_ground.webp")
	bg.centered = false
	ground_layer.add_child(bg)

	# --- 4 Real @han_25d_town Modular Buildings Arranged in Grand Prefectural Avenue Layout ---
	# 1. NW Prefectural Yamen / Granary Bureau (司仓官署)
	var yamen := add_iso_building("xuchang_yamen", Vector2(615, 455), 0.80, make_iso_diamond(Vector2(645, 375), 124.0, 146.0), Vector2(0, 16))
	if yamen: yamen.modulate = Color(0.94, 0.91, 0.86)
	add_plaque_label("许昌司仓官署", Vector2(635, 290), 16, Color(0.99, 0.90, 0.56))

	# 2. NE Wenyuan Bookshop (文渊书肆 -> Enterable Sub-Scene #2! Round 24: portal & plaque aligned directly to front stairs!)
	var bookshop := add_iso_building("xuchang_bookshop", Vector2(1245, 390), 0.78, make_iso_diamond(Vector2(1245, 315), 118.0, 138.0), Vector2(-115, 14))
	if bookshop: bookshop.modulate = Color(0.96, 0.94, 0.88)
	add_plaque_label("▲ 进文渊书肆", Vector2(1265, 442), 16, Color(1.0, 0.92, 0.62), fg_layer)

	# 3. SW Tea & Notice Pavilion (茶亭与布告栏)
	add_iso_building("xuchang_tea", Vector2(455, 735), 0.74, make_iso_diamond(Vector2(485, 658), 112.0, 134.0), Vector2(0, 16))

	# 4. SE Prefectural Armory / Market Hall (百工甲兵铺)
	add_iso_building("xuchang_weapons", Vector2(1385, 735), 0.76, make_iso_diamond(Vector2(1402, 655), 122.0, 120.0), Vector2(0, 14))

	# --- Real B1/B3 Modular Urban Props (ZERO cartoon SVGs!) ---
	add_iso_prop("stone_lantern", Vector2(785, 485), 0.62, make_iso_diamond(Vector2(785, 476), 26.0, 26.0))
	add_iso_prop("stone_lantern", EAST_LANTERN, 0.62, make_iso_diamond(Vector2(1075, 476), 26.0, 26.0))
	add_spot_interactable("lamp_lantern", EAST_LANTERN, 54.0)
	_lamp_hint = add_plaque_label("", EAST_LANTERN + Vector2(0, 38), 14)
	_lamp_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lamp_glow = _make_lantern_glow(EAST_LANTERN + Vector2(0, -54))
	add_iso_prop("stone_railing", Vector2(880, 405), 0.60, make_iso_diamond(Vector2(845, 385), 62.0, 24.0))
	add_iso_prop("courier_signpost", Vector2(735, 650), 0.72, make_iso_diamond(Vector2(735, 640), 22.0, 18.0))
	add_plaque_label("✦ 官府布告栏（查案）", Vector2(735, 518), 14, Color(1.0, 0.90, 0.48))
	add_spot_interactable("notice_board", Vector2(735, 650), 86.0)

	# Round 24: moved village_well clear of xuchang_weapons porch/spear-rack & moved xuchang_courier clear of roof clipping!
	add_iso_prop("village_well", Vector2(1010, 760), 0.62, make_iso_diamond(Vector2(1010, 743), 40.0, 30.0))

	# Post-Resolution Relief Grain Carts (visible once Xuchang grain crisis is resolved!)
	_relief_cart_1 = add_iso_prop("grain_cart", Vector2(930, 620), 0.68)
	_relief_cart_2 = add_iso_prop("grain_cart", Vector2(1035, 650), 0.64)

	# Clear Exit Plaques
	add_plaque_label("↖ 城西暗巷 · 官仓暗院", Vector2(275, 375), 16, Color(0.99, 0.88, 0.56), ground_layer)
	add_plaque_label("▼ 出许昌南门 · 返回中原大地图", Vector2(930, 935), 18, Color(1.0, 0.94, 0.70), ground_layer)

	# --- NPCs (Reused real @han_25d_town candidates, tracked transparently in ASSET_TRACKER.md) ---
	_npc_guojia = add_npc("guojia", "颍川谋士·郭嘉", "res://assets/art_han25d/chars/guojia/idle_SE.webp", Vector2(825, 575), "", "SE", 0.48)
	_npc_xunyu = add_npc("xunyu", "尚书郎·荀彧", "res://assets/art_han25d/chars/xunyu/idle_SE.webp", Vector2(985, 515), "", "SE", 0.48)
	_npc_cui = add_npc("cui_steward", "崔氏家宰", "res://assets/art_han25d/chars/merchant_chen/idle_SE.webp", Vector2(805, 695), "", "SE", 0.47)
	_npc_clerk = add_npc("xuchang_clerk", "司仓吏王奎", "res://assets/art_han25d/chars/elder_zhou/idle_SW.webp", Vector2(655, 515), "", "SW", 0.47)
	_npc_refugee = add_npc("xuchang_refugee", "许昌灾民阿婶", "res://assets/art_han25d/chars/refugee_woman/idle_SE.webp", Vector2(620, 745), "", "SE", 0.47)
	_npc_guard = add_npc("xuchang_courier", "许昌驿使", "res://assets/art_han25d/chars/courier_ashun/idle_SE.webp", Vector2(1110, 650), "", "SW", 0.47)

	# --- Multi-Scene City Portals (Wired to SceneRouter Return Stack!) ---
	add_portal("enter_bookshop", Rect2(1215, 405, 118, 72), "文渊书肆")
	add_portal("enter_granary_yard", Rect2(160, 325, 165, 92), "城西官仓暗院")
	add_portal("exit_south_gate", Rect2(835, 895, 190, 80), "中原大地图")

	_refresh_xuchang_visuals()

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
	if _lamp_hint and player:
		_lamp_hint.visible = player.position.distance_to(EAST_LANTERN) < 135.0 and not dialogue.is_open() and not hud.is_modal_open()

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
	var xy_started := bool(GameState.world_flags.get("xunyu_tuntian_started", false))
	var xy_won := bool(GameState.world_flags.get("xuchang_tuntian_won", false))
	if _relief_cart_1: _relief_cart_1.visible = resolved or xy_resolved
	if _relief_cart_2: _relief_cart_2.visible = resolved
	if _npc_clerk: _npc_clerk.visible = not resolved

	if _npc_guojia:
		_npc_guojia.visible = not recruited
		if not recruited:
			if resolved or bool(GameState.world_flags.get("xuchang_granary_cleared", false)):
				_npc_guojia.set_bubble("！破案结缘")
			else:
				_npc_guojia.set_bubble("？假军令案")

	if _npc_xunyu:
		_npc_xunyu.visible = not xy_recruited and Origins.shown("xunyu")
		if not xy_recruited:
			if xy_resolved or xy_won or (GameState.has_item("runan_land_counterfoil") and GameState.has_item("cui_forged_deed_note")):
				_npc_xunyu.set_bubble("！屯田定策")
			elif xy_started:
				_npc_xunyu.set_bubble("？核册查契")
			else:
				_npc_xunyu.set_bubble("！屯田错籍")

	if _npc_cui:
		_npc_cui.visible = not xy_resolved
		if _npc_cui.visible:
			if xy_won:
				_npc_cui.set_bubble("豪奴溃散")
			elif xy_started:
				_npc_cui.set_bubble("？查验私契")
			else:
				_npc_cui.set_bubble("田契疑云")

	if _npc_clerk and _npc_clerk.visible:
		_npc_clerk.set_bubble("？对质" if _count_clues() >= 2 else "斥民封仓")

	if _npc_refugee:
		if XuchangLamp.can_tell_auntie():
			_npc_refugee.set_bubble("！灯签喜讯")
		elif resolved and xy_resolved:
			_npc_refugee.set_bubble("粮足田安")
		elif resolved:
			_npc_refugee.set_bubble("开仓放粮啦")
		elif xy_resolved:
			_npc_refugee.set_bubble("屯田保住啦")
		elif bool(GameState.world_flags.get("xuchang_people_calmed", false)):
			_npc_refugee.set_bubble("愿出面作证")
		else:
			_npc_refugee.set_bubble("！断粮求助")

	if _lamp_hint:
		_lamp_hint.text = XuchangLamp.lantern_hint()
	if _lamp_glow:
		_lamp_glow.visible = XuchangLamp.route() != ""

	if _npc_guard:
		var sima_ready := GameState.get_faction_hero_count("wei") >= GameState.STRATEGIST_THRESHOLD or bool(GameState.world_flags.get("sima_yi_lead_unlocked", false))
		if sima_ready and not bool(GameState.world_flags.get("sima_yi_note_received", false)):
			_npc_guard.set_bubble("！河内密札")
		else:
			_npc_guard.set_bubble("许昌风闻")

func _on_portal_entered(portal_id: String) -> void:
	AudioManager.play_sfx("click")
	match portal_id:
		"enter_bookshop":
			SceneRouter.enter_subscene("xuchang_bookshop_interior", Vector2(548, 502), "xuchang_main_street", Vector2(1240, 525), "SW", "xuchang_bookshop_door")
		"enter_granary_yard":
			SceneRouter.enter_subscene("xuchang_granary_yard", Vector2(780, 620), "xuchang_main_street", Vector2(360, 415), "SE", "xuchang_west_alley")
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
			if not Origins.recall(dialogue,"xunyu",_refresh_xuchang_visuals):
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

func _inspect_notice_board() -> void:
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	dialogue.start_dialogue([{
		"speaker": "{player_name}", "title": "许昌官府布告栏", "portrait": p_lin,
		"text": "告示贴着一份盖有朱印的《征调军粮令》，竟将拨给豫州灾民的三百石救荒粮改调城西偏仓。印泥色暗、刻边毛糙——东北「文渊书肆」的周掌柜熟谙印信文墨，城西暗巷则直通官仓暗院。"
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
		 "text": "破局何必拘泥一格？【智】可去东北「文渊书肆」查验印泥底簿，凑齐两证当街戳穿王奎；【仁】可先济助城南乡亲、聚众作证；【勇】则可直入西北「官仓暗院」击破私兵夺回真账！",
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
	var p_ref := "res://assets/art_han25d/portraits/refugee_woman.webp"
	if bool(GameState.world_flags.get("xuchang_case_resolved", false)):
		var r_str := String(GameState.world_flags.get("xuchang_route", "wisdom"))
		var how_txt := "当街拿出铁证叫那奸吏无话可说" if r_str == "wisdom" else ("先安抚大伙儿、叫百姓齐心作证" if r_str == "benevolence" else "直捣城西暗仓把囤粮硬抢回来")
		var lines: Array = [{
			"speaker": "许昌灾民阿婶", "title": "许昌百姓", "portrait": p_ref,
			"text": "谢天谢地！{player_name}少侠当日%s，救荒粮车已经开进朱雀大街，官府也换了清廉司仓！" % how_txt
		}]
		if GameState.has_hero("xunyu"):
			lines.append({
				"speaker": "许昌灾民阿婶", "title": "许昌百姓", "portrait": p_ref,
				"text": "荀尚书真乃青天大老爷！连咱从汝南逃荒来的四十户老乡都分着了明明白白的官田鱼鳞契，再不怕崔家豪奴半夜拔界桩啦！"
			})
		elif GameState.has_hero("guanyu"):
			lines.append({
				"speaker": "许昌灾民阿婶", "title": "许昌百姓", "portrait": p_ref,
				"text": "哎呀，少侠身旁这位红脸长须的大将军威风凛凛，瞧着就不像寻常官兵——有这样的义士护着百姓，咱许昌城真踏实！"
			})
		elif GameState.has_hero("xu_chu"):
			lines.append({
				"speaker": "许昌灾民阿婶", "title": "许昌百姓", "portrait": p_ref,
				"text": "那位扛大锤的许大侠昨儿还帮粥棚抬了两口大锅，力气真大，心地也好着呢！"
			})
		if GameState.claimed_rewards.has("xuchang_lamp_thanks"):
			var rline := XuchangLamp.auntie_revisit_line()
			if rline != "":
				lines.append({
					"speaker": "许昌灾民阿婶", "title": "许昌百姓", "portrait": p_ref,
					"text": rline
				})
		if XuchangLamp.can_tell_auntie():
			lines[lines.size() - 1]["choices"] = [
				{"id": "lamp_tell_auntie", "label": "说起东石灯与西仓那捆红绳抄卷的事", "style": "jade"},
				{"id": "xc_leave", "label": "暂且告辞"}
			]
		dialogue.start_dialogue(lines)
		return
	if bool(GameState.world_flags.get("xuchang_people_calmed", false)):
		var calmed_line: Dictionary = {
			"speaker": "许昌灾民阿婶", "title": "许昌百姓", "portrait": p_ref,
			"text": "多亏少侠赠钱施药稳住了大伙儿！我们已经把目击王奎深夜私运官粮的乡亲都叫齐了，少侠随时可以去找郭先生或王奎当众作证！"
		}
		if XuchangLamp.can_tell_auntie():
			calmed_line["choices"] = [
				{"id": "lamp_tell_auntie", "label": "说起东石灯与西仓那捆红绳抄卷的事", "style": "jade"},
				{"id": "xc_leave", "label": "暂且告辞"}
			]
		dialogue.start_dialogue([calmed_line])
		return

	var ref_choices: Array = [
		{"id": "xc_help_silver", "label": "【仁】赠 60 两银钱购粥稳住乡亲，请大伙儿联名作证（当前 %d 两）" % GameState.gold, "style": "jade"},
		{"id": "xc_help_herbs", "label": "【仁】分赠 1 份草药散/金疮药救治病弱，凝聚民心作证", "style": "jade"}
	]
	if XuchangLamp.can_tell_auntie():
		ref_choices.append({"id": "lamp_tell_auntie", "label": "说起东石灯与西仓那捆红绳抄卷的事", "style": "jade"})
	ref_choices.append({"id": "xc_leave", "label": "我先去查清假军令的来历"})
	dialogue.start_dialogue([
		{"speaker": "许昌灾民阿婶", "title": "受困灾民", "portrait": p_ref,
		 "text": "少侠行行好吧……司仓吏王奎扣着救荒粮不放，好些乡亲饿得连去府衙喊冤的力气都没了……昨晚我还亲眼看见蒙面人把粮袋偷运进城西暗院！",
		 "choices": ref_choices}
	])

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
			 "text": "「{player_name}足下：豫州三英（虎痴、奉孝、文若）竟能同襄一客，足见君非寻常江湖侠士。洛阳旧脉陆衡谋逆非止一城之乱，司马懿现正暗察邺城与洛阳太史废墟之变。待北方驿道贯通、足下整备妥当，不妨北上邺城一叙——切记，乱世观势，莫轻信表象。河内司马仲达谨启。」"},
			{"speaker": "荀彧", "title": "颍川王佐", "portrait": p_xy,
			 "text": "……河内司马防次子司马仲达？此人深沉莫测、藏锋不露，能主动致书于你，可见你连平豫州两案已惊动北地名士。他日北赴邺城与他深谈，务须审慎观其志向。"},
			{"speaker": "郭嘉", "title": "颍川奇佐", "portrait": p_gj,
			 "text": "哈哈，文若兄何必这般紧绷？司马仲达既肯亮出洛阳废墟的暗脉线索，便说明他眼下与陆衡并非一路人！此事已记入「纪事」，待北道贯通再与他当面过招不迟！"}
		]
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
		txt += "多亏少侠帮荀彧先生保住了四十户流民屯田！城中司仓囤粮案若尚未查清，也可随时找郭先生或去东北文渊书肆打听。"
	else:
		txt += "最近官署前风声紧得很——一边是司仓囤粮风波，另一边崔家管事拿了张田契催人交地，东北「文渊书肆」掌柜见多识广，少侠不妨多方走访。"
	if not ny_done and not bool(GameState.world_flags.get("sima_yi_note_received", false)):
		txt += " 另闻西南荆北「南阳宛城」急传河东海捕风声，少侠可自由安排行程。"
	dialogue.start_dialogue([{
		"speaker": "许昌驿使", "title": "豫州驿亭", "portrait": p_cur,
		"text": txt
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
	var p_cui := "res://assets/art_han25d/portraits/merchant_chen.webp"
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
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
	if GameState.has_hero("guojia"):
		lines.append({
			"speaker": "郭嘉", "title": "颍川奇佐", "portrait": p_gj,
			"text": "哈哈，文若兄肯出官署同行真是大喜事！往后你在后阵撑起「清议明辨」护住全队不受敌军暗算，我在旁放离火调顺位，许昌双士合璧岂不妙哉？"
		})
	elif GameState.has_hero("xu_chu"):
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
	if GameState.has_hero("xu_chu"):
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
	if choice_id.begins_with("lamp_"):
		XuchangLamp.choose(self, choice_id)
		_refresh_xuchang_visuals()
		return
	match choice_id:
		"xc_solve_wisdom":
			_complete_xuchang_case("wisdom")
		"xc_solve_benevolence":
			_complete_xuchang_case("benevolence")
		"xc_ask_hint":
			hud.show_toast("提示：东北「文渊书肆」查伪印底簿，城南助灾民，或西北入「城西官仓暗院」强突。")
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
					{"speaker": "崔氏家宰", "title": "许昌豪强家宰", "portrait": "res://assets/art_han25d/portraits/merchant_chen.webp",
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
			EncounterSystem.snapshot_return_point("xuchang_main_street", Vector2(960, 560), "SE")
			SceneRouter.start_battle({
				"mode": "xuchang_tuntian",
				"is_story_battle": false,
				"guest_allies": ["xunyu"],
				"enemies": ["cui_retainer_cap", "cui_shield_guard", "cui_bow_guard"],
				"return_scene": "xuchang_main_street",
				"return_pos": Vector2(960, 560),
				"title": "许昌城郊屯田 · 驱逐崔氏豪奴战",
				"subtitle": "荀彧助阵 · 护阵净除异常（允许撤退）"
			})
