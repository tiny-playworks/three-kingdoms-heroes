extends "res://scripts/world/huaiyin_scene.gd"

const FLOOR := [Vector2(421, 445), Vector2(624, 326), Vector2(861, 428), Vector2(670, 577), Vector2(547, 601), Vector2(478, 549), Vector2(446, 513)]

func _get_default_spawn() -> Vector2:
	return Vector2(524, 536)

func _build_scene() -> void:
	map_bounds = Rect2(410, 325, 455, 277)
	hud.set_scene_title("槐荫镇 · 鲁记铁铺")
	var bg := Sprite2D.new()
	bg.texture = preload("res://assets/art_han25d/scenes/huaiyin_forge_interior.webp")
	bg.centered = false
	bg.scale = Vector2.ONE * 0.5
	ground_layer.add_child(bg)
	walkable_polygons.append(PackedVector2Array(FLOOR))
	obstacle_polygons.append(make_iso_diamond(Vector2(612, 451), 43, 30))
	obstacle_polygons.append(make_iso_diamond(Vector2(689, 373), 101, 32))
	obstacle_polygons.append(make_iso_diamond(Vector2(523, 384), 42, 31))
	obstacle_polygons.append(make_iso_diamond(Vector2(768, 509), 51, 31))
	_foreground(bg, 448, PackedVector2Array([Vector2(588, 405), Vector2(646, 423), Vector2(646, 463), Vector2(601, 471)]))
	_foreground(bg, 560, PackedVector2Array([Vector2(560, 551), Vector2(630, 523), Vector2(688, 554), Vector2(630, 591)]))
	add_npc("forge_master", "鲁师傅", "res://assets/art_han25d/chars/sandbar_oarsman/idle_SW.webp", Vector2(714, 433), "", "SW", 0.31)
	_resident("forge_helper", "磨刀人 · 阿木", "courier_ashun", Vector2(571, 482), "SE", Color("856a45"), "这石上为何洒水？", "磨刀得慢，火性下去了才耐用。俺师父手艺好，烂刃也舍不得扔。")
	add_spot_interactable("forge_anvil", Vector2(612, 451), 50.0)
	interactables.back()["hint"] = "铁砧"
	_street_exit("exit_forge", bg)

func _on_portal_entered(id: String) -> void:
	if id == "exit_forge":
		SceneRouter.leave_subscene("huaiyin_town", preload("res://scripts/world/huaiyin_paving.gd").point(1850, 727), "SW")

func _trigger_interact(id: String) -> void:
	if _talk_neighbor(id):
		return
	match id:
		"forge_anvil":
			dialogue.start_dialogue([DialogueBox.player_line("铁砧被打得发亮，还留着几道浅浅的凹痕。"), {"speaker": "鲁师傅", "text": "不是每把剑都要重打。多磨一遍，好的刃口还能用上许多年。"}])
		"forge_master":
			_talk_forge()

func _talk_forge() -> void:
	dialogue.start_dialogue([DialogueBox.player_line("师傅，这炉火可真旺。"), {"speaker": "鲁师傅", "text": "庄户的锄，行路人的刀，都等着我这炉火呢。客官有什么事？", "choices": [
		{"id": "forge_news", "label": "打听镇上见闻"},
		{"id": "forge_goods", "label": "看看兵甲"},
		{"id": "forge_leave", "label": "告辞"}
	]}])

func _on_dialogue_choice(id: String) -> void:
	match id:
		"forge_news":
			var news := "粮车回来后，禾儿送来一只磨损的车轴。补好这道裂口，他又能赶车了。" if GameState.quest_stage >= 3 else ("听说你们正商量去古渡救人。我把赶车人的车轴修好了，盼他们都能平安回来。" if GameState.has_hero("xu_chu") else "早晨几位赶车的来修车轴，听说古渡粮道有匪。若要行远路，先和酒肆的壮士商量。")
			dialogue.start_dialogue([DialogueBox.player_line("古渡那边近日可安稳？"), {"speaker": "鲁师傅", "text": news}])
		"forge_goods":
			dialogue.start_dialogue([{"speaker": "鲁师傅", "text": "这两件都刚收拾齐整。手头有%d两银子。" % GameState.gold, "choices": [
				{"id": "forge_buy_sword", "label": "精钢游侠剑 · 150两"},
				{"id": "forge_buy_robe", "label": "青布护身侠衣 · 80两"},
				{"id": "forge_back", "label": "再聊聊"},
				{"id": "forge_leave", "label": "离开"}
			]}])
		"forge_back":
			_talk_forge()
		"forge_buy_sword":
			_buy("jinggang_sword", 150, "精钢游侠剑")
		"forge_buy_robe":
			_buy("cloth_ranger_robe", 80, "青布护身侠衣")

func _buy(id: String, price: int, title: String) -> void:
	if GameState.gold < price:
		hud.show_toast("银两不足。")
		return
	GameState.gold -= price
	GameState.add_item(id, 1)
	AudioManager.play_sfx("loot")
	hud.show_toast("购得%s。" % title)
