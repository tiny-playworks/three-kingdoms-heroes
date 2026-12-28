extends ExplorationScene

const BorrowedBowl := preload("res://scripts/world/borrowed_bowl.gd")
const MILL := Vector2(664, 529)
var _mill_hint: Label

# New Walkable City Sub-Scene: Huaiyin Apothecary & Smithy Interior (槐荫百工药肆 · 室内)
# Demonstrates multi-scene city network (Town -> Interior Shop -> Back to Town doorway via return stack),
# real shopping/supply loop (including JP-bonus accessory "悟武玉简"), and non-combat lore puzzle
# rewarding Star Stone Rubbing #2 ("星碑拓片·天璇") toward protagonist's secret art "九曜星落斩"!

var _npc_shopkeeper: CharacterActor
var _curio_label: Label
var _room_floor_poly := PackedVector2Array([
	Vector2(616, 336),
	Vector2(820, 446),
	Vector2(624, 566),
	Vector2(448, 466)
])

func _get_default_spawn() -> Vector2:
	return Vector2(548, 502)

func _build_scene() -> void:
	map_bounds = Rect2(440, 325, 395, 255)
	hud.set_scene_title("槐荫镇 · 百工药肆（室内）")

	var bg := Sprite2D.new()
	bg.texture = load("res://assets/art_han25d/scenes/shop_interior_han25d.webp")
	bg.centered = false
	ground_layer.add_child(bg)

	# Exact isometric collision diamonds matched to painted medicine grinder & scroll counter!
	obstacle_polygons.append(make_iso_diamond(Vector2(656, 508), 44.0, 26.0)) # Stone medicine grinder
	obstacle_polygons.append(make_iso_diamond(Vector2(692, 386), 78.0, 24.0)) # Apothecary scroll counter
	add_spot_interactable("bowl_mill", MILL, 46.0)
	_mill_hint = add_plaque_label("碾座上有刻痕", MILL + Vector2(30, 53), 14)
	_mill_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Interactive Curio Scroll Desk right on the painted bamboo scrolls on the counter!
	_curio_label = add_plaque_label("✦ 汉碑古卷案（探查）", Vector2(672, 330), 14, Color(1.0, 0.90, 0.44))
	add_spot_interactable("curio_desk", Vector2(665, 412), 88.0)

	# Real B2 Merchant Chen standing beside the apothecary counter!
	_npc_shopkeeper = add_npc("merchant_chen", "百工掌柜陈货郎", "res://assets/art_han25d/chars/merchant_chen/idle_SW.webp", Vector2(746, 444), "买卖整备", "SW", 0.38)

	# Exit portal aligned to painted SW wooden doorway!
	add_interior_exit("exit_shop", Rect2(472, 492, 68, 56), "槐荫街市")
	_refresh_shop_visuals()

func _process(delta: float) -> void:
	super._process(delta)
	_mill_hint.visible = player.position.distance_to(MILL) < 126 and not dialogue.is_open() and not hud.is_modal_open()

func _spawn_player() -> void:
	super._spawn_player()
	# The painted room fills the viewport, the floor polygon only limits walking.
	camera.limit_right = 1280
	camera.limit_bottom = 720
	if player and player.visual:
		player.sprite_scale = 0.38
		player.visual.setup_character(player.actor_id, player.sprite_path, 0.38)
		player.visual.set_direction(GameState.player_dir)

func _is_blocked(pt: Vector2) -> bool:
	if not Geometry2D.is_point_in_polygon(pt, _room_floor_poly):
		return true
	return super._is_blocked(pt)

func _refresh_shop_visuals() -> void:
	if _curio_label:
		_curio_label.text = "✓ 汉碑古卷案（已拓天璇）" if GameState.claimed_rewards.has("collect_star_rubbing_2") else "✦ 汉碑古卷案（探查）"

func _on_portal_entered(portal_id: String) -> void:
	if portal_id == "exit_shop":
		AudioManager.play_sfx("click")
		SceneRouter.leave_subscene("huaiyin_town", Vector2(1215, 748), "SW")

func _trigger_interact(id: String) -> void:
	AudioManager.play_sfx("click")
	match id:
		"bowl_mill":
			dialogue.start_dialogue(BorrowedBowl.mill())
		"merchant_chen":
			_open_shop_dialogue()
		"curio_desk":
			_inspect_curio_desk()

func _herb_price() -> int:
	return 25 if BorrowedBowl.route() == "herbs" else 35

func _open_shop_dialogue() -> void:
	var p_chen := "res://assets/art_han25d/portraits/merchant_chen.webp"
	var choices: Array = [
		{"id": "open_trade_huaiyin", "label": "【南北行商】槐荫特产与四城货栈买卖（汝南茯苓 / 听商情）", "style": "crimson"},
		{"id": "buy_balm", "label": "购「金疮药」（50两，战中回65血）", "style": "jade"},
		{"id": "buy_huiqi", "label": "购「回气丸」（45两，战中回35内力）", "style": "jade"},
		{"id": "buy_smoke", "label": "购「避敌烟雾弹」（35两，大地图脱身并避敌28步）", "style": "jade"},
		{"id": "buy_herbs", "label": "购「云谷草药散」（%d两，回45气血）" % _herb_price(), "style": "jade"},
		{"id": "buy_qingxin", "label": "购「清心避尘佩」（145两，饰品：速+6、暗雷减半）", "style": "crimson"},
		{"id": "buy_jade_slip", "label": "购「悟武玉简」（120两，饰品：JP获取+25%、速+4）", "style": "crimson"},
		{"id": "buy_iron_charm", "label": "购「护身铁佩」（90两，饰品：气血+18、防+5）"},
		{"id": "shop_rest", "label": "【药肆歇脚】煎服粗茶歇息（全队免费回满气血内力）", "style": "jade"},
		{"id": "shop_leave", "label": "收起货单，再聊几句"}
	]
	var news := "古渡通了，连南边来的药车也敢走夜路了。" if GameState.quest_stage >= 3 else "古渡那头不太平。我的货还在路上，周伯也急着等消息呢。"
	var herbs := "这回你替乡亲留了药，草药散给你算二十五两。" if _herb_price() == 25 else "药碾边有些药末，别拂掉，乡亲们还等着煎药呢。"
	dialogue.start_dialogue([{
		"speaker": "百工掌柜陈货郎", "title": "槐荫百工药肆", "portrait": p_chen,
		"text": "来，先坐下喝口茶。是要配药，还是问行情？",
		"choices": [
			{"id": "wares", "label": "看看货单，买卖货物", "ask": "路上想备些药。你这儿也收外地货吗？",
			 "reply": "收。大宗买卖看南北货栈，散药随你挑。你身上有 %d 两。" % GameState.gold, "options": choices},
			{"id": "news", "label": "打听古渡商路", "ask": "渡口那边，药车还来得了吗？", "reply": news},
			{"id": "herbs", "label": "聊聊乡亲们的药", "ask": "你这药碾一天没停，是给谁备药？", "reply": herbs},
			{"id": "merchant_leave", "label": "多谢掌柜，告辞"}
		]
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
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	var p_chen := "res://assets/art_han25d/portraits/merchant_chen.webp"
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
			hud.show_toast(String(tres.get("toast", "")))
		return
	match choice_id:
		"buy_balm":
			_buy_item("jinchuang_balm", "金疮药", 50)
		"buy_huiqi":
			_buy_item("huiqi_pill", "回气丸", 45)
		"buy_smoke":
			_buy_item("smoke_bomb", "避敌烟雾弹", 35)
		"buy_qingxin":
			_buy_item("qingxin_pendant", "清心避尘佩", 145)
		"shop_rest":
			GameState.heal_party_full()
			AudioManager.play_sfx("click")
			hud.show_toast("在百工药肆歇息片刻，全队气血与内力已回满！")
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
					"text": "机括轻响！匣中取出一枚完好的【星碑拓片·天璇】（智 +3）！若集齐天枢、天璇、天玑三片拓片，便可参悟主角专属秘技「九曜星落斩」！"
				}])
		"riddle_wrong":
			hud.show_toast("机括纹丝不动，看来并非「摇光」星位，不妨再细想北斗前三之序。")

func _open_trade_dialogue() -> void:
	var p_chen := "res://assets/art_han25d/portraits/merchant_chen.webp"
	var pros := "古渡粮道既通，槐荫行商越发热络！" if TradeSystem.is_city_prosperous(GameState, "huaiyin") else "眼下官道商旅谨慎，倒给懂行情的侠客留出差价空间。"
	dialogue.start_dialogue([{
		"speaker": "百工掌柜陈货郎", "title": "槐荫南北货栈", "portrait": p_chen,
		"text": "%s 汝南干爽坡地盛产【汝南茯苓药材】（42两/份），江东柴桑潮湿极缺此药；若从江东带回【柴桑江干银鱼】，小店愿出高价收下！（当前银两：%d 两）" % [pros, GameState.gold],
		"choices": TradeSystem.build_trade_choices(GameState, "huaiyin")
	}])

func _buy_item(item_id: String, label: String, price: int) -> void:
	if GameState.gold < price:
		hud.show_toast("银两不足（需 %d 两，当前 %d 两）。" % [price, GameState.gold])
		return
	GameState.gold -= price
	GameState.add_item(item_id, 1)
	AudioManager.play_sfx("click")
	hud.show_toast("购得【%s】×1（银两 -%d）" % [label, price])
