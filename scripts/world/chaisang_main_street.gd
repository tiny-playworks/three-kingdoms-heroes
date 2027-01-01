extends ExplorationScene

# Third Faction Direction (东吴线首城): Chaisang Riverfront Market (扬州 · 柴桑江口集市)
# Open-world accessible with ZERO prerequisite lock!
# Stage 1 of Gan Ning's maritime cargo & wrongful-detention predicament (distinct from Wei/Shu):
#   - Lu Su (鲁子敬) acts as Jiangdong witness/mediator & entrusts 【鲁肃米船货单】 (lusu_cargo_manifest)
#   - Dock Boatman reveals disguised smuggler ships unloading fire-oil barrels at the eastern pier
#   - Dock Clerk blocks the harbor until confronted with verified cargo proof or defeated
#   - Proceed east to chaisang_dock_pier to inspect suspicious oil crates & meet detained Gan Ning!

const ChaisangFerry := preload("res://scripts/world/chaisang_ferry.gd")
const SHED_SPOT := Vector2(785, 730)

var _npc_lusu: CharacterActor
var _npc_boatman: CharacterActor
var _npc_clerk: CharacterActor
var _npc_lumeng_study: CharacterActor
var _npc_jianye_envoy: CharacterActor
var _harbor_label: Label
var _pillar_label: Label
var _ferry_shed_hint: Label
var _ferry_shed_half: Sprite2D
var _ferry_shed_matched: Sprite2D
var _ferry_shed_lamp: Sprite2D
var _ferry_shed_bell: Sprite2D

func _get_default_spawn() -> Vector2:
	return Vector2(930, 320)

func _build_scene() -> void:
	map_bounds = Rect2(140, 210, 1640, 725)
	extra_camera_margin_bottom = 185
	hud.set_scene_title("扬州 · 柴桑江口集市")

	# Seamless southern Yangtze river water continuation below 1080 so moored boats float cleanly in open water
	var water_ext := ColorRect.new()
	water_ext.position = Vector2(0, 1074)
	water_ext.size = Vector2(1920, 220)
	water_ext.color = Color(0.232, 0.376, 0.420, 1.0)
	ground_layer.add_child(water_ext)

	var bg := Sprite2D.new()
	bg.texture = load("res://assets/art_han25d/scenes/chaisang_market_ground.webp")
	bg.centered = false
	ground_layer.add_child(bg)

	# Soft 48px gradient feather so the river water transitions into water_ext with zero seam
	var wg := Gradient.new()
	wg.offsets = PackedFloat32Array([0.0, 1.0])
	wg.colors = PackedColorArray([Color(0.232, 0.376, 0.420, 0.0), Color(0.232, 0.376, 0.420, 1.0)])
	var wtex := GradientTexture2D.new()
	wtex.gradient = wg
	wtex.width = 4
	wtex.height = 64
	wtex.fill = GradientTexture2D.FILL_LINEAR
	wtex.fill_from = Vector2(0.0, 0.0)
	wtex.fill_to = Vector2(0.0, 1.0)
	var wfade := Sprite2D.new()
	wfade.texture = wtex
	wfade.centered = false
	wfade.position = Vector2(0, 1028)
	wfade.scale = Vector2(1920.0 / 4.0, 52.0 / 64.0)
	ground_layer.add_child(wfade)

	# Modular @han_25d_town Riverside Market Buildings (transparently tracked in ASSET_TRACKER.md)
	add_iso_building("chaisang_tea", Vector2(545, 505), 0.76, make_iso_diamond(Vector2(575, 425), 116.0, 136.0), Vector2(0, 14))
	add_plaque_label("柴桑江口茶寮", Vector2(560, 344), 15, Color(0.99, 0.90, 0.58))

	add_iso_building("chaisang_residence", Vector2(1295, 445), 0.74, make_iso_diamond(Vector2(1315, 370), 112.0, 132.0), Vector2(0, 14))
	add_iso_building("chaisang_apothecary", Vector2(465, 755), 0.72, make_iso_diamond(Vector2(475, 682), 110.0, 128.0), Vector2(0, 14))

	# Modular B3/B1 + R28 Chaisang Grain Trade Props (shed, trade sign & waterfront rice boat!)
	add_iso_prop("ancient_locust_tree", Vector2(1070, 500), 0.68, make_iso_diamond(Vector2(1070, 480), 38.0, 26.0))
	add_iso_prop("ancient_locust_tree_upper", Vector2(1070, 500), 0.68, PackedVector2Array(), fg_layer)
	# R28 Formal Chaisang Charity Grain Shed (replaces placeholder grain_cart for Lu Su's flat-price grain trade!)
	var ferry_shed_art := add_iso_prop("chaisang_grain_shed", Vector2(785, 865), 0.68, make_iso_diamond(Vector2(785, 808), 86.0, 58.0))
	# Child detail sprites share the shed's depth and parent scale; these are feedback,
	# not new interactions, obstacles or items. Positions are local source-pixel pivots.
	if ferry_shed_art:
		_ferry_shed_half = add_iso_prop("ferry_ship_tally_half_a", Vector2(-20, -117), 0.55, PackedVector2Array(), ferry_shed_art)
		_ferry_shed_matched = add_iso_prop("ferry_broken_ship_tally_pair", Vector2(-20, -89), 0.58, PackedVector2Array(), ferry_shed_art)
		_ferry_shed_lamp = add_iso_prop("ferry_guidance_lantern", Vector2(36, -137), 0.58, PackedVector2Array(), ferry_shed_art)
		_ferry_shed_bell = add_iso_prop("ferry_single_copper_bell", Vector2(36, -137), 0.62, PackedVector2Array(), ferry_shed_art)
	add_spot_interactable("ferry_shed", SHED_SPOT, 52.0)
	_ferry_shed_hint = add_plaque_label("", SHED_SPOT + Vector2(0, 38), 14)
	_ferry_shed_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_plaque_label("平粜义仓粮棚", Vector2(785, 622), 14, Color(0.99, 0.92, 0.60))
	add_iso_prop("stone_lantern", Vector2(855, 330), 0.56, make_iso_diamond(Vector2(855, 322), 22.0, 22.0))
	add_iso_prop("stone_lantern", Vector2(1015, 330), 0.56, make_iso_diamond(Vector2(1015, 322), 22.0, 22.0))
	# R28 Formal Chaisang Trade & Harbor Notice Signboard
	add_iso_prop("chaisang_trade_sign", Vector2(1145, 655), 0.76, make_iso_diamond(Vector2(1145, 642), 36.0, 22.0))
	_harbor_label = add_plaque_label("！水坞宵禁告示", Vector2(1145, 496), 14, Color(1.0, 0.76, 0.44))
	add_spot_interactable("harbor_notice", Vector2(1145, 655), 88.0)

	# R28 Formal Black-Awning Rice Boat floating squarely in the southern Yangtze river (moored near shore!)
	_add_water_mooring_ripples(Vector2(905, 1068), Vector2(168, 42))
	add_iso_prop("chaisang_rice_boat", Vector2(905, 1065), 0.72, PackedVector2Array())

	# Yangtze Tide & Dipper Star Pillar (Wu Route Star Stone Rubbing #3 Trial!)
	add_iso_prop("stone_lantern", Vector2(985, 765), 0.62, make_iso_diamond(Vector2(985, 756), 26.0, 26.0))
	_pillar_label = add_plaque_label("✦ 江口观潮星柱（观星）", Vector2(985, 650), 14, Color(0.68, 0.94, 1.0))
	add_spot_interactable("chaisang_star_pillar", Vector2(985, 765), 95.0)

	# Clear Exit Plaques
	add_plaque_label("▲ 出柴桑北门 · 返回中原大地图", Vector2(935, 245), 17, Color(1.0, 0.94, 0.70), ground_layer)
	add_plaque_label("➡ 往东入柴桑水坞栈桥（查验货箱 · 探望甘宁）", Vector2(1415, 675), 15, Color(0.99, 0.92, 0.62), ground_layer)

	# NPCs (Reused real B1/B2 candidates, transparently listed in ASSET_TRACKER.md!)
	_npc_lusu = add_npc("lusu_witness", "江东名士·鲁肃", "res://assets/art_han25d/chars/lusu/idle_SE.webp", Vector2(825, 545), "", "SE", 0.48)
	_npc_boatman = add_npc("dock_boatman", "柴桑老船夫", "res://assets/art_han25d/chars/elder_zhou/idle_SE.webp", Vector2(608, 845), "", "SE", 0.47)
	_npc_clerk = add_npc("dock_clerk", "水寨税吏", "res://assets/art_han25d/chars/merchant_chen/idle_SW.webp", Vector2(1240, 600), "", "SW", 0.47)
	_npc_lumeng_study = add_npc("lumeng_study", "勤学少将·吕蒙", "res://assets/art_han25d/chars/lumeng/idle_SE.webp", Vector2(635, 575), "", "SE", 0.48)
	_npc_jianye_envoy = add_npc("jianye_envoy", "建业水师急使", "res://assets/art_han25d/chars/courier_ashun/idle_SE.webp", Vector2(1010, 560), "", "SW", 0.46)

	# Multi-Scene City Portals (Return Stack!)
	add_portal("exit_north_gate", Rect2(840, 220, 190, 75), "中原大地图")
	add_portal("enter_dock_pier", Rect2(1445, 545, 165, 130), "柴桑水坞栈桥")

	_refresh_chaisang_visuals()

func _process(delta: float) -> void:
	super._process(delta)
	if not is_inside_tree():
		return
	if _ferry_shed_hint and player:
		_ferry_shed_hint.visible = player.position.distance_to(SHED_SPOT) < 140.0 and not dialogue.is_open() and not hud.is_modal_open()

func _add_water_mooring_ripples(center: Vector2, radii: Vector2) -> void:
	var n := Node2D.new()
	n.position = center
	n.z_index = 1
	n.draw.connect(func():
		# Soft deep-teal hull reflection + gentle concentric waterline ripples
		n.draw_set_transform(Vector2.ZERO, 0.34, Vector2(1.0, radii.y / maxf(radii.x, 1.0)))
		n.draw_circle(Vector2(-6, 10), radii.x * 0.88, Color(0.10, 0.20, 0.25, 0.36))
		n.draw_arc(Vector2(-4, 6), radii.x * 0.96, 0.0, TAU, 40, Color(0.76, 0.89, 0.92, 0.32), 2.0)
		n.draw_arc(Vector2(-4, 12), radii.x * 1.12, 0.0, TAU, 44, Color(0.72, 0.86, 0.90, 0.18), 1.5)
	)
	shadow_layer.add_child(n)
	n.queue_redraw()

func _refresh_chaisang_visuals() -> void:
	var resolved := bool(GameState.world_flags.get("chaisang_ganning_resolved", false))
	var ls_resolved := bool(GameState.world_flags.get("chaisang_lusu_resolved", false))
	var ls_recruited := GameState.has_hero("lusu")
	var ls_started := bool(GameState.world_flags.get("chaisang_lusu_started", false))
	if _harbor_label:
		_harbor_label.text = "✓ 水坞商航重开" if resolved else "！水坞宵禁告示"
	if _pillar_label:
		_pillar_label.text = "✓ 观潮星柱（已获天玑）" if GameState.has_star_trial(3) else "✦ 江口观潮星柱（观星）"
	if _npc_lusu:
		_npc_lusu.visible = not ls_recruited
		if _npc_lusu.visible:
			if ls_resolved or GameState.has_item("chaisang_freight_pact") or (ls_started and _find_carried_north_good() != ""):
				_npc_lusu.set_bubble("！平粜定约")
			elif resolved:
				_npc_lusu.set_bubble("！指囷商困" if not ls_started else "？破垄断策")
			elif GameState.has_item("lusu_cargo_manifest"):
				_npc_lusu.set_bubble("货单已交·商困")
			else:
				_npc_lusu.set_bubble("！米船失货")
	if _npc_boatman:
		if ChaisangFerry.can_tell_boatman():
			_npc_boatman.set_bubble("！半块船牌")
		elif ls_started and not ls_resolved and not bool(GameState.world_flags.get("chaisang_boatman_pledged", false)):
			_npc_boatman.set_bubble("！商议水运约")
		elif ls_resolved and resolved:
			_npc_boatman.set_bubble("米足航安啦")
		else:
			_npc_boatman.set_bubble("商船通航啦" if resolved else "甘侠被冤")
	if _ferry_shed_hint:
		_ferry_shed_hint.text = ChaisangFerry.shed_hint()
	var ferry_route := ChaisangFerry.route()
	if _ferry_shed_half:
		_ferry_shed_half.visible = ferry_route == "" and not bool(GameState.world_flags.get("ferry_matched", false))
	if _ferry_shed_matched:
		_ferry_shed_matched.visible = ferry_route in ["shoal_beacon", "rope_coop", "ganning_bells"]
	if _ferry_shed_lamp:
		_ferry_shed_lamp.visible = ferry_route == "shoal_beacon"
	if _ferry_shed_bell:
		_ferry_shed_bell.visible = ferry_route == "ganning_bells"
	if _npc_clerk:
		_npc_clerk.visible = not resolved
		if _npc_clerk.visible:
			_npc_clerk.set_bubble("封锁水坞")
	if _npc_lumeng_study:
		var lm_rescued := bool(GameState.world_flags.get("chaisang_lumeng_rescued", false))
		var lm_recruited := GameState.has_hero("lumeng")
		_npc_lumeng_study.visible = lm_rescued and not lm_recruited
		if _npc_lumeng_study.visible:
			var dc := GameState.lumeng_delivered_books().size()
			var has_new := _has_undelivered_book_in_bag()
			_npc_lumeng_study.set_bubble("！呈递兵书(%d/3)" % dc if has_new else "苦读兵书(%d/3)" % dc)
	if _npc_jianye_envoy:
		var wu_ready := GameState.get_faction_hero_count("wu") >= GameState.STRATEGIST_THRESHOLD
		_npc_jianye_envoy.visible = wu_ready
		if wu_ready:
			var got_letter := bool(GameState.world_flags.get("zhou_yu_letter_received", false))
			_npc_jianye_envoy.set_bubble("周公瑾静候" if got_letter else "！周瑜焦尾琴笺")

func _has_undelivered_book_in_bag() -> bool:
	var done := GameState.lumeng_delivered_books()
	for bid in GameState.LUMENG_BOOKS:
		if not done.has(bid) and GameState.has_item(bid):
			return true
	return false

func _find_carried_north_good() -> String:
	for gid in ["trade_runan_herbs", "trade_nanyang_tea", "trade_xuchang_scrolls"]:
		if GameState.has_item(gid):
			return gid
	return ""

func _on_portal_entered(portal_id: String) -> void:
	AudioManager.play_sfx("click")
	if portal_id == "enter_dock_pier":
		SceneRouter.enter_subscene("chaisang_dock_pier", Vector2(360, 560), "chaisang_main_street", Vector2(1380, 610), "SW", "chaisang_east_pier")
	elif portal_id == "exit_north_gate":
		SceneRouter.leave_subscene("overworld_map", Vector2(7295, 4585), "SW")

func _trigger_interact(id: String) -> void:
	AudioManager.play_sfx("click")
	match id:
		"harbor_notice":
			_inspect_harbor_notice()
		"ferry_shed":
			dialogue.start_dialogue(ChaisangFerry.shed())
			_refresh_chaisang_visuals()
		"chaisang_star_pillar":
			_inspect_star_pillar()
		"lusu_witness":
			_talk_lusu()
		"dock_boatman":
			_talk_boatman()
		"dock_clerk":
			_talk_clerk()
		"lumeng_study":
			_talk_lumeng_study()
		"jianye_envoy":
			_talk_jianye_envoy()

func _inspect_harbor_notice() -> void:
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	GameState.world_flags["chaisang_saw_notice"] = true
	if bool(GameState.world_flags.get("chaisang_ganning_resolved", false)):
		dialogue.start_dialogue([{
			"speaker": "{player_name}", "title": "柴桑水坞木牌", "portrait": p_lin,
			"text": "先前封锁江口的宵禁令已被撤除，米船与商旅正井然有序地停泊柴桑渡口。"
		}])
		return
	dialogue.start_dialogue([{
		"speaker": "{player_name}", "title": "水坞宵禁告示", "portrait": p_lin,
		"text": "告示称：昨夜柴桑水坞丢失两船官米，税吏已将『锦帆游侠』甘宁与三名船夫暂扣东栈桥水寨候审。一旁身着儒袍的鲁肃先生正拿着舱单眉头紧锁。"
	}])

func _talk_lusu(ask_crisis := false) -> void:
	var p_ls := "res://assets/art_han25d/portraits/lusu.webp"
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	var gn_resolved := bool(GameState.world_flags.get("chaisang_ganning_resolved", false))
	var ls_resolved := bool(GameState.world_flags.get("chaisang_lusu_resolved", false))
	var ls_started := bool(GameState.world_flags.get("chaisang_lusu_started", false))

	if ls_resolved and not GameState.has_hero("lusu"):
		_recruit_lusu_sequence()
		return

	# Preserve Gan Ning's original witness quest 100% intact when not yet given manifest!
	var needs_manifest := not gn_resolved and not GameState.has_item("lusu_cargo_manifest")
	if needs_manifest and not ls_started and not ask_crisis:
		dialogue.start_dialogue([
			{"speaker": "鲁肃", "title": "江东名士", "portrait": p_ls,
			 "text": "这位游侠请了，在下临淮鲁肃字子敬。我在柴桑筹措的救荒米船昨夜失窃，水寨税吏竟不分青红皂白扣下了素来仗义护船的甘宁壮士与几名穷苦船夫。"},
			{"speaker": "鲁肃", "title": "江东名士", "portrait": p_ls,
			 "text": "我核对过自家【鲁肃米船货单】，真正偷梁换柱运走官米、反在东栈桥卸下大批黑桶火油的，分明是一伙伪装商旅的暗脉水贼！少侠若愿东入栈桥相助，请收下这份货单作证！（此外，我自身筹粮平粜亦遭囤商挤兑，少侠稍后也可过问。）",
			 "choices": [
				{"id": "take_lusu_manifest", "label": "【甘宁案·商路查证】接下「鲁肃米船货单」，往东栈桥查验货箱！", "style": "jade"},
				{"id": "ls_ask_crisis", "label": "【独立支线·鲁肃之困】见先生眉头紧锁，莫非柴桑平粜粮仓另有难处？", "style": "crimson"},
				{"id": "leave", "label": "我先再向船夫打听两句"}
			 ]}
		])
		return

	# First-time intro to Lu Su's independent personal predicament ("柴桑·指囷平粜商路困局")
	if not ls_started:
		var gn_note := ""
		if gn_resolved:
			var m_txt := "以商契保释和平洗清甘兴霸与船夫冤屈" if String(GameState.world_flags.get("chaisang_ganning_method", "")) == "bail" else "在栈桥痛击伪商水贼夺回救荒米船"
			gn_note = "多亏{player_name}少侠当日%s，甘兴霸既已随行，水坞航道也算重开。" % m_txt
		elif needs_manifest:
			gn_note = "甘壮士的案子可稍后再议。眼前还有一桩难处。"
		else:
			gn_note = "东面水坞甘宁壮士的货单已托付少侠，此外另有一桩关乎柴桑百姓生计的急难，不知少侠可愿一听？"
		dialogue.start_dialogue([
			{"speaker": "鲁肃", "title": "江东长者 · 指囷商困", "portrait": p_ls,
			 "text": gn_note + " 实不相瞒，我此前倾家「指囷济民」、平价接济江口灾民与船夫，眼下自家粮仓将空；囤粮奸商却趁机抬高北药与糙米市价三倍，逼船夫签下高利债契！"},
			{"speaker": "{player_name}", "title": "浑仪游侠", "portrait": p_lin,
			 "text": "先生散尽家财济世，奸商反倒趁火打劫！这桩商路困局靠刀剑未必能叫粮价回稳，子敬先生意下如何破局？"},
			{"speaker": "鲁肃", "title": "江东长者 · 指囷商困", "portrait": p_ls,
			 "text": "破商帮挤兑，须断其垄断之根——【通商】可自北地运来稀缺商货（尤缺「汝南茯苓药材」）交平粜棚；【义约】可与老船夫及东栈桥船行掌柜商定联营；抑或【解囊】出资 160 两共稳期粮。全凭少侠裁度！",
			 "choices": [
				{"id": "ls_start_crisis", "label": "【应承相助】子敬先生宽心，这桩平粜商困我定帮你破局！", "style": "jade"},
				{"id": "leave", "label": "容我先巡视集市与水坞商情"}
			 ]}
		])
		return

	# Active Lu Su resolution hub — 3 genuinely distinct paths tied organically to trade & river freight!
	var north_gid := _find_carried_north_good()
	var choices: Array = []
	if north_gid != "":
		var gname := String(TradeSystem.GOODS[north_gid]["name"])
		var fair_pay := TradeSystem.get_sell_price(GameState, "chaisang", north_gid)
		choices.append({
			"id": "ls_resolve_trade__" + north_gid,
			"label": "【北药通商】交付 1 份「%s」平粜（回款 %d 两）" % [gname, fair_pay],
			"style": "jade"
		})
	if GameState.has_item("chaisang_freight_pact"):
		choices.append({
			"id": "ls_resolve_pact",
			"label": "【水运义约】呈上【柴桑水运平粜义约】共破垄断！",
			"style": "jade"
		})
	choices.append({
		"id": "ls_resolve_patron_test",
		"label": "【指囷解囊】出资 160 两买断囤商期粮（持 %d 两）" % GameState.gold,
		"style": "crimson"
	})
	if needs_manifest:
		choices.append({"id": "take_lusu_manifest", "label": "另问甘宁一案，取米船货单前去查证"})
	choices.append({"id": "ls_ask_hint", "label": "请教子敬先生：三条破局门路眼下何处最便？"})
	choices.append({"id": "leave", "label": "我再去集市与水坞筹划一番"})

	var trade_st: Dictionary = GameState.world_flags.get("trade_state", {})
	var profit_so_far := int(trade_st.get("total_profit", 0))
	var status_line := "北地商货：%s ｜ 水运平粜义约：%s ｜ 累计行商净利：%+d两" % [
		("✓ 已携【%s】" % String(TradeSystem.GOODS[north_gid]["name"])) if north_gid != "" else "○ 待运北货（槐荫药材尤俏）",
		"✓ 已签成" if GameState.has_item("chaisang_freight_pact") else ("船夫已应允，往东栈桥会船行掌柜" if bool(GameState.world_flags.get("chaisang_boatman_pledged", false)) else "○ 可先问老船夫"),
		profit_so_far
	]
	dialogue.start_dialogue([{
		"speaker": "鲁肃", "title": "江东长者 · 指囷平粜", "portrait": p_ls,
		"text": "{player_name}少侠回来了！眼下江口粮价仍紧，诸事进展：%s。不知少侠拟以何策解此商路之困？" % status_line,
		"choices": choices
	}])

func _complete_lusu_quest(method: String, delivered_good: String = "") -> void:
	GameState.world_flags["chaisang_lusu_resolved"] = true
	GameState.world_flags["chaisang_lusu_method"] = method
	var reward_payload: Dictionary = {}
	var banner := ""
	match method:
		"trade":
			var pay := TradeSystem.get_sell_price(GameState, "chaisang", delivered_good)
			GameState.remove_item(delivered_good, 1)
			reward_payload = {"gold": pay + 60, "wisdom": 6, "benevolence": 8, "exp": 80, "jp": 90, "item": "zhiqun_jade_abacus"}
			banner = "【北药通商破垄断】亲运北货抵港稳住江口市价，囤商挤兑不攻自破！获平价回款与谢仪 %d两、90 JP 及【指囷玉算】！" % (pay + 60)
		"pact":
			reward_payload = {"gold": 140, "wisdom": 5, "benevolence": 10, "exp": 80, "jp": 90, "item": "zhiqun_jade_abacus"}
			banner = "【柴桑水运平粜义约】船工与船行联营反哺义仓，江口粮价立复平稳！获银 140两、90 JP 与【指囷玉算】！"
		_:
			reward_payload = {"gold": 0, "wisdom": 4, "benevolence": 12, "exp": 85, "jp": 95, "item": "zhiqun_jade_abacus"}
			banner = "【指囷解囊 · 仁厚识势】买断囤商期粮并立下长远平粜之规！获 95 JP 与【指囷玉算】！"

	if GameState.claim_reward_once("chaisang_lusu_quest_reward", reward_payload):
		AudioManager.play_sfx("fanfare")
		hud.show_toast(banner)
	_recruit_lusu_sequence()

func _recruit_lusu_sequence() -> void:
	var p_ls := "res://assets/art_han25d/portraits/lusu.webp"
	var p_gn := "res://assets/art_han25d/portraits/ganning.webp"
	var method := String(GameState.world_flags.get("chaisang_lusu_method", "trade"))
	# Once recruited the witness leaves the market. Preserve the noncombat route.
	var handed_manifest := false
	if not GameState.world_flags.get("chaisang_ganning_resolved", false) and not GameState.has_item("lusu_cargo_manifest"):
		handed_manifest = GameState.claim_reward_once("collect_lusu_manifest", {"item": "lusu_cargo_manifest", "wisdom": 3})
	GameState.recruit_hero("lusu")
	GameState.save_autosave()
	_refresh_chaisang_visuals()

	var praise := "少侠亲走南北官道、以实打实的北地商货当场击穿囤商垄断，既懂生财通商之道，又不忘济世初心，实在令鲁肃大开眼界！" if method == "trade" else ("少侠不费一兵一卒，居中撮合老船夫与水坞船行立下公道义约，此等和衷共济的外交手腕正合江东所求！" if method == "pact" else "少侠轻财重义且深明『济民必立长法』之理，与我鲁子敬志趣相投！")
	var lines: Array = [
		{"speaker": "鲁肃", "title": "东吴名士 · 江东长者", "portrait": p_ls,
		 "text": "%s {player_name}兄，柴桑义仓既已安稳运转，鲁肃愿携青竹筹简随君同行！临阵之际我虽非冲锋猛将，却能以「指囷济军」为周身三格同袍源源补足气血内力，以「和衷调停」折挫敌锋，更有「敦厚长者」助全队战后与行商皆添丰利！" % praise}
	]
	if handed_manifest:
		lines.append({"speaker": "鲁肃", "title": "米船失货", "portrait": p_ls,
			"text": "还有一件事。甘兴霸替我护船，反被诬作米贼。这份米船货单你先收好（智 +3），咱们去东栈桥查查那几只火油箱。"})
	if GameState.has_hero("ganning"):
		lines.append({
			"speaker": "甘宁", "title": "东吴名将", "portrait": p_gn,
			"text": "哈哈哈哈！太痛快了，子敬先生也肯出山同行啦！往后俺在前头连放「百骑劫营」耗尽内力，全指望先生在后头一招「指囷济军」给俺续满气力继续冲！"
		})
	var wu_now := GameState.get_faction_hero_count("wu")
	var wu_hint := "柴桑江口已现「建业水师急使」，似携周公瑾亲笔琴笺而来。" if wu_now >= GameState.STRATEGIST_THRESHOLD else "（当前东吴归位 %d/3）" % wu_now
	lines.append({
		"speaker": "旁白", "title": "名将归位 · 柴桑常开", "portrait": p_ls,
		"text": "【鲁肃】已加入队伍！（初始 110 JP，被动「敦厚长者」使战后银两 +25%、跨城售外地商货每份 +4 两；可在「队伍」页调整出战阵容。）" + wu_hint
	})
	dialogue.start_dialogue(lines)

func _talk_boatman() -> void:
	var p_b := "res://assets/art_han25d/portraits/elder_zhou.webp"
	var gn_done := bool(GameState.world_flags.get("chaisang_ganning_resolved", false))
	var ls_started := bool(GameState.world_flags.get("chaisang_lusu_started", false))
	var ls_done := bool(GameState.world_flags.get("chaisang_lusu_resolved", false))

	if ls_started and not ls_done and not bool(GameState.world_flags.get("chaisang_boatman_pledged", false)):
		var b_choices: Array = [
			{"id": "boatman_pledge_pact", "label": "【应允传话】一言为定！我这便去东栈桥找水坞船行掌柜商议联营义约！", "style": "jade"}
		]
		if ChaisangFerry.can_tell_boatman():
			b_choices.append({"id": "ferry_tell_boatman", "label": "递上合拢的杉木船牌与阿远寄回的清欠票", "style": "jade"})
		b_choices.append({"id": "leave", "label": "我先记下船工们的难处"})
		var b_lines: Array = [
			{"speaker": "柴桑老船夫", "title": "江口船工", "portrait": p_b,
			 "text": "少侠是为鲁大善人被粮行囤商挤兑的事来的？哼，那帮奸商把米价抬到天上，还逼咱船工签卖身契！鲁先生平素待咱仁至义尽——只要东边「水坞船行掌柜」肯保咱船工足额工钱、把银鱼北运的盈余拨一成补贴平粜米船，俺和弟兄们愿半价替义仓跑船！",
			 "choices": b_choices}
		]
		dialogue.start_dialogue(b_lines)
		return

	if ls_done:
		GameState.heal_party_full()
		var lines_ls: Array = [{
			"speaker": "柴桑老船夫", "title": "江口船工", "portrait": p_b,
			"text": "托{player_name}少侠和鲁先生的福，奸商挤兑彻底泡汤，江口米价稳下来、北运银鱼的活计也红火得很！快喝碗热姜茶歇歇脚！（全队气血与内力已回满）"
		}]
		_append_ferry_boatman_hook(lines_ls, p_b)
		dialogue.start_dialogue(lines_ls)
	elif gn_done:
		GameState.heal_party_full()
		var lines_gn: Array = [{
			"speaker": "柴桑老船夫", "title": "江口船工", "portrait": p_b,
			"text": "甘大侠和兄弟们都放出来啦！多谢{player_name}少侠替咱水乡撑腰，快喝碗热姜茶驱驱江风！对了，鲁先生这几日正被江口囤粮奸商刁难，少侠有空不妨去问问。（全队气血与内力已回满）"
		}]
		_append_ferry_boatman_hook(lines_gn, p_b)
		dialogue.start_dialogue(lines_gn)
	else:
		var lines_base: Array = [{
			"speaker": "柴桑老船夫", "title": "江口船工", "portrait": p_b,
			"text": "甘宁大侠前阵子才帮咱穷船工赶跑强收过江钱的恶霸，怎么可能偷鲁大善人的救荒米！俺亲眼看见东栈桥那帮外乡伪商半夜抬了好多闻着刺鼻的『火油桶』上岸，少侠快去瞧瞧！"
		}]
		_append_ferry_boatman_hook(lines_base, p_b)
		dialogue.start_dialogue(lines_base)

func _append_ferry_boatman_hook(lines: Array, p_b: String) -> void:
	if GameState.claimed_rewards.has("chaisang_ferry_thanks"):
		var rline := ChaisangFerry.boatman_revisit_line()
		if rline != "":
			lines.append({"speaker": "柴桑老船夫", "title": "江口船工", "portrait": p_b, "text": rline})
	if ChaisangFerry.can_tell_boatman():
		lines[lines.size() - 1]["choices"] = [
			{"id": "ferry_tell_boatman", "label": "递上合拢的杉木船牌与阿远寄回的清欠票", "style": "jade"},
			{"id": "leave", "label": "暂且告辞"}
		]

func _talk_clerk() -> void:
	var p_c := "res://assets/art_han25d/portraits/merchant_chen.webp"
	dialogue.start_dialogue([{
		"speaker": "水寨税吏", "title": "柴桑税官", "portrait": p_c,
		"text": "哼！锦帆游侠甘宁平日桀骜不驯，失了米船不抓他抓谁？除非你能拿出两船舱单与赃物铁证，再请鲁子敬先生当面具保，否则休想叫我放人！"
	}])

func _inspect_star_pillar() -> void:
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	if GameState.has_star_trial(3):
		dialogue.start_dialogue([{
			"speaker": "{player_name}", "title": "柴桑观潮星柱", "portrait": p_lin,
			"text": "石柱底座的水师星匣已开启，【星碑拓片·天玑】与【江东轻鳞甲】均已妥善收妥。"
		}])
		return
	var choices: Array = [
		{"id": "tianji_ans_correct", "label": "【江潮辨星】斗柄指南天下皆夏，主司水陆时衡第三星乃「天玑」！", "style": "jade"}
	]
	if GameState.has_hero("ganning"):
		choices.append({"id": "tianji_ans_ganning", "label": "【甘宁指潮】兴霸熟谙长江夜航斗柄方位，立时拨正星柱刻环！", "style": "crimson"})
	choices.append({"id": "tianji_ans_wrong", "label": "试拨刻环：「斗柄指南为冬 · 第三星为玉衡」"})
	choices.append({"id": "leave", "label": "先观察一番江面再说"})
	dialogue.start_dialogue([
		{"speaker": "{player_name}", "title": "江口观潮星柱 · 星位之试", "portrait": p_lin,
		 "text": "江堤石柱刻着古代江东夜航北斗星诀：『斗柄指东天下皆春；那么斗柄指南对应何季？又，承天枢、天璇之后主司水陆时衡之北斗第三星何名？』柱底暗格隐隐透出青铜拓纹与鳞甲光泽。",
		 "choices": choices}
	])

func _talk_lumeng_study() -> void:
	var p_lm := "res://assets/art_han25d/portraits/lumeng.webp"
	var done := GameState.lumeng_delivered_books()
	var cnt := done.size()
	if cnt >= 3 and not GameState.has_hero("lumeng"):
		_complete_lumeng_recruitment()
		return

	var choices: Array = []
	var missing_hints: Array[String] = []
	for bid in GameState.LUMENG_BOOKS:
		var book_name := String(DataRegistry.get_item(bid).name)
		if done.has(bid):
			continue
		if GameState.has_item(bid):
			choices.append({
				"id": "lm_deliver__" + bid,
				"label": "【赠阅兵书】将【%s】交给吕蒙研读（当前进度 %d/3 → %d/3）" % [book_name, cnt, cnt + 1],
				"style": "jade"
			})
		else:
			missing_hints.append("・【%s】：%s" % [book_name, GameState.LUMENG_BOOKS[bid].where])
	choices.append({"id": "leave", "label": "子明兄安心苦读，我再去九州寻访余卷"})

	var stage_line := ""
	if cnt == 0:
		stage_line = "（吕蒙正对着空白竹简皱眉抓耳）{player_name}兄来了！从前不曾系统读过兵书，起初翻阅实觉晦涩；可想到沙洲险些丧命，我绝不肯再做只凭蛮力的『吴下阿蒙』！"
	elif cnt == 1:
		stage_line = "（吕蒙已端坐案前工整抄注，神色沉稳了许多）{player_name}兄！读完第一卷兵书后，我才发觉过去行军布阵竟有那么多疏漏，如今只觉豁然开朗——还差两卷兵书便能融会贯通！"
	else:
		stage_line = "（吕蒙执笔圈点地图，眉宇间已有大将沉着气象）{player_name}兄！两卷兵书互相印证，我已隐约悟出『白衣渡江』奇正破甲之理！只要再集齐最后一卷兵书，吕蒙定以脱胎换骨之姿随兄台出征！"

	var hint_tail := ("\n\n尚缺兵书线索：\n" + "\n".join(missing_hints)) if not missing_hints.is_empty() else "\n\n余下兵书都带来了，愿借我一读吗？"
	dialogue.start_dialogue([{
		"speaker": "吕蒙", "title": "柴桑苦读（兵书 %d/3）" % cnt, "portrait": p_lm,
		"text": stage_line + hint_tail,
		"choices": choices
	}])

func _deliver_lumeng_book(book_id: String) -> void:
	var p_lm := "res://assets/art_han25d/portraits/lumeng.webp"
	var done := GameState.lumeng_delivered_books()
	if GameState.has_hero("lumeng") or not GameState.LUMENG_BOOKS.has(book_id) or done.has(book_id) or not GameState.has_item(book_id):
		return
	GameState.remove_item(book_id, 1)
	done.append(book_id)
	GameState.world_flags["lumeng_delivered_books"] = done
	GameState.claim_reward_once("lumeng_book_study_" + book_id, {"wisdom": 3, "jp": 25})
	_refresh_chaisang_visuals()

	var reflection := ""
	match book_id:
		"book_sunzi_scroll":
			reflection = "吕蒙展卷细读《孙子十三篇残卷》，击节叹道：「『攻其无备，出其不意』！原来破坚城重盾并非靠硬拼蛮力，而是要先察虚实！多谢{player_name}兄赐书（智+3 · 全队 25 JP）！」"
		"book_river_tides":
			reflection = "吕蒙对着《江防潮信图志》反复比划江势：「妙极！竟连暗礁子午潮差都标得一清二楚——若借夜雾涨潮暗渡奇兵，重防之敌亦措手不及！（智+3 · 全队 25 JP）」"
		_:
			reflection = "吕蒙捧读《六韬奇正抄本》，神情越发沉静：「『以正合，以奇胜』！进可奇锋破甲，退可严阵固守，我终于明白攻守节度之妙！（智+3 · 全队 25 JP）」"

	if done.size() >= 3:
		_complete_lumeng_recruitment(reflection)
	else:
		AudioManager.play_sfx("click")
		GameState.save_autosave()
		dialogue.start_dialogue([{
			"speaker": "吕蒙", "title": "勤学精进（兵书 %d/3）" % done.size(), "portrait": p_lm,
			"text": reflection + "\n\n（当前已研读 %d/3 卷兵书；待三卷齐备，吕蒙即脱胎换骨正式入队！随时可再回柴桑江口寻访。）" % done.size()
		}])

func _complete_lumeng_recruitment(last_reflection: String = "") -> void:
	GameState.world_flags["chaisang_lumeng_resolved"] = true
	var rw := {"gold": 160, "wisdom": 8, "courage": 6, "exp": 90, "jp": 100, "item": "baiyi_tactics_manual"}
	if GameState.claim_reward_once("chaisang_lumeng_oath_reward", rw):
		AudioManager.play_sfx("fanfare")
		hud.show_toast("【士别三日 · 刮目相看】吕蒙读毕三卷兵书正式归心入队！获【白衣兵法囊】与 100 JP！")

	GameState.recruit_hero("lumeng")
	GameState.save_autosave()
	_refresh_chaisang_visuals()

	var p_lm := "res://assets/art_han25d/portraits/lumeng.webp"
	var p_ls := "res://assets/art_han25d/portraits/lusu.webp"
	var lines: Array = []
	if last_reflection != "":
		lines.append({"speaker": "吕蒙", "title": "三卷贯通 · 刮目相看", "portrait": p_lm, "text": last_reflection})
	lines.append({
		"speaker": "吕蒙", "title": "白衣学将 · 东吴名将", "portrait": p_lm,
		"text": "{player_name}兄！《孙子》明虚实、《图志》通江潮、《六韬》定奇正，三卷兵书合而为一，吕蒙如今已非昔日沙洲莽夫！请收下我亲手批注的【白衣兵法囊】，自今日起愿执白衣儒将刀随兄台纵横九州！"
	})
	if GameState.has_hero("lusu"):
		lines.append({
			"speaker": "鲁肃", "title": "江东长者", "portrait": p_ls,
			"text": "哈哈哈哈！子明如今谈兵论势沉稳如渊，真乃『士别三日，即更刮目相待』！我江东得你这般文武兼修之将，何愁大事不成！"
		})
	var wu_cnt := GameState.get_faction_hero_count("wu")
	var wu_extra := "\n\n★ 东吴三英并聚柴桑！江口集市已现「建业水师急使」，似携周公瑾亲笔琴笺而来。" if wu_cnt >= GameState.STRATEGIST_THRESHOLD else "（当前东吴归位 %d/3）" % wu_cnt
	lines.append({
		"speaker": "旁白", "title": "名将归位 · 刮目相看", "portrait": p_lm,
		"text": "【吕蒙】已加入队伍！（初始 120 JP，擅「白衣渡江」无视防御，被动「刮目相看」随习得技能数成长属性。）" + wu_extra
	})
	dialogue.start_dialogue(lines)

func _talk_jianye_envoy() -> void:
	var p_ev := "res://assets/art_han25d/portraits/courier_ashun.webp"
	if bool(GameState.world_flags.get("zhou_yu_letter_received", false)):
		dialogue.start_dialogue([{
			"speaker": "建业水师急使", "title": "东吴周都督信使", "portrait": p_ev,
			"text": "【建业焦尾琴笺】已交由{player_name}阁下收妥！周公瑾都督赞叹甘宁、鲁肃、吕蒙三英齐聚，静候阁下日后顺江东进建业水师大营共议破暗脉大计。"
		}])
		return
	GameState.world_flags["zhou_yu_letter_received"] = true
	if GameState.claim_reward_once("wu_zhou_yu_lead_letter", {"item": "zhou_yu_qin_letter", "wisdom": 4, "jp": 40}):
		AudioManager.play_sfx("fanfare")
		hud.show_toast("【东吴高阶线索】获【建业焦尾琴笺】（智+4 · 40 JP），周瑜静候建业水师大营！")
	GameState.save_story_checkpoint()
	_refresh_chaisang_visuals()
	dialogue.start_dialogue([
		{"speaker": "建业水师急使", "title": "东吴周都督信使", "portrait": p_ev,
		 "text": "阁下便是名动荆吴的{player_name}少侠？奉建业周瑜周公瑾都督急令特来柴桑呈递【建业焦尾琴笺】！"},
		{"speaker": "建业水师急使", "title": "周瑜亲笔琴笺", "portrait": p_ev,
		 "text": "笺上墨迹清雅：『闻君于柴桑雪锦帆之冤、助子敬稳平粜、启子明折节通兵，东吴三英咸归心焉。江东潮信将变，司天残仪之影已近赤壁水寨；瑜方镇守建业未敢轻离，特备焦尾雅席静候君携三英东来，共论破局大策。』"},
		{"speaker": "旁白", "title": "建业琴笺入手", "portrait": p_ev,
		 "text": "已收妥【建业焦尾琴笺】！待他日水路东通建业，便可携江东同袍赴水师大营与周公瑾共商大局。"}
	])

func _on_dialogue_choice(choice_id: String) -> void:
	if choice_id.begins_with("ferry_"):
		ChaisangFerry.choose(self, choice_id)
		_refresh_chaisang_visuals()
		return
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	if choice_id == "take_lusu_manifest":
		if GameState.claim_reward_once("collect_lusu_manifest", {"item": "lusu_cargo_manifest", "wisdom": 3}):
			AudioManager.play_sfx("fanfare")
			_refresh_chaisang_visuals()
			hud.show_toast("获得【鲁肃米船货单】（智 +3），可向东前往「柴桑水坞栈桥」查验货箱！")
	elif choice_id == "ls_ask_crisis":
		_talk_lusu(true)
	elif choice_id == "ls_start_crisis":
		GameState.world_flags["chaisang_lusu_started"] = true
		hud.refresh()
		_refresh_chaisang_visuals()
		hud.show_toast("已接鲁肃商路之托：可运北货抵港、联结老船夫与船行签义约，或出资共稳米市！")
	elif choice_id == "boatman_pledge_pact":
		GameState.world_flags["chaisang_boatman_pledged"] = true
		GameState.add_virtues(0, 3, 0)
		_refresh_chaisang_visuals()
		hud.show_toast("老船夫愿半价替义仓跑船（仁 +3）！速往东面「柴桑水坞栈桥」与船行掌柜商定联营义约！")
	elif choice_id.begins_with("ls_resolve_trade__"):
		var gid := choice_id.substr("ls_resolve_trade__".length())
		if GameState.has_item(gid):
			_complete_lusu_quest("trade", gid)
		else:
			hud.show_toast("行囊中暂未携带该北地商货。")
	elif choice_id == "ls_resolve_pact":
		if GameState.has_item("chaisang_freight_pact"):
			_complete_lusu_quest("pact")
	elif choice_id == "ls_resolve_patron_test":
		if GameState.gold < 160:
			hud.show_toast("银两不足（需 160 两，亦可通商运货或签水运义约零花费破局）。")
		else:
			var p_ls := "res://assets/art_han25d/portraits/lusu.webp"
			dialogue.start_dialogue([{
				"speaker": "鲁肃", "title": "仁厚与识势之问", "portrait": p_ls,
				"text": "少侠愿与鲁肃同解私囊 160 两买断囤商期粮，这份豪情令人动容。然我有一问相询：若只凭你我二人反复自掏腰包填补米价，囤商明年卷土重来，又该如何令江口百姓长久安稳？",
				"choices": [
					{"id": "ls_patron_pass", "label": "【济世立制】今日解囊应急，明日即以船行联营与南北通商定平粜长规，令民自食其力！", "style": "jade"},
					{"id": "ls_patron_fail", "label": "大不了明年再多凑些银钱施舍便是"}
				]
			}])
	elif choice_id == "ls_patron_pass":
		if GameState.gold >= 160:
			GameState.gold -= 160
			_complete_lusu_quest("patron")
	elif choice_id == "ls_patron_fail":
		hud.show_toast("鲁肃温声摇头：「救急可凭义气，安民须靠商路与长策，少侠不妨再思。」")
	elif choice_id == "ls_ask_hint":
		hud.show_toast("破局三途：①带1份北地商货（如槐荫茯苓药材）交鲁肃；②先找老船夫再去东栈桥找船行掌柜签义约；③出资160两并答长策之问。")
	elif choice_id == "tianji_ans_correct" or choice_id == "tianji_ans_ganning":
		var rubbing := "" if GameState.has_item("star_rubbing_3") else "【星碑拓片·天玑】、"
		if GameState.complete_star_trial(3, {"wisdom": 2, "courage": 2}):
			AudioManager.play_sfx("fanfare")
			_refresh_chaisang_visuals()
			var extra_gn := "甘宁笑着一拍石柱：「哈哈，走惯了长江夜船哪能认错夏夜斗柄！」" if choice_id == "tianji_ans_ganning" else "石环咔哒契合，江风拂过星纹！"
			dialogue.start_dialogue([{
				"speaker": "{player_name}", "title": "天玑观潮 · 试炼完成", "portrait": p_lin,
				"text": extra_gn + "暗格开启，获得" + rubbing + "【江东轻鳞甲】（防+7、血+20、速+8）与 30 JP！"
			}])
	elif choice_id.begins_with("lm_deliver__"):
		var bid := choice_id.substr("lm_deliver__".length())
		_deliver_lumeng_book(bid)
	elif choice_id == "tianji_ans_wrong":
		hud.show_toast("石环未动：春夏秋冬顺行东南西北，第三星并非玉衡，不妨再试！")
