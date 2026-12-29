extends "res://scripts/world/huaiyin_scene.gd"

# Source coordinates on the ungridded riverbank. Collision follows the bank,
# the two fence openings and the planks, independently of combat cells.
const Paving := preload("res://scripts/world/huaiyin_paving.gd")
# Logical points are at half-resolution for a 2560x1440 exploration canvas.
const TOWN := Vector2(246, 174)
const ROAD := Vector2(194, 673)
const CART := Vector2(760, 395)
const RETURN := Vector2(725, 406)
const FORD_ART := "res://assets/art_han25d/huaiyin_hd/r57_gemini/"
const CARTMEN := [
	["shisheng", "石生", Vector2(648, 344), "_v2"],
	["mancang", "满仓", Vector2(740, 354), ""],
	["tianqi", "田七", Vector2(848, 340), "_v2"],
	["alu", "阿禄", Vector2(870, 400), ""]
]
var _xu: CharacterActor
var _cartmen: Array[CharacterActor] = []

func _get_default_spawn() -> Vector2:
	return TOWN * 2

func _floor(points: Array) -> void:
	var poly := PackedVector2Array()
	for pt in points:
		poly.append(pt * 2)
	walkable_polygons.append(poly)

func _block(points: Array) -> void:
	var poly := PackedVector2Array()
	for pt in points:
		poly.append(pt * 2)
	obstacle_polygons.append(poly)

func _cartman(row: Array, freed: bool) -> void:
	var role: String = row[0]
	var state := "free" if freed else "bound"
	var art := "gudu_" + role + "_" + state
	var path := FORD_ART + role + "_" + state + "_SW" + String(row[3]) + "_candidate.webp"
	var actor := add_npc(art, "赶车人 · " + String(row[1]), path, Vector2(row[2])*2, "", "SW", 0.45)
	actor.actor_id = "cartman_" + role
	interactables.back().id = actor.actor_id
	interactables.back().radius = 55.0
	_cartmen.append(actor)
	if not freed:
		# A broad low-opacity penumbra sits under the hip/boots, not beneath a floating sprite.
		_shade(actor.position + Vector2(-4,2), Vector2(70,22), 0.0)

func _build_scene() -> void:
	_street = true
	hud.set_scene_title("南郊 · 古渡枯林")
	map_bounds = Rect2(0, 0, 2560, 1440)
	var bank := Sprite2D.new()
	bank.texture = preload("res://assets/art_han25d/huaiyin_hd/r57_gemini/gudu_ford_v2_candidate.webp")
	bank.centered = false
	ground_layer.add_child(bank)
	# Lane traces the actual new track into the ford. The central grass/rise,
	# timber enclosure, crates and river are excluded rather than traversable.
	_floor([Vector2(162,148),Vector2(215,128),Vector2(268,141),Vector2(296,171),
		Vector2(306,225),Vector2(349,259),Vector2(545,275),Vector2(563,223),
		Vector2(636,195),Vector2(689,209),Vector2(738,263),Vector2(765,280),
		Vector2(796,306),Vector2(861,309),Vector2(920,344),Vector2(919,413),
		Vector2(994,440),Vector2(947,484),Vector2(858,496),Vector2(743,515),
		Vector2(627,557),Vector2(500,608),Vector2(358,654),Vector2(265,694),
		Vector2(148,705),Vector2(91,671),Vector2(184,622),Vector2(222,573),
		Vector2(205,538),Vector2(141,500),Vector2(93,445),Vector2(103,411),
		Vector2(179,383),Vector2(183,344),Vector2(217,306),Vector2(231,263),
		Vector2(212,222),Vector2(187,195),Vector2(158,174)])
	# Intact northern pier connected to the dirt approach, not the broken SE span.
	_floor([Vector2(750,270),Vector2(798,237),Vector2(855,205),Vector2(920,174),
		Vector2(983,211),Vector2(923,261),Vector2(873,284),Vector2(822,287),Vector2(797,306)])
	_block([Vector2(218,426),Vector2(303,363),Vector2(462,367),Vector2(524,402),
		Vector2(560,452),Vector2(503,490),Vector2(418,523),Vector2(298,497)])
	_exit("town", "回槐荫镇", Vector2(218,142))
	_exit("road", "中原官道", Vector2(167,692))
	_spot("hut", "渡口木棚", Vector2(508,289))
	_spot("tracks", "绕坡的车辙", Vector2(600,400))
	_spot("pier", "旧渡泊船", Vector2(854,254))
	if GameState.quest_stage >= 3:
		_spot("ropes", "解开的绳索", Vector2(827,415))
		if GameState.world_flags.get("ford_rescue_pending", false):
			for row in CARTMEN:
				_cartman(row, true)
			_worker("heer", "赶车人 · 禾儿", "courier_ashun", Vector2(905,365)*2, "SW", Color("a45338"))
	else:
		add_iso_prop("grain_cart", CART*2, 0.72, make_iso_diamond(CART*2 - Vector2(0,18), 58, 46))
		_spot("cart", "被扣的粮车", CART + Vector2(0, 14))
		for row in CARTMEN:
			_cartman(row, false)
		add_npc("tiezhua_xiong", "铁爪熊", "res://assets/art_han25d/chars/tiezhua_xiong/idle_SW.webp", Vector2(676,389)*2, "", "SW", 0.54)
		if GameState.is_in_battle_squad("xu_chu"):
			_xu = add_npc("xu_chu", "许褚", "res://assets/art_han25d/chars/xu_chu/idle_SE.webp", Vector2(625,417)*2, "", "SE", 0.51)
func _spawn_player() -> void:
	super._spawn_player()
	if GameState.quest_stage == 3 and GameState.world_flags.get("ford_rescue_pending", false):
		GameState.world_flags.erase("ford_rescue_pending")
		dialogue.dialogue_finished.connect(_send_cart_home, CONNECT_ONE_SHOT)
		dialogue.start_dialogue([
			DialogueBox.player_line("割开绳子！石生、满仓，扶着田七。阿禄在哪儿？"),
			{"speaker":"赶车人 · 禾儿","text":"阿禄在套车。我是禾儿，连我正好五个。我们先把粮车赶回去，叫周伯把五只碗盛满！"},
			DialogueBox.player_line("你们先走。我再看一眼渡口，就从西北小路回槐荫镇复命。")])

func _send_cart_home() -> void:
	for it in interactables:
		if it.id == "heer" or String(it.id).begins_with("cartman_"):
			it.node.hide()
	_refresh_footprints()
	hud.show_toast("任务更新 · 五人脱险　" + GameState.grain_lead())
	GameState.save_story_checkpoint()

func _speaker_position(speaker: String) -> Vector2:
	for it in interactables:
		if it.node and it.node.display_name == speaker:
			return get_canvas_transform() * (it.node.position - Vector2(0, 110))
	return super._speaker_position(speaker)

func _exit(id: String, title: String, at: Vector2) -> void:
	add_portal(id, Rect2(at*2 - Vector2(66,48), Vector2(132,96)), title)
	var door: Dictionary = portals.back()
	door.landing = at*2
	_mark_threshold(door, "↖ 回镇" if id == "town" else "↙ 官道", Vector2(0, 28))

func _spot(id: String, title: String, at: Vector2) -> void:
	add_spot_interactable(id, at*2, 62)
	interactables.back()["hint"] = title

func _on_portal_entered(id: String) -> void:
	if id == "town":
		if GameState.scene_return_stack.is_empty():
			SceneRouter.enter_subscene("huaiyin_town", Paving.gudu_return(), "overworld_map", Vector2(6855,3575), "SW", "huaiyin_gate")
		else:
			SceneRouter.go_to("huaiyin_town", Paving.gudu_return())
		GameState.player_dir = "NW"
	elif id == "road":
		GameState.scene_return_stack.clear()
		GameState.player_dir = "SW"
		SceneRouter.go_to("overworld_map", WorldRegistry.gate_return("gudu_battle"))

func _trigger_interact(id: String) -> void:
	var safe := GameState.quest_stage >= 3
	if id.begins_with("cartman_"):
		for actor in _cartmen:
			if actor.actor_id == id:
				dialogue.start_dialogue([{"speaker": actor.display_name, "text": "再等片刻，我们随禾儿一道回镇。" if safe else "绳索勒得紧，他们不许我们碰粮车，先想法子引开铁爪熊。"}])
				return
	match id:
		"tracks":
			dialogue.start_dialogue([DialogueBox.player_line("回镇的辙印很深，粮食一袋没少。" if safe else "满载的车在这里急转了弯，往东北的水边去了。")])
		"hut":
			dialogue.start_dialogue([DialogueBox.player_line("棚柱下压着五枚领粮木牌。石生、满仓、田七、阿禄、禾儿。")])
		"pier", "ropes":
			dialogue.start_dialogue([DialogueBox.player_line("岸边留着五截断绳。水上还有半座桥，船家得从下游绕行。" if safe else "桥断了，船也被锁死。车辕旁捆着五个人，得从陆路救他们。")])
		"heer":
			dialogue.start_dialogue([{"speaker":"赶车人 · 禾儿","text":"我先去追车，回镇见！"}])
		"xu_chu":
			dialogue.start_dialogue([{"speaker":"许褚","text":"别惊了弓手。你上前跟铁爪熊说话，我盯着车辕。"}])
		"cart", "tiezhua_xiong":
			if safe:
				return
			var lines := [{"speaker":"铁爪熊","text":"站住！这五个赶车的要把粮送回槐荫？先交过路钱。不交，连人带车都留下！"}]
			if _xu:
				lines.append({"speaker":"许褚","text":"车底能藏下五个人。我去扳车，你把树上的弓手引开。"})
			elif GameState.has_hero("xu_chu"):
				lines.append(DialogueBox.player_line("许褚还在待命。要他上阵，得先退开，在队伍里换人。"))
			else:
				lines.append(DialogueBox.player_line("五个人都在。这一仗可以先试探，也能回醉月酒肆找许褚帮忙。"))
			var plan := "喊话离间弓手" if GameState.route_choice == "diplomacy" and GameState.has_hero("xu_chu") else "冲向车辕，掩护五人"
			lines.append({"speaker":"{player_name}", "text":"他们等着这车粮救命。", "choices":[
				{"id":"rescue", "label":plan + ("（不可撤退）" if GameState.has_hero("xu_chu") else "（可撤退）")},
				{"id":"ford_leave","label":"先退开整备"}]})
			dialogue.start_dialogue(lines)

func _on_dialogue_choice(id: String) -> void:
	if id != "rescue" or GameState.quest_stage >= 3 or SceneRouter.is_in_battle:
		return
	var committed := GameState.has_hero("xu_chu")
	if not committed:
		GameState.route_choice = "assault"
	GameState.save_story_checkpoint()
	SceneRouter.start_battle({"mode":"story", "is_story_battle":committed,
		"return_scene":"gudu_ford", "return_pos":RETURN*2})
