extends "res://scripts/world/huaiyin_scene.gd"

const Ledger := preload("res://scripts/systems/behavior_ledger.gd")
const DOOR := Vector2(506, 574)
const BED := Vector2(790, 413)

func _get_default_spawn() -> Vector2:
	return Vector2(578, 523)

func _build_scene() -> void:
	hud.set_scene_title("槐荫 · 醉月客房")
	map_bounds = Rect2(400, 305, 500, 335)
	# New room cutaway floor and the separate doorway.
	walkable_polygons.append(PackedVector2Array([
		Vector2(455,425),Vector2(667,310),Vector2(833,386),Vector2(862,465),
		Vector2(820,506),Vector2(642,602),Vector2(476,534)]))
	walkable_polygons.append(PackedVector2Array([
		Vector2(468,500),Vector2(549,533),Vector2(544,608),Vector2(470,570)]))
	var bg := Sprite2D.new()
	bg.texture = preload("res://assets/art_han25d/huaiyin_hd/r57_gemini/zuiyue_guestroom_v2_candidate.webp")
	bg.centered = false
	ground_layer.add_child(bg)
	# Only front half-curtain, independently sorted, no duplicated mattress.
	_local_prop("r57_gemini/guestroom_curtain_v2_candidate", Vector2(835,454), 0.34, Vector2(369,510), PackedVector2Array(), SceneOcclusion.KIND_PROP)
	# Standalone stair is reserved: the current transparent image does not align to the painted sill.
	obstacle_polygons.append(make_iso_diamond(Vector2(575,391), 40, 22))
	obstacle_polygons.append(make_iso_diamond(Vector2(631,332), 35, 20))
	obstacle_polygons.append(PackedVector2Array([
		Vector2(709,379),Vector2(770,347),Vector2(882,413),Vector2(832,457)]))
	obstacle_polygons.append(make_iso_diamond(Vector2(447,419), 29, 22))
	add_spot_interactable("guest_bed", BED, 46.0)
	interactables.back().hint = "客房木榻"
	interactables.back().approach = Vector2(770,465)
	add_spot_interactable("guest_basin", Vector2(450,412), 36.0)
	interactables.back().hint = "洗漱木盆"
	interactables.back().approach = Vector2(478,451)
	add_portal("exit_to_tavern", Rect2(DOOR-Vector2(27,23),Vector2(54,46)), "下楼回酒肆")
	var door: Dictionary = portals.back()
	door.landing = DOOR
	door.hit = Rect2(449,435,114,181)
	_mark_threshold(door, "下楼 ↓", Vector2(0,6))
	_foreground(bg, 581, PackedVector2Array([
		Vector2(457,442),Vector2(471,449),Vector2(474,579),Vector2(459,574)]))
	_foreground(bg, 620, PackedVector2Array([
		Vector2(456, 427), Vector2(560, 480), Vector2(560, 496),
		Vector2(554, 499), Vector2(554, 619), Vector2(539, 613),
		Vector2(539, 493), Vector2(456, 447)
	]))

func _scene_music() -> String:
	return "tavern_bgm"

func _scene_soundscape() -> String:
	return "interior"

func _on_portal_entered(id: String) -> void:
	if id == "exit_to_tavern":
		SceneRouter.leave_subscene("zuiyue_tavern", Vector2(687,452), "SW")

func _fee() -> int:
	if GameState.world_flags.get("bowl_route", "") == "pot":
		return 0
	var base := 10 if (GameState.world_flags.get("ford_peace", false) or Ledger.npc_knows("liu_erniang", "huaiyin.ford_resolution.peace")) else 20
	return 0 if GameState.gold < base else base

func _trigger_interact(id: String) -> void:
	if id == "guest_basin":
		dialogue.start_dialogue([DialogueBox.player_line("掌柜备了清水，可以洗一洗渡口沾来的泥。")])
	elif id == "guest_bed":
		dialogue.start_dialogue([{"speaker":"{player_name}","text":"草席和被褥都齐全，睡上一晚再赶路。","choices":[
			{"id":"guest_rest","label":"歇息一晚 · 全队 %d 两（身上 %d 两）" % [_fee(), GameState.gold]},
			{"id":"guest_leave","label":"暂且不歇"}]}])

func _on_dialogue_choice(id: String) -> void:
	if id != "guest_rest":
		return
	var injured := false
	for cid in GameState.party_order:
		var m: Dictionary = GameState.party[cid]
		var stats := GameState.get_effective_stats(cid)
		if m.hp < stats.max_hp or m.mp < stats.max_mp:
			injured = true
	if not injured:
		hud.show_toast("全队气血与内力充盈，未收房钱。")
		return
	var fee := _fee()
	GameState.gold -= fee
	GameState.heal_party_full()
	GameState.save_story_checkpoint()
	dialogue.start_dialogue([{"speaker":"次日清晨","text":"全队气血、内力恢复。房钱 %d 两，余 %d 两。" % [fee, GameState.gold]}])