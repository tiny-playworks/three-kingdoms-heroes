extends "res://scripts/world/huaiyin_scene.gd"

const BorrowedBowl := preload("res://scripts/world/borrowed_bowl.gd")
const HerbMarket := preload("res://scripts/world/huaiyin_herb_market.gd")
const Ledger := preload("res://scripts/systems/behavior_ledger.gd")
const OccupationArt := preload("res://scripts/world/huaiyin_occupation_art.gd")
const ROAD_KIT := {"jinchuang_balm": 50, "huiqi_pill": 45}
const MILL := Vector2(664, 529)

var _npc_shopkeeper: CharacterActor
var _desk: Dictionary
var _room_floor_poly := PackedVector2Array([
	Vector2(616, 336),
	Vector2(820, 446),
	Vector2(624, 566),
	Vector2(448, 466)
])

func _get_default_spawn() -> Vector2:
	return Vector2(548, 502)

func _build_scene() -> void:
	map_bounds = Rect2(440, 325, 395, 275)
	walkable_polygons.append(_room_floor_poly)
	hud.set_scene_title("槐荫镇 · 百工药肆（室内）")

	var bg := Sprite2D.new()
	bg.texture = load("res://assets/art_han25d/scenes/shop_interior_han25d.webp")
	bg.centered = false
	_use_hd(bg, "shop_interior_han25d")
	ground_layer.add_child(bg)

	# Exact isometric collision diamonds matched to painted medicine grinder & scroll counter!
	obstacle_polygons.append(make_iso_diamond(Vector2(656, 508), 44.0, 26.0)) # Stone medicine grinder
	obstacle_polygons.append(make_iso_diamond(Vector2(692, 386), 78.0, 24.0)) # Apothecary scroll counter
	add_spot_interactable("bowl_mill", MILL, 46.0)
	interactables.back()["hint"] = "药碾刻痕"

	# Interactive Curio Scroll Desk right on the painted bamboo scrolls on the counter!
	add_spot_interactable("curio_desk", Vector2(665, 411), 40.0)
	_desk = interactables.back()
	_desk.aim = Vector2(736, 366)
	_desk.approach = Vector2(665, 411)
	_foreground(bg, 510, PackedVector2Array([Vector2(618, 511), Vector2(660, 473), Vector2(710, 474), Vector2(720, 492), Vector2(661, 554), Vector2(620, 528)]))
	_resident("herbalist", "拣药人 · 兰姑", "liu_erniang", Vector2(536, 429), "SE", Color("58825a"),
		"怎么把碎末单挑出来？", "碾过的茯苓，留一撮在牙缝里就能串了下一味药。你看碾座下头，年年都有人刻记号。")
	# Sort the existing hand-held tray, not the shop's separate grinder.
	# This changes no inventory, preparation flag or medicinal credit.
	OccupationArt.apply_work(_locals["herbalist"].record.node)

	# Real B2 Merchant Chen standing beside the apothecary counter!
	_npc_shopkeeper = add_npc("merchant_chen", "百工掌柜陈货郎", "res://assets/art_han25d/chars/merchant_chen/idle_SW.webp", Vector2(746, 444), "买卖整备", "SW", 0.32)

	# Exit portal aligned to painted SW wooden doorway!
	_street_exit("exit_shop", bg)
	_refresh_shop_visuals()

func _refresh_shop_visuals() -> void:
	_desk.hint = "古卷 · 已拓" if GameState.claimed_rewards.has("collect_star_rubbing_2") else "查看古卷"

func _on_portal_entered(portal_id: String) -> void:
	if portal_id == "exit_shop":
		SceneRouter.leave_subscene("huaiyin_town", Vector2(1215, 748), "SW")

func _trigger_interact(id: String) -> void:
	AudioManager.play_sfx("click")
	if id == "herbalist":
		_check_pouch()
		return
	if _talk_neighbor(id):
		return
	match id:
		"bowl_mill":
			dialogue.start_dialogue(BorrowedBowl.mill())
		"merchant_chen":
			_open_shop_dialogue()
		"curio_desk":
			_inspect_curio_desk()

# Stock only missing staples, at the counter's exact single-item prices.
func _missing_medicine() -> Array[String]:
	var missing: Array[String] = []
	for item in ROAD_KIT:
		if GameState.get_item_count(item) == 0:
			missing.append(item)
	return missing

func _pouch_unit_price(item_id: String) -> int:
	var base := int(ROAD_KIT.get(item_id, 50))
	if Ledger.npc_knows_any("herbalist", ["huaiyin.potter_stamp.shared_silver", "huaiyin.potter_stamp.shared_favor"]):
		return maxi(10, base - 5)
	return base

func _check_pouch() -> void:
	var missing := _missing_medicine()
	var line := "救回来的车夫说，赶路最怕一袋子都是同一种药。" if GameState.quest_stage >= 3 else "去古渡前，把止血的和回气的分开包，摸黑也好找。"
	var jar_discount := Ledger.npc_knows_any("herbalist", ["huaiyin.potter_stamp.shared_silver", "huaiyin.potter_stamp.shared_favor"])
	if jar_discount:
		line += " 听说你保住了小满的双月牙窑，她新烧的封药小罐送来铺里，省了油纸钱，补药每味少算五两。"
	var herb_note := HerbMarket.langu_note()
	if not herb_note.is_empty():
		line += " " + herb_note
	var options: Array = []
	if not missing.is_empty():
		var names: Array[String] = []
		var cost := 0
		for item in missing:
			names.append(DataRegistry.get_item(item).name)
			cost += _pouch_unit_price(item)
		options.append({"id": "pouch_fill", "label": "补齐缺的%s，各一份 · 共 %d 两%s" % ["、".join(names), cost, "（小满瓷罐惠减）" if jar_discount else ""]})
	else:
		line += "两样都齐，不必多花钱。"
	if HerbMarket.can_langu_brew():
		options.append({"id": "herb_langu_brew", "label": "【药肆代煎】以净药信用 15 两煎一包云谷草药散（原价 35 两，限一次）", "style": "jade"})
	options.append({"id": "pouch_mill", "label": "问她为何细拣药末"})
	options.append({"id": "pouch_leave", "label": "收起药囊"})
	line += "　金疮药 %d 包，回气丸 %d 颗。身上 %d 两。" % [
		GameState.get_item_count("jinchuang_balm"), GameState.get_item_count("huiqi_pill"), GameState.gold]
	dialogue.start_dialogue([{"speaker": "拣药人 · 兰姑", "text": line, "choices": options}])

func _fill_pouch() -> void:
	var missing := _missing_medicine()
	var cost := 0
	for item in missing:
		cost += _pouch_unit_price(item)
	if cost == 0:
		return
	if GameState.gold < cost:
		hud.show_toast("还差 %d 两。药囊未动，陈掌柜处可以单买。" % (cost - GameState.gold))
		return
	GameState.gold -= cost
	for item in missing:
		GameState.add_item(item, 1)
	AudioManager.play_sfx("loot")
	dialogue.start_dialogue([{"speaker": "拣药人 · 兰姑", "text": "药囊给你。扁包止血，圆包回气。收了 %d 两，还剩 %d 两。" % [cost, GameState.gold]}])

func _herb_price() -> int:
	return 25 if BorrowedBowl.route() == "herbs" else 35

func _open_shop_dialogue() -> void:
	var p_chen := "res://assets/art_han25d/portraits/merchant_chen.webp"
	var choices: Array = [
		{"id": "open_trade_huaiyin", "label": "【南北行商】槐荫特产与四城货栈买卖（汝南茯苓 / 听商情）", "style": "crimson"},
		{"id": "buy_balm", "label": "购「金疮药」（%d两，战中回65血）" % ROAD_KIT.jinchuang_balm, "style": "jade"},
		{"id": "buy_huiqi", "label": "购「回气丸」（%d两，战中回35内力）" % ROAD_KIT.huiqi_pill, "style": "jade"},
		{"id": "buy_smoke", "label": "购「避敌烟雾弹」（35两，大地图脱身并避敌28步）", "style": "jade"},
		{"id": "buy_herbs", "label": "购「云谷草药散」（%d两，回45气血）" % _herb_price(), "style": "jade"},
		{"id": "buy_qingxin", "label": "购「清心避尘佩」（145两，饰品：速+6、暗雷减半）", "style": "crimson"},
		{"id": "buy_jade_slip", "label": "购「悟武玉简」（120两，饰品：JP获取+25%、速+4）", "style": "crimson"},
		{"id": "buy_iron_charm", "label": "购「护身铁佩」（90两，饰品：气血+18、防+5）"},
		{"id": "shop_rest", "label": "打听住宿", "style": "jade"},
		{"id": "shop_leave", "label": "收起货单，再聊几句"}
	]
	var news := "古渡通了，连南边来的药车也敢走夜路了。" if GameState.quest_stage >= 3 else "古渡那头不太平。我的货还在路上，周伯也急着等消息呢。"
	if GameState.quest_stage < 3 and GameState.has_hero("xu_chu"):
		news = "许壮士来问过哪箱药最怕潮。只盼他把人和车一道带回来。"
	news += " 茯苓现有 %d 份，货架能放 %d 份。" % [TradeSystem.get_city_stock(GameState, "huaiyin"), TradeSystem.get_stock_cap(GameState, "huaiyin")]
	var herbs := "这回你替乡亲留了药，草药散给你算二十五两。" if _herb_price() == 25 else "药碾边有些药末，别拂掉，乡亲们还等着煎药呢。"
	if Ledger.npc_knows_any("merchant_chen", ["huaiyin.potter_stamp.shared_silver", "huaiyin.potter_stamp.shared_favor"]):
		herbs += " 缪家新窑那批带双月牙印的封药罐也进了铺里，防潮极好，我让兰姑替你补药时少算五两。"
	herbs += HerbMarket.chen_note()
	var topics: Array = [
		{"id": "wares", "label": "看看货单，买卖货物", "ask": "路上想备些药。你这儿也收外地货吗？",
		 "reply": "收。大宗买卖看南北货栈，散药随你挑。你身上有 %d 两。" % GameState.gold, "options": choices},
		{"id": "news", "label": "打听古渡商路", "ask": "渡口那边，药车还来得了吗？", "reply": news},
		{"id": "herbs", "label": "聊聊乡亲们的药", "ask": "你这药碾一天没停，是给谁备药？", "reply": herbs}
	]
	if _ledger_available():
		topics.append({"id": "chen_ask_intel", "label": "问药箱里那页私盐账"})
	elif GameState.quest_stage < 3:
		topics.append({"id": "ledger", "label": "再问问密账", "ask": "账上三个手印，怎么落的都是同一个名？",
			"reply": "钱进了铁爪熊的口袋，罪名留给树上放哨的弓手。你若见着他，把那三笔念给他听。"})
	topics.append({"id": "merchant_leave", "label": "多谢掌柜，告辞"})
	dialogue.start_dialogue([{
		"speaker": "百工掌柜陈货郎", "title": "槐荫百工药肆", "portrait": p_chen,
		"text": "陆九在外头看货，铺里的事问我就成。是要配药，还是问行情？",
		"choices": topics
	}])

func _inspect_curio_desk() -> void:
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	if GameState.claimed_rewards.has("collect_star_rubbing_2"):
		dialogue.start_dialogue([{
			"speaker": "{player_name}", "title": "汉碑古卷案", "portrait": p_lin,
			"text": "案上夹藏的【星碑拓片·天璇】已收入行囊。其余只是些寻常的药材账本。"
		}])
		return
	dialogue.start_dialogue([
		{"speaker": "{player_name}", "title": "汉碑古卷案", "portrait": p_lin,
		 "text": "药案夹层里压着一匣带星轨刻纹的古拓匣，匣面刻着北斗七星的前三星序问：「天枢居首、天玑居三，居中定衡者为哪一星？」",
		 "choices": [
			{"id": "riddle_tianxuan", "label": "【辨星】居中定衡者为「天璇」！", "style": "jade"},
			{"id": "riddle_wrong", "label": "随手拨动「摇光」刻钮试试"},
			{"id": "riddle_leave", "label": "稍后再仔细辨认"}
		 ]}
	])

func _on_dialogue_choice(choice_id: String) -> void:
	if choice_id.begins_with("bowl_"):
		BorrowedBowl.choose(self, choice_id)
		return
	if choice_id.begins_with("herb_"):
		var reply := HerbMarket.choose(choice_id, hud)
		if not reply.is_empty():
			dialogue.start_dialogue(reply)
		return
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	var p_chen := "res://assets/art_han25d/portraits/merchant_chen.webp"
	if choice_id == "chen_ask_intel":
		_give_ledger("百工掌柜陈货郎", "陆九替我卸货，箱底掉出这页盐铁密账。铁爪熊领了三份钱，却叫放哨的弓手一个人画押。带去给他瞧瞧吧。")
		return
	if choice_id == "shop_leave":
		_open_shop_dialogue()
		return
	if choice_id == "open_trade_huaiyin":
		_open_trade_dialogue()
		return
	var tres := TradeSystem.handle_trade_choice(GameState, choice_id)
	if bool(tres.get("handled", false)):
		var tk := String(tres.get("kind", ""))
		if tk == "rumor":
			dialogue.start_dialogue([{"speaker": "百工掌柜陈货郎", "title": "槐荫商旅风闻", "portrait": p_chen, "text": String(tres["text"])}])
		elif tk == "toast":
			_open_trade_dialogue(String(tres.get("toast", "")))
		return
	match choice_id:
		"pouch_mill":
			_talk_neighbor("herbalist")
		"pouch_fill":
			_fill_pouch()
		"buy_balm":
			_buy_item("jinchuang_balm", "金疮药", ROAD_KIT.jinchuang_balm)
		"buy_huiqi":
			_buy_item("huiqi_pill", "回气丸", ROAD_KIT.huiqi_pill)
		"buy_smoke":
			_buy_item("smoke_bomb", "避敌烟雾弹", 35)
		"buy_qingxin":
			_buy_item("qingxin_pendant", "清心避尘佩", 145)
		"shop_rest":
			dialogue.start_dialogue([{"speaker":"陈货郎", "text":"认准西边那面红酒幌。醉月酒肆的柳二娘管客房，二十两住一晚。"}])
		"buy_herbs":
			_buy_item("cloud_valley_herbs", "云谷草药散", _herb_price())
		"buy_jade_slip":
			_buy_item("wuxue_jade_slip", "悟武玉简", 120)
		"buy_iron_charm":
			_buy_item("iron_guard_charm", "护身铁佩", 90)
		"riddle_tianxuan":
			if GameState.claim_reward_once("collect_star_rubbing_2", {"item": "star_rubbing_2", "wisdom": 3}):
				AudioManager.play_sfx("fanfare")
				_refresh_shop_visuals()
				dialogue.start_dialogue([{
					"speaker": "{player_name}", "title": "古卷解谜成功", "portrait": p_lin,
					"text": "机括轻响！匣中取出一枚完好的【星碑拓片·天璇】（智 +3）！纸边的星轨往两侧延伸，指尖一碰，残盘也轻轻震了一下。"
				}])
		"riddle_wrong":
			hud.show_toast("机括纹丝不动，看来并非「摇光」星位，不妨再细想北斗前三之序。")

func _open_trade_dialogue(receipt := "") -> void:
	var p_chen := "res://assets/art_han25d/portraits/merchant_chen.webp"
	var stock := TradeSystem.get_city_stock(GameState, "huaiyin")
	var cap := TradeSystem.get_stock_cap(GameState, "huaiyin")
	var quote := receipt if not receipt.is_empty() else TradeSystem.get_city_rumor_text(GameState, "huaiyin")
	dialogue.start_dialogue([{
		"speaker": "百工掌柜陈货郎", "title": "槐荫南北货栈", "portrait": p_chen,
		"text": "%s\n茯苓库存 %d/%d　随身 %d 份　银两 %d" % [
			quote, stock, cap, GameState.get_item_count("trade_runan_herbs"), GameState.gold],
		"choices": TradeSystem.build_trade_choices(GameState, "huaiyin")
	}])

func _buy_item(item_id: String, label: String, price: int) -> void:
	if GameState.gold < price:
		hud.show_toast("银两不足（需 %d 两，当前 %d 两）。" % [price, GameState.gold])
		return
	GameState.gold -= price
	GameState.add_item(item_id, 1)
	AudioManager.play_sfx("loot")
	hud.show_toast("购得【%s】×1（银两 -%d）" % [label, price])
