extends "res://scripts/world/huaiyin_scene.gd"

# Source coordinates on the ungridded riverbank. Collision follows the bank,
# the two fence openings and the planks, independently of combat cells.
const Snare := preload("res://scripts/world/ford_snare.gd")
const Paving := preload("res://scripts/world/huaiyin_paving.gd")
const Ledger := preload("res://scripts/systems/behavior_ledger.gd")
const OccupationArt := preload("res://scripts/world/huaiyin_occupation_art.gd")
# Logical points are at half-resolution for a 2560x1440 exploration canvas.
const TOWN := Vector2(246, 174)
const ROAD := Vector2(194, 673)
const CART := Vector2(760, 395)
const RETURN := Vector2(725, 406)
const FORD_ART := "res://assets/art_han25d/huaiyin_hd/r57_gemini/"
# Authored NE grasp pose and loose oar share this original pier approach.
# The separate object is placed at the exact hand contact from the source frame.
const OAR_APPROACH := Vector2(1656,540)
const OAR_AT := Vector2(1694.4,532.3)
const CARTMEN := [
	["shisheng", "石生", Vector2(648, 344), "_v2"],
	["mancang", "满仓", Vector2(740, 354), ""],
	["tianqi", "田七", Vector2(848, 340), "_v2"],
	["alu", "阿禄", Vector2(870, 400), ""]
]
var _loose_chock: Sprite2D
var _loose_oar: Sprite2D
var _pier_record: Dictionary = {}
var _oar_event_active := false
var _trap: Sprite2D
var _xu: CharacterActor
var _cartmen: Array[CharacterActor] = []
var _cart: Sprite2D
var _cart_floor := PackedVector2Array()
var _shadows: Array[Sprite2D] = []
const CART_FOOT := Vector2(1496,806)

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

func _scene_soundscape() -> String:
	return "field"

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
		Vector2(983,211),Vector2(923,261),Vector2(873,284),Vector2(841,287),Vector2(820,327),Vector2(767,321),Vector2(750,286)])
	_block([Vector2(218,426),Vector2(303,363),Vector2(462,367),Vector2(524,402),
		Vector2(560,452),Vector2(503,490),Vector2(418,523),Vector2(298,497)])
	_exit("town", "回槐荫镇", Vector2(218,142))
	_exit("road", "中原官道", Vector2(167,692))
	_spot("hut", "渡口木棚", Vector2(508,289))
	_spot("tracks", "绕坡的车辙", Vector2(600,400))
	if GameState.quest_stage < 3:
		_trap = Sprite2D.new()
		_trap.texture = preload("res://assets/art_han25d/props/ford_snare.svg")
		_trap.scale = Vector2.ONE * 0.38
		_trap.position = Vector2(1200,800)
		ground_layer.add_child(_trap)
		_show_snare()
	_spot("pier", "旧渡泊船", Vector2(854,254))
	_pier_record = interactables.back()
	_pier_record.approach = OAR_APPROACH
	_refresh_oar_art()
	var pending: bool = GameState.world_flags.get("ford_rescue_pending", false)
	if GameState.quest_stage < 3 or pending:
		_cart_floor = PackedVector2Array([Vector2(1418,759),Vector2(1576,672),
			Vector2(1654,709),Vector2(1645,764),Vector2(1492,811)])
		obstacle_polygons.append(_cart_floor)
		_cart = add_iso_prop("grain_cart", CART_FOOT, 0.91)
		if occlusion != null and _cart != null:
			occlusion.register_tall_prop(_cart)
		_shadows.append(_add_soft_contact_shadow(_cart,_cart_floor))
		_spot("cart","归镇粮车" if pending else "被扣的粮车", CART + Vector2(0, 14))
		interactables.back().silhouette = _cart
		interactables.back().aim = CART_FOOT+Vector2(70,-96)
		if pending:
			interactables.back().approach = Vector2(1542,850)
	if GameState.quest_stage >= 3:
		_spot("ropes", "解开的绳索", Vector2(827,415))
		if pending:
			for row in CARTMEN:
				_cartman(row, true)
			_worker("heer", "赶车人 · 禾儿", "courier_ashun", Vector2(1770,876), "SW", Color("a45338"))
			if not GameState.world_flags.has("ford_east") and not GameState.world_flags.get("ford_chock_taken", false):
				_loose_chock = add_iso_prop("ford_chock", Vector2(1812,790), 0.68)
				_spot("loose_chock", "箱边的斜木", _loose_chock.position / 2)
				interactables.back().silhouette = _loose_chock
			for key in ["ford_west","ford_east"]:
				if GameState.world_flags.has(key):
					_stage_pair(GameState.world_flags[key])
	else:
		for row in CARTMEN:
			_cartman(row, false)
		add_npc("tiezhua_xiong", "铁爪熊", "res://assets/art_han25d/chars/tiezhua_xiong/idle_SW.webp", Vector2(676,389)*2, "", "SW", 0.54)
	_sync_companion()

# Formation changes are possible in this scene, including after loading a rescue.
func _sync_companion() -> void:
	var f := GameState.world_flags
	var pending: bool = f.get("ford_rescue_pending", false)
	var present := GameState.is_in_battle_squad("xu_chu") and (GameState.quest_stage < 3 or pending)
	if not is_instance_valid(_xu) and present:
		var foot := Vector2(1426,879) if pending else Vector2(1250,834)
		_xu = add_npc("xu_chu","许褚","res://assets/art_han25d/chars/xu_chu/idle_SE.webp",foot,"","SE",0.50)
		if pending:
			interactables.back().approach = Vector2(1506,899)
		_xu.name_lbl.hide()
		_xu.bubble_lbl.hide()
		_xu.visual.use_grounded_exploration()
		if f.get("ford_east","") == "lift":
			_pose("xu_chu","lift",foot)
	elif not is_instance_valid(_xu) or _xu.visible == present:
		return
	_xu.visible = present
	if is_instance_valid(player):
		_refresh_footprints()
		_clear_navigation()
		_unstick()

func _process(delta: float) -> void:
	# Still allow the child visual to advance authored event frames, but don't
	# walk/portal/retarget the actor until the very short one-shot pose is over.
	if _oar_event_active:
		return
	_sync_companion()
	super._process(delta)

func _input(_event: InputEvent) -> void:
	if _oar_event_active:
		get_viewport().set_input_as_handled()

func _oar_available() -> bool:
	var f := GameState.world_flags
	return bool(f.get("ford_rescue_pending", false)) and not f.has("ford_west") and not f.has("ford_oar")

func _refresh_oar_art() -> void:
	if _pier_record.is_empty():
		return
	if _oar_available():
		if not is_instance_valid(_loose_oar):
			_loose_oar = add_iso_prop("ford_broken_oar_loose", OAR_AT, 0.48)
		if is_instance_valid(_loose_oar):
			_loose_oar.show()
			_pier_record.silhouette = _loose_oar
			_pier_record.aim = OAR_AT
	else:
		if is_instance_valid(_loose_oar):
			_loose_oar.hide()
		# Preserve the generic pier investigation after the unique object is gone.
		_pier_record.erase("silhouette")
		_pier_record.erase("aim")

func _take_oar() -> void:
	if _oar_event_active or not _oar_available():
		return
	# Preserve the existing choice, checkpoint and one-time consumption.
	# Animation is purely a presentation of the already accepted action.
	GameState.world_flags.ford_oar = true
	_refresh_oar_art()
	AudioManager.play_sfx("item")
	GameState.save_story_checkpoint()
	# Original mouse and keyboard reachability remains intact. Only the
	# actually aligned workstation and equipped sword family can use these
	# art frames (other gear or valid nearby stops keep the original feedback).
	if player.position.distance_to(OAR_APPROACH) <= 6.0 and SkillTree.weapon_family(GameState.party.get(GameState.PROTAGONIST_ID, {})) == "sword":
		_clear_navigation()
		if OccupationArt.play_event(player, "gudu_take_oar_NE"):
			_oar_event_active = true
			hud.set_toolbar_visible(false)
			player.visual.stationary_event_finished.connect(_finish_oar_event, CONNECT_ONE_SHOT)
			return
	_show_oar_reply()

func _finish_oar_event(_completed: bool) -> void:
	_oar_event_active = false
	if is_inside_tree():
		_show_oar_reply()

func _show_oar_reply() -> void:
	dialogue.start_dialogue([DialogueBox.player_line("把断桨劈成两片，旧布撕成宽条，正好能裹住脚踝。")])

func _unstick() -> void:
	if _is_blocked(player.position):
		player.position = _grid.get_point_position(_nearest_cell(player.position))
		GameState.player_pos = player.position

# Stage a real change of pose at the cart. Interaction, feet and sorting follow
# the person. The seated driver's contact point is on the load bed.
func _pose(id: String, pose: String, feet: Vector2, offset := Vector2.ZERO) -> void:
	for it in interactables:
		if it.id != id:
			continue
		var actor: CharacterActor = it.node
		actor.position = feet
		actor.visual.hide()
		var piece := add_iso_prop("ford_"+pose,offset,0.50,PackedVector2Array(),actor)
		it.pos = feet
		it.silhouette = piece
		it.aim = feet + offset + piece.get_rect().get_center()*piece.scale
		it.radius = 38.0
		if pose != "seat":
			var shade := _add_soft_contact_shadow(piece,make_iso_diamond(feet,34,25))
			shade.position = feet
			if id == "xu_chu":
				shade.reparent(actor)
				shade.z_index = -1
			_shadows.append(shade)
		return

func _stage_pair(choice: String) -> void:
	if choice in ["seat","splint"]:
		_pose("cartman_mancang","seat", Vector2(1514,809), Vector2(0,-81))
		_pose("cartman_shisheng","support", Vector2(1430,814))
	else:
		_pose("cartman_alu","buckle", Vector2(1668,813))
		_pose("cartman_tianqi","rein", Vector2(1742,730))
		# Continue the short rope painted in Tianqi's hands to the cart rail.
		for width in [3.6, 1.8]:
			var cord := Line2D.new()
			cord.points = PackedVector2Array([Vector2(163,-140),Vector2(195,-130),Vector2(225,-137)])
			cord.width = width
			cord.antialiased = true
			cord.default_color = Color("52341e") if width > 2 else Color("c49855")
			_cart.add_child(cord)
		if choice == "lift":
			if is_instance_valid(_xu):
				_pose("xu_chu","lift",_xu.position)
		else:
			add_iso_prop("ford_chock",Vector2(96,-36),0.64,PackedVector2Array(),_cart)

func _spawn_player() -> void:
	super._spawn_player()
	var f := GameState.world_flags
	if f.get("ford_rescue_pending",false) and not f.get("ford_greeted",false):
		f.ford_greeted = true
		GameState.met("heer")
		var greeting := []
		if f.get("ford_peace",false):
			greeting.append({"speaker":"林中弓手","text":"药酒我拿了。绳头就在车底下。熊哥，把刀留下，咱们走。"})
			if f.get("bowl_tags","") == "lost":
				greeting.append(DialogueBox.player_line("一股浑水掠过棚脚，木签转眼便不见了。"))
		greeting.append_array([
			{"speaker":"赶车人 · 禾儿","text":"绳子都割开了。我叫禾儿，赶头车的。西边满仓扭了脚，东边车套又脱了，大家都在等。"},
			DialogueBox.player_line("我去两头照看。等人齐了，咱们再发车。")])
		dialogue.start_dialogue(greeting)

func _pair(id: String) -> void:
	var west := id in ["cartman_mancang","cartman_shisheng"]
	var key := "ford_west" if west else "ford_east"
	if GameState.world_flags.has(key):
		dialogue.start_dialogue([DialogueBox.player_line("满仓坐稳了，石生在旁照应。" if west else "阿禄已把车套扣好，田七牵住了马。")])
		return
	var line := {"speaker":"赶车人 · 石生" if west else "赶车人 · 田七",
		"text":"满仓偏说自己能走。这脚踝都肿成馒头了，哪能走山路？" if west else "车往坡下滑，阿禄只顾拉缰绳，腾不出手来扣车套。"}
	if west:
		line.choices = [{"id":"seat","label":"腾出车板，扶满仓上车"},{"id":"splint","label":"拿断桨和旧布给满仓固定脚踝" if GameState.world_flags.has("ford_oar") else "找两片硬木给满仓绑个夹板"}]
	else:
		line.choices = [{"id":"rein","label":"拉紧缰绳，让马倒退"},{"id":"wedge","label":"看看车轮下的辙印"}]
		if GameState.is_in_battle_squad("xu_chu"):
			line.choices.append({"id":"lift","label":"请许褚到辕头搭把手"})
	line.choices.append({"id":"rescue_leave","label":"先去别处看看"})
	dialogue.start_dialogue([line])

func _remove_chock() -> void:
	if is_instance_valid(_loose_chock):
		_loose_chock.hide()
		interactables = interactables.filter(func(it): return it.id != "loose_chock")

func _send_cart_home(dispatch: String) -> void:
	var f := GameState.world_flags
	if not f.get("ford_rescue_pending",false):
		return
	# Both pairs account for four people. Only the roll call with He'er adds the fifth.
	f.ford_counted = dispatch == "send_home"
	f.erase("ford_rescue_pending")
	_remove_chock()
	for key in ["ford_chock_taken","ford_brace","ford_oar","ford_wheel_seen"]:
		f.erase(key)
	_refresh_oar_art()
	if f.ford_counted:
		Ledger.record({
			"event_id": "huaiyin.ford_rescue.all_counted",
			"quest_id": "grain",
			"actor": "heer",
			"place": "gudu_ford",
			"outcome": "all_counted",
			"polarity": "positive",
			"cost": "",
			"witnesses": ["heer", "cartman_shisheng", "cartman_mancang", "cartman_tianqi", "cartman_alu"] + (["xu_chu"] if f.ford_east == "lift" and GameState.is_in_battle_squad("xu_chu") else []),
			"spread": ["gudu_ford", "huaiyin_grain_depot"],
			"summary": ("为满仓绑好夹板，" if f.ford_west == "splint" else "扶满仓坐稳，") + ("与许褚合力托辕扣套。" if f.ford_east == "lift" else "用斜木抵轮扣套。") + "五人齐，粮车归镇。",
			"feedback_ref": "journal:grain"
		})
	else:
		Ledger.record({
			"event_id": "huaiyin.ford_rescue.delegated",
			"quest_id": "grain",
			"actor": "heer",
			"place": "gudu_ford",
			"outcome": "delegated",
			"polarity": "negative",
			"cost": "托付禾儿收尾，未亲自点齐五人",
			"witnesses": ["heer"],
			"spread": ["gudu_ford", "huaiyin_grain_depot"],
			"summary": ("已照看满仓。" if f.has("ford_west") else "") + ("已扣好车套。" if f.has("ford_east") else "") + "未点齐五人便离渡，余事托付禾儿。",
			"feedback_ref": "journal:grain"
		})
	_cart.hide()
	if occlusion != null:
		occlusion.unregister(_cart)
	obstacle_polygons.erase(_cart_floor)
	for shade in _shadows:
		shade.hide()
	interactables = interactables.filter(func(it): return it.id != "cart")
	pending_interact_id = ""
	for it in interactables:
		if it.id in ["heer","xu_chu"] or String(it.id).begins_with("cartman_"):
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
	if GameState.world_flags.get("ford_rescue_pending",false):
		var ready := GameState.world_flags.has("ford_west") and GameState.world_flags.has("ford_east")
		var words := "伤脚和车套都照看好了。你留下来跟我一道点名，还是我点齐了就发车？" if ready else "这就走？我去喊艄公帮忙，五个人和粮车一起回镇。"
		dialogue.start_dialogue([{"speaker":"赶车人 · 禾儿","text":words,"choices":[
			{"id":"rescue_leave","label":"留下来亲自清点"},{"id":"delegate_"+id,"label":"托付给禾儿，先离开"}]}])
		return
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

func _show_snare() -> void:
	if not is_instance_valid(_trap):
		return
	match GameState.world_flags.get("ford_bell",""):
		"rang":
			_trap.hide()
		"quiet":
			_trap.rotation = 0.32
			_trap.modulate = Color("aa9376")
			_trap.position = Vector2(1176,819)

func _trigger_interact(id: String) -> void:
	var safe := GameState.quest_stage >= 3
	if not safe:
		var evidence := Snare.examine(id)
		if not evidence.is_empty():
			dialogue.start_dialogue(evidence)
			return
	var f := GameState.world_flags
	if f.get("ford_rescue_pending",false):
		if id == "loose_chock" and is_instance_valid(_loose_chock) and _loose_chock.visible:
			f.ford_chock_taken = true
			_remove_chock()
			AudioManager.play_sfx("item")
			GameState.save_story_checkpoint()
			dialogue.start_dialogue([DialogueBox.player_line("斜木拾在手里，薄边磨出一道弧，沾着黑油。")])
			return
		if id == "pier" and not f.has("ford_west") and not f.has("ford_oar"):
			dialogue.start_dialogue([{"speaker":"旧渡泊船","text":"船头搁着一截断桨，裹着几圈旧布，木头倒还结实。","choices":[
				{"id":"take_oar","label":"抽出断桨，连布带收好"},{"id":"rescue_leave","label":"留在船上"}]}])
			return
		if id == "cart" and not f.has("ford_east") and f.get("ford_chock_taken",false):
			dialogue.start_dialogue([{"speaker":"粮车","text":"辙印朝坡下越陷越深。轮子还在往下蹭。","choices":[
				{"id":"chock_up","label":"把斜木塞在轮后，厚边朝坡上"},{"id":"chock_down","label":"把斜木塞在轮前，厚边朝坡下"},{"id":"rescue_leave","label":"再看看坡势"}]}])
			return
		if id == "xu_chu" and GameState.is_in_battle_squad("xu_chu") and not f.has("ford_east"):
			if f.get("ford_brace",false):
				dialogue.start_dialogue([{"speaker":"许褚","text":"我一托，车就要往下溜。你看田七的手。","choices":[
					{"id":"brace_now","label":"趁他换手，立刻抬辕"},{"id":"brace_ready","label":"等他收住缰绳，再喊起"},{"id":"rescue_leave","label":"等等，先放下"}]}])
			else:
				dialogue.start_dialogue([{"speaker":"许褚","text":"我在辕头等着。你去问问东头那两个，别各使各的力。"}])
			return
	if safe and id.begins_with("cartman_"):
		_pair(id)
		return
	match id:
		"tracks":
			var sign := "回镇的辙印很深，粮食一袋没少。"
			if GameState.world_flags.get("ford_rescue_pending",false):
				sign = "车还停在坡上。新压出来的车辙有半指深。"
			dialogue.start_dialogue([DialogueBox.player_line(sign)])
		"hut":
			if not safe and GameState.world_flags.get("bowl_tags","") != "taken":
				dialogue.start_dialogue([{"speaker":"{player_name}","text":"水漫到棚脚了。五枚领粮木签压在柱下，背面各有一道刻痕。","choices":[
					{"id":"tags_pick","label":"收好木签，送还槐荫镇"},{"id":"rescue_leave","label":"先放在这里"}]}])
			else:
				dialogue.start_dialogue([DialogueBox.player_line("只剩一道潮湿的水痕。")])
		"pier", "ropes":
			dialogue.start_dialogue([DialogueBox.player_line("岸边留着五截断绳。水上还有半座桥，船家得从下游绕行。" if safe else "桥断了，船也被锁死。车辕旁捆着五个人，得从陆路救他们。")])
		"heer":
			if GameState.world_flags.has("ford_west") and GameState.world_flags.has("ford_east"):
				dialogue.start_dialogue([{"speaker":"赶车人 · 禾儿","text":"石生，满仓，田七，阿禄……还有我。五个人，一个都没落下！","choices":[
					{"id":"send_home","label":"一路当心，回去吃热饭吧"},{"id":"rescue_leave","label":"稍等片刻"}]}])
			else:
				dialogue.start_dialogue([{"speaker":"赶车人 · 禾儿","text":GameState.grain_lead()}])
		"xu_chu":
			dialogue.start_dialogue([{"speaker":"许褚","text":("车辕我撑着。等禾儿一声招呼，我再慢慢放下。" if f.get("ford_east","") == "lift" else "轮下垫得稳，车不会溜了。") if safe else "别惊了弓手。你上前跟铁爪熊说话，我盯着车辕。"}])
		"cart", "tiezhua_xiong":
			if safe:
				var flags := GameState.world_flags
				if not flags.has("ford_west"):
					_pair("cartman_mancang")
				elif not flags.has("ford_east"):
					_pair("cartman_alu")
				else:
					dialogue.start_dialogue([DialogueBox.player_line("满仓已坐稳，车套也扣牢了。再请禾儿点一遍人。")])
				return
			var lines := [{"speaker":"铁爪熊","text":"站住！这五个赶车的要把粮送回槐荫？先交过路钱。不交，连人带车都留下！"}]
			if GameState.is_in_battle_squad("xu_chu"):
				lines.append({"speaker":"许褚","text":"车底能藏下五个人。我去扳车，你把树上的弓手引开。"})
			elif GameState.has_hero("xu_chu"):
				lines.append(DialogueBox.player_line("许褚还在待命。要他上阵，得先退开，在队伍里换人。"))
			elif GameState.has_met("xu_chu"):
				lines.append(DialogueBox.player_line("五个人都在。若难以周全，回醉月酒肆问问许褚的主意。"))
			else:
				lines.append(DialogueBox.player_line("五个人都在。那弓手盯着车辕，得先把他引开。实在拼不过，先退到坡后。"))
			if GameState.world_flags.get("bowl_tags","") == "asked":
				lines.append(DialogueBox.player_line("水已漫到棚下，现在救人就来不及取木签了。"))
			var plan := "喊话离间弓手 · 开战" if GameState.route_choice == "diplomacy" and GameState.has_hero("xu_chu") else "冲向车辕，掩护五人 · 开战"
			lines.append({"speaker":"{player_name}", "text":"他们等着这车粮救命。", "choices":[
				{"id":"rescue", "label":plan + ("（不可撤退）" if GameState.has_hero("xu_chu") else "（可撤退）")},
				{"id":"ford_leave","label":"先退开整备"}]})
			if Snare.available():
				lines.back().choices.push_front({"id":"snare_talk","label":"绕到树后，问弓手那船怎么开"})
			elif not GameState.world_flags.has("ford_bell"):
				lines.back().text += " 他一面喊价，一面用脚跟踩着通往坡下车辙的绳。"
			dialogue.start_dialogue(lines)

func _on_dialogue_choice(id: String) -> void:
	if id.begins_with("snare_"):
		if id == "snare_terms" and Snare.release():
			GameState.player_pos = RETURN * 2
			GameState.save_story_checkpoint()
			SceneRouter.go_to("gudu_ford",RETURN * 2)
		else:
			var answer := Snare.respond(id)
			_show_snare()
			if not answer.is_empty():
				dialogue.start_dialogue(answer)
		return
	var f := GameState.world_flags
	if f.get("ford_rescue_pending",false):
		if id in ["send_home","delegate_town","delegate_road"]:
			if id == "send_home" and not (f.has("ford_west") and f.has("ford_east")):
				return
			_send_cart_home(id)
			if id != "send_home":
				_on_portal_entered(id.trim_prefix("delegate_"))
		elif id == "take_oar" and not f.has("ford_west") and not f.has("ford_oar"):
			_take_oar()
		elif id == "splint" and not f.has("ford_oar"):
			dialogue.start_dialogue([{"speaker":"赶车人 · 石生","text":"我只剩这身短褂了。北边泊船的地方，倒有根裹布的旧桨。"}])
		elif id == "lift" and not f.has("ford_east") and GameState.is_in_battle_squad("xu_chu"):
			f.ford_brace = true
			GameState.save_story_checkpoint()
			dialogue.start_dialogue([{"speaker":"赶车人 · 田七","text":"得叫他听着我的动静。劳你到辕头跟他对个号。"}])
		elif id == "wedge" and not f.has("ford_east"):
			f.ford_wheel_seen = true
			GameState.save_story_checkpoint()
			dialogue.start_dialogue([DialogueBox.player_line("手里这块斜木，倒像车轮下缺的那一角。去车边试试。" if f.has("ford_chock_taken") else "轮边留着一块三角浅印。几道拖痕斜斜划过去，一直延到东边木箱旁。")])
		elif id == "brace_now" and GameState.is_in_battle_squad("xu_chu"):
			dialogue.start_dialogue([{"speaker":"许褚","text":"缰绳还松着，马一惊，车就要侧翻！我先放下。"}])
		elif id == "chock_up":
			dialogue.start_dialogue([DialogueBox.player_line("轮子一转，斜木就松了。捡回来，拍去泥沙，还能用。")])
		elif id == "rein":
			dialogue.start_dialogue([DialogueBox.player_line("马受了惊，再拉就要翻车。得先把轮子稳住。")])
		elif id in ["seat","splint","brace_ready","chock_down"]:
			if id == "brace_ready":
				if not f.get("ford_brace",false) or not GameState.is_in_battle_squad("xu_chu"):
					return
				id = "lift"
			elif id == "chock_down":
				if not f.get("ford_chock_taken",false):
					return
				id = "wedge"
			var key := "ford_west" if id in ["seat","splint"] else "ford_east"
			if f.has(key):
				return
			f[key] = id
			if key == "ford_east":
				_remove_chock()
				f.erase("ford_brace")
				f.erase("ford_chock_taken")
				f.erase("ford_wheel_seen")
			else:
				f.erase("ford_oar")
				_refresh_oar_art()
			AudioManager.play_sfx("item")
			_stage_pair(id)
			pending_interact_id = ""
			_refresh_footprints()
			_unstick()
			for person in (["shisheng","mancang"] if key=="ford_west" else ["tianqi","alu"]):
				GameState.met("cartman_"+person)
			var lines := {"seat":"石生挪开两袋粟，扶着满仓在车头坐稳。","splint":"绑好断桨，石生把满仓背上了车。","lift":"许褚双手托住车辕，阿禄趁势把车套扣紧。","wedge":"楔木咬住了车轮。阿禄扣好车套，田七拉住缰绳。"}
			dialogue.start_dialogue([{"speaker":"古渡","text":lines[id]}])
			GameState.save_story_checkpoint()
		return
	if id == "tags_pick" and GameState.quest_stage < 3:
		f.bowl_tags = "taken"
		Ledger.record({
			"event_id": "huaiyin.ford_tags.saved",
			"quest_id": "tags",
			"actor": "elder_zhou",
			"place": "gudu_ford",
			"outcome": "saved",
			"polarity": "positive",
			"cost": "",
			"witnesses": ["elder_zhou", "heer"],
			"spread": ["gudu_ford", "huaiyin_grain_depot"],
			"summary": "抢在河水漫棚前收妥五枚领粮木签，保住赶车人的交粮凭据。",
			"feedback_ref": "journal:tags"
		})
		GameState.save_story_checkpoint()
		hud.show_toast("木签收妥，等赶车人平安回镇再交给周伯。")
		return
	if id != "rescue" or GameState.quest_stage >= 3 or SceneRouter.is_in_battle:
		return
	var committed := GameState.has_hero("xu_chu")
	if not committed:
		GameState.route_choice = "assault"
	GameState.save_story_checkpoint()
	SceneRouter.start_battle({"mode":"story", "is_story_battle":committed,
		"return_scene":"gudu_ford", "return_pos":RETURN*2})
