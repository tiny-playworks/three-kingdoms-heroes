extends "res://scripts/world/huaiyin_scene.gd"

const Ledger := preload("res://scripts/systems/behavior_ledger.gd")
const OccupationArt := preload("res://scripts/world/huaiyin_occupation_art.gd")
const HONE_PRICE := 25
const GOODS := {"forge_buy_sword": "jinggang_sword", "forge_buy_robe": "cloth_ranger_robe",
	"forge_saber":"forge_saber", "forge_spear":"forge_spear", "forge_bow":"forge_bow", "forge_hammer":"forge_hammer"}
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
	_worker("forge_master", "鲁师傅", "huaiyin_forge_master", Vector2(714, 433), "SW", Color.WHITE)
	_resident("forge_helper", "磨刀人 · 阿木", "courier_ashun", Vector2(571, 482), "SE", Color("856a45"), "这石上为何洒水？", "磨刀得慢，火性下去了才耐用。俺师父手艺好，烂刃也舍不得扔。", "车轴得慢慢磨，五道刻痕一处也碰不得。把古渡带回的物件拿到砧边，师傅还能替你掂掂轻重。")
	# Self-contained small whetstone and blade in hand; no second grinding
	# station or claim that the story axle was repaired.
	OccupationArt.apply_work(_locals["forge_helper"].record.node)
	add_spot_interactable("forge_anvil", Vector2(612, 451), 50.0)
	var anvil: Dictionary = interactables.back()
	anvil.hint = "铁砧 · 比兵甲"
	anvil.approach = Vector2(650, 491)
	_street_exit("exit_forge", bg)

func _on_portal_entered(id: String) -> void:
	if id == "exit_forge":
		SceneRouter.leave_subscene("huaiyin_town", preload("res://scripts/world/huaiyin_paving.gd").point(1850, 727), "SW")

func _trigger_interact(id: String) -> void:
	if _talk_neighbor(id):
		return
	match id:
		"forge_anvil":
			_show_samples()
		"forge_master":
			if GameState.world_flags.get("axle_return","") == "asked" and GameState.is_in_battle_squad("xu_chu"):
				GameState.world_flags.axle_return = "measured"
				GameState.save_story_checkpoint()
				dialogue.start_dialogue([{"speaker":"鲁师傅","text":"许壮士，搁在砧边就好。拿纸覆上去，蹭点炉灰……这五道痕就拓下来了。替我还给阎五。"}])
				return
			_talk_forge()

func _can_compare(iid: String) -> bool:
	return GOODS.values().has(iid) or (GameState.has_item(iid) and DataRegistry.get_item(iid).get("slot", "") == "accessory")

func _show_samples() -> void:
	var choices: Array = []
	var samples := GOODS.values()
	for iid in GameState.inventory:
		if not samples.has(iid) and _can_compare(iid):
			samples.append(iid)
	for iid in samples:
		var held := GameState.get_item_count(iid)
		var item := DataRegistry.get_item(iid)
		var source := "行囊 ×%d" % held if held > 0 else "铺中样品"
		choices.append({"id": "weigh_" + iid, "label": "%s　%s" % [item.name, source]})
	choices.append({"id": "forge_leave", "label": "搁回去"})
	dialogue.start_dialogue([{"speaker": "鲁师傅", "text": "来，把手头的和身上的比比。只看轻重，不收钱，也不替你换。", "choices": choices}])

func _weigh(iid: String) -> void:
	if not _can_compare(iid):
		return
	var item := DataRegistry.get_item(iid)
	var options: Array = []
	for cid in GameState.party_order:
		if not GameState.can_equip_item(cid, iid):
			continue
		var member: Dictionary = GameState.party[cid]
		var old := DataRegistry.get_item(String(member.get(item.slot, "")))
		var before := GameState.get_effective_stats(cid)
		var copy := member.duplicate()
		copy[item.slot] = iid
		var after := GameState.stats_for_member(copy)
		before.jp_bonus_pct = SkillTree.get_jp_bonus_pct(member)
		after.jp_bonus_pct = SkillTree.get_jp_bonus_pct(copy)
		var terms := {"atk": "攻", "def": "防", "spd": "速", "max_hp": "气血", "max_mp": "内力", "move": "移动", "jp_bonus_pct": "JP加成"}
		var changes: Array[String] = []
		for stat in terms:
			if before[stat] != after[stat]:
				var unit := "%" if stat == "jp_bonus_pct" else ""
				changes.append("%s %d%s→%d%s" % [terms[stat], before[stat], unit, after[stat], unit])
		var result := "面板数值相同" if changes.is_empty() else "　".join(changes)
		options.append({"id": "compare_" + cid, "label": "%s · 现用%s" % [member.name, old.get("name", "空位")],
			"ask": "若给%s换上呢？" % member.name, "reply": "%s换上%s后，%s。特殊功效还得看物件本身。" % [member.name, item.name, result]})
	options.append({"id": "forge_samples", "label": "换件比比"})
	options.append({"id": "forge_leave", "label": "心里有数了"})
	dialogue.start_dialogue([{"speaker": "鲁师傅", "text": "%s　%s" % [item.name, item.description], "choices": options}])

func _talk_forge() -> void:
	var honed := int(GameState.world_flags.get("forge_honed_charges", 0)) > 0
	var hone_label := "炉前淬锋（已开锋 · 下场战斗主角兵刃招式攻 +5）" if honed else "炉前淬锋 · %d 两（下场战斗主角兵刃招式攻 +5，可消耗）" % HONE_PRICE
	dialogue.start_dialogue([DialogueBox.player_line("师傅，这炉火可真旺。"), {"speaker": "鲁师傅", "text": "庄户的锄，行路人的刀，都等着我这炉火呢。客官有什么事？", "choices": [
		{"id": "forge_news", "label": "打听镇上见闻"},
		{"id": "forge_goods", "label": "看看兵甲"},
		{"id": "forge_hone", "label": hone_label},
		{"id": "forge_samples", "label": "借铁砧比比身上的装备"},
		{"id": "forge_leave", "label": "告辞"}
	]}])

func _hone_blade() -> void:
	if int(GameState.world_flags.get("forge_honed_charges", 0)) > 0:
		dialogue.start_dialogue([{"speaker": "鲁师傅", "text": "刃口还亮着呢，不必白花银子。等过了一仗锋口钝了，再来找我磨。"}])
		return
	if GameState.gold < HONE_PRICE:
		hud.show_toast("淬锋需 %d 两炭火工料，还差 %d 两。" % [HONE_PRICE, HONE_PRICE - GameState.gold])
		return
	GameState.gold -= HONE_PRICE
	GameState.world_flags["forge_honed_charges"] = 1
	AudioManager.play_sfx("blade")
	GameState.save_story_checkpoint()
	var w_name := String(DataRegistry.get_item(String(GameState.party.get(GameState.PROTAGONIST_ID, {}).get("weapon", ""))).get("name", "随身兵器"))
	hud.show_toast("已为【%s】炉前淬锋（-%d 两 · 下场战斗兵刃招式攻 +5）" % [w_name, HONE_PRICE])
	dialogue.start_dialogue([{"speaker": "鲁师傅", "text": "淬过凉水、压过细石，这口【%s】利索多了。下场交手头一回见刃便有准头，打完一仗锋气就散了。" % w_name}])

func _on_dialogue_choice(id: String) -> void:
	if id.begins_with("weigh_"):
		_weigh(id.trim_prefix("weigh_"))
		return
	match id:
		"forge_hone":
			_hone_blade()
		"forge_samples":
			_show_samples()
		"forge_news":
			var news := "粮车回来后，禾儿送来一只磨损的车轴。阎五怕旧辕上的刻痕剥落，用油布裹了好几层。" if GameState.quest_stage >= 3 else ("听说你们正商量去古渡救人。我把赶车人的车轴修好了，盼他们都能平安回来。" if GameState.has_hero("xu_chu") else "早晨几位赶车的来修车轴，听说古渡粮道有匪。若要行远路，先和酒肆的壮士商量。")
			if Ledger.npc_knows("forge_master", "huaiyin.axle_wedge.crafted"):
				news = "你和许壮士拓下的那五道刻痕，阎五已经照着留在新辕上了，旧木截成的车楔也垫上了轮子。手艺传得下去，炉火才没白旺。"
			dialogue.start_dialogue([DialogueBox.player_line("古渡那边近日可安稳？"), {"speaker": "鲁师傅", "text": news}])
		"forge_goods":
			var stock: Array = []
			for action in GOODS:
				var iid: String = GOODS[action]
				var item := DataRegistry.get_item(iid)
				stock.append({"id": action, "label": "%s · %d 两 · %s" % [item.name, item.price, "主角专用" if item.get("owner") == "lin_qingyun" else "通用"]})
			stock.append({"id": "forge_back", "label": "再聊聊"})
			stock.append({"id": "forge_leave", "label": "离开"})
			dialogue.start_dialogue([{"speaker": "鲁师傅", "text": "手头有 %d 两。想先比一比，砧上有样品。" % GameState.gold, "choices": stock}])
		"forge_back":
			_talk_forge()
		_:
			if GOODS.has(id):
				_buy(GOODS[id])

func _buy(id: String) -> void:
	var item := DataRegistry.get_item(id)
	var price := int(item.price)
	if GameState.gold < price:
		hud.show_toast("还差 %d 两，未购买。" % (price - GameState.gold))
		return
	GameState.gold -= price
	GameState.add_item(id, 1)
	AudioManager.play_sfx("loot")
	hud.show_toast("%s已入行囊，余 %d 两。可在「装备」页穿戴。" % [item.name, GameState.gold])
