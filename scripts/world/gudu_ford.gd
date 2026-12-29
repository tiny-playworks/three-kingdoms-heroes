extends "res://scripts/world/huaiyin_scene.gd"

# Source coordinates on the ungridded riverbank. Collision follows the bank,
# the two fence openings and the planks, independently of combat cells.
const Paving := preload("res://scripts/world/huaiyin_paving.gd")
const TOWN := Vector2(337, 259)
const ROAD := Vector2(272, 562)
const CART := Vector2(803, 332)
const RETURN := Vector2(667, 394)
var _xu: CharacterActor

func _get_default_spawn() -> Vector2:
	return TOWN * 2

func _floor(points: Array) -> void:
	var poly := PackedVector2Array()
	for pt in points:
		poly.append(pt * 2)
	walkable_polygons.append(poly)

func _build_scene() -> void:
	_street = true
	hud.set_scene_title("汝南 · 古渡枯林")
	map_bounds = Rect2(0, 0, 2480, 1360)
	var bank := Sprite2D.new()
	bank.texture = preload("res://assets/art_han25d/scenes/gudu_iso_battleground.webp")
	bank.centered = false
	bank.scale = Vector2.ONE * 2
	ground_layer.add_child(bank)
	_floor([Vector2(195,134), Vector2(260,115), Vector2(308,212), Vector2(486,211),
		Vector2(602,159), Vector2(676,212), Vector2(763,263), Vector2(895,326),
		Vector2(1041,383), Vector2(959,444), Vector2(1128,533), Vector2(1055,578),
		Vector2(815,545), Vector2(592,530), Vector2(432,560), Vector2(312,609),
		Vector2(169,661), Vector2(115,626), Vector2(278,539), Vector2(181,448),
		Vector2(271,400), Vector2(94,358), Vector2(221,302), Vector2(248,235)])
	_floor([Vector2(718,271),Vector2(845,207),Vector2(907,246),Vector2(796,304)])
	_exit("town", "槐荫镇", Vector2(240,155))
	_exit("road", "中原官道", Vector2(180,622))
	_spot("hut", "渡棚木牌", Vector2(490,210))
	_spot("tracks", "两道车辙", Vector2(482,424))
	_spot("pier", "断桥缆绳", Vector2(846,237))
	if GameState.quest_stage >= 3:
		_spot("ropes", "割断的绳索", Vector2(882,322))
		if GameState.world_flags.get("ford_rescue_pending", false):
			_worker("heer", "赶车人 · 禾儿", "courier_ashun", Vector2(727,390)*2, "SE", Color("a45338"))
	else:
		add_iso_prop("grain_cart", CART*2, 0.72, make_iso_diamond(CART*2 - Vector2(0,18), 58, 46))
		_spot("cart", "被扣的粮车", CART + Vector2(0, 14))
		add_npc("tiezhua_xiong", "铁爪熊", "res://assets/art_han25d/chars/tiezhua_xiong/idle_SW.webp", Vector2(724,359)*2, "", "SW", 0.54)
		if GameState.is_in_battle_squad("xu_chu"):
			_xu = add_npc("xu_chu", "许褚", "res://assets/art_han25d/chars/xu_chu/idle_SE.webp", Vector2(619,349)*2, "", "SE", 0.51)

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
		if it.id == "heer":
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
