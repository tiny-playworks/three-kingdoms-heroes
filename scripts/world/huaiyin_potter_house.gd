extends "res://scripts/world/huaiyin_scene.gd"

# Use one uniformly scaled slab. The lower 36 source pixels
# form the exposed foundation and are never part of the walkable floor.
const FLOOR := preload("res://assets/art_han25d/huaiyin_hd/miao_house_floor.webp")
const LEFT := preload("res://assets/art_han25d/huaiyin_hd/miao_house_wall_left.webp")
const RIGHT := preload("res://assets/art_han25d/huaiyin_hd/miao_house_wall_right.webp")
const MAT := preload("res://assets/art_han25d/huaiyin_hd/miao_house_mat.webp")
const ORIGIN := Vector2(640, 294)
const YARD_RETURN := Vector2(570, 434)
const PLACE := "huaiyin_potter_guest"
const WAITING := "huaiyin_potter_waiting"
var _small_bowl: Sprite2D
var _cabinet: Sprite2D
var _table: Sprite2D

static func _p(u: float, v: float) -> Vector2:
	return ORIGIN + Vector2(u - v, (u + v) * 0.55)

static func arrival() -> Vector2:
	return _p(234, 203)

func _get_default_spawn() -> Vector2:
	return arrival()

func _background_piece(tex: Texture2D, at: Vector2, foot: Vector2, factor: float) -> void:
	var piece := Sprite2D.new()
	piece.texture = tex
	piece.centered = false
	piece.position = at
	piece.offset = -foot
	piece.scale = Vector2.ONE * factor
	piece.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ground_layer.add_child(piece)

func _build_scene() -> void:
	hud.set_scene_title("槐荫镇 · 缪家正屋")
	map_bounds = Rect2(368, 308, 544, 310)
	walkable_polygons.append(PackedVector2Array([
		_p(20, 20), _p(286, 20), _p(286, 286), _p(20, 286)
	]))
	_background_piece(FLOOR, ORIGIN, Vector2(420, 2), 0.72)
	# Register the inner posts at the rear corner, with a small overlap.
	_background_piece(LEFT, ORIGIN + Vector2(5, 11), Vector2(510, 374), 0.60)
	_background_piece(RIGHT, ORIGIN + Vector2(-5, 11), Vector2(2, 374), 0.60)
	_background_piece(MAT, _p(68, 106), Vector2(200, 105), 0.32)

	# Sort by the foot of each piece. Keep the centre aisle clear from the sill
	# to the cabinet. The woven mat stays flush with the walkable surface.
	var cabinet := _p(117, 36)
	_cabinet = _local_prop("miao_house_cabinet", cabinet, 0.34, Vector2(160, 210),
		make_iso_diamond(cabinet, 39, 17))
	var bed := _p(243, 79)
	_local_prop("miao_house_bed", bed, 0.36, Vector2(240, 200),
		make_iso_diamond(bed, 32, 56))
	var table := _p(148, 206)
	_table = _local_prop("miao_house_table", table, 0.29, Vector2(200, 203),
		make_iso_diamond(table, 24, 35))
	_shade(_p(9, 149), Vector2(385, 48), -atan(0.55))
	_shade(_p(151, 9), Vector2(385, 48), atan(0.55))
	# E uses the nearest spot after loading, when no pointer intent survives.
	# Stay on the cabinet side of the gap, outside the mat's interaction range.
	_spot("cabinet", cabinet, "柜上的小碗", cabinet + Vector2(-8, -36), _p(130, 86))
	_spot("bed", _p(214, 101), "木榻边", bed - Vector2(16, 25), _p(189, 103))
	_spot("table", table, "两副碗筷", table - Vector2(0, 26), _p(193, 202))
	_spot("mat", _p(68, 106), "墙边草席", _p(68, 106), _p(91, 129))
	_build_door()
	_small_bowl = Sprite2D.new()
	_small_bowl.region_enabled = true
	_small_bowl.region_rect = Rect2(0, 0, 96, 80)
	_small_bowl.offset = Vector2(0, -32)
	_arrange_bowl()

func _spot(id: String, at: Vector2, label_text: String, aim: Vector2, approach: Vector2) -> void:
	add_spot_interactable(id, at, 40.0)
	var spot: Dictionary = interactables.back()
	spot.hint = label_text
	spot.aim = aim
	spot.approach = approach

func _build_door() -> void:
	var sill := _p(298, 205)
	var at := _p(279, 205)
	_local_prop("miao_house_door", sill, 0.28, Vector2(205, 510), PackedVector2Array(), SceneOcclusion.KIND_PROP)
	for v in [162, 248]:
		obstacle_polygons.append(make_iso_diamond(_p(294, v), 11, 9))
	add_portal("exit_to_yard", Rect2(at - Vector2(24, 17), Vector2(48, 34)), "返回陶院")
	var door: Dictionary = portals.back()
	door.landing = at
	door.hit = Rect2(sill - Vector2(51, 76), Vector2(102, 105))
	_mark_threshold(door, "回院 ↘", Vector2(32, 31))

func _on_portal_entered(id: String) -> void:
	if id == "exit_to_yard":
		SceneRouter.leave_subscene("huaiyin_potter_yard", YARD_RETURN, "SE")

static func place() -> String:
	return String(GameState.world_flags.get(PLACE, ""))

static func _remember(value: String) -> void:
	GameState.world_flags[PLACE] = value
	GameState.save_story_checkpoint()

static func _served() -> bool:
	# R53 seats have no waiting flag. Keep their existing state on load.
	return place() in ["table", "mat"] and GameState.quest_stage >= 3 and not GameState.world_flags.get(WAITING, false)

static func revisit_from_street() -> void:
	# Only a new visit advances late seating. Loading the yard, or stepping
	# out of the house to talk to Xiaoman, must not skip the invitation.
	if GameState.world_flags.erase(WAITING):
		GameState.save_story_checkpoint()

static func ask_daughter() -> Array:
	var reply: String
	match place():
		"noticed":
			_remember("invited")
			return [DialogueBox.player_line("柜上那只小雀碗，是你捏的？"),
				{"speaker": "缪小满", "text": "嗯。隔壁阿梨跟娘来取陶罐，闻到粥香，肚子咕噜一声，羞得躲到门后。我小时候也这样。"},
				{"speaker": "缪小满", "text": "这回想请她进屋吃。我手上全是泥，劳你把小碗摆在饭案边，或是草席上，好不好？"}]
		"invited":
			reply = "我爹吃饭爱讲故事，阿梨又怕生。饭案边、草席上，你帮她挑一处吧。"
		"table":
			reply = "爹才把故事讲到一半，她就把碗递过来，说还想听一碗！" if _served() else "那我挨着她坐。爹要是问她几岁，我就先替她答。"
		"mat":
			reply = "阿梨把头一勺粥让给了小雀。你瞧，嘴上还粘着一粒粟呢。" if _served() else "我去把枕边的泥珠拿来。她若不开口，我就陪她串珠子。"
	return [{"speaker": "缪小满", "text": reply}]

static func father_reply() -> String:
	match place():
		"table":
			return "如今我讲一个故事，要收一粒粟。阿梨把半碗粥都拨给我了！" if _served() else "小满让我备个故事。你给小客人添了座，我也得出点力。"
		"mat":
			return "阿梨上席前把小鞋摆得齐齐整整。瞧见我的鞋东一只西一只，又跑来替我摆齐了。" if _served() else "那草席是我新编的，边上有毛刺。等我回家再刮一刮，别扎了小客人。"
	return ""

func _arrange_bowl() -> void:
	var where := place()
	_small_bowl.texture = preload("res://assets/art_han25d/props/zhou_millet.webp") if _served() else preload("res://assets/art_han25d/props/zhou_empty.webp")
	# Inherit the furniture's depth and fade. A top-surface Y used as a
	# standalone sort pivot would put the bowl behind its own cabinet.
	if _small_bowl.get_parent() != null:
		_small_bowl.get_parent().remove_child(_small_bowl)
	if where == "mat":
		ysort_world.add_child(_small_bowl)
		_small_bowl.position = _p(68, 106) + Vector2(-29, 11)
		_small_bowl.scale = Vector2.ONE * 0.19
	else:
		var support := _table if where == "table" else _cabinet
		support.add_child(_small_bowl)
		_small_bowl.position = (Vector2(-26, -22) if where == "table" else Vector2(-9, -51)) / support.scale
		_small_bowl.scale = Vector2.ONE * 0.19 / support.scale
	for it in interactables:
		if it.id == "cabinet" and where in ["mat", "table"]:
			it.hint = "木柜"
		if it.id == where:
			it.hint = "给小客人留的座"

func _trigger_interact(id: String) -> void:
	var where := place()
	match id:
		"bed":
			var beads := "枕边只剩一截红线。小满把泥珠拿到席上去了。" if where == "mat" and _served() else "被子叠得方正，枕边却落了一串泥珠。穿珠的红线，一头还拴着个小泥雀。"
			dialogue.start_dialogue([DialogueBox.player_line(beads)])
		"cabinet":
			if where in ["table", "mat"]:
				dialogue.start_dialogue([DialogueBox.player_line("柜顶留着一圈浅印。那只小碗已经有了去处。")])
			elif where == "invited":
				dialogue.start_dialogue([DialogueBox.player_line("小满说，饭案边或草席上都行。过去挑个地方，给小客人留座吧。")])
			else:
				if where.is_empty():
					_remember("noticed")
				dialogue.start_dialogue([DialogueBox.player_line("这只碗只够盛半勺粥，碗沿捏了只小雀。院里的小满兴许知道它是给谁的。")])
		"table", "mat":
			if where == id:
				var line := "小雀朝着门口，等着小客人来。"
				if _served():
					line = "小碗里又添了粟粥。缪伯跟前排着一溜粟米，一粒一个故事。" if where == "table" else "小碗旁摆着一串泥珠，碗沿的小雀嘴上沾了一粒金黄的粟米。"
				dialogue.start_dialogue([DialogueBox.player_line(line)])
			elif where == "invited":
				var seat := "摆在饭案下首，一起吃" if id == "table" else "摆在草席一角，让她自在些"
				var line := DialogueBox.player_line("给小满的小客人留这个位置？")
				line.choices = [{"id": "seat_" + id, "label": seat}, {"id": "seat_leave", "label": "再看看别处"}]
				dialogue.start_dialogue([line])
			else:
				var line := "两只碗，两双筷。柜顶怎么还多了一只小碗？" if id == "table" else "草席边的小鞋并得整齐，鞋尖还粘着一点陶泥。"
				if id == "table" and where == "mat":
					line = "案上两副碗筷，席边还给小客人留了一只小碗。"
				dialogue.start_dialogue([DialogueBox.player_line(line)])

func _on_dialogue_choice(id: String) -> void:
	if place() != "invited" or id not in ["seat_table", "seat_mat"]:
		return
	var where := id.trim_prefix("seat_")
	if GameState.quest_stage >= 3:
		GameState.world_flags[WAITING] = true
	preload("res://scripts/systems/behavior_ledger.gd").record({
		"event_id": "huaiyin.potter_seat.placed",
		"quest_id": "seat",
		"actor": "potter_daughter",
		"place": "huaiyin_potter_house",
		"outcome": where,
		"polarity": "positive",
		"cost": "",
		"witnesses": ["potter_daughter", "potter"],
		"spread": ["huaiyin_potter_yard", "huaiyin_potter_house"],
		"summary": "在缪家正屋把小雀碗摆在%s，替怕生的阿梨留出喝粥的位子。" % ("饭案下首" if where == "table" else "草席一角"),
		"feedback_ref": "journal:seat"
	})
	_remember(where)
	_arrange_bowl()
	AudioManager.play_sfx("item")
	dialogue.start_dialogue([DialogueBox.player_line("把柜上的小碗取来，稳稳放在饭案边。" if where == "table" else "把小碗放在席边，坐在软垫上正好够得着。")])
