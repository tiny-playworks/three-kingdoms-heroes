extends "res://scripts/world/huaiyin_scene.gd"

const Paving := preload("res://scripts/world/huaiyin_paving.gd")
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
	paving.position = ORIGIN
	ground_layer.add_child(paving)

	# The tiled family steps face the gap in the outer parapet.
	var base := _p(-94, 144)
	var house := add_iso_building("residence", base, 0.9, make_iso_diamond(base, 103, 144), Vector2(-77, 132))
	_use_hd(house, "residence")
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
	_facades.append(tree)
	var lamp := _p(267, 57)
	_facades.append(add_iso_prop("stone_lantern", lamp, 0.29, make_iso_diamond(lamp - Vector2(0, 6), 12, 12)))

	# Leave the central bowl visible above the near rail, off the tiled walk.
	var bench := _p(119, 211)
	_rack = _bowl_rack(bench, 1.0)
	_rack.turn_center(turned())
	var clay_at := _p(44, 231)
	_local_prop("pottery_workbench_muse", clay_at, 0.24, Vector2(192, 232),
		make_iso_diamond(clay_at - Vector2(0, 5), 21, 16))
	_ground_detail("ground_moss_stone_muse", _p(211, 252), 0.19, 0.64)
	add_spot_interactable("potter_bowls", bench - Vector2(0, 15), 43)
	interactables.back()["hint"] = "晾架上的碗"
	_resident("potter_daughter", "缪小满", "liu_erniang", _p(55, 125), "SE", Color("9b5340"),
		"姑娘，这些碗也要送去周伯那儿？", "爹说等那五个孩子回来，得有只大碗给赶车的人。架上朝天那只，劳烦你帮我翻过来晾晾底。",
		"今早那五个孩子争着来洗碗，倒把赶车人的大碗落下了。架上那只还得翻过来晾晾底。")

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
	_facades.append(rail)

func _on_portal_entered(id: String) -> void:
	if id == "exit_to_town":
		SceneRouter.leave_subscene("huaiyin_town", street_return(), "SE")

func _trigger_interact(id: String) -> void:
	if id == "potter_daughter":
		if not turned():
			_talk_neighbor(id)
			return
		var reply := "我小时候照着爹的手比划，按歪了。他舍不得抹掉，后来每只大碗都让我按一下。"
		if GameState.quest_stage >= 3:
			reply = "赶车的大叔认得我的月牙，今早喝完粥，特意把碗送回来给我瞧。"
		dialogue.start_dialogue([DialogueBox.player_line("小月牙是你印的？"), {"speaker": "缪小满", "text": reply}])
	elif id == "potter_bowls":
		if turned():
			dialogue.start_dialogue([DialogueBox.player_line("碗底两弯月牙，一大一小，像两枚指甲印。")])
			return
		var line := DialogueBox.player_line("两只碗已经倒扣着，中间那只碗口朝天，还积着一汪水。")
		line["choices"] = [{"id": "potter_turn", "label": "倒掉水，翻过来晾好"}, {"id": "potter_leave", "label": "先放着"}]
		dialogue.start_dialogue([line])

func _on_dialogue_choice(id: String) -> void:
	if id != "potter_turn" or turned():
		return
	_rack.turn_center(true)
	GameState.world_flags[MARK] = true
	GameState.save_story_checkpoint()
	dialogue.start_dialogue([DialogueBox.player_line("咦，碗底的歪月牙旁边，还藏着一弯小的。")])
