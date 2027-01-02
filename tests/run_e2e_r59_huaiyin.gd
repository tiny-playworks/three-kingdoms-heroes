extends Node

# R59 Real-Graphics Isolated E2E Verification Suite
# Drives real mouse/keyboard inputs from the Title screen on isolated saves
# under res://.godot/r59-verify/<track>/ (never touches player saves).
# Tracks:
#   --main     : Cloud Valley pickup/cancel/dedup -> Huaiyin all interiors/portals/map/names/journal/potter/shop/forge/tavern/guestroom -> Gudu peace -> revisit -> manual save
#   --resume   : Cold restart load from Manual Slot 1 -> verify persistence & zero duplicate rewards/ledger
#   --negative : Negative ledger outcomes (single kiln, bell rang, battle with honed blade, delegated rescue) + journal failed/ledger views

const OUT := "res://.godot/r59-verify/"
const Ledger := preload("res://scripts/systems/behavior_ledger.gd")
const Journal := preload("res://scripts/systems/journey_log.gd")
const Library := preload("res://scripts/systems/encyclopedia.gd")
const Paving := preload("res://scripts/world/huaiyin_paving.gd")

var tree: SceneTree
var args := OS.get_cmdline_user_args()
var track := "main"
var captured := {}
var checks_passed := 0

func _ready() -> void:
	tree = get_tree()
	process_mode = Node.PROCESS_MODE_ALWAYS
	if "--r59-verify" not in args or not OS.get_environment("APPDATA").ends_with("r59-verify") or DisplayServer.get_name() == "headless":
		printerr("R59 REFUSED: must run with --r59-verify, isolated APPDATA=.../r59-verify, and real graphics")
		tree.quit(2)
		return
	if "--resume" in args:
		track = "main"
	elif "--negative" in args:
		track = "negative"
	GameState.save_dir_override = OUT + track
	Preferences.path = OUT + "preferences_" + track + ".cfg"
	_run.call_deferred()

func _frames(n := 4) -> void:
	for _i in n:
		await tree.process_frame

func _snap(label: String) -> void:
	var tag := ("resume_" if "--resume" in args else (track + "_")) + label
	if captured.has(tag):
		return
	captured[tag] = true
	await _frames(5)
	RenderingServer.force_draw(false)
	var img := get_viewport().get_texture().get_image()
	var err := img.save_webp(OUT + tag + ".webp", false, 0.92) if img != null else ERR_UNAVAILABLE
	print("R59 SNAP ", tag, " scene=", GameState.current_scene, " stage=", GameState.quest_stage, " gold=", GameState.gold, " err=", err)
	if err != OK:
		await _fail("capture failed " + tag)

func _fail(why: String) -> void:
	printerr("R59 FAIL: ", why, " scene=", GameState.current_scene, " pos=", GameState.player_pos)
	await _snap("failed")
	tree.quit(1)

func _check(ok: bool, msg: String) -> void:
	if ok:
		checks_passed += 1
		print("[R59 PASS] ", msg)
	else:
		await _fail(msg)

func _key(key: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = key
		ev.pressed = down
		Input.parse_input_event(ev)
		await _frames(2)

func _hold_key(key: Key, frames := 8) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(frames)
	var up := InputEventKey.new()
	up.keycode = key
	up.pressed = false
	Input.parse_input_event(up)
	await _frames(2)

func _hover(p: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	get_viewport().push_input(m, true)
	await _frames(3)

func _click(p: Vector2, btn := MOUSE_BUTTON_LEFT) -> void:
	await _hover(p)
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	get_viewport().push_input(m, true)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = p
		e.global_position = p
		e.button_index = btn
		e.pressed = down
		get_viewport().push_input(e, true)
	await _frames(3)

func _button(ctrl: Control) -> void:
	await _frames(6)
	await _check(is_instance_valid(ctrl) and ctrl.is_visible_in_tree(), "visible button " + str(ctrl))
	await _click(ctrl.get_global_rect().get_center())
	await _frames(3)

func _press(caption: String) -> void:
	await _frames(3)
	for b in tree.current_scene.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and caption in b.text and not b.disabled:
			await _button(b)
			return
	await _fail("missing button: " + caption)

func _scene(id: String) -> void:
	for _i in 180:
		var s := tree.current_scene
		if s and s.scene_file_path.ends_with("/" + id + ".tscn"):
			await _frames(14)
			return
		await _frames(1)
	await _fail("expected scene " + id + " got " + str(tree.current_scene))

func _advance(d) -> void:
	for _n in 35:
		if not is_instance_valid(d) or not d.is_open() or d._waiting_choice:
			return
		await _click(Vector2(70, 160))
	await _fail("dialogue stalled")

func _choose(id: String) -> void:
	var d = tree.current_scene.dialogue
	await _advance(d)
	for _p in 5:
		for btn in d._choices_box.get_children():
			if btn.get_meta("choice_id", "") == id and btn.is_visible_in_tree():
				await _button(btn)
				return
		if not d._next.is_visible_in_tree() or d._next.disabled:
			break
		await _button(d._next)
	await _fail("missing choice: " + id + " in " + d._text_label.get_parsed_text())

func _close_lines() -> void:
	if is_instance_valid(tree.current_scene) and "dialogue" in tree.current_scene:
		await _advance(tree.current_scene.dialogue)

func _world_to_screen(pt: Vector2) -> Vector2:
	return tree.current_scene.get_canvas_transform() * pt

func _hit_point_for(id: String) -> Vector2:
	var s = tree.current_scene
	for door in s.portals:
		if door.id == id:
			if door.has("marker_rect"):
				return Rect2(door.marker_rect).get_center()
			return door.get("landing", Rect2(door.rect).get_center())
	for it in s.interactables:
		if it.id == id:
			if id == "scroll_table":
				var sp: Sprite2D = it.silhouette
				return sp.to_global(sp.get_rect().position + Vector2(124, 52))
			if id == "curio_desk":
				return Vector2(736, 366)
			if id == "shrine_scroll":
				var sp2: Sprite2D = it.silhouette
				return sp2.to_global(sp2.get_rect().get_center())
			if it.has("silhouette"):
				var sp3: Sprite2D = it.silhouette
				return sp3.to_global(sp3.get_rect().get_center())
			if it.node != null:
				var body := Vector2(it.pos) - Vector2(0, it.node.sprite_scale * 105.0)
				if s._pointer_entity(body).get("id", "") != id:
					var plates: Dictionary = s.markers_overlay._canvas._name_rects
					if plates.has(id):
						return s.make_canvas_position_local(plates[id].get_center())
				return body
			return it.get("aim", Vector2(it.pos))
	return Vector2(-1, -1)

func _approach_for(id: String) -> Vector2:
	var s = tree.current_scene
	for door in s.portals:
		if door.id == id:
			return door.get("landing", Rect2(door.rect).get_center())
	for it in s.interactables:
		if it.id == id:
			return s._approach_point(it)
	return Vector2(-1, -1)

# Walk via empty-ground clicks until target hit point is comfortably inside viewport,
# ensuring walking past NPCs/doors NEVER accidentally triggers dialogue or scene change.
func _bring_onscreen(id: String) -> Vector2:
	var window := Rect2(20, 18, 1240, 688)
	var start_scene := GameState.current_scene
	for _step in 22:
		var s = tree.current_scene
		var target := _hit_point_for(id)
		await _check(target.x >= 0, "entity exists: " + id)
		var sp := _world_to_screen(target)
		if window.has_point(sp):
			return sp
		var dest := _approach_for(id)
		var route: PackedVector2Array = s._plan_route_to(dest)
		var aim_world := Vector2(-1, -1)
		if not route.is_empty():
			for pt in route:
				var scr := _world_to_screen(pt)
				if window.has_point(scr) and s._pointer_entity(pt).is_empty() and not s._is_blocked(pt):
					aim_world = pt
		# In a forked valley the next bend can itself be off screen.
		# Follow the visible part of the path instead of clicking into a hillside.
		if start_scene == GameState.Valley.OUTSIDE and aim_world.x < 0 and not route.is_empty():
			var origin: Vector2 = s.player.position
			for pt in route:
				var n := ceili(origin.distance_to(pt)/18.0)
				for i in range(1,n+1):
					var part := origin.lerp(pt,float(i)/n)
					if window.has_point(_world_to_screen(part)) and s._pointer_entity(part).is_empty() and not s._is_blocked(part):
						aim_world = part
				origin = pt
		var scr_pt := _world_to_screen(aim_world) if aim_world.x >= 0 else Vector2(-1, -1)
		if scr_pt.x < 0 or not window.has_point(scr_pt):
			var pscr := _world_to_screen(s.player.position)
			var base_dir := (sp - pscr).normalized()
			for dist: float in [240.0, 180.0, 120.0]:
				for ang: float in [0.0, 0.35, -0.35, 0.7, -0.7, 1.1, -1.1]:
					var cand: Vector2 = (pscr + base_dir.rotated(ang) * dist).clamp(window.position + Vector2(20, 20), window.end - Vector2(20, 20))
					var w_cand: Vector2 = s.make_canvas_position_local(cand)
					if s._pointer_entity(w_cand).is_empty() and not s._is_blocked(w_cand):
						scr_pt = cand
						break
				if scr_pt.x >= 0:
					break
		await _check(scr_pt.x >= 0, "found safe empty ground point walking toward " + id)
		await _click(scr_pt)
		for _f in 420:
			if GameState.current_scene != start_scene or s.dialogue.is_open() or s.click_target.x < 0:
				break
			await _frames(1)
		# Wait for camera smoothing before picking another screen-space point.
		await _frames(32)
		await _check(GameState.current_scene == start_scene and not s.dialogue.is_open(), "empty ground walk did not auto-trigger while moving toward " + id)
	return _world_to_screen(_hit_point_for(id))

# Click target directly with mouse and verify auto-approach + auto-execution WITHOUT pressing E!
func _click_talk_or_use(id: String, expect_cursor := "") -> void:
	var scr := await _bring_onscreen(id)
	var s = tree.current_scene
	await _hover(scr)
	if expect_cursor != "":
		var cur: String = s.cursor_at(scr)
		await _check(cur == expect_cursor, "cursor for %s expected %s got %s" % [id, expect_cursor, cur])
	await _click(scr)
	for _f in 420:
		if not is_instance_valid(s) or s.dialogue.is_open():
			await _frames(4)
			return
		if s.click_target.x < 0 and not s._auto_interact:
			break
		await _frames(1)
	await _check(is_instance_valid(s) and s.dialogue.is_open(), "left-click auto-triggered dialogue/pickup for " + id)

func _click_portal(id: String, expected_scene: String) -> void:
	var scr := await _bring_onscreen(id)
	var s = tree.current_scene
	await _hover(scr)
	await _check(s.cursor_at(scr) == "door", "door cursor on portal " + id)
	await _click(scr)
	for _f in 420:
		var cur := tree.current_scene
		if cur and cur.scene_file_path.ends_with("/" + expected_scene + ".tscn"):
			await _frames(14)
			return
		if is_instance_valid(s) and s.dialogue.is_open():
			await _frames(4)
			return
		await _frames(1)
	await _fail("left-click portal %s did not reach %s (stuck in %s)" % [id, expected_scene, GameState.current_scene])

func _check_overlay_hygiene(label: String) -> void:
	await _frames(4)
	var s = tree.current_scene
	await _check(is_instance_valid(s.markers_overlay), label + " has WorldMarkersOverlay")
	var canvas = s.markers_overlay._canvas
	var nrects: Dictionary = canvas._name_rects
	var prects: Dictionary = canvas._portal_rects
	# Check zero overlapping nameplates and zero "按 E" text on portals
	var all_rects: Array[Rect2] = []
	for pid in prects:
		all_rects.append(prects[pid])
	for door in s.portals:
		var cap := String(door.get("sign_caption", door.get("label", "")))
		await _check("按 E" not in cap and "[E]" not in cap and "按E" not in cap, label + " portal has no permanent E tutorial: " + cap)
	var names_list := nrects.keys()
	for i in names_list.size():
		var r1: Rect2 = nrects[names_list[i]]
		for j in range(i + 1, names_list.size()):
			var r2: Rect2 = nrects[names_list[j]]
			await _check(not r1.intersects(r2), "%s non-overlapping NPC names: %s vs %s" % [label, names_list[i], names_list[j]])
		for pr in all_rects:
			await _check(not r1.intersects(pr), "%s NPC name %s does not overlap portal icon" % [label, names_list[i]])

func _overworld_gate(id: String) -> void:
	var s = tree.current_scene
	var pos: Vector2 = WorldRegistry.get_accessible_node(id).gate_pos
	for _i in 60:
		if s.dialogue.is_open():
			var d = s.dialogue
			await _advance(d)
			for action in ["enc_intimidate", "enc_bribe", "enc_smoke", "enc_evade"]:
				var picked := false
				for b in d._choices_box.get_children():
					if b.get_meta("choice_id", "") == action and b.is_visible_in_tree():
						await _button(b)
						picked = true
						break
				if picked:
					break
			await _advance(d)
			continue
		var gate_screen := _world_to_screen(pos)
		if Rect2(20, 60, 1240, 580).has_point(gate_screen):
			await _check(s.cursor_at(gate_screen) == "door", "world gate cursor " + id)
			await _click(gate_screen)
			for _frame in 360:
				if not is_instance_valid(s) or not s.is_inside_tree():
					return
				if s.dialogue.is_open() or s._walk_path.is_empty():
					break
				await _frames(1)
			continue
		var path = s._path_to(pos)
		await _check(not path.is_empty(), "overworld route to " + id)
		var view: Transform2D = s.get_canvas_transform()
		var aim := view * Vector2(path[0])
		await _click(view * s.player.position + (aim - view * s.player.position).limit_length(260.0))
		for _frame in 95:
			if not is_instance_valid(s) or not s.is_inside_tree():
				return
			if s.dialogue.is_open() or s._walk_path.is_empty():
				break
			await _frames(1)
		await _frames(4)
	await _fail("could not reach overworld gate " + id)

func _run() -> void:
	reparent(tree.root)
	await _frames(30)
	if "--resume" in args:
		await _run_resume()
	elif "--negative" in args:
		await _run_negative()
	else:
		await _run_main()
	print("========================================")
	print("R59 E2E PASS track=%s checks=%d" % ["resume" if "--resume" in args else track, checks_passed])
	print("========================================")
	await AudioManager.quit_game()

func _start_from_title() -> void:
	await _press("启程入世")
	await _press("确认入世")
	await _scene("opening_sequence")
	await _press("跳过开场")
	await _scene("cloud_valley_observatory")
	await _choose("cv_q_wisdom")
	await _close_lines()
	await _check(GameState.gold == 180 and GameState.claimed_rewards.has("cv_starter_kit"), "Title -> Cloud Valley starter kit granted")

func _frame_scroll() -> Vector2:
	var s = tree.current_scene
	var p := _world_to_screen(_hit_point_for("scroll_table"))
	if not Rect2(20,18,1240,688).has_point(p):
		var approach := Vector2.ZERO
		for x in range(3320, 3450, 12):
			var at := Vector2(x,1680)
			if s._pointer_entity(at).is_empty() and not s._is_blocked(at) and not s._plan_route_to(at).is_empty():
				approach = at
				break
		await _check(approach != Vector2.ZERO,"open terrace beside the armillary")
		await _click(_world_to_screen(approach))
		for i in 240:
			if s.click_target.x < 0:
				break
			await _frames(1)
		await _frames(64)
		p = _world_to_screen(_hit_point_for("scroll_table"))
	await _check(Rect2(20,18,1240,688).has_point(p) and s.cursor_at(p) == "treasure","scroll visible beyond pickup range")
	return p

func _run_main() -> void:
	await _start_from_title()
	var s = tree.current_scene
	await _check_overlay_hygiene("cloud_valley")
	await _check(s.interactables.any(func(it): return it.id == "nanhua" and it.node.position == GameState.Valley.ROOMS.nanhua.at), "Nanhua returned to the roadside court")

	# 1. Cloud Valley hidden bamboo scroll: hover treasure -> far click -> WASD cancel -> right-click cancel -> auto-path pickup -> dedup
	var scroll_scr := await _frame_scroll()
	await _hover(scroll_scr)
	await _check(s.cursor_at(scroll_scr) == "treasure", "Far hidden scroll_table shows treasure cursor")
	await _click(scroll_scr)
	await _frames(8)
	await _check(s._auto_interact and s.pending_interact_id == "scroll_table", "Far click starts auto-approach to scroll_table")
	await _hold_key(KEY_S, 6)
	await _check(not s._auto_interact and s.pending_interact_id == "" and not GameState.has_item("star_rubbing_1"), "WASD cleanly cancels auto-pickup")

	scroll_scr = _world_to_screen(_hit_point_for("scroll_table"))
	await _click(scroll_scr)
	await _frames(8)
	await _check(s._auto_interact, "Re-click starts auto-approach again")
	await _click(Vector2(640, 360), MOUSE_BUTTON_RIGHT)
	await _frames(4)
	await _check(not s._auto_interact and not s.hud.is_modal_open() and not GameState.has_item("star_rubbing_1"), "Right-click while walking cancels auto-pickup without opening menu")

	# Now let full obstacle-avoiding pathfinding around armillary sphere complete and auto-pickup!
	await _click_talk_or_use("scroll_table")
	await _close_lines()
	await _check(GameState.has_item("star_rubbing_1") and GameState.get_item_count("star_rubbing_1") == 1, "Far click around armillary auto-picked star_rubbing_1")

	# Verify post-pickup cursor becomes inspect and near-click cannot duplicate
	scroll_scr = _world_to_screen(_hit_point_for("scroll_table"))
	await _hover(scroll_scr)
	await _check(s.cursor_at(scroll_scr) == "inspect", "Claimed scroll_table switches cursor from treasure/pickup to inspect")
	await _click_talk_or_use("scroll_table", "inspect")
	await _close_lines()
	await _check(GameState.get_item_count("star_rubbing_1") == 1, "Re-clicking claimed scroll_table never duplicates reward")
	await _snap("01_valley_names_portal")

	# Check Nanhua at his court, then click the exit portal to enter the overworld.
	await _bring_onscreen("nanhua")
	await _check(s.markers_overlay._canvas._name_rects.has("nanhua"), "Cloud Valley overhead nameplate visible for Nanhua")
	await _click_portal("exit_to_overworld", "overworld_map")
	await _overworld_gate("huaiyin_town")
	await _scene("huaiyin_town")

	# 2. Huaiyin Street: overhead names, empty ground walk-past, click NPC to talk, Map landmarks, Journal main/side+rewards
	s = tree.current_scene
	await _check_overlay_hygiene("huaiyin_town")
	# Empty ground click near Zhou must NOT auto-open dialogue
	var empty_world := Paving.point(280, 910)
	var empty_scr := _world_to_screen(empty_world)
	await _click(empty_scr)
	for _f in 90:
		if s.click_target.x < 0:
			break
		await _frames(1)
	await _check(not s.dialogue.is_open(), "Empty ground click walks cleanly without auto-talking to Zhou")

	# Far click NPC Elder Zhou -> auto-walk & talk!
	await _click_talk_or_use("elder_zhou", "grab_hand")
	await _advance(s.dialogue)
	await _snap("02_zhou_main_accept")
	await _check("主线" in str(s.dialogue._lines) and "220" in str(s.dialogue._lines), "Zhou acceptance shows 主线 and real reward")
	await _choose("zhou_accept_benevolent")
	await _close_lines()
	await _check(GameState.quest_stage == 1, "Accepted main quest via click-to-talk")

	# Open M district map -> verify landmarks (车棚, 村井, 粮棚, 书案, 五碗摊)
	await _key(KEY_M)
	await _frames(6)
	await _check(s._map.visible, "Huaiyin M district map opened")
	var lm_names: Array[String] = []
	for lm in s._map._scene_landmarks():
		lm_names.append(String(lm.name))
	await _check("车棚" in lm_names and "村井" in lm_names and "粮棚" in lm_names and "书案" in lm_names, "Huaiyin M map includes 车棚/村井/粮棚/书案 landmarks")
	await _snap("03_huaiyin_map_landmarks")
	await _key(KEY_M)
	await _frames(4)

	# Open J Journal -> verify Main badge + truthful reward
	await _key(KEY_J)
	await _frames(6)
	await _snap("04_journal_main")
	await _key(KEY_ESCAPE)
	await _frames(4)

	# Accept side quest five_bowls via left-click
	await _click_talk_or_use("five_bowls", "inspect")
	await _choose("tags_accept")
	await _close_lines()

	# 3. Huaiyin hidden collectible shrine_scroll: far click auto-path & pickup + dedup!
	await _click_talk_or_use("shrine_scroll", "treasure")
	await _close_lines()
	await _check(GameState.collected_spots.has("huaiyin_shrine_scroll") and GameState.get_item_count("jixing_scroll") == 1, "Huaiyin shrine_scroll far click auto-picked jixing_scroll once")
	await _snap("05_shrine_pickup")
	await _click_talk_or_use("shrine_scroll", "inspect")
	await _close_lines()
	await _check(GameState.get_item_count("jixing_scroll") == 1, "Huaiyin shrine_scroll cannot be collected twice")

	# 4. Potter Yard + Potter House (2-layer portals + click-to-talk + shared stamp + BehaviorLedger + anti-omniscience)
	await _click_portal("enter_potter", "huaiyin_potter_yard")
	await _check_overlay_hygiene("potter_yard")
	await _snap("06_potter_yard")
	await _click_portal("enter_potter_house", "huaiyin_potter_house")
	await _check_overlay_hygiene("potter_house")
	await _click_talk_or_use("cabinet")
	await _close_lines()
	await _click_portal("exit_to_yard", "huaiyin_potter_yard")
	await _click_talk_or_use("potter_bowls")
	await _choose("potter_turn")
	await _close_lines()
	await _click_talk_or_use("potter_daughter", "grab_hand")
	await _choose("stamp_story")
	await _close_lines()
	await _click_talk_or_use("workbench")
	await _choose("stamp_light")
	await _close_lines()
	await _click_portal("exit_to_town", "huaiyin_town")

	var gold_before_potter := GameState.gold
	await _click_talk_or_use("potter", "grab_hand")
	await _choose("stamp_silver")
	await _close_lines()
	await _check(GameState.gold == gold_before_potter - 12 and Ledger.has_event("huaiyin.potter_stamp.shared_silver"), "Potter shared_silver debited 12 silver and recorded in BehaviorLedger")
	await _check(Ledger.npc_knows("basket", "huaiyin.potter_stamp.shared_silver") and not Ledger.npc_knows("watch_east", "huaiyin.potter_stamp.shared_silver"), "West alley basket knows potter stamp; east gate guard does NOT")
	await _click_talk_or_use("basket", "grab_hand")
	await _check("双月牙" in str(tree.current_scene.dialogue._lines), "West alley neighbor Ah Ling references double-crescent kiln")
	await _close_lines()

	# 5. Apothecary Interior: hidden curio_desk around grinder + Lan Gu clay-jar 5-silver discount!
	await _click_portal("enter_shop", "huaiyin_shop_interior")
	await _check_overlay_hygiene("shop_interior")
	await _snap("07_shop_interior")
	await _click_talk_or_use("curio_desk", "treasure")
	await _choose("riddle_tianxuan")
	await _close_lines()
	await _check(GameState.has_item("star_rubbing_2"), "Curio desk far-click around grinder auto-triggered riddle & granted star_rubbing_2")
	var gold_before_pouch := GameState.gold
	await _click_talk_or_use("herbalist", "grab_hand")
	await _check("小满" in str(tree.current_scene.dialogue._lines), "Lan Gu cites Xiaoman's double-crescent jars")
	await _choose("pouch_fill")
	await _close_lines()
	await _check(GameState.gold == gold_before_pouch - 40 and GameState.has_item("huiqi_pill"), "Lan Gu applied real 5-silver jar discount (45 -> 40)")
	await _click_portal("exit_shop", "huaiyin_town")

	# 6. Forge Interior: Blade Honing consumable service (25 silver, non-stackable)
	await _click_portal("enter_forge", "huaiyin_forge_interior")
	await _check_overlay_hygiene("forge_interior")
	var gold_before_hone := GameState.gold
	await _click_talk_or_use("forge_master", "grab_hand")
	await _choose("forge_hone")
	await _close_lines()
	await _check(GameState.gold == gold_before_hone - 25 and int(GameState.world_flags.get("forge_honed_charges", 0)) == 1, "Forge blade honing debited 25 silver and set 1 charge")
	await _click_talk_or_use("forge_master", "grab_hand")
	await _choose("forge_hone")
	await _close_lines()
	await _check(GameState.gold == gold_before_hone - 25, "Forge refuses duplicate blade honing charge")
	await _click_portal("exit_forge", "huaiyin_town")

	# 7. Zuiyue Tavern + Guestroom + Xu Chu diplomacy recruit
	await _click_portal("enter_tavern", "zuiyue_tavern")
	await _check_overlay_hygiene("zuiyue_tavern")
	await _click_talk_or_use("liu_erniang", "grab_hand")
	await _choose("liu_room")
	await _scene("zuiyue_guestroom")
	await _check_overlay_hygiene("zuiyue_guestroom")
	await _click_portal("exit_to_tavern", "zuiyue_tavern")
	await _click_talk_or_use("xu_chu", "grab_hand")
	await _choose("model_try")
	await _close_lines()
	await _click_talk_or_use("wagon_table")
	await _choose("model_hold")
	await _close_lines()
	await _click_talk_or_use("liu_erniang", "grab_hand")
	await _choose("liu_talk")
	await _choose("take_herbal_wine")
	await _close_lines()
	await _click_talk_or_use("xu_chu", "grab_hand")
	await _choose("route_diplomacy")
	await _close_lines()
	await _check(GameState.has_hero("xu_chu") and GameState.quest_stage == 2, "Xu Chu recruited via click-to-talk")
	await _click_portal("exit_to_town", "huaiyin_town")

	# 8. Gudu Ford: Map landmarks + Tags + Snare quiet + Peace terms + All Counted + Return!
	await _click_portal("go_gudu_battle", "gudu_ford")
	await _check_overlay_hygiene("gudu_ford")
	await _key(KEY_M)
	await _frames(6)
	await _snap("08_gudu_map")
	await _key(KEY_M)
	await _frames(4)
	await _click_talk_or_use("hut")
	await _choose("tags_pick")
	await _close_lines()
	await _click_talk_or_use("tracks")
	await _choose("snare_short")
	await _close_lines()
	await _click_talk_or_use("pier")
	await _close_lines()
	var gold_before_peace := GameState.gold
	var jp_before_peace: int = GameState.party.lin_qingyun.jp
	await _click_talk_or_use("tiezhua_xiong", "grab_hand")
	await _choose("snare_talk")
	await _choose("snare_terms")
	await _frames(26)
	await _close_lines()
	await _check(Ledger.has_event("huaiyin.ford_resolution.peace") and GameState.gold == gold_before_peace and GameState.party.lin_qingyun.jp == jp_before_peace, "Peace resolution recorded in ledger with zero battle loot/JP")
	await _check(not Ledger.npc_knows("watch_east", "huaiyin.ford_resolution.peace"), "East gate guard does NOT know peace outcome before town report")
	await _click_talk_or_use("cartman_shisheng", "grab_hand")
	await _choose("seat")
	await _close_lines()
	await _click_talk_or_use("cartman_alu", "grab_hand")
	await _choose("wedge")
	await _close_lines()
	await _click_talk_or_use("loose_chock","inspect")
	await _close_lines()
	await _click_talk_or_use("cart","inspect")
	await _choose("chock_down")
	await _close_lines()
	await _click_talk_or_use("heer", "grab_hand")
	await _choose("send_home")
	await _close_lines()
	await _check(Ledger.has_event("huaiyin.ford_rescue.all_counted"), "All-counted rescue recorded in BehaviorLedger")
	await _click_portal("town", "huaiyin_town")

	# 9. Report to Zhou + verify propagation + east gate revisit + tavern chrysanthemum reward + Journal & Behavior Ledger UI + Manual Save!
	var gold_before_report := GameState.gold
	await _click_talk_or_use("elder_zhou", "grab_hand")
	await _close_lines()
	await _check(GameState.gold == gold_before_report + 220 and GameState.quest_stage == 4, "Report to Zhou paid 220 silver once")
	await _check(Ledger.npc_knows("watch_east", "huaiyin.ford_resolution.peace"), "East gate guard learns of peace resolution after Zhou report")
	await _click_talk_or_use("watch_east", "grab_hand")
	await _check("没动刀兵" in str(tree.current_scene.dialogue._lines), "East gate guard reacts to propagated peace resolution")
	await _close_lines()

	await _click_portal("enter_tavern", "zuiyue_tavern")
	var pills_before := GameState.get_item_count("huiqi_pill")
	await _click_talk_or_use("liu_erniang", "grab_hand")
	await _check("10 两" in str(tree.current_scene.dialogue._lines), "Liu Erniang halved lodging fee to 10 silver after peace route")
	await _choose("liu_talk")
	await _check("空坛" in str(tree.current_scene.dialogue._lines) and GameState.get_item_count("huiqi_pill") == pills_before + 1, "Liu Erniang empty jar memory + one-time chrysanthemum pill")
	await _close_lines()

	# Journal Done & Behavior Ledger screenshots
	await _key(KEY_J)
	await _frames(6)
	await _press("已完成")
	await _frames(6)
	await _snap("09_journal_done")
	await _press("行迹账")
	await _frames(6)
	await _snap("10_behavior_ledger")
	await _press("系统")
	await _frames(6)
	await _press("存入此档")
	await _frames(6)
	await _key(KEY_ESCAPE)
	await _frames(4)
	await _check(GameState.get_slot_metadata(1).exists, "Manual Slot 1 saved via UI")

func _run_resume() -> void:
	await _button(tree.current_scene._btn_cont)
	await _frames(36)
	await _check(GameState.current_scene == "zuiyue_tavern" and GameState.quest_stage == 4, "Cold restart resumed into zuiyue_tavern stage=4")
	await _check(Ledger.all_entries().size() >= 5 and Ledger.has_event("huaiyin.potter_stamp.shared_silver") and Ledger.has_event("huaiyin.ford_resolution.peace"), "Cold restart restored complete BehaviorLedger")
	await _check(int(GameState.world_flags.get("forge_honed_charges", 0)) == 1 and GameState.get_item_count("jixing_scroll") == 1, "Cold restart restored honed charge and unique scroll")
	# Duplicate protection after cold reload
	var pills := GameState.get_item_count("huiqi_pill")
	await _click_talk_or_use("liu_erniang", "grab_hand")
	await _choose("liu_talk")
	await _close_lines()
	await _check(GameState.get_item_count("huiqi_pill") == pills, "Liu Erniang chrysanthemum reward does NOT duplicate after reload")
	await _click_portal("exit_to_town", "huaiyin_town")
	var gold_now := GameState.gold
	await _click_talk_or_use("elder_zhou", "grab_hand")
	await _close_lines()
	await _check(GameState.gold == gold_now, "Zhou report reward does NOT duplicate after reload")
	await _snap("01_resumed_huaiyin")

func _run_negative() -> void:
	await _start_from_title()
	await _click_portal("exit_to_overworld", "overworld_map")
	await _overworld_gate("huaiyin_town")
	await _scene("huaiyin_town")
	await _click_talk_or_use("elder_zhou", "grab_hand")
	await _choose("zhou_accept_courage")
	await _close_lines()

	# Negative branch 1: Seal kiln with single mark (no clay jar discount, workbench locked)
	await _click_portal("enter_potter", "huaiyin_potter_yard")
	await _click_talk_or_use("potter_bowls")
	await _choose("potter_turn")
	await _close_lines()
	await _click_talk_or_use("potter_daughter", "grab_hand")
	await _choose("stamp_story")
	await _close_lines()
	await _click_portal("exit_to_town", "huaiyin_town")
	await _click_talk_or_use("potter", "grab_hand")
	await _choose("stamp_single")
	await _close_lines()
	await _check(Ledger.has_event("huaiyin.potter_stamp.single_sealed") and Ledger.has_negative("stamp"), "Negative single_sealed recorded in BehaviorLedger")
	await _click_talk_or_use("basket", "grab_hand")
	await _check("刮了" in str(tree.current_scene.dialogue._lines), "West alley neighbor Ah Ling notices Xiaoman scraping clay")
	await _close_lines()

	# Verify Lan Gu gives NO jar discount when single_sealed
	await _click_portal("enter_shop", "huaiyin_shop_interior")
	await _click_talk_or_use("herbalist", "grab_hand")
	await _check("45 两" in str(tree.current_scene.dialogue._lines) and "小满" not in str(tree.current_scene.dialogue._lines), "Lan Gu gives NO jar discount after single_sealed")
	await _choose("pouch_leave")
	await _close_lines()
	await _click_portal("exit_shop", "huaiyin_town")

	# Hone blade at Forge before battle
	await _click_portal("enter_forge", "huaiyin_forge_interior")
	await _click_talk_or_use("forge_master", "grab_hand")
	await _choose("forge_hone")
	await _close_lines()
	await _check(int(GameState.world_flags.get("forge_honed_charges", 0)) == 1, "Honed blade ready for battle")
	await _click_portal("exit_forge", "huaiyin_town")

	# Recruit Xu Chu assault route (decline wine)
	await _click_portal("enter_tavern", "zuiyue_tavern")
	await _click_talk_or_use("xu_chu", "grab_hand")
	await _choose("route_assault")
	await _close_lines()
	await _click_portal("exit_to_town", "huaiyin_town")

	# Negative branch 2: Ring the bell at Gudu Ford -> closes peace -> real battle with honed preview -> delegate rescue!
	await _click_portal("go_gudu_battle", "gudu_ford")
	await _click_talk_or_use("tracks")
	await _choose("snare_long")
	await _close_lines()
	await _check(Ledger.has_event("huaiyin.ford_snare.bell_rang") and Ledger.has_negative("snare"), "Negative bell_rang recorded in BehaviorLedger")
	await _click_talk_or_use("tiezhua_xiong", "grab_hand")
	await _check("snare_talk" not in str(tree.current_scene.dialogue._lines), "Peace negotiation permanently closed after bell rang")
	await _choose("rescue")
	await _scene("gudu_battle")

	# Win battle via real UI controls and verify honed blade preview + consumption
	var saw_honed_preview := false
	for _turn in 1200:
		var bs = tree.current_scene
		if bs.scene_file_path.ends_with("/gudu_ford.tscn"):
			break
		if bs.get("_dialogue") != null and bs._dialogue.is_open():
			await _click(Vector2(70, 160))
			await _frames(4)
			continue
		if bs._result_modal.visible:
			if bs.battle_phase == "defeat":
				await _fail("Lost gudu_battle in negative track")
				break
			await _press("回渡口")
			await _scene("gudu_ford")
			break
		if bs.battle_phase != "player_input" or bs.current_unit.is_empty():
			await _frames(6)
			continue
		var u: Dictionary = bs.current_unit
		var enemies: Array = bs.units.filter(func(e): return e.alive and e.team == "enemy")
		if enemies.is_empty():
			await _frames(6)
			continue
		enemies.sort_custom(func(a, b): return BattleAI.manhattan(u.cell, a.cell) < BattleAI.manhattan(u.cell, b.cell))
		var foe: Dictionary = enemies[0]
		# Move closer if out of melee range
		if BattleAI.manhattan(u.cell, foe.cell) > 1 and bs.moved_steps_this_turn == 0:
			var best_c: Vector2i = u.cell
			var best_d := BattleAI.manhattan(u.cell, foe.cell)
			for c in bs.reachable_cells.keys():
				if bs._get_unit_at_cell(c).is_empty():
					var d := BattleAI.manhattan(c, foe.cell)
					if d < best_d:
						best_d = d
						best_c = c
			if best_c != u.cell:
				await _click(bs.cell_to_screen(best_c))
				for _mw in 60:
					await _frames(2)
					if bs.battle_phase == "player_input":
						break
		# Ensure main menu is open
		for _mm in 3:
			if bs.input_mode == "main_menu":
				break
			await _click(Vector2(620, 360), MOUSE_BUTTON_RIGHT)
			await _frames(4)
		# Heal if wounded and balm/herbs available
		if int(u.hp) * 100 < int(u.max_hp) * 52 and (GameState.get_item_count("jinchuang_balm") > 0 or GameState.get_item_count("cloud_valley_herbs") > 0):
			await _press("道  具")
			await _frames(4)
			if not bs._submenu_buttons.is_empty():
				await _button(bs._submenu_buttons[0])
				await _frames(24)
				continue
		# Attack if in melee range (or try skill submenu)
		if BattleAI.manhattan(u.cell, foe.cell) <= 1:
			await _press("攻击")
			await _frames(4)
			# Pick basic_attack first for Lin's honed blade preview screenshot, then strongest enabled offensive skill
			var pick_btn: Button = bs._submenu_buttons[0]
			if saw_honed_preview or u.uid != GameState.PROTAGONIST_ID:
				for sb_i in range(bs._submenu_buttons.size() - 1, 0, -1):
					var cand: Button = bs._submenu_buttons[sb_i]
					if not cand.disabled:
						pick_btn = cand
						break
			await _button(pick_btn)
			await _frames(6)
			if bs.input_mode == "target_select":
				if u.uid == GameState.PROTAGONIST_ID and "淬锋+5" in bs._mode_badge_lbl.text and not saw_honed_preview:
					saw_honed_preview = true
					await _snap("01_battle_honed_preview")
				if not bs._legal_targets().is_empty():
					await _click(bs.cell_to_screen(bs._legal_targets()[0]))
					for _aw in 90:
						await _frames(2)
						if bs.battle_phase != "animating":
							break
					continue
			# Fallback if skill had no legal target
			await _click(Vector2(620, 360), MOUSE_BUTTON_RIGHT)
			await _frames(3)
			await _click(Vector2(620, 360), MOUSE_BUTTON_RIGHT)
			await _frames(3)
		await _press("待  机")
		for _ww in 40:
			await _frames(2)
			if bs.battle_phase != "animating":
				break
	await _check(saw_honed_preview, "Battle target preview displayed real 淬锋+5 honed blade bonus")
	await _check(int(GameState.world_flags.get("forge_honed_charges", 0)) == 0, "Honed blade charge consumed after battle victory")
	await _check(Ledger.has_event("huaiyin.ford_resolution.battle"), "Battle resolution recorded in BehaviorLedger")
	await _close_lines()

	# Negative branch 3: Delegate rescue early instead of checking cartmen!
	await _click_portal("town", "huaiyin_town")
	await _choose("delegate_town")
	await _scene("huaiyin_town")
	await _check(Ledger.has_event("huaiyin.ford_rescue.delegated") and Ledger.has_negative("grain"), "Negative delegated rescue recorded in BehaviorLedger")
	await _click_talk_or_use("elder_zhou", "grab_hand")
	await _check("肿了一圈" in str(tree.current_scene.dialogue._lines), "Zhou remarks on Mancang's swollen ankle after delegated rescue")
	await _close_lines()

	# Inspect Journal Failed & Behavior Ledger with negative outcomes!
	await _click(Vector2(90, 230), MOUSE_BUTTON_RIGHT)
	await _press("任务")
	await _frames(6)
	await _press("已失败")
	await _frames(6)
	await _snap("02_journal_failed")
	await _press("行迹账")
	await _frames(6)
	await _snap("03_behavior_ledger_neg")
	await _click(Vector2(620, 360), MOUSE_BUTTON_RIGHT)
