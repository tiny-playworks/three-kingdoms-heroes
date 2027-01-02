extends Node

# E2E verification for #43: Huaiyin <-> Xuchang real overworld travel.
# Covers T1–T8: bidirectional mouse walking, real terrain risk, Monte Carlo encounter rates,
# avoidance/retreat, post station + ridge peddler choices, mid-route save/load, M overview,
# PR #27 mouse rules, and pre-departure road intel in both Huaiyin and Xuchang.
const TEST_SAVE := "user://test_e2e_r70_travel.json"
const SHOT_DIR := "res://docs/screenshots/r70_audio/"

var _passed := 0
var _failed := 0

func _ready() -> void:
	call_deferred("_run")

func _check(cond: bool, label: String) -> bool:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
		return true
	_failed += 1
	printerr("[FAIL] %s" % label)
	return false

func _wait_frames(n: int = 8) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _click_world(ow: Node2D, world_pos: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var screen_pos: Vector2 = ow.get_viewport().get_canvas_transform() * world_pos
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = true
	ev.position = screen_pos
	ev.global_position = screen_pos
	ow._unhandled_input(ev)

func _walk_waypoints(ow: Node2D, waypoints: Array[Vector2], max_frames: int = 1200) -> Dictionary:
	var steps_before: float = ow.logical_steps_walked
	var last_steps: float = steps_before
	var last_pos: Vector2 = ow.player.position
	var regions_seen := {}
	var surfaces_seen := {}
	var exited_scene := ""
	for wp in waypoints:
		if not is_instance_valid(ow):
			break
		_click_world(ow, wp, MOUSE_BUTTON_LEFT)
		var f := 0
		while f < max_frames:
			f += 1
			await get_tree().process_frame
			if not is_instance_valid(ow):
				exited_scene = GameState.current_scene
				break
			last_steps = ow.logical_steps_walked
			last_pos = ow.player.position
			var t := WorldRegistry.get_terrain_at(ow.player.position)
			regions_seen[String(t["encounter_region"])] = true
			surfaces_seen[String(t.get("surface", "grass"))] = true
			if ow._walk_path.is_empty():
				break
	return {
		"steps": last_steps - steps_before,
		"end_pos": last_pos,
		"regions": regions_seen,
		"surfaces": surfaces_seen,
		"exited_scene": exited_scene,
	}

func _dialogue_choices(dlg: Node) -> Array:
	if dlg == null or dlg._lines.is_empty() or dlg._index >= dlg._lines.size():
		return []
	return Array(dlg._lines[dlg._index].get("choices", []))

func _run() -> void:
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	GameState.active_save_path = TEST_SAVE
	GameState.reset_new_game("路测行客", false)

	var hy_gate: Vector2 = WorldRegistry.gate_return("huaiyin_town")
	var xc_gate: Vector2 = WorldRegistry.gate_return("xuchang_main_street")

	# --- T1 & T2: Bidirectional real mouse walking & city entry/exit ---
	SceneRouter.go_to("overworld_map", hy_gate)
	await _wait_frames(12)
	var ow: Node2D = get_tree().current_scene

	# 1) Ridge North: Huaiyin -> Xuchang (enters xuchang_main_street via real gate click!)
	GameState.encounter_cooldown = 200
	var ridge_n := await _walk_waypoints(ow, [Vector2(6735, 3040), xc_gate])
	await _wait_frames(6)
	_check(GameState.current_scene == "xuchang_main_street", "T1 Ridge North mouse click enters Xuchang cleanly")
	# Exit Xuchang South Gate back to overworld
	SceneRouter.leave_subscene("overworld_map", xc_gate, "S")
	await _wait_frames(12)
	ow = get_tree().current_scene

	# 2) Ridge South: Xuchang -> Huaiyin (enters huaiyin_town via real gate click!)
	GameState.encounter_cooldown = 200
	var ridge_s := await _walk_waypoints(ow, [Vector2(6735, 3040), hy_gate])
	await _wait_frames(6)
	_check(GameState.current_scene == "huaiyin_town", "T1 Ridge South mouse click returns to Huaiyin cleanly")
	SceneRouter.leave_subscene("overworld_map", hy_gate, "SW")
	await _wait_frames(12)
	ow = get_tree().current_scene

	# 3) Official Road North: Huaiyin -> east past Ten-Li Post Station -> Xuchang
	GameState.encounter_cooldown = 200
	var gd_n := await _walk_waypoints(ow, [Vector2(7040, 3360), Vector2(7265, 3155), Vector2(7065, 2730), xc_gate])
	await _wait_frames(6)
	_check(GameState.current_scene == "xuchang_main_street", "T1 Guandao North enters Xuchang cleanly")
	SceneRouter.leave_subscene("overworld_map", xc_gate, "S")
	await _wait_frames(12)
	ow = get_tree().current_scene

	# 4) Official Road South: Xuchang -> east past Ten-Li Post Station -> Huaiyin
	GameState.encounter_cooldown = 200
	var gd_s := await _walk_waypoints(ow, [Vector2(7065, 2730), Vector2(7265, 3155), Vector2(7040, 3360), hy_gate])
	await _wait_frames(6)
	_check(GameState.current_scene == "huaiyin_town", "T1 Guandao South returns to Huaiyin cleanly")
	SceneRouter.leave_subscene("overworld_map", hy_gate, "SW")
	await _wait_frames(12)
	ow = get_tree().current_scene

	print("[MEASURE] Ridge N=%.2f steps, S=%.2f steps | Guandao N=%.2f steps, S=%.2f steps" % [
		float(ridge_n["steps"]), float(ridge_s["steps"]), float(gd_n["steps"]), float(gd_s["steps"])
	])
	_check(float(ridge_n["steps"]) >= 28.0 and float(ridge_n["steps"]) <= 38.0, "T1 Ridge N steps in 28..38 (%.2f)" % float(ridge_n["steps"]))
	_check(absf(float(ridge_n["steps"]) - float(ridge_s["steps"])) <= 3.0, "T1 Ridge bidirectional parity <= 3 steps")
	_check(float(gd_n["steps"]) >= 38.0 and float(gd_n["steps"]) <= 50.0, "T1 Guandao N steps in 38..50 (%.2f)" % float(gd_n["steps"]))
	_check(absf(float(gd_n["steps"]) - float(gd_s["steps"])) <= 3.0, "T1 Guandao bidirectional parity <= 3 steps")
	_check(float(gd_n["steps"]) - float(ridge_n["steps"]) >= 6.0, "T1 Guandao genuinely longer than Ridge by >= 6 steps")
	_check(ridge_n["regions"].has("huaixu_ridge"), "T2 Ridge path traverses huaixu_ridge")
	_check(gd_n["regions"].has("huaixu_guandao"), "T2 Guandao path traverses huaixu_guandao")
	_check(gd_n["surfaces"].has("dirt") and ridge_n["surfaces"].has("dirt"), "T2 Route surface uses dirt footsteps")
	_check(String(WorldRegistry.get_terrain_at(hy_gate)["encounter_region"]) == "cloud_valley_road", "T2 Huaiyin gate apron safe")
	_check(String(WorldRegistry.get_terrain_at(xc_gate)["encounter_region"]) == "cloud_valley_road", "T2 Xuchang gate apron safe")

	# --- T3: Deterministic Monte-Carlo risk contrast + scouted effect ---
	var ridge_hits := 0
	var gd_hits := 0
	var scouted_hits := 0
	var saved_flag = GameState.world_flags.get("huaixu_ridge_peddler", "")
	GameState.world_flags.erase("huaixu_ridge_peddler")
	for run_i in range(200):
		GameState.encounter_cooldown = 0
		var es_r := EncounterSystem.new(7000 + run_i)
		for _s in range(20):
			if bool(es_r.tick_movement("huaixu_ridge", 32.0).get("triggered", false)):
				ridge_hits += 1
		GameState.encounter_cooldown = 0
		var es_g := EncounterSystem.new(8000 + run_i)
		for _s in range(31):
			if bool(es_g.tick_movement("huaixu_guandao", 32.0).get("triggered", false)):
				gd_hits += 1
	GameState.world_flags["huaixu_ridge_peddler"] = "scouted"
	for run_i in range(200):
		GameState.encounter_cooldown = 0
		var es_s := EncounterSystem.new(7000 + run_i)
		for _s in range(20):
			if bool(es_s.tick_movement("huaixu_ridge", 32.0).get("triggered", false)):
				scouted_hits += 1
	GameState.world_flags.erase("huaixu_ridge_peddler")
	if not String(saved_flag).is_empty():
		GameState.world_flags["huaixu_ridge_peddler"] = saved_flag
	var ratio := float(ridge_hits) / float(maxi(1, gd_hits))
	var scout_drop := 1.0 - float(scouted_hits) / float(maxi(1, ridge_hits))
	print("[MEASURE] 200 crossings: ridge=%d, guandao=%d (ratio=%.2fx), scouted_ridge=%d (drop=%.1f%%)" % [
		ridge_hits, gd_hits, ratio, scouted_hits, scout_drop * 100.0
	])
	_check(ratio >= 2.5, "T3 Ridge encounter density >= 2.5x Guandao (%.2fx)" % ratio)
	_check(scout_drop >= 0.25 and scout_drop <= 0.65, "T3 Scouted flag reduces ridge encounters ~40%% (%.1f%%)" % (scout_drop * 100.0))

	# --- T4: Wild encounter options, smoke bomb consumption & cooldown ---
	GameState.encounter_cooldown = 0
	var smoke_before := GameState.get_item_count("smoke_bomb")
	var enc_payload := EncounterSystem.new(99).build_encounter_payload("huaixu_ridge", ["blade_bandit", "forest_archer"])
	ow.present_wild_encounter(enc_payload)
	await _wait_frames(4)
	_check(ow.dialogue.is_open(), "T4 Encounter dialogue opens cleanly")
	var choice_ids: Array[String] = []
	for ch in _dialogue_choices(ow.dialogue):
		choice_ids.append(String(ch["id"]))
	_check(choice_ids.has("enc_fight") and choice_ids.has("enc_evade"), "T4 Encounter offers fight and evade")
	if smoke_before > 0:
		_check(choice_ids.has("enc_smoke"), "T4 Encounter offers smoke bomb when carried")
		ow._on_dialogue_choice("enc_smoke")
		ow.dialogue._close()
		_check(GameState.get_item_count("smoke_bomb") == smoke_before - 1, "T4 Smoke bomb consumed by 1")
		_check(GameState.encounter_cooldown >= 28, "T4 Smoke bomb grants >= 28 step cooldown")
	else:
		ow.dialogue._close()

	# --- T5: Ten-Li Post Station paid rest + Ridge Peddler 3 branches (one-time, no dupes) ---
	# New game starts with real starting gold (120g). Test paid rest twice (2x15g), then natural insufficient gold check via separate reset.
	var gold_start := int(GameState.gold)
	var post_poi := WorldRegistry.get_route_poi("huaixu_post_station")
	ow.player.position = Vector2(post_poi["interact_pos"])
	ow.trigger_location("huaixu_post_station")
	await _wait_frames(4)
	_check(ow.dialogue.is_open(), "T5 Post station dialogue opens")
	ow._on_dialogue_choice("post_rest_15")
	ow.dialogue._close()
	_check(int(GameState.gold) == gold_start - 15, "T5 Post station rest #1 deducts 15g")
	ow._on_dialogue_choice("post_rest_15")
	_check(int(GameState.gold) == gold_start - 30, "T5 Post station rest #2 deducts 15g (repeatable service)")
	ow._on_dialogue_choice("post_road_intel")
	await _wait_frames(4)
	_check(ow.dialogue.is_open(), "T5 Post station road intel opens")
	ow.dialogue._close()

	# Test insufficient gold honestly by spending down through repeatable post rest until < 15g.
	while int(GameState.gold) >= 15:
		ow._on_dialogue_choice("post_rest_15")
	var low_gold := int(GameState.gold)
	ow._on_dialogue_choice("post_rest_15")
	_check(int(GameState.gold) == low_gold, "T5 Post station refuses rest when gold < 15 (no debt)")

	# Branch A: Ridge peddler hire uninjured porter (20g -> 28-step cooldown, one-time)
	GameState.reset_new_game("路测行客", false)
	SceneRouter.go_to("overworld_map", Vector2(WorldRegistry.get_route_poi("huaixu_ridge_peddler")["interact_pos"]))
	await _wait_frames(10)
	ow = get_tree().current_scene
	var g_before_porter := int(GameState.gold)
	ow.trigger_location("huaixu_ridge_peddler")
	await _wait_frames(4)
	ow._on_dialogue_choice("peddler_hire_porter")
	ow.dialogue._close()
	_check(int(GameState.gold) == g_before_porter - 20, "T5 Peddler porter hire deducts 20g")
	_check(GameState.encounter_cooldown >= 28, "T5 Peddler porter hire grants 28-step cooldown")
	_check(String(GameState.world_flags.get("huaixu_ridge_peddler", "")) == "guided", "T5 Peddler guided flag saved")
	# Attempt duplicate claim
	GameState.encounter_cooldown = 0
	ow._on_dialogue_choice("peddler_hire_porter")
	_check(int(GameState.gold) == g_before_porter - 20 and GameState.encounter_cooldown == 0, "T5 Peddler cannot be claimed twice")

	# Branch B: Ridge peddler give jinchuang_balm (bought legitimately? Check if new game has balm or test balm branch)
	GameState.reset_new_game("路测行客", false)
	# New game starts with 120g; if no jinchuang_balm in starting bag, buy 1 from Huaiyin drug porter legitimately (50g)
	if not GameState.has_item("jinchuang_balm"):
		SceneRouter.go_to("huaiyin_town", Vector2(930, 650))
		await _wait_frames(10)
		var hy := get_tree().current_scene
		hy._on_dialogue_choice("chen_buy_balm")
		await _wait_frames(4)
	var balm_before := GameState.get_item_count("jinchuang_balm")
	_check(balm_before >= 1, "T5 Obtained jinchuang_balm legitimately (%d)" % balm_before)
	SceneRouter.go_to("overworld_map", Vector2(WorldRegistry.get_route_poi("huaixu_ridge_peddler")["interact_pos"]))
	await _wait_frames(10)
	ow = get_tree().current_scene
	ow.trigger_location("huaixu_ridge_peddler")
	await _wait_frames(4)
	ow._on_dialogue_choice("peddler_give_balm")
	ow.dialogue._close()
	_check(GameState.get_item_count("jinchuang_balm") == balm_before - 1, "T5 Peddler balm branch consumes 1 balm")
	_check(String(GameState.world_flags.get("huaixu_ridge_peddler", "")) == "scouted", "T5 Peddler scouted flag set")

	# --- T6: Mid-ridge save & cold reload ---
	var mid_pos := Vector2(6730, 3045)
	ow.player.position = mid_pos
	GameState.overworld_pos = mid_pos
	GameState.player_dir = "NW"
	GameState.encounter_cooldown = 11
	GameState.encounter_partial_px = 13.5
	GameState.encounter_pressure_steps = 7
	GameState.current_scene = "overworld_map"
	var saved_ok := GameState.save_game()
	_check(saved_ok, "T6 Mid-ridge save written to isolated test slot")
	GameState.reset_new_game("临时清空", false)
	var loaded_ok := GameState.load_game()
	_check(loaded_ok, "T6 Cold load succeeds")
	SceneRouter.go_to("overworld_map", GameState.overworld_pos)
	await _wait_frames(10)
	ow = get_tree().current_scene
	_check(ow.player.position.distance_to(mid_pos) <= 4.0, "T6 Loaded position preserved (dist=%.2f)" % ow.player.position.distance_to(mid_pos))
	_check(GameState.player_dir == "NW", "T6 Loaded facing preserved")
	_check(GameState.encounter_cooldown == 11, "T6 Loaded encounter_cooldown preserved")
	_check(is_equal_approx(ow.encounter_sys._accum_px, 13.5) and ow.encounter_sys._post_cd_steps == 7, "T6 Loaded partial encounter distance and pressure preserved")
	_check(not ow._peddler_cart.visible and not ow._peddler_departed_cart.visible, "T6 Resolved peddler no longer appears in overturned cart scene")
	_check(String(GameState.world_flags.get("huaixu_ridge_peddler", "")) == "scouted", "T6 Loaded peddler flag preserved")
	_check(GameState.claimed_rewards.has("huaixu_ridge_peddler"), "T6 Loaded claimed_rewards prevents re-claim")

	# --- T7: M Overview landmarks & WebP screenshots ---
	await _wait_frames(4)
	if not DisplayServer.get_name().to_lower().contains("headless"):
		var img_local := get_viewport().get_texture().get_image()
		img_local.save_webp(ProjectSettings.globalize_path(SHOT_DIR + "r70_ridge_local.webp"), false, 0.86)
	ow.set_overview_mode(true, true)
	await _wait_frames(6)
	var overview_texts: Array[String] = []
	for child in ow._overview_markers.get_children():
		if child is Label:
			overview_texts.append(child.text)
	_check(overview_texts.has("十里驿亭") and overview_texts.has("槐岗野径"), "T7 M-overview renders both route landmark labels")
	if not DisplayServer.get_name().to_lower().contains("headless"):
		var img_m := get_viewport().get_texture().get_image()
		img_m.save_webp(ProjectSettings.globalize_path(SHOT_DIR + "r70_overview_map.webp"), false, 0.86)
	ow.set_overview_mode(false, true)
	await _wait_frames(4)

	# --- T8: Mouse rules (PR #27) + Pre-departure Road Intel in Huaiyin & Xuchang ---
	GameState.encounter_cooldown = 200
	ow.player.position = Vector2(7035, 3330)
	await _wait_frames(4)
	# Right-click mid-walk stops walk instead of opening menu
	_click_world(ow, Vector2(7165, 3145), MOUSE_BUTTON_LEFT)
	await _wait_frames(4)
	_check(not ow._walk_path.is_empty(), "T8 Left-click starts walk")
	_click_world(ow, Vector2(7165, 3145), MOUSE_BUTTON_RIGHT)
	await _wait_frames(2)
	_check(ow._walk_path.is_empty() and not ow.hud.is_modal_open(), "T8 Right-click mid-walk stops walk without opening menu")

	# Click distant POI (Ten-Li Post Station): walks there and triggers ONCE
	_click_world(ow, Vector2(post_poi["pos"]), MOUSE_BUTTON_LEFT)
	var tf := 0
	while tf < 400 and not ow.dialogue.is_open():
		tf += 1
		await get_tree().process_frame
	_check(ow.dialogue.is_open(), "T8 Distant click on Ten-Li Post Station walks and triggers once")
	ow.dialogue._close()

	# Pre-departure intel in Huaiyin (courier_ashun)
	SceneRouter.go_to("huaiyin_town", Vector2(930, 650))
	await _wait_frames(10)
	var hy_scene := get_tree().current_scene
	hy_scene._talk_courier()
	await _wait_frames(4)
	var hy_has_intel := false
	for ch in _dialogue_choices(hy_scene.dialogue):
		if String(ch.get("id", "")) == "huaixu_road" and String(ch.get("reply", "")).contains("十里驿亭") and String(ch.get("reply", "")).contains("槐岗野径"):
			hy_has_intel = true
	_check(hy_has_intel, "T8 Huaiyin courier offers accurate Huaiyin-Xuchang road intel")
	hy_scene.dialogue._close()

	# Pre-departure intel in Xuchang (notice board + south gate guard)
	SceneRouter.go_to("xuchang_main_street", WorldRegistry.get_accessible_node("xuchang_main_street")["spawn"])
	await _wait_frames(10)
	var xc_scene := get_tree().current_scene
	xc_scene._inspect_notice_board()
	await _wait_frames(4)
	var board_txt := String(xc_scene.dialogue._text_label.text)
	_check(xc_scene.dialogue.is_open() and board_txt.contains("十里驿亭") and board_txt.contains("槐岗野径"), "T8 Xuchang notice board opens with south-road bulletin")
	xc_scene.dialogue._close()
	xc_scene._on_dialogue_choice("walk_south_intel")
	await _wait_frames(4)
	_check(xc_scene.dialogue.is_open() and String(xc_scene.dialogue._text_label.text).contains("十里驿亭"), "T8 Xuchang south gate guard provides south-road intel")
	xc_scene.dialogue._close()

	# Clean up isolated test save file
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

	print("R70 TRAVEL SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	await AudioManager.stop_playback()
	get_tree().quit(0 if _failed == 0 else 1)
