extends "res://scripts/world/huaiyin_scene.gd"

const Stamp := preload("res://scripts/world/potter_stamp.gd")
const Paving := preload("res://scripts/world/huaiyin_paving.gd")
const House := preload("res://scripts/world/huaiyin_potter_house.gd")
const ORIGIN := Vector2(640, 318)
const SPAWN := ORIGIN + Vector2(58, 173)
const MARK := "huaiyin_potter_moon"
var _rack: BowlRack

static func street_return() -> Vector2:
	return Paving.point(396, 1232)

static func turned() -> bool:
	return bool(GameState.world_flags.get(MARK, false))

static func _p(u: float, v: float) -> Vector2:
	return ORIGIN + Vector2(u - v, (u + v) * 0.5)

func _get_default_spawn() -> Vector2:
	return SPAWN

func _build_scene() -> void:
	hud.set_scene_title("槐荫镇 · 缪家陶院")
	map_bounds = Rect2(352, 318, 576, 288)
	walkable_polygons.append(make_iso_diamond(_p(144, 144), 144, 144))
	var paving := Paving.new()
	paving.courtyard = true
	paving.surface_density = _zoom() / STREET_ZOOM
	paving.position = ORIGIN
	ground_layer.add_child(paving)

	# The tiled family steps face the gap in the outer parapet.
	var base := _p(-94, 144)
	var house := add_iso_building("residence", base, 0.9, make_iso_diamond(base, 103, 144), Vector2(-77, 132))
	_use_hd(house, "residence")
	house.texture = preload("res://assets/art_han25d/huaiyin_hd/residence_half_open_muse.webp")
	if occlusion != null:
		occlusion.register_building(house)
	var steps := _p(24, 181)
	add_portal("enter_potter_house", Rect2(steps - Vector2(23, 12), Vector2(46, 24)), "缪家正屋")
	var entrance: Dictionary = portals.back()
	entrance.landing = steps
	entrance.hit = Rect2(450, 260, 82, 157)
	_mark_threshold(entrance, "↖ 正屋", Vector2(-20, -27))
	_shade(_p(12, 133), Vector2(499, 137), -atan(0.5))
	for i in 4:
		var edge := (i + 1) * 72
		_rail(_p(edge, -4), false)
		_rail(_p(edge, 298), false)
		if i == 0 or i == 3:
			_rail(_p(298, edge), true)
	var shade := _p(219, 18)
	var tree := add_iso_prop("ancient_locust_tree", shade, 0.77, make_iso_diamond(shade - Vector2(0, 12), 30, 28))
	_use_hd(tree, "ancient_locust_tree")
	_shade(shade + Vector2(-45, 0), Vector2(279, 141), -0.12)
	if occlusion != null:
		occlusion.register_tree(tree)
	var lamp := _p(267, 57)
	add_iso_prop("stone_lantern", lamp, 0.29, make_iso_diamond(lamp - Vector2(0, 6), 12, 12))

	# Leave the central bowl visible above the near rail, off the tiled walk.
	var bench := _p(159, 237)
	_rack = _bowl_rack(bench, 1.0)
	_rack.turn_center(turned())
	if Stamp.state() == "single":
		_rack.get_child(1).hide()
	elif Stamp.state() == "shared":
		var sample := _rack.get_child(1).duplicate() as Sprite2D
		sample.position += Vector2(0,-5)
		_rack.add_child(sample)
	var clay_at := _p(63, 230)
	_local_prop("r57_gemini/miao_workbench_corrected_candidate", clay_at, 0.22, Vector2(230, 282),
		make_iso_diamond(clay_at, 23, 22))
	add_spot_interactable("workbench", clay_at, 37)
	interactables.back()["hint"] = "修坯矮案"
	add_spot_interactable("potter_bowls", bench - Vector2(0, 15), 43)
	interactables.back()["hint"] = "晾架上的碗"
	_resident("potter_daughter", "缪小满", "liu_erniang", clay_at + Vector2(43,-24), "SW", Color("9b5340"),
		"姑娘，这些碗也要送去周伯那儿？", "爹说等那五个孩子回来，得有只大碗给赶车的人。架上朝天那只，劳烦你帮我翻过来晾晾底。",
		"今早那五个孩子争着来洗碗，倒把赶车人的大碗落下了。架上那只还得翻过来晾晾底。")

	var pottery_paths: Array[String] = []
	for beat in 4:
		pottery_paths.append(HUAIYIN_ART + "r57_gemini/xiaoman_pottery_SW_%d_candidate.webp" % beat)
	_locals["potter_daughter"].record.node.visual.use_stationary_work(pottery_paths, "SW", Vector2(82,226))

	var at := _p(274, 144)
	add_portal("exit_to_town", Rect2(at - Vector2(34, 25), Vector2(68, 50)), "返回镇街")
	var door: Dictionary = portals.back()
	door.landing = at
	door.hit = Rect2(door.rect).expand(_p(338, 144))
	_mark_threshold(door, "出院 ↘", Vector2(33, 33))

func _rail(at: Vector2, along_v: bool) -> void:
	# The anchor is the lower post. Both runs sit outside the walkable floor.
	var rail := add_iso_prop("stone_railing", at, 0.35)
	if along_v:
		rail.scale.x *= -1
	_shade(at + Vector2(36 if along_v else -36, -20), Vector2(142, 42), atan(-0.5 if along_v else 0.5))

func _on_portal_entered(id: String) -> void:
	if id == "enter_potter_house":
		GameState.player_dir = "NW"
		SceneRouter.enter_subscene("huaiyin_potter_house", House.arrival(), "huaiyin_potter_yard", House.YARD_RETURN, "SE", "house_steps")
	elif id == "exit_to_town":
		SceneRouter.leave_subscene("huaiyin_town", street_return(), "SE")

func _ask_about_rack() -> void:
	if not turned():
		_talk_neighbor("potter_daughter")
		return
	var reply := "我小时候照着爹的手比划，按歪了。他舍不得抹掉，后来每只大碗都让我按一下。"
	if GameState.quest_stage >= 3:
		reply = "赶车的大叔认得我的月牙，今早喝完粥，特意把碗送回来给我瞧。"
	dialogue.start_dialogue([DialogueBox.player_line("小月牙是你印的？"), {"speaker": "缪小满", "text": reply}])

func _trigger_interact(id: String) -> void:
	if id == "workbench":
		dialogue.start_dialogue(Stamp.bench())
	elif id == "potter_daughter":
		if turned():
			var options := [{"id":"stamp_story","label":"问下一窑的小月牙"}]
			if not House.place().is_empty():
				options.append({"id":"potter_guest","label":"聊聊那只带小雀的碗"})
			options.append({"id":"potter_rack","label":"问晾架上旧碗的来历"})
			options.append({"id":"potter_leave","label":"先走了"})
			dialogue.start_dialogue([{"speaker":"缪小满","text":"碗底那两弯，你都看清了？" if Stamp.state() == "" else "慢些，别碰着湿坯。","choices":options}])
			return
		if House.place().is_empty():
			_ask_about_rack()
			return
		dialogue.start_dialogue([{"speaker": "缪小满", "text": "你也想学捏陶？先把手沾湿，泥才不粘手。", "choices": [
			{"id": "potter_guest", "label": "聊聊那只带小雀的碗"},
			{"id": "potter_rack", "label": "问问晾架上的碗"},
			{"id": "potter_leave", "label": "不耽搁你了"}
		]}])
	elif id == "potter_bowls":
		if Stamp.state() == "single":
			dialogue.start_dialogue([DialogueBox.player_line("中间空了一块。新碗全收走了，只剩两只旧碗。")])
			return
		if Stamp.state() == "shared":
			dialogue.start_dialogue([DialogueBox.player_line("中间多了一只新碗。翻过来看，小月牙端端正正落在圈足上，大的倒往旁边挪开了。")])
			return
		if turned():
			dialogue.start_dialogue([DialogueBox.player_line("碗底两弯月牙，一大一小，像两枚指甲印。")])
			return
		var line := DialogueBox.player_line("两只碗已经倒扣着，中间那只碗口朝天，还积着一汪水。")
		line["choices"] = [{"id": "potter_turn", "label": "倒掉水，翻过来晾好"}, {"id": "potter_leave", "label": "先放着"}]
		dialogue.start_dialogue([line])

func _on_dialogue_choice(id: String) -> void:
	if id == "stamp_story":
		dialogue.start_dialogue(Stamp.daughter())
		return
	if id.begins_with("stamp_"):
		var answer := Stamp.choose(id)
		if not answer.is_empty():
			dialogue.start_dialogue(answer)
		return
	if id == "potter_rack":
		_ask_about_rack()
		return
	if id == "potter_guest":
		dialogue.start_dialogue(House.ask_daughter())
		return
	if id != "potter_turn" or turned():
		return
	_rack.turn_center(true)
	GameState.world_flags[MARK] = true
	GameState.save_story_checkpoint()
	dialogue.start_dialogue([DialogueBox.player_line("咦，碗底的歪月牙旁边，还藏着一弯小的。问问案边的小满吧。")])
