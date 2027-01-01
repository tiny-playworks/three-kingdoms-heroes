extends ExplorationScene

# Chaisang Sub-Scene #2: Chaisang Dock Pier (柴桑 · 水坞栈桥)
# Distinct Maritime Dilemma for Gan Ning (甘宁 · 锦帆水侠) — NOT copying Wei/Shu templates:
#   1. Inspect suspicious fire-oil cargo crates (oil_crate_spot) -> uncover 【暗脉火油货票】 (fake_oil_seal)
#   2. Resolve via TWO genuinely distinct paths:
#      - Path A (水坞夜袭 · 火油桶互动战棋): Fight beside controllable Guest Ally Gan Ning in `chaisang_dock`
#        battle featuring real interactive Fire-Oil Barrels & Gan Ning's `timeline_steal` (百骑劫营)!
#      - Path B (商契保释 · 鲁肃具保): Present BOTH maritime documents (`lusu_cargo_manifest` + `fake_oil_seal`)
#        with `智>=12` or `仁>=12` to invoke Lu Su's merchant guarantee and clear Gan Ning peacefully!
#   3. Post-resolution: Gan Ning joins as Wu's 1st hero (`wu: 1/3`, NO premature Zhou Yu senior trigger!),
#      key-node Autosave fires cleanly, and Dock Quartermaster opens 【锦帆铜铃】 shop + free rest!

const ChaisangFerry := preload("res://scripts/world/chaisang_ferry.gd")
const RAILING_SPOT := Vector2(760, 416)
const CART_SPOT := Vector2(545, 488)

var _npc_ganning: CharacterActor
var _npc_smuggler: CharacterActor
var _npc_quartermaster: CharacterActor
var _npc_lumeng: CharacterActor
var _crate_label: Label
var _tide_label: Label
var _ferry_railing_hint: Label
var _ferry_cart_hint: Label
var _beacon_glow: Sprite2D
var _ferry_railing_half: Sprite2D
var _ferry_railing_lamp: Sprite2D
var _ferry_railing_chimes: Sprite2D

func _get_default_spawn() -> Vector2:
	return Vector2(360, 560)

func _build_scene() -> void:
	map_bounds = Rect2(200, 260, 1140, 520)
	extra_camera_margin_right = 200
	extra_camera_margin_bottom = 220
	hud.set_scene_title("柴桑 · 水坞栈桥")

	# Seamless Yangtze river continuation beyond 1561x972 so moored boats float cleanly in open river water
	var water_bg := ColorRect.new()
	water_bg.position = Vector2(0, 0)
	water_bg.size = Vector2(1800, 1180)
	water_bg.color = Color(0.208, 0.342, 0.398, 1.0)
	water_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ground_layer.add_child(water_bg)

	var bg := Sprite2D.new()
	bg.texture = load("res://assets/art_han25d/scenes/chaisang_dock_battle_ground.webp")
	bg.centered = false
	bg.scale = Vector2(1.22, 1.35)
	ground_layer.add_child(bg)

	# Soft gradient feathers on bottom & east water edges so texture merges invisibly into water_bg
	var dwg := Gradient.new()
	dwg.offsets = PackedFloat32Array([0.0, 1.0])
	dwg.colors = PackedColorArray([Color(0.208, 0.342, 0.398, 0.0), Color(0.208, 0.342, 0.398, 1.0)])
	var btex := GradientTexture2D.new()
	btex.gradient = dwg
	btex.width = 4
	btex.height = 64
	btex.fill = GradientTexture2D.FILL_LINEAR
	btex.fill_from = Vector2(0.0, 0.0)
	btex.fill_to = Vector2(0.0, 1.0)
	var bfade := Sprite2D.new()
	bfade.texture = btex
	bfade.centered = false
	bfade.position = Vector2(0, 918)
	bfade.scale = Vector2(1568.0 / 4.0, 58.0 / 64.0)
	ground_layer.add_child(bfade)

	var rtex := GradientTexture2D.new()
	rtex.gradient = dwg
	rtex.width = 64
	rtex.height = 4
	rtex.fill = GradientTexture2D.FILL_LINEAR
	rtex.fill_from = Vector2(0.0, 0.0)
	rtex.fill_to = Vector2(1.0, 0.0)
	var rfade := Sprite2D.new()
	rfade.texture = rtex
	rfade.centered = false
	rfade.position = Vector2(1508, 0)
	rfade.scale = Vector2(58.0 / 64.0, 980.0 / 4.0)
	ground_layer.add_child(rfade)

	# Modular Riverside Dock Props (grain carts, stone railings, lanterns, suspicious oil crates)
	add_iso_prop("grain_cart", Vector2(540, 445), 0.66, make_iso_diamond(Vector2(540, 428), 64.0, 38.0))
	add_spot_interactable("ferry_cart", CART_SPOT, 52.0)
	_ferry_cart_hint = add_plaque_label("", CART_SPOT + Vector2(0, 36), 14)
	_ferry_cart_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ferry_railing_art := add_iso_prop("stone_railing", Vector2(760, 385), 0.62, make_iso_diamond(Vector2(730, 368), 62.0, 24.0))
	# Half plaque under the old rope and the route-specific lights are visual
	# overlays only. Keep the existing railing interaction and collision authority.
	if ferry_railing_art:
		_ferry_railing_half = add_iso_prop("ferry_ship_tally_half_b", Vector2(-10, -50), 0.58, PackedVector2Array(), ferry_railing_art)
		_ferry_railing_lamp = add_iso_prop("ferry_guidance_lantern", Vector2(-10, -177), 0.60, PackedVector2Array(), ferry_railing_art)
		_ferry_railing_chimes = add_iso_prop("ferry_bronze_chimes", Vector2(-103, -163), 0.58, PackedVector2Array(), ferry_railing_art)
	add_spot_interactable("ferry_railing", RAILING_SPOT, 50.0)
	_ferry_railing_hint = add_plaque_label("", RAILING_SPOT + Vector2(0, 36), 14)
	_ferry_railing_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Align the old route glow with the new lamp flame rather than the pillar foot.
	_beacon_glow = _make_beacon_glow(Vector2(754, 298))
	_beacon_glow.scale = Vector2.ONE * 0.46
	add_iso_prop("stone_lantern", Vector2(465, 625), 0.60, make_iso_diamond(Vector2(465, 616), 24.0, 24.0))
	var oil_crate_spot_art := add_iso_prop("dock_cargo", Vector2(985, 625), 0.48, make_iso_diamond(Vector2(985, 612), 54.0, 44.0))
	_crate_label = add_plaque_label("？可疑火油货箱", Vector2(985, 495), 14, Color(1.0, 0.72, 0.34))
	_crate_label.hide()
	add_spot_interactable("oil_crate_spot", Vector2(985, 625), 95.0)
	interactables.back().silhouette = oil_crate_spot_art

	# Tide-Marker Exploration Spot (Lu Meng Scroll #2: 江防潮信图志!)
	var tide_marker_spot_art := add_iso_prop("courier_signpost", Vector2(575, 650), 0.70, make_iso_diamond(Vector2(575, 640), 20.0, 16.0))
	_tide_label = add_plaque_label("✦ 柴桑潮信木桩（勘水志）", Vector2(575, 536), 13, Color(0.68, 0.94, 1.0))
	_tide_label.hide()
	add_spot_interactable("tide_marker_spot", Vector2(575, 650), 92.0)
	interactables.back().silhouette = tide_marker_spot_art

	# R28 Formal Black-Awning Rice Boat floating squarely in the Yangtze river off the southern pier edge
	_add_water_mooring_ripples(Vector2(1055, 962), Vector2(168, 42))
	add_iso_prop("chaisang_rice_boat", Vector2(1055, 958), 0.72, PackedVector2Array())

	add_plaque_label("⬅ 离开水坞栈桥 · 返回柴桑江口集市", Vector2(320, 710), 16, Color(1.0, 0.94, 0.70), ground_layer)
	add_portal("exit_to_chaisang", Rect2(210, 515, 120, 125), "柴桑江口集市")

	# NPCs (Reused real B2 candidates, explicitly documented in ASSET_TRACKER.md)
	_npc_ganning = add_npc("ganning", "锦帆水侠·甘宁", "res://assets/art_han25d/chars/ganning/idle_SW.webp", Vector2(665, 535), "", "SW", 0.49)
	_npc_smuggler = add_npc("smuggler_captain", "伪商水贼督领", "res://assets/art_han25d/chars/smuggler_captain/idle_SW.webp", Vector2(885, 475), "", "SW", 0.48)
	_npc_quartermaster = add_npc("dock_quartermaster", "水坞船行掌柜", "res://assets/art_han25d/chars/merchant_chen/idle_SW.webp", Vector2(1075, 485), "", "SW", 0.47)
	_npc_lumeng = add_npc("lumeng", "江东少将·吕蒙", "res://assets/art_han25d/chars/lumeng/idle_SW.webp", Vector2(1195, 570), "", "SW", 0.48)

	_refresh_pier_visuals()
	call_deferred("_check_post_battle_oath")

func _make_beacon_glow(pos: Vector2) -> Sprite2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color(1.0, 0.88, 0.46, 0.64), Color(0.98, 0.68, 0.24, 0.26), Color(0.98, 0.60, 0.18, 0.0)])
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
	if player:
		var free_ui := not dialogue.is_open() and not hud.is_modal_open()
		if _ferry_railing_hint:
			_ferry_railing_hint.visible = player.position.distance_to(RAILING_SPOT) < 135.0 and free_ui
		if _ferry_cart_hint:
			_ferry_cart_hint.visible = player.position.distance_to(CART_SPOT) < 135.0 and free_ui

func _add_water_mooring_ripples(center: Vector2, radii: Vector2) -> void:
	var n := Node2D.new()
	n.position = center
	n.z_index = 1
	n.draw.connect(func():
		n.draw_set_transform(Vector2.ZERO, 0.34, Vector2(1.0, radii.y / maxf(radii.x, 1.0)))
		n.draw_circle(Vector2(-6, 10), radii.x * 0.88, Color(0.09, 0.18, 0.23, 0.36))
		n.draw_arc(Vector2(-4, 6), radii.x * 0.96, 0.0, TAU, 40, Color(0.74, 0.88, 0.92, 0.32), 2.0)
		n.draw_arc(Vector2(-4, 12), radii.x * 1.12, 0.0, TAU, 44, Color(0.70, 0.84, 0.90, 0.18), 1.5)
	)
	shadow_layer.add_child(n)
	n.queue_redraw()

func _check_post_battle_oath() -> void:
	if bool(GameState.world_flags.get("chaisang_lumeng_battle_won", false)) and not bool(GameState.world_flags.get("chaisang_lumeng_rescued", false)):
		_complete_lumeng_rescue("fight")
	elif bool(GameState.world_flags.get("chaisang_dock_cleared", false)) and not bool(GameState.world_flags.get("chaisang_ganning_resolved", false)):
		_complete_ganning_oath("raid")

func _refresh_pier_visuals() -> void:
	var resolved := bool(GameState.world_flags.get("chaisang_ganning_resolved", false))
	var recruited := GameState.has_hero("ganning")
	var lm_rescued := bool(GameState.world_flags.get("chaisang_lumeng_rescued", false))
	if _crate_label:
		_crate_label.text = "✓ 伪商赃物已查封" if (resolved or GameState.has_item("fake_oil_seal")) else "？可疑火油货箱"
	if _tide_label:
		_tide_label.text = "✓ 潮信木桩（已得图志）" if GameState.claimed_rewards.has("collect_book_river_tides") else "✦ 柴桑潮信木桩（勘水志）"
	if _ferry_railing_hint:
		_ferry_railing_hint.text = ChaisangFerry.railing_hint()
	if _ferry_cart_hint:
		_ferry_cart_hint.text = ChaisangFerry.cart_hint()
	if _beacon_glow:
		_beacon_glow.visible = ChaisangFerry.has_beacon_glow()
	var ferry_route := ChaisangFerry.route()
	if _ferry_railing_half:
		_ferry_railing_half.visible = ferry_route == "" and not bool(GameState.world_flags.get("ferry_matched", false))
	if _ferry_railing_lamp:
		_ferry_railing_lamp.visible = ChaisangFerry.has_beacon_glow()
	if _ferry_railing_chimes:
		_ferry_railing_chimes.visible = ferry_route == "ganning_bells"
	if _npc_ganning:
		_npc_ganning.visible = not recruited
		if _npc_ganning.visible:
			_npc_ganning.set_bubble("！锦帆蒙冤")
	if _npc_smuggler:
		_npc_smuggler.visible = not resolved and not bool(GameState.world_flags.get("chaisang_dock_cleared", false))
		if _npc_smuggler.visible:
			_npc_smuggler.set_bubble("看守火油")
	if _npc_lumeng:
		_npc_lumeng.visible = not lm_rescued
		if _npc_lumeng.visible:
			_npc_lumeng.set_bubble("！沙洲受困")
	if _npc_quartermaster:
		var ls_wait_pact := bool(GameState.world_flags.get("chaisang_lusu_started", false)) and not bool(GameState.world_flags.get("chaisang_lusu_resolved", false)) and not GameState.has_item("chaisang_freight_pact")
		if ls_wait_pact and bool(GameState.world_flags.get("chaisang_boatman_pledged", false)):
			_npc_quartermaster.set_bubble("！商定水运义约")
		elif bool(GameState.world_flags.get("chaisang_lusu_resolved", false)):
			_npc_quartermaster.set_bubble("平粜通商·补给")
		else:
			_npc_quartermaster.set_bubble("锦帆铜铃·补给" if resolved else "愁眉不展")

func _on_portal_entered(portal_id: String) -> void:
	if portal_id == "exit_to_chaisang":
		AudioManager.play_sfx("click")
		SceneRouter.leave_subscene("chaisang_main_street", Vector2(1380, 610), "SW")

func _trigger_interact(id: String) -> void:
	AudioManager.play_sfx("click")
	match id:
		"ferry_railing":
			dialogue.start_dialogue(ChaisangFerry.railing())
			_refresh_pier_visuals()
		"ferry_cart":
			dialogue.start_dialogue(ChaisangFerry.cart())
			_refresh_pier_visuals()
		"oil_crate_spot":
			_inspect_oil_crates()
		"ganning":
			_talk_ganning()
		"smuggler_captain":
			_talk_smuggler()
		"dock_quartermaster":
			_talk_quartermaster()
		"tide_marker_spot":
			_inspect_tide_marker()
		"lumeng":
			_talk_lumeng_trapped()

func _can_resolve_by_bail() -> bool:
	return GameState.has_item("lusu_cargo_manifest") and GameState.has_item("fake_oil_seal") and (GameState.wisdom >= 12 or GameState.benevolence >= 12)

func _inspect_oil_crates() -> void:
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	if GameState.has_item("fake_oil_seal"):
		dialogue.start_dialogue([{
			"speaker": "{player_name}", "title": "水坞火油货箱", "portrait": p_lin,
			"text": "货箱里的【暗脉火油货票】已掌握在手，铁证如山！"
		}])
		return
	if GameState.claim_reward_once("collect_fake_oil_seal", {"item": "fake_oil_seal", "wisdom": 4}):
		AudioManager.play_sfx("fanfare")
		_refresh_pier_visuals()
		hud.show_toast("查获【暗脉火油货票】（智 +4）！伪商嫁祸甘宁之真相水落石出！")
		dialogue.start_dialogue([{
			"speaker": "{player_name}", "title": "水坞货箱勘验", "portrait": p_lin,
			"text": "掀开油布，里头哪是什么官米，分明是一桶桶猛烈火油与夹层里的【暗脉火油货票】！若同时握有鲁肃的米船货单，即可当堂具保平反；若开战亦可引爆栈桥上的火油桶重创这伙伪商！"
		}])

func _talk_ganning() -> void:
	var p_gn := "res://assets/art_han25d/portraits/ganning.webp"
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	if bool(GameState.world_flags.get("chaisang_dock_cleared", false)) and not GameState.has_hero("ganning"):
		_complete_ganning_oath("raid")
		return

	var choices: Array = [
		{"id": "cs_path_raid", "label": "【水坞突袭】联手引爆火油桶，痛击伪商水贼！（甘宁助阵）", "style": "crimson"}
	]
	if _can_resolve_by_bail():
		choices.append({"id": "cs_path_bail", "label": "【商契保释】两证俱全，请鲁子敬先生当堂具保平反！", "style": "jade"})
	elif GameState.has_item("lusu_cargo_manifest") or GameState.has_item("fake_oil_seal"):
		choices.append({"id": "cs_need_docs", "label": "（商契保释需齐备货单与火油货票，且智/仁 ≥12）"})
	else:
		choices.append({"id": "cs_hint_docs", "label": "先查验火油货箱，或回集市向鲁肃取米船货单"})
	choices.append({"id": "cs_leave", "label": "容我先巡查栈桥片刻"})

	dialogue.start_dialogue([
		{"speaker": "甘宁", "title": "锦帆水侠", "portrait": p_gn,
		 "text": "哈哈，哪来的青衣俊杰敢闯封锁的柴桑栈桥？某乃巴郡甘宁字兴霸！税吏拿两船失米冤枉我倒无所谓，可那三个老船夫家小都指着工钱吃饭，这口闷气咱咽不下！"},
		{"speaker": "{player_name}", "title": "浑仪游侠", "portrait": p_lin,
		 "text": "兴霸兄莫急，在下{player_name}！鲁子敬先生也知你是遭伪商嫁祸，咱们今日定替你与众船夫洗清冤屈！"},
		{"speaker": "甘宁", "title": "锦帆水侠", "portrait": p_gn,
		 "text": "痛快！我瞧见那帮伪商把火油桶就堆在栈桥正中——咱们要么趁其不备杀进去引爆火油、来一出水坞夜袭；要么凑齐商契赃证叫鲁先生当堂掀了他们的老底！全凭兄台拿主意！",
		 "choices": choices}
	])

func _talk_smuggler() -> void:
	var p_s := "res://assets/art_han25d/portraits/smuggler_captain.webp"
	var choices: Array = [
		{"id": "cs_path_raid", "label": "拔剑揭破伪商面目，与甘宁联手突袭柴桑水坞！", "style": "crimson"}
	]
	if _can_resolve_by_bail():
		choices.append({"id": "cs_path_bail", "label": "【亮出米船货单与火油货票】唤鲁肃与水寨官兵当场扣押这伙暗脉走私贼！", "style": "jade"})
	choices.append({"id": "cs_leave", "label": "暂且不动声色，继续勘查"})
	dialogue.start_dialogue([
		{"speaker": "伪商水贼督领", "title": "暗脉走私首领", "portrait": p_s,
		 "text": "滚开！这批货是奉上头密令连夜装船的，再敢多看一眼火油货箱，连你一块沉江喂鱼！",
		 "choices": choices}
	])

func _talk_quartermaster() -> void:
	var p_q := "res://assets/art_han25d/portraits/merchant_chen.webp"
	var ls_need_pact := bool(GameState.world_flags.get("chaisang_lusu_started", false)) and not bool(GameState.world_flags.get("chaisang_lusu_resolved", false)) and not GameState.has_item("chaisang_freight_pact")
	var balm_p := ChaisangFerry.balm_price()
	var smoke_p := ChaisangFerry.smoke_price()
	if not bool(GameState.world_flags.get("chaisang_ganning_resolved", false)):
		var pre_choices: Array = [
			{"id": "open_trade_chaisang", "label": "【柴桑货栈】买卖特产（柴桑银鱼 / 高价收汝南药材）", "style": "crimson"}
		]
		if ls_need_pact and bool(GameState.world_flags.get("chaisang_boatman_pledged", false)):
			pre_choices.append({"id": "qm_discuss_lusu_pact", "label": "【鲁肃平粜】携老船夫之诺，商议「柴桑水运平粜义约」打破粮商垄断！", "style": "jade"})
		if ChaisangFerry.has_supply_discount():
			pre_choices.append({"id": "buy_balm", "label": "购「金疮药」（%d两，回65气血）" % balm_p, "style": "jade"})
			if ChaisangFerry.route() == "rope_coop":
				pre_choices.append({"id": "buy_smoke", "label": "购「避敌烟雾弹」（%d两，大地图脱身并避敌28步）" % smoke_p, "style": "jade"})
		pre_choices.append({"id": "cs_leave", "label": "我先去帮甘大侠查清失米冤案"})
		dialogue.start_dialogue([{
			"speaker": "水坞船行掌柜", "title": "柴桑船行", "portrait": p_q,
			"text": "唉，宵禁封港一日便亏上百贯……不过栈桥里还压着几筐江干银鱼，少侠若要行商或商议水运义约，倒也可先谈谈！",
			"choices": pre_choices
		}])
		return
	var choices: Array = []
	if ls_need_pact and bool(GameState.world_flags.get("chaisang_boatman_pledged", false)):
		choices.append({"id": "qm_discuss_lusu_pact", "label": "【鲁肃平粜】携老船夫之诺，商议「柴桑水运平粜义约」打破粮商垄断！", "style": "jade"})
	choices.append({"id": "open_trade_chaisang", "label": "【柴桑货栈】江口特产买卖（柴桑银鱼 / 高价收汝南药材）", "style": "crimson"})
	choices.append({"id": "buy_bell", "label": "购「锦帆铜铃」（135两，饰品：速+10、JP+15%）", "style": "crimson"})
	choices.append({"id": "buy_huiqi", "label": "购「回气丸」（45两，回35内力）", "style": "jade"})
	choices.append({"id": "buy_smoke", "label": "购「避敌烟雾弹」（%d两，大地图脱身并避敌28步）" % smoke_p, "style": "jade"})
	choices.append({"id": "buy_balm", "label": "购「金疮药」（%d两，回65气血）" % balm_p, "style": "jade"})
	choices.append({"id": "free_rest", "label": "【免费歇脚】在船行歇息整备（补满气血内力）", "style": "jade"})
	choices.append({"id": "cs_leave", "label": "多谢掌柜，告辞"})
	var greeting := "柴桑江口千帆重开，鲁子敬先生的平粜义仓与咱船行联营后生意红火极了！少侠随时来船行整备行商！（当前银两：%d 两）" % GameState.gold if bool(GameState.world_flags.get("chaisang_lusu_resolved", false)) else "柴桑江口千帆重开！少侠与甘大侠往来荆吴水路，随时来船行歇脚补给！（当前银两：%d 两）" % GameState.gold
	dialogue.start_dialogue([
		{"speaker": "水坞船行掌柜", "title": "柴桑船行", "portrait": p_q,
		 "text": greeting,
		 "choices": choices}
	])

func _complete_ganning_oath(method: String) -> void:
	GameState.world_flags["chaisang_ganning_resolved"] = true
	GameState.world_flags["chaisang_ganning_method"] = method
	var reward_data: Dictionary = {}
	var toast_msg := ""
	if method == "bail":
		reward_data = {"gold": 160, "wisdom": 8, "benevolence": 8, "exp": 85, "jp": 92, "item": "jiangdong_pass_charm"}
		toast_msg = "【商契保释】鲁肃具保洗清冤狱，重开柴桑航道！获【江东水路信符】与 92 JP！"
	else:
		reward_data = {"gold": 175, "courage": 10, "wisdom": 4, "exp": 80, "jp": 88, "item": "jiangdong_pass_charm"}
		toast_msg = "【水坞夜袭】火油破敌擒获伪商水贼！获【江东水路信符】与 88 JP！"

	if GameState.claim_reward_once("chaisang_ganning_oath_reward", reward_data):
		AudioManager.play_sfx("fanfare")
		hud.show_toast(toast_msg)

	GameState.recruit_hero("ganning")
	GameState.save_autosave()
	_refresh_pier_visuals()

	var p_gn := "res://assets/art_han25d/portraits/ganning.webp"
	var p_ls := "res://assets/art_han25d/portraits/lusu.webp"
	var p_gy := "res://assets/art_han25d/portraits/guanyu.webp"
	var lines: Array = []
	if method == "bail":
		lines.append({
			"speaker": "鲁肃", "title": "江东名士", "portrait": p_ls,
			"text": "妙极！{player_name}少侠凭舱单与火油货票当众戳穿走私暗脉，既保下三位船夫性命，又叫税吏心服口服释放甘兴霸！"
		})
	else:
		lines.append({
			"speaker": "甘宁", "title": "锦帆水侠", "portrait": p_gn,
			"text": "哈哈哈哈！栈桥上那几声火油闷雷炸得真痛快！{player_name}兄身手利落、胆识过人，合我甘兴霸脾气！"
		})
	lines.append({
		"speaker": "甘宁", "title": "东吴名将", "portrait": p_gn,
		"text": "鲁先生说江东尚待群英齐聚再启水师大计；在此之前，某愿先提着锦帆环首刀随{player_name}兄纵横九州，谁敢挡路我就抢他先手！"
	})
	if GameState.has_hero("guanyu"):
		lines.append({
			"speaker": "关羽", "title": "蜀汉名将", "portrait": p_gy,
			"text": "哼，早闻江东「锦帆」名号张扬，今日观兴霸兄为护穷苦船夫甘受委屈，倒非寻常浪荡之辈。日后阵前同袍，某愿拭目以待！"
		})
	var wu_now := GameState.get_faction_hero_count("wu")
	var wu_tail := "\n\n★ 东吴三英并聚柴桑！江口集市已现「建业水师急使」，似携周公瑾亲笔琴笺而来。" if wu_now >= GameState.STRATEGIST_THRESHOLD else "（可在「纪事」查看各线进展，柴桑江口永久开放回访。）"
	lines.append({
		"speaker": "旁白", "title": "东吴名将归位", "portrait": p_gn,
		"text": "【甘宁】已加入队伍！（初始 105 JP，擅「百骑劫营」窃取敌方时序、「锦帆踏浪」等水侠绝技。）" + wu_tail
	})
	dialogue.start_dialogue(lines)

func _inspect_tide_marker() -> void:
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	if GameState.claimed_rewards.has("collect_book_river_tides"):
		dialogue.start_dialogue([{
			"speaker": "{player_name}", "title": "柴桑潮信木桩", "portrait": p_lin,
			"text": "木桩暗匣内的【江防潮信图志】已取走，江面涨落刻度清晰可辨。"
		}])
		return
	if GameState.claim_reward_once("collect_book_river_tides", {"item": "book_river_tides", "wisdom": 3}):
		AudioManager.play_sfx("fanfare")
		_refresh_pier_visuals()
		var knows_lm := bool(GameState.world_flags.get("chaisang_lumeng_rescued", false))
		hud.show_toast("勘得兵书【江防潮信图志】（智 +3）！" + ("可带回柴桑集市赠予吕蒙。" if knows_lm else ""))
		var tail := "，正合交给折节苦读的吕子明研习！" if knows_lm else "，实乃难得的江防水文孤本！"
		dialogue.start_dialogue([{
			"speaker": "{player_name}", "title": "水坞勘查 · 潮信图志", "portrait": p_lin,
			"text": "拨开潮信木桩底部的防潮油布，里面竟藏着江东老水候手绘的【江防潮信图志】（智 +3），详载长江暗礁涨落与奇兵暗渡之法" + tail
		}])

func _can_rescue_lumeng_by_channel() -> bool:
	return GameState.has_hero("ganning") or GameState.has_hero("lusu") or GameState.has_item("jiangdong_pass_charm") or GameState.has_item("chaisang_freight_pact") or GameState.wisdom >= 18

func _talk_lumeng_trapped() -> void:
	var p_lm := "res://assets/art_han25d/portraits/lumeng.webp"
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	if bool(GameState.world_flags.get("chaisang_lumeng_battle_won", false)) and not bool(GameState.world_flags.get("chaisang_lumeng_rescued", false)):
		_complete_lumeng_rescue("fight")
		return
	var choices: Array = [
		{"id": "lm_rescue_fight", "label": "【破围解困】与吕蒙并肩杀散沙洲水贼伏兵！（吕蒙助阵）", "style": "crimson"}
	]
	if _can_rescue_lumeng_by_channel():
		var by_who := "甘兴霸/鲁子敬熟识的水道暗潮" if (GameState.has_hero("ganning") or GameState.has_hero("lusu")) else "水路信符与涨潮规律"
		choices.append({
			"id": "lm_rescue_channel",
			"label": "【暗潮引舟脱险】借%s趁涨潮撑平底轻舟绕出芦苇荡，不战救出吕蒙！" % by_who,
			"style": "jade"
		})
	choices.append({"id": "cs_leave", "label": "先观察沙洲水势片刻"})
	dialogue.start_dialogue([
		{"speaker": "吕蒙", "title": "江东少将 · 孤军陷围", "portrait": p_lm,
		 "text": "可恶！我吕蒙字子明好歹也是江东领兵少将，本想孤身追进芦苇沙洲剿了这伙截船水贼，谁料不识暗礁潮汐、反叫他们三面包围断了归路！"},
		{"speaker": "{player_name}", "title": "浑仪游侠", "portrait": p_lin,
		 "text": "子明兄莫急！孤军冒进最忌贪功恋战，先脱出这片暗礁沙洲再作计较！",
		 "choices": choices}
	])

func _complete_lumeng_rescue(method: String) -> void:
	GameState.world_flags["chaisang_lumeng_rescued"] = true
	GameState.world_flags["chaisang_lumeng_rescue_method"] = method
	var rw := {"benevolence": 4, "wisdom": 4, "jp": 45} if method == "channel" else {"courage": 5, "benevolence": 3, "jp": 45}
	if GameState.claim_reward_once("chaisang_lumeng_rescue_reward", rw):
		AudioManager.play_sfx("fanfare")
		hud.show_toast("【吕蒙沙洲脱险】少将立志折节苦读兵书，请赴柴桑江口集市与他细谈！")
	GameState.save_autosave()
	_refresh_pier_visuals()

	var p_lm := "res://assets/art_han25d/portraits/lumeng.webp"
	var p_ls := "res://assets/art_han25d/portraits/lusu.webp"
	var lines: Array = []
	if method == "channel":
		lines.append({
			"speaker": "吕蒙", "title": "江东少将", "portrait": p_lm,
			"text": "惭愧……方才我只凭血气直闯险滩，反倒是{player_name}兄借暗潮轻舟一箭未发便带我脱险！我此刻才算真正听懂鲁子敬先生平日劝我多读兵书的苦心。"
		})
	else:
		lines.append({
			"speaker": "吕蒙", "title": "江东少将", "portrait": p_lm,
			"text": "多谢{player_name}兄仗义破围！虽杀退了沙洲伏兵，可我若只靠匹夫之勇、不懂谋略水文，日后统军终究要误大事！"
		})
	if GameState.has_hero("lusu"):
		lines.append({
			"speaker": "鲁肃", "title": "东吴名士", "portrait": p_ls,
			"text": "子明肯生出这份求学之心，实乃江东之福！光凭武勇终究只是『吴下阿蒙』；若能通读《孙子》《六韬》与江防水志，他日定叫天下人刮目相看！"
		})
	lines.append({
		"speaker": "吕蒙", "title": "立志苦读 · 暂留柴桑集市", "portrait": p_lm,
		"text": "{player_name}兄，我如今还不够格随你纵横九州——我先回「柴桑江口集市」茶寮旁安下书案苦读！"
	})
	lines.append({
		"speaker": "吕蒙", "title": "立志苦读 · 三卷兵书", "portrait": p_lm,
		"text": "听闻《孙子十三篇残卷》（许昌书肆）、《江防潮信图志》（柴桑潮信木桩）与《六韬奇正抄本》（南阳茶肆）散落诸城。兄台若愿替我寻来，待三卷读通，吕蒙必执刀随行！"
	})
	dialogue.start_dialogue(lines)

func _on_dialogue_choice(choice_id: String) -> void:
	if choice_id.begins_with("ferry_"):
		ChaisangFerry.choose(self, choice_id)
		_refresh_pier_visuals()
		return
	var p_q := "res://assets/art_han25d/portraits/merchant_chen.webp"
	if choice_id == "open_trade_chaisang":
		var fund_note := " 有义修仓护航，外地商货每份再多算 6 两！" if ChaisangFerry.has_trade_bonus() else ""
		dialogue.start_dialogue([{
			"speaker": "水坞船行掌柜", "title": "柴桑江口货栈", "portrait": p_q,
			"text": "江口风干【柴桑江干银鱼】（58两/筐）北上槐荫或许昌可卖近百两！眼下江风湿冷，船工急缺北方干药——若有【汝南茯苓药材】，小号立出高价全收！%s（当前银两：%d 两）" % [fund_note, GameState.gold],
			"choices": TradeSystem.build_trade_choices(GameState, "chaisang")
		}])
		return
	var tres := TradeSystem.handle_trade_choice(GameState, choice_id)
	if bool(tres.get("handled", false)):
		var tk := String(tres.get("kind", ""))
		if tk == "rumor":
			dialogue.start_dialogue([{"speaker": "水坞船行掌柜", "title": "江东水路商情", "portrait": p_q, "text": String(tres["text"])}])
		elif tk == "toast":
			hud.show_toast(String(tres.get("toast", "")))
		return
	match choice_id:
		"qm_discuss_lusu_pact":
			dialogue.start_dialogue([{
				"speaker": "水坞船行掌柜", "title": "柴桑水运义约 · 商议条款", "portrait": p_q,
				"text": "老船夫肯半价替鲁先生义仓跑船，小号自然也痛恨囤粮奸商抬价毁市！只是船行也要给弟兄发工钱、修船板，少侠居中做保，这联营义约该如何拟定方能长久？",
				"choices": [
					{"id": "qm_pact_fair", "label": "【公平互利】保船工足额工钱，由北运银鱼盈余按成反哺平粜仓，商船免受囤商盘剥！", "style": "jade"},
					{"id": "qm_pact_squeeze", "label": "先压低船工工钱凑米本，反正他们没别处去"}
				]
			}])
		"qm_pact_fair":
			if GameState.claim_reward_once("chaisang_freight_pact_grant", {"item": "chaisang_freight_pact", "wisdom": 3, "benevolence": 3}):
				AudioManager.play_sfx("fanfare")
				_refresh_pier_visuals()
				dialogue.start_dialogue([{
					"speaker": "水坞船行掌柜", "title": "水运平粜义约签成", "portrait": p_q,
					"text": "妙极！既护住船工活计，又借咱柴桑银鱼北销赚来的正经货利稳住米价——这份【柴桑水运平粜义约】我已画押盖印（智+3 · 仁+3），快拿回集市交给鲁子敬先生，叫囤商彻底死心！"
				}])
		"qm_pact_squeeze":
			hud.show_toast("掌柜连连摆手：「克扣老船夫工钱，鲁大善人头一个不答应！还是拟个互利公道的条款罢。」")
		"cs_path_raid":
			EncounterSystem.snapshot_return_point("chaisang_dock_pier", Vector2(720, 560), "NE")
			SceneRouter.start_battle({
				"mode": "chaisang_dock",
				"is_story_battle": false,
				"guest_allies": ["ganning"],
				"enemies": ["smuggler_captain", "hook_sailor", "oil_thrower"],
				"return_scene": "chaisang_dock_pier",
				"return_pos": Vector2(720, 560),
				"title": "柴桑水坞 · 甘宁助阵火油夜袭",
				"subtitle": "击打火油桶或波及邻格可引爆范围火伤并推后时序（允许撤退）"
			})
		"cs_path_bail":
			_complete_ganning_oath("bail")
		"cs_hint_docs":
			hud.show_toast("提示：先查验栈桥东南「可疑火油货箱」，再回柴桑江口集市向鲁肃取得【鲁肃米船货单】。")
		"cs_need_docs":
			hud.show_toast("商契保释需齐备【鲁肃米船货单】与【暗脉火油货票】且智/仁≥12，亦可直接选择水坞突袭。")
		"buy_bell":
			if GameState.gold >= 135:
				GameState.gold -= 135
				GameState.add_item("jinfan_copper_bell", 1)
				hud.show_toast("购得【锦帆铜铃】×1（银两 -135，速+10 · JP+15%）")
			else:
				hud.show_toast("银两不足（需 135 两）。")
		"buy_huiqi":
			if GameState.gold >= 45:
				GameState.gold -= 45
				GameState.add_item("huiqi_pill", 1)
				hud.show_toast("购得「回气丸」×1（银两 -45，战中回35内力）")
			else:
				hud.show_toast("银两不足（需 45 两）。")
		"buy_smoke":
			var sm_p := ChaisangFerry.smoke_price()
			if GameState.gold >= sm_p:
				GameState.gold -= sm_p
				GameState.add_item("smoke_bomb", 1)
				hud.show_toast("购得「避敌烟雾弹」×1（银两 -%d）" % sm_p)
			else:
				hud.show_toast("银两不足（需 %d 两）。" % sm_p)
		"buy_balm":
			var bm_p := ChaisangFerry.balm_price()
			if GameState.gold >= bm_p:
				GameState.gold -= bm_p
				GameState.add_item("jinchuang_balm", 1)
				hud.show_toast("购得「金疮药」×1（银两 -%d）" % bm_p)
			else:
				hud.show_toast("银两不足（需 %d 两）。" % bm_p)
		"free_rest":
			GameState.heal_party_full()
			hud.show_toast("在柴桑水坞船行休整片刻，全队气血与内力已回满！")
		"lm_rescue_fight":
			EncounterSystem.snapshot_return_point("chaisang_dock_pier", Vector2(1095, 575), "E")
			SceneRouter.start_battle({
				"mode": "chaisang_lumeng_rescue",
				"is_story_battle": false,
				"guest_allies": ["lumeng"],
				"enemies": ["sandbar_leader", "sandbar_oarsman", "sandbar_bowman"],
				"return_scene": "chaisang_dock_pier",
				"return_pos": Vector2(1095, 575),
				"title": "柴桑沙洲 · 吕蒙解围突围战",
				"subtitle": "吕蒙助阵！善用白衣渡江全额破甲击退沙洲伏兵（允许撤退）"
			})
		"lm_rescue_channel":
			_complete_lumeng_rescue("channel")
