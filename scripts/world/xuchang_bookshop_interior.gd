extends ExplorationScene

# Xuchang Sub-Scene #2: Wenyuan Bookshop Interior (许昌 · 文渊书肆)
# Dedicated Wenyuan Bookshop isometric cutaway; existing trade and story logic preserved.
# Offers strategist equipment/supply shopping + Clue #1 (forged seal ink) + Clue #2 (imperial grain ledger)!

const XuchangLamp := preload("res://scripts/world/xuchang_lamp.gd")
const NanyangScroll := preload("res://scripts/world/nanyang_scroll.gd")
const Paving := preload("res://scripts/world/xuchang_paving.gd")
const XuchangMap := preload("res://scripts/world/xuchang_map.gd")
const INKSTONE := Vector2(803, 471)
const LEDGER_DESK := Vector2(616, 399)

var _npc_keeper: CharacterActor
var _ledger_label: Label
var _ink_hint: Label
var _map: XuchangMap
var _room_floor_poly := PackedVector2Array([
	Vector2(399, 429), Vector2(668, 312), Vector2(938, 436),
	Vector2(639, 600), Vector2(546, 553), Vector2(534, 601), Vector2(474, 576), Vector2(491, 515)
])

func _get_default_spawn() -> Vector2:
	return Vector2(585, 522)

func _scene_soundscape() -> String:
	return "interior"

func _build_scene() -> void:
	map_bounds = Rect2(395, 308, 550, 305)
	hud.set_scene_title("许昌 · 文渊书肆（室内）")

	var bg := Sprite2D.new()
	bg.texture = preload("res://assets/art_han25d/scenes/xuchang_bookshop_interior.webp")
	bg.centered = false
	bg.scale = Vector2.ONE * 0.625
	ground_layer.add_child(bg)


	walkable_polygons.append(_room_floor_poly)
	obstacle_polygons.append(make_iso_diamond(INKSTONE, 52.0, 24.0))
	obstacle_polygons.append(make_iso_diamond(LEDGER_DESK, 35.0, 26.0))
	obstacle_polygons.append(make_iso_diamond(Vector2(483, 416), 43.0, 18.0))
	obstacle_polygons.append(make_iso_diamond(Vector2(755, 346), 35.0, 20.0))
	obstacle_polygons.append(make_iso_diamond(Vector2(874, 408), 33.0, 19.0))
	# Follow the bevel and both legs. The slanted left edge previously
	# exposed a narrow strip of the keeper through the stone lip.
	_bookshop_foreground(bg, 503, PackedVector2Array([
		Vector2(717, 411), Vector2(760, 390), Vector2(875, 449), Vector2(875, 464),
		Vector2(867, 468), Vector2(867, 484), Vector2(831, 502), Vector2(815, 494),
		Vector2(815, 478), Vector2(757, 446), Vector2(739, 454), Vector2(727, 448),
		Vector2(727, 430), Vector2(717, 425)
	]))
	_bookshop_foreground(bg, 430, PackedVector2Array([Vector2(557, 371), Vector2(641, 339), Vector2(692, 368), Vector2(683, 396), Vector2(573, 427)]))
	_bookshop_foreground(bg, 620, PackedVector2Array([
		Vector2(462, 444), Vector2(552, 496), Vector2(552, 515),
		Vector2(548, 517), Vector2(548, 616), Vector2(534, 622),
		Vector2(534, 507), Vector2(462, 469)
	]))
	add_spot_interactable("lamp_inkstone", INKSTONE, 46.0)
	interactables.back()["approach"] = Vector2(770, 510)
	_ink_hint = add_plaque_label("", INKSTONE + Vector2(30, 53), 14)
	_ink_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_ledger_label = add_plaque_label("✦ 官印底簿架（查账）", Vector2(616, 355), 14, Color(1.0, 0.90, 0.44))
	_ledger_label.hide()
	add_spot_interactable("imperial_ledger_desk", LEDGER_DESK, 68.0)
	interactables.back()["approach"] = Vector2(654, 445)
	interactables.back()["aim"] = Vector2(616, 369)

	_npc_keeper = add_npc("bookseller_zhou", "书肆掌柜周文", "res://assets/art_han25d/chars/bookseller_zhou/idle_SW.webp", Vector2(708, 435), "购书查印", "SW", 0.38)
	add_portal("exit_bookshop", Rect2(472, 544, 66, 60), "许昌朱雀大街")
	var door: Dictionary = portals.back()
	door.landing = Vector2(505, 574)
	door.hit = Rect2(455, 485, 98, 135)
	_refresh_visuals()

func _bookshop_foreground(bg: Sprite2D, depth: float, corners: PackedVector2Array) -> Polygon2D:
	var face := Polygon2D.new()
	face.position.y = depth
	var tex_uv := PackedVector2Array()
	var shape := PackedVector2Array()
	for pt in corners:
		tex_uv.append(pt / bg.scale)
		shape.append(pt - face.position)
	face.uv = tex_uv
	face.polygon = shape
	face.texture = bg.texture
	ysort_world.add_child(face)
	occlusion.register_pointer_face(face)
	return face

func _object_hit(it: Dictionary, at: Vector2) -> bool:
	if it.id == "imperial_ledger_desk":
		return Geometry2D.is_point_in_polygon(at, PackedVector2Array([
			Vector2(558, 371), Vector2(640, 341), Vector2(682, 363), Vector2(602, 397)
		]))
	return super._object_hit(it, at)

func _process(delta: float) -> void:
	super._process(delta)
	if not is_inside_tree():
		return
	if _ink_hint and player:
		_ink_hint.visible = player.position.distance_to(INKSTONE) < 126.0 and not dialogue.is_open() and not hud.is_modal_open()

func _spawn_player() -> void:
	super._spawn_player()
	if occlusion != null:
		occlusion.set_outdoors(false)
	camera.zoom = Vector2.ONE * 1.68
	camera.limit_left = 240
	camera.limit_right = 1040
	camera.limit_top = 110
	camera.limit_bottom = 690
	player.name_lbl.hide()
	if player.position.distance_to(Vector2(548, 502)) < 15.0:
		player.position = _get_default_spawn()
		GameState.player_pos = player.position
	if _is_blocked(player.position):
		player.position = _grid.get_point_position(_nearest_cell(player.position))
		GameState.player_pos = player.position
		camera.reset_smoothing()
	if player and player.visual:
		player.sprite_scale = 0.38
		player.visual.setup_character(player.actor_id, player.sprite_path, 0.38)
		player.visual.set_direction(GameState.player_dir)
		player.visual.use_grounded_exploration()
	if is_instance_valid(_npc_keeper) and _npc_keeper.visual:
		_npc_keeper.visual.use_grounded_exploration()
	_map = XuchangMap.new(self, false)
	hud.add_child(_map)
	hud.menu_modal.map_button.show()
	hud.menu_modal.map_button.pressed.connect(func():
		hud.close_modals()
		_map.enabled = true
	)

func _unhandled_input(event: InputEvent) -> void:
	if dialogue.is_open() or hud.is_modal_open():
		return
	var back: bool = _map != null and _map.enabled and ((event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT) or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE))
	if back or (event is InputEventKey and event.pressed and not event.echo and event.keycode == Preferences.keys.map):
		if _map != null:
			_clear_navigation()
			_map.enabled = not _map.enabled
			get_viewport().set_input_as_handled()
			return
	super._unhandled_input(event)

func _is_blocked(pt: Vector2) -> bool:
	if not Geometry2D.is_point_in_polygon(pt, _room_floor_poly):
		return true
	return super._is_blocked(pt)

func _refresh_visuals() -> void:
	if _ledger_label:
		_ledger_label.text = "✓ 官印底簿架（已抄录）" if GameState.claimed_rewards.has("xuchang_ledger_clue") else "✦ 官印底簿架（查账）"
	if _ink_hint:
		_ink_hint.text = XuchangLamp.inkstone_hint()

func _on_portal_entered(portal_id: String) -> void:
	if portal_id == "exit_bookshop":
		AudioManager.play_sfx("click")
		SceneRouter.leave_subscene("xuchang_main_street", Paving.bookshop_return(), "SW")

func _trigger_interact(id: String) -> void:
	AudioManager.play_sfx("click")
	match id:
		"lamp_inkstone":
			dialogue.start_dialogue(XuchangLamp.inkstone())
			_refresh_visuals()
		"bookseller_zhou":
			_talk_keeper()
		"imperial_ledger_desk":
			_inspect_ledger_desk()

func _talk_keeper() -> void:
	var p_k := "res://assets/art_han25d/portraits/bookseller_zhou.webp"
	var choices: Array = []
	if not GameState.claimed_rewards.has("xuchang_seal_clue"):
		choices.append({"id": "ask_forged_seal", "label": "【智·查印】请掌柜辨识布告栏《调粮军令》的朱印真伪", "style": "jade"})
	if bool(GameState.world_flags.get("xunyu_tuntian_started", false)) and not GameState.has_item("cui_forged_deed_note"):
		choices.append({"id": "ask_xuxian_history", "label": "【核查县界】打听许县官田界名与十年前旧契沿革", "style": "jade"})
	if not GameState.has_star_trial(1):
		choices.append({"id": "start_tianshu_trial", "label": "【星碑考证】鉴校洛阳流散的汉代《天枢星历》残碑", "style": "jade"})
	if not GameState.claimed_rewards.has("collect_book_sunzi"):
		var lm_tag := "（赠予柴桑吕蒙）" if bool(GameState.world_flags.get("chaisang_lumeng_rescued", false)) else ""
		choices.append({"id": "ask_sunzi_scroll", "label": "【寻访兵书】请教镇店精注《孙子十三篇残卷》" + lm_tag, "style": "jade"})
	choices.append({"id": "open_trade_xuchang", "label": "【南北行商】许昌书茶货栈（许昌兵书 / 高价收南阳毛尖）", "style": "crimson"})
	var hq_p := XuchangLamp.huiqi_price()
	var sm_p := XuchangLamp.smoke_price()
	choices.append({"id": "buy_fan_badge", "label": "购「羽扇竹佩」（140两，内力+14、速+5、JP+20%）", "style": "crimson"})
	choices.append({"id": "buy_huiqi", "label": "购「回气丸」（%d两，回35内力）" % hq_p, "style": "jade"})
	choices.append({"id": "buy_smoke", "label": "购「避敌烟雾弹」（%d两，大地图脱身并避敌28步）" % sm_p, "style": "jade"})
	choices.append({"id": "buy_balm", "label": "购「金疮药」（50两，回65气血）", "style": "jade"})
	if NanyangScroll.can_ask_zhouwen():
		choices.append({"id": "ny_scroll_ask_zhou", "label": "【宛西托付】出示宛西古驿残符，寻访韩老丈寄存的半卷《左氏》", "style": "jade"})
	choices.append({"id": "ask_xuchang_chronicle", "label": "【官城掌故】请教天子迁都许县与许下屯田旧闻"})
	choices.append({"id": "leave", "label": "多谢掌柜，我再看看"})

	dialogue.start_dialogue([
		{"speaker": "书肆掌柜周文", "title": "许昌文渊书肆", "portrait": p_k,
		 "text": "客官请进！许昌文渊书肆专营兵书印谱、名士佩饰与行旅伤药。郭奉孝先生平日最爱来小店借阅典籍。%s（当前银两：%d 两）" % [NanyangScroll.zhouwen_echo(), GameState.gold],
		 "choices": choices}
	])

func _inspect_ledger_desk() -> void:
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	if GameState.claimed_rewards.has("xuchang_ledger_clue"):
		dialogue.start_dialogue([{
			"speaker": "{player_name}", "title": "官印底簿架", "portrait": p_lin,
			"text": "那份【官仓调粮底簿】副本已妥善收好，足以揭穿司仓吏王奎私扣救荒粮的谎言。"
		}])
		return
	if GameState.claim_reward_once("xuchang_ledger_clue", {"item": "xuchang_clue_ledger", "wisdom": 3}):
		AudioManager.play_sfx("fanfare")
		_refresh_visuals()
		dialogue.start_dialogue([{
			"speaker": "{player_name}", "title": "查账线索 +1", "portrait": p_lin,
			"text": "在书肆代抄的官文底簿里找到真凭实据：【官仓调粮底簿】（智 +3）！底簿明载本月豫州并无军粮急调，王奎竟私自将三百石救荒粮转入了城西偏仓！"
		}])

func _on_dialogue_choice(choice_id: String) -> void:
	if choice_id.begins_with("lamp_"):
		XuchangLamp.choose(self, choice_id)
		_refresh_visuals()
		return
	if choice_id.begins_with("ny_scroll_"):
		NanyangScroll.choose(self, choice_id)
		_refresh_visuals()
		return
	var p_k := "res://assets/art_han25d/portraits/bookseller_zhou.webp"
	if choice_id == "open_trade_xuchang":
		var pros := "许昌粮案平息后士林雅集频开，外地好茶更抢手！" if TradeSystem.is_city_prosperous(GameState, "xuchang") else "城中士子近来闭门读书，极缺好茶解闷。"
		var ledger_note := " 有大娃替小店记着四城活账，外地商货每份再多给 6 两！" if XuchangLamp.has_trade_bonus() else ""
		dialogue.start_dialogue([{
			"speaker": "书肆掌柜周文", "title": "许昌文渊货栈", "portrait": p_k,
			"text": "%s%s 小店精刻【许昌精刻兵书】（68两/份）在荆北南阳最紧俏；若少侠从南阳带回【南阳毛尖新茶】，许昌士林愿出 90 两以上高价收购！（当前银两：%d 两）" % [pros, ledger_note, GameState.gold],
			"choices": TradeSystem.build_trade_choices(GameState, "xuchang")
		}])
		return
	var tres := TradeSystem.handle_trade_choice(GameState, choice_id)
	if bool(tres.get("handled", false)):
		var tk := String(tres.get("kind", ""))
		if tk == "rumor":
			dialogue.start_dialogue([{"speaker": "书肆掌柜周文", "title": "许昌商情风闻", "portrait": p_k, "text": String(tres["text"])}])
		elif tk == "toast":
			hud.show_toast(String(tres.get("toast", "")))
		return
	match choice_id:
		"ask_xuchang_chronicle":
			GameState.discover("xuchang_capital")
			GameState.save_story_checkpoint()
			dialogue.start_dialogue([{
				"speaker": "书肆掌柜周文", "title": "许昌文渊书肆 · 官城掌故", "portrait": p_k,
				"text": "建安元年天子自洛阳残垣东迁许县，朝廷随即兴办许下屯田、立司仓与百工坊以安流民、供军需。自那时起，许昌城凡进出关防、调粮支炭皆须登记入册——书肆案头也因此多了不少官文底簿与印谱。"
			}])
		"ask_xuxian_history":
			dialogue.start_dialogue([{
				"speaker": "书肆掌柜周文", "title": "许昌文渊书肆 · 舆图考证", "portrait": p_k,
				"text": "客官问得真巧！颍水西岸那片官荒，直到黄巾平息后朝廷改置『许县屯田新界』才正式划界立桩；十年前中平以前的旧地契里，压根不可能出现『许县屯田新界』这几个字！若崔家拿这种契纸唬人，一戳即穿！"
			}])
		"ask_forged_seal":
			if GameState.claim_reward_once("xuchang_seal_clue", {"item": "xuchang_clue_seal", "wisdom": 3}):
				AudioManager.play_sfx("fanfare")
				dialogue.start_dialogue([{
					"speaker": "书肆掌柜周文", "title": "辨印线索 +1", "portrait": p_k,
					"text": "嘘——小声些！官府真印用的是上等朱砂，盖出的『建安』篆边带暗钩；王奎那份告示印色浑暗、缺了暗钩！这份【伪印朱砂样】（智 +3）你拿去，配合案上底簿定能叫他当街哑口无言！"
				}])
		"buy_fan_badge":
			if GameState.gold >= 140:
				GameState.gold -= 140
				GameState.add_item("tactician_jade_badge", 1)
				hud.show_toast("购得【羽扇竹佩】×1（银两 -140，JP 获取 +20%）")
			else:
				hud.show_toast("银两不足（需 140 两）。")
		"start_tianshu_trial":
			var t_choices: Array = [
				{"id": "tianshu_ans_correct", "label": "【星历校勘】「天枢」居魁首定北极，以岁终置闰正四时！", "style": "jade"}
			]
			if GameState.is_in_battle_squad("guojia"):
				t_choices.append({"id": "tianshu_ans_guojia", "label": "【郭嘉同行点破】请奉孝先生当场识破司天暗脉篡改的闰月刻痕！", "style": "crimson"})
			t_choices.append({"id": "tianshu_ans_wrong", "label": "随手批注：「天权」居首、春分置闰"})
			t_choices.append({"id": "leave", "label": "容我先再细看碑文"})
			dialogue.start_dialogue([
				{"speaker": "书肆掌柜周文", "title": "汉碑星历校勘之试", "portrait": p_k,
				 "text": "实不相瞒，小店暗匣里收着一块自洛阳太史署流散出来的汉代星碑残拓，可惜历法刻文遭人蓄意涂改！若少侠能校定『北斗何星居首定枢机、汉历置闰当归于何端』，便可补拓天枢，取走镇店【玄铁锁链甲】！",
				 "choices": t_choices}
			])
		"tianshu_ans_correct", "tianshu_ans_guojia":
			if choice_id == "tianshu_ans_guojia" and not GameState.is_in_battle_squad("guojia"):
				return
			var rubbing := "" if GameState.has_item("star_rubbing_1") else "【星碑拓片·天枢】、"
			if GameState.complete_star_trial(1, {"wisdom": 3}):
				AudioManager.play_sfx("fanfare")
				var extra_gj := "郭嘉轻摇羽扇笑道：「好个天枢定极！暗脉妄图乱改汉历，反倒露了马脚。」" if choice_id == "tianshu_ans_guojia" else "周文抚掌大赞：「少侠星算精湛，一语道破太史真传！」"
				dialogue.start_dialogue([{
					"speaker": "书肆掌柜周文", "title": "天枢校勘 · 试炼完成", "portrait": p_k,
					"text": extra_gj + "请收下" + rubbing + "【玄铁锁链甲】（防+10、血+28）与 30 JP！另闻荆北南阳古驿与江东柴桑江口亦藏有其余星碑残刻。"
				}])
		"tianshu_ans_wrong":
			hud.show_toast("星匣暗扣未开：汉历以岁终置闰，北斗魁首并非天权，不妨再细思。")
		"ask_sunzi_scroll":
			dialogue.start_dialogue([{
				"speaker": "书肆掌柜周文", "title": "文渊书肆 · 兵书问策", "portrait": p_k,
				"text": "原来客官想求这部前朝名将批注的【孙子十三篇残卷】！若能答出孙武所言『百战百胜非善之善者，何为善之善者？』，小店愿作雅赠；若嫌考校费神，出 60 两照价购去亦可！",
				"choices": [
					{"id": "sunzi_ans_correct", "label": "【兵法雅答】「不战而屈人之兵，善之善者也」——重在知彼知己、以谋代力！", "style": "jade"},
					{"id": "sunzi_buy_copy", "label": "【照价购卷】出银 60 两直接购下精注残卷（当前银两 %d 两）" % GameState.gold, "style": "crimson"},
					{"id": "sunzi_ans_wrong", "label": "「遇敌便倾巢猛冲，砍得多便是善之善者」"}
				]
			}])
		"sunzi_ans_correct":
			if GameState.claim_reward_once("collect_book_sunzi", {"item": "book_sunzi_scroll", "wisdom": 3}):
				AudioManager.play_sfx("fanfare")
				var knows_lm := bool(GameState.world_flags.get("chaisang_lumeng_rescued", false))
				hud.show_toast("雅答获赠【孙子十三篇残卷】（智 +3）！" + ("可带回柴桑赠予吕蒙。" if knows_lm else ""))
				var gift_tail := "望江东那位立志苦读的少将早日通晓兵略！" if knows_lm else "日后若遇潜心学兵的同道，不妨将此卷转赠一读！"
				dialogue.start_dialogue([{
					"speaker": "书肆掌柜周文", "title": "兵书赠知音", "portrait": p_k,
					"text": "说得好！『不战而屈人之兵，善之善者也』！这部【孙子十三篇残卷】赠予懂书之人，" + gift_tail
				}])
		"sunzi_buy_copy":
			if GameState.gold < 60:
				hud.show_toast("银两不足（需 60 两，亦可直接答出孙子兵法名言免费获赠）。")
			elif GameState.claim_reward_once("collect_book_sunzi", {"item": "book_sunzi_scroll", "wisdom": 2}):
				GameState.gold -= 60
				AudioManager.play_sfx("fanfare")
				var knows_lm2 := bool(GameState.world_flags.get("chaisang_lumeng_rescued", false))
				hud.show_toast("购得【孙子十三篇残卷】（银两 -60 · 智 +2）！" + ("可带回柴桑赠予吕蒙。" if knows_lm2 else ""))
		"sunzi_ans_wrong":
			hud.show_toast("周文笑着摇头：「只凭血气猛冲可不是孙武本意，再想想『不战而屈人之兵』罢！」")
		"buy_huiqi":
			var hq_p := XuchangLamp.huiqi_price()
			if GameState.gold >= hq_p:
				GameState.gold -= hq_p
				GameState.add_item("huiqi_pill", 1)
				hud.show_toast("购得「回气丸」×1（银两 -%d，战中回35内力）" % hq_p)
			else:
				hud.show_toast("银两不足（需 %d 两）。" % hq_p)
		"buy_smoke":
			var sm_p := XuchangLamp.smoke_price()
			if GameState.gold >= sm_p:
				GameState.gold -= sm_p
				GameState.add_item("smoke_bomb", 1)
				hud.show_toast("购得「避敌烟雾弹」×1（银两 -%d，大地图可100%%避战）" % sm_p)
			else:
				hud.show_toast("银两不足（需 %d 两）。" % sm_p)
		"buy_balm":
			if GameState.gold >= 50:
				GameState.gold -= 50
				GameState.add_item("jinchuang_balm", 1)
				hud.show_toast("购得「金疮药」×1（银两 -50）")
			else:
				hud.show_toast("银两不足（需 50 两）。")
