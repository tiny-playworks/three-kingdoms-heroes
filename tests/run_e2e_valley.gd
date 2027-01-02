extends "res://tests/run_e2e_r59_huaiyin.gd"

const Layout := preload("res://scripts/world/valley_layout.gd")
const ValleyEvents := preload("res://scripts/world/valley_events.gd")
var root: String
var phase: String
var failed := false

func _ready() -> void:
	tree = get_tree()
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = OS.get_environment("APPDATA").simplify_path()
	if "--valley" not in args or root != ProjectSettings.globalize_path("res://.godot/cv46/verify").simplify_path() or DisplayServer.get_name() == "headless":
		printerr("Valley needs a real viewport and isolated APPDATA under .godot/cv46/verify")
		tree.quit(2)
		return
	phase = args[-1].trim_prefix("--")
	if phase not in ["tour", "cold", "road", "keys"]:
		tree.quit(2)
		return
	GameState.save_dir_override = root + "/" + str(get_window().size.x) + "_" + ("tour" if phase == "cold" else phase)
	Preferences.path = root + "/prefs.cfg"
	get_window().unfocusable = true
	_run.call_deferred()

func _snap(tag: String) -> void:
	await _frames(6)
	RenderingServer.force_draw(false)
	var im := get_viewport().get_texture().get_image()
	var path := root + "/" + str(im.get_width()) + "_" + phase + "_" + tag + ".webp"
	if im.save_webp(path, false, 0.95) != OK:
		tree.quit(3)
	print("VALLEY ", tag, " ", im.get_size(), " ", GameState.current_scene, " ", GameState.player_pos, " ", GameState.player_dir)

func _fail(why: String) -> void:
	if failed:
		return
	failed = true
	printerr("VALLEY FAIL ", why, " ", GameState.current_scene, " ", GameState.player_pos)
	await _snap("failed")
	tree.quit(1)
	await tree.process_frame

func _has_npc(id: String) -> bool:
	var s = tree.current_scene
	for it in s.interactables:
		if it.id == id and it.node != null and is_instance_valid(it.node) and it.node.visible:
			return true
	return false

func _walk_to_world(dest: Vector2) -> void:
	var window := Rect2(20, 18, 1240, 688)
	var start_scene := GameState.current_scene
	for _step in 18:
		var s = tree.current_scene
		if s.player.position.distance_to(dest) <= 44.0:
			return
		var route: PackedVector2Array = s._plan_route_to(dest)
		await _check(not route.is_empty(), "route exists to " + str(dest))
		var aim_world := Vector2(-1, -1)
		var origin: Vector2 = s.player.position
		for pt in route:
			var n := maxi(1, ceili(origin.distance_to(pt) / 18.0))
			for i in range(1, n + 1):
				var part := origin.lerp(pt, float(i) / n)
				if window.has_point(_world_to_screen(part)) and s._pointer_entity(part).is_empty() and not s._is_blocked(part):
					aim_world = part
			origin = pt
		await _check(aim_world.x >= 0, "visible step toward " + str(dest))
		await _click(_world_to_screen(aim_world))
		for _f in 420:
			if GameState.current_scene != start_scene or s.dialogue.is_open() or s.click_target.x < 0:
				break
			await _frames(1)
		await _frames(28)

func _run() -> void:
	reparent(tree.root)
	await _frames(26)
	if phase == "cold":
		await _button(tree.current_scene._btn_cont)
		await _scene("cloud_valley_training")
		var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GameState.resolve_slot_path(1)))
		await _check(GameState.player_dir == saved.player_dir and GameState.player_pos.is_equal_approx(Vector2(saved.player_pos[0], saved.player_pos[1])) and GameState.scene_return_stack.size() == 1, "cold room, facing and return stack")
		await _check(_has_npc("zuoci") and ValleyEvents.zuoci_outcome() == "tempo" and ValleyEvents.nanhua_outcome() == "people" and ValleyEvents.yuji_outcome() == "travelers", "cold reload keeps single-location Zuoci and all three outcomes")
		await _training()
	else:
		await _press("启程入世")
		await _press("确认入世")
		await _scene("opening_sequence")
		if phase == "keys":
			for i in 5:
				await _check(tree.current_scene.current_index == i, "opening beat " + str(i))
				await _button(tree.current_scene._next_btn)
		else:
			await _press("跳过开场")
		await _scene(Layout.OUTSIDE)
		await _snap("intro")
		var s = tree.current_scene
		await _check(s.player.position == Layout.AWAKEN and s.dialogue.is_open(), "spawn A and awakening")
		await _click(Vector2(30, 300), MOUSE_BUTTON_RIGHT)
		await _click(Vector2(30, 300), MOUSE_BUTTON_RIGHT)
		await _check(s.dialogue._waiting_choice, "right click stops at the three-way decision")
		var branch := "wisdom" if phase == "tour" else ("courage" if phase == "keys" else "benevolence")
		await _choose("cv_q_" + branch)
		await _close_lines()
		await _frames(65)
		await _check(GameState.get(branch) == 13 and GameState.wisdom + GameState.benevolence + GameState.courage == 33, "single choice bonus " + branch)
		await _check(GameState.world_flags.has("cv_awakened") and GameState.claimed_rewards.has("cv_starter_kit"), "one-time state")
		await _check(not _has_npc("nanhua") and _has_npc("yuji") and _has_npc("zuoci"), "post-ritual single presence: Nanhua in study, Yuji & Zuoci in yards")
		await _kit()
		await _snap("control")
		if phase == "tour":
			await _tour()
		elif phase == "road":
			await _road()
		elif phase == "keys":
			await _keys()
	if not failed:
		print("VALLEY PASS ", phase, " checks=", checks_passed)
	await AudioManager.quit_game()

func _kit() -> void:
	await _check(GameState.gold == 180 and GameState.get_item_count("jinchuang_balm") == 2 and GameState.get_item_count("cloud_valley_herbs") == 2 and GameState.get_item_count("armillary_shard") == 1, "kit exact")

func _visit_item(id: String, choice := "") -> void:
	await _click_talk_or_use(id)
	if choice != "":
		await _choose(choice)
	await _close_lines()

func _enter(id: String, snap_yard := true, snap_room := true, room_tag := "") -> void:
	var h: Dictionary = Layout.ROOMS[id]
	await _bring_onscreen("enter_" + id)
	if snap_yard:
		await _snap(id + "_yard")
	await _click_portal("enter_" + id, h.scene)
	await _check(GameState.player_pos == h.inside and GameState.player_dir == h["in"] and GameState.scene_return_stack.back().anchor == "enter_" + id, "room " + id)
	if snap_room:
		await _snap(room_tag if room_tag != "" else (id + "_room"))

func _leave(id: String, snap_return := true, return_tag := "") -> void:
	var h: Dictionary = Layout.ROOMS[id]
	await _click_portal("exit_to_yard", Layout.OUTSIDE)
	if snap_return:
		await _snap(return_tag if return_tag != "" else (id + "_return"))
	var s = tree.current_scene
	var portal: Dictionary = s.portals.filter(func(p): return p.id == "enter_" + id).front()
	await _check(s._pointer_entity(portal.hit.get_center()).get("id", "") == portal.id, "painted doorway " + id)
	await _check(GameState.player_pos == h.return_at and GameState.player_dir == h.out and not tree.current_scene.dialogue.is_open(), "back to " + id)

func _tour() -> void:
	var s = tree.current_scene
	await _click(Vector2(44, 265), MOUSE_BUTTON_RIGHT)
	await _press("地图")
	await _snap("map")
	await _check(s._map.visible, "map via mouse")
	await _click(Vector2(132, 128))
	var p := await _frame_scroll()
	await _click(p)
	await _frames(7)
	await _check(s._auto_interact, "started distant pickup")
	await _click(Vector2(80, 260), MOUSE_BUTTON_RIGHT)
	await _check(not s._auto_interact and not s.hud.is_modal_open() and not GameState.has_item("star_rubbing_1"), "cancel pickup")
	await _visit_item("scroll_table")
	await _visit_item("scroll_table")
	await _check(GameState.wisdom == 15 and GameState.get_item_count("star_rubbing_1") == 1, "single rubbing")
	await _visit_item("armillary_sphere")

	# 1. Nanhua: starts ONLY inside study; verify repeated enter/exit does not clone/teleport;
	# inspect furnishings, test recoverable misread, commit "people" -> Nanhua moves out to yard.
	await _bring_onscreen("enter_nanhua")
	await _check(not _has_npc("nanhua"), "Nanhua absent outdoors while waiting inside study")
	await _visit_item("star_notes")
	await _enter("nanhua")
	await _check(_has_npc("nanhua"), "Nanhua present inside study")
	# Repeated exit & re-enter before event must keep Nanhua indoors without teleporting
	await _leave("nanhua", false)
	await _check(not _has_npc("nanhua"), "repeated exit keeps Nanhua absent outdoors")
	await _enter("nanhua", false, false)
	await _check(_has_npc("nanhua"), "repeated re-enter keeps Nanhua inside study")
	await _visit_item("shelf")
	await _visit_item("star_notes")
	await _click_talk_or_use("nanhua")
	await _choose("cv_nh_pin_office")
	await _choose("cv_close")
	await _close_lines()
	await _check(not ValleyEvents.nanhua_done(), "recoverable Nanhua misread does not lock")
	await _click_talk_or_use("nanhua")
	await _choose("cv_nh_pin_ford")
	await _choose("cv_nh_people")
	await _close_lines()
	await _frames(30)
	await _check(ValleyEvents.nanhua_outcome() == "people" and not _has_npc("nanhua"), "Nanhua departs study cleanly after star-chart choice")
	await _snap("nanhua_room_after")
	await _visit_item("star_notes")
	await _leave("nanhua")
	await _check(_has_npc("nanhua"), "Nanhua now stands outdoors in roadside yard")
	await _visit_item("nanhua")

	# 2. NE mountain trail screenshot + Yuji: starts ONLY outdoors; empty room keeps furnishings
	# explorable; wrong leaf retry, sort at indoor mill, choose travelers -> Yuji moves indoors.
	await _bring_onscreen("armillary_sphere")
	await _walk_to_world(Vector2(3980, 1410))
	await _snap("ne_trail")
	await _bring_onscreen("enter_yuji")
	await _check(_has_npc("yuji"), "Yuji present in herb yard")
	await _enter("yuji", true, true, "yuji_room_empty")
	await _check(not _has_npc("yuji"), "Yuji absent indoors while tending yard (zero clone)")
	await _visit_item("yuji_cabinet")
	await _visit_item("yuji_stove")
	await _visit_item("sort", "cv_leaf_round")
	await _leave("yuji", false)
	await _check(_has_npc("yuji"), "repeated pharmacy exit keeps Yuji outdoors without teleporting")
	await _visit_item("leaves")
	await _visit_item("yuji_rack")
	await _enter("yuji", false, false)
	await _visit_item("sort", "cv_leaf_point")
	await _leave("yuji", false)
	await _click_talk_or_use("yuji")
	await _choose("cv_yj_travelers")
	await _close_lines()
	await _frames(30)
	await _check(ValleyEvents.yuji_outcome() == "travelers" and not _has_npc("yuji"), "Yuji moves cleanly inside pharmacy after relief choice")
	await _snap("yuji_return")
	await _enter("yuji", false, true, "yuji_room")
	await _check(_has_npc("yuji"), "Yuji now stands inside pharmacy")
	await _visit_item("yuji", "cv_close")
	await _leave("yuji", false)
	await _check(not _has_npc("yuji"), "Yuji stays absent from yard after moving indoors")

	# 3. NW mountain trail screenshot + Zuoci: starts ONLY outdoors; empty room keeps furnishings
	# explorable; skip tutorial without battle; complete martial insight -> Zuoci moves indoors.
	await _bring_onscreen("armillary_sphere")
	await _walk_to_world(Vector2(2820, 1410))
	await _snap("nw_trail")
	await _bring_onscreen("enter_zuoci")
	await _check(_has_npc("zuoci"), "Zuoci present in training yard")
	await _visit_item("zuoci", "cv_skip_tutorial")
	await _check(GameState.tutorial_completed, "skip without battle")
	await _visit_item("roots")
	await _enter("zuoci", true, true, "zuoci_room_empty")
	await _check(not _has_npc("zuoci"), "Zuoci absent indoors while in yard (zero clone)")
	await _visit_item("steps")
	await _visit_item("zuoci_rack")
	await _leave("zuoci", false)
	await _check(_has_npc("zuoci"), "repeated training room exit keeps Zuoci in yard")
	await _click_talk_or_use("zuoci")
	await _choose("cv_zuoci_insight")
	await _choose("cv_zc_tempo")
	await _close_lines()
	await _frames(30)
	await _check(ValleyEvents.zuoci_outcome() == "tempo" and not _has_npc("zuoci"), "Zuoci moves cleanly inside training house after martial exchange")
	await _snap("zuoci_return")
	await _enter("zuoci", false, true, "zuoci_room")
	await _check(_has_npc("zuoci"), "Zuoci now stands inside training house")
	await _visit_item("steps")
	await _visit_item("zuoci", "cv_close")
	await _check(GameState.wisdom == 15 and GameState.benevolence == 10 and GameState.courage == 10, "optional sage events add zero free virtue spam")
	await _kit()
	await _click(Vector2(80, 240), MOUSE_BUTTON_RIGHT)
	await _press("系统")
	await _press("覆盖此档" if GameState.get_slot_metadata(1).exists else "存入此档")
	await _frames(10)
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GameState.resolve_slot_path(1)))
	await _check(saved.current_scene == Layout.ROOMS.zuoci.scene and Vector2(saved.player_pos[0], saved.player_pos[1]).is_equal_approx(GameState.player_pos), "manual room save")

func _training() -> void:
	await _click_talk_or_use("zuoci")
	await _choose("cv_start_tutorial")
	await _scene("gudu_battle")
	await _advance(tree.current_scene._dialogue)
	await _frames(36)
	if tree.current_scene.input_mode != "main_menu":
		await _click(Vector2(620, 360), MOUSE_BUTTON_RIGHT)
	await _press("结束演武")
	await _press("结束演武")
	await _scene(Layout.OUTSIDE)
	await _check(GameState.player_pos == Layout.TRAINING and GameState.player_dir == "SE" and GameState.scene_return_stack.is_empty(), "retreat to C, room popped")
	await _check(bool(GameState.world_flags.get("cv_trial_retreated", false)) and not _has_npc("zuoci"), "retreat recorded and Zuoci remains indoors (no clone outdoors)")
	await _snap("training")
	# Outdoor dummy still works cleanly even while Zuoci is indoors
	await _click_talk_or_use("training_dummy")
	await _choose("cv_start_tutorial")
	await _scene("gudu_battle")
	await _win()
	await _check(GameState.player_pos == Layout.TRAINING and GameState.player_dir == "SE" and GameState.tutorial_completed and bool(GameState.world_flags.get("cv_trial_won", false)), "repeat win returns to C and records victory")
	await _kit()
	await _out()
	await _back()
	await _check(_has_npc("nanhua") and not _has_npc("yuji") and not _has_npc("zuoci"), "re-entering valley keeps exact single-authoritative presence")
	await _kit()

func _out() -> void:
	await _bring_onscreen("exit_to_overworld")
	await _snap("gate")
	await _click_portal("exit_to_overworld", "overworld_map")
	await _check(GameState.overworld_pos == Vector2(5790, 2935) and GameState.prologue_completed and GameState.scene_return_stack.is_empty(), "world gate")

func _back() -> void:
	await _overworld_gate(Layout.OUTSIDE)
	await _scene(Layout.OUTSIDE)
	await _check(GameState.player_pos == Layout.RETURN and GameState.player_dir == "NW" and not tree.current_scene._is_blocked(GameState.player_pos), "walkable B")
	await _snap("debrief" if tree.current_scene.dialogue.is_open() else "return")

func _win() -> void:
	var bs = tree.current_scene
	await _advance(bs._dialogue)
	for turn in 300:
		if bs._result_modal.visible:
			await _press("返回云谷")
			await _scene(Layout.OUTSIDE)
			return
		if bs.battle_phase != "player_input" or bs.current_unit.is_empty():
			await _frames(8)
			continue
		var foe: Dictionary = bs.units.filter(func(u): return u.team == "enemy" and u.alive).front()
		var cell: Vector2i = bs.current_unit.cell
		if BattleAI.manhattan(cell, foe.cell) > 1 and bs.moved_steps_this_turn == 0:
			var best := cell
			for c in bs.reachable_cells:
				if bs._get_unit_at_cell(c).is_empty() and BattleAI.manhattan(c, foe.cell) < BattleAI.manhattan(best, foe.cell):
					best = c
			await _click(bs.cell_to_screen(best))
			await _frames(52)
			continue
		if bs.input_mode != "main_menu":
			await _click(Vector2(620, 360), MOUSE_BUTTON_RIGHT)
		await _press("攻击")
		await _button(bs._submenu_buttons[0])
		await _check(foe.cell in bs._legal_targets(), "actual target preview")
		await _click(bs.cell_to_screen(foe.cell))
		await _frames(45)
	await _fail("trial did not finish")

func _keys() -> void:
	var s = tree.current_scene
	await _key(KEY_M)
	await _check(s._map.visible, "M")
	await _key(KEY_M)
	await _click(await _frame_scroll())
	await _hold_key(KEY_S, 6)
	await _check(not s._auto_interact and not GameState.has_item("star_rubbing_1"), "direction cancels")
	await _bring_onscreen("enter_nanhua")
	var h: Dictionary = Layout.ROOMS.nanhua
	var target := _world_to_screen(h.door + Vector2(-85, 45))
	await _click(target)
	await _frames(135)
	await _check(GameState.current_scene == Layout.OUTSIDE and s.player.position.distance_to(h.door + Vector2(-85, 45)) < 8, "ground near door walks without transition")
	await _click_portal("enter_nanhua", h.scene)
	# Fallible hasty pin inside Nanhua study -> Nanhua moves out to yard
	await _click_talk_or_use("nanhua")
	await _choose("cv_nh_pin_office")
	await _choose("cv_nh_hasty_confirm")
	await _close_lines()
	await _frames(30)
	await _check(ValleyEvents.nanhua_outcome() == "hasty" and not _has_npc("nanhua"), "fallible hasty pin resolves and moves Nanhua out of study")
	await _leave("nanhua")
	await _check(_has_npc("nanhua"), "Nanhua now stands outside after hasty pin")
	await _hold_key(KEY_RIGHT, 32)
	await _hold_key(KEY_UP, 15)
	await _key(KEY_E)
	await _scene(h.scene)
	await _check(not _has_npc("nanhua"), "re-entering study via E keeps Nanhua absent indoors")
	await _leave("nanhua", false)

func _road() -> void:
	await _check(ValleyEvents.journal_entries().is_empty(), "direct downhill has zero optional-event journal clutter")
	await _out()
	await _check(not GameState.tutorial_completed, "direct exit without training")
	await _back()
	await _check(not tree.current_scene.dialogue.is_open(), "no second awakening")
	await _check(not _has_npc("nanhua") and _has_npc("yuji") and _has_npc("zuoci"), "returning before Huaiyin preserves exact post-ritual locations")
	await _kit()
	await _out()
	await _overworld_gate("huaiyin_town")
	await _scene("huaiyin_town")
	await _visit_item("elder_zhou", "zhou_accept_benevolent")
	await _visit_item("five_bowls", "tags_accept")
	await _click_portal("enter_tavern", "zuiyue_tavern")
	await _visit_item("xu_chu", "model_try")
	await _visit_item("wagon_table", "model_hold")
	await _click_talk_or_use("liu_erniang")
	await _choose("liu_talk")
	await _choose("take_herbal_wine")
	await _close_lines()
	await _visit_item("xu_chu", "route_diplomacy")
	await _click_portal("exit_to_town", "huaiyin_town")
	await _click_portal("go_gudu_battle", "gudu_ford")
	await _visit_item("hut", "tags_pick")
	await _visit_item("tracks", "snare_short")
	await _visit_item("pier")
	await _click_talk_or_use("tiezhua_xiong")
	await _choose("snare_talk")
	await _choose("snare_terms")
	await _frames(26)
	await _close_lines()
	await _visit_item("cartman_shisheng", "seat")
	await _visit_item("cartman_alu", "wedge")
	await _visit_item("loose_chock")
	await _visit_item("cart", "chock_down")
	await _visit_item("heer", "send_home")
	await _click_portal("town", "huaiyin_town")
	await _visit_item("elder_zhou")
	await _check(GameState.quest_stage == 4, "reported to Zhou")
	await _click_portal("exit_to_overworld", "overworld_map")
	await _back()
	await _check(tree.current_scene.dialogue.is_open() and GameState.world_flags.has("cv_debrief_1_done"), "debrief")
	await _close_lines()
	# Post-Huaiyin single presence even when all optional events were skipped before leaving
	await _check(_has_npc("nanhua") and not _has_npc("yuji") and not _has_npc("zuoci"), "post-Huaiyin presence: Nanhua outdoors, Yuji & Zuoci indoors")
	await _visit_item("nanhua", "cv_close")
	await _enter("nanhua", false, false)
	await _check(not _has_npc("nanhua"), "post-Huaiyin Nanhua study has no clone")
	await _leave("nanhua", false)
	await _out()
	await _back()
	await _check(not tree.current_scene.dialogue.is_open(), "debrief once")
