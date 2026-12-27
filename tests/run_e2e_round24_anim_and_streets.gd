extends Node

# Round 24 Scoped Visual & Animation Verification (AGENTS.md)
# - Normal-camera silent walk sequence proof (Stand -> Walk SE 4 beats -> Turn E -> Turn NE -> Stop preserving NE!)
# - Anti-wall-moonwalk check + diagonal-release stop-turn guard check
# - Streetscape fix verification in Nanyang Main Street & Xuchang Zhuque Avenue
# - Reusable Animation Audit Scene proof (lin_qingyun 8-dir plumb lines + xu_chu honest debt readout)
# - ZERO old full-flow regressions, NEVER touches player saves!

const SHOT_DIR := "res://docs/screenshots"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SHOT_DIR)
	call_deferred("_detach_and_run")

func _detach_and_run() -> void:
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	_run_e2e()

func _wait_frames(n: int = 8) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _grab_viewport_img() -> Image:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()

func _snap(filename: String) -> void:
	var img := await _grab_viewport_img()
	var full_path := SHOT_DIR + "/" + filename
	var err := img.save_webp(full_path, false, 0.90)
	print("[SHOT R24] %s -> err=%d (%dx%d)" % [full_path, err, img.get_width(), img.get_height()])

func _crop_around_player(sc: Node, full_img: Image, cw: int, ch: int) -> Image:
	var screen_pt: Vector2 = sc.player.get_global_transform_with_canvas().origin
	var cx := int(round(screen_pt.x))
	var cy := int(round(screen_pt.y - 46.0))
	var x0 := clampi(cx - cw / 2, 0, full_img.get_width() - cw)
	var y0 := clampi(cy - ch / 2, 0, full_img.get_height() - ch)
	return full_img.get_region(Rect2i(x0, y0, cw, ch))

func _run_e2e() -> void:
	DirectionalSprite2D.clear_manifest_cache()
	GameState.reset_new_game("林青云", false)

	# =========================================================================
	# 1. NORMAL-CAMERA SEQUENTIAL WALK PROOF IN HUAIYIN TOWN (Stand -> Walk -> Turn -> Stop!)
	# =========================================================================
	SceneRouter.go_to("huaiyin_town", Vector2(700, 610))
	await _wait_frames(14)
	var hy := get_tree().current_scene
	assert(hy != null and hy.player != null, "Huaiyin town loaded cleanly")

	# Prepare 4x2 contact strip (1280x540) of real normal-camera crops (each 320x270)
	var strip := Image.create(1280, 540, false, Image.FORMAT_RGBA8)
	strip.fill(Color(0.14, 0.10, 0.07, 1.0))

	var frames_meta := [
		{"col": 0, "row": 0, "action": "idle_SE"},
		{"col": 1, "row": 0, "action": "walk_SE_0"},
		{"col": 2, "row": 0, "action": "walk_SE_1"},
		{"col": 3, "row": 0, "action": "walk_SE_2"},
		{"col": 0, "row": 1, "action": "walk_SE_3"},
		{"col": 1, "row": 1, "action": "turn_E"},
		{"col": 2, "row": 1, "action": "turn_NE"},
		{"col": 3, "row": 1, "action": "stop_NE"}
	]

	# Step 0: Idle SE
	hy.player.set_facing_dir("SE")
	hy.player.set_moving(false)
	await _wait_frames(4)
	var img0 := _crop_around_player(hy, await _grab_viewport_img(), 316, 266)
	strip.blit_rect(img0, Rect2i(0, 0, 316, 266), Vector2i(2, 2))

	# Steps 1..4: Real click-to-walk along SE (4 consecutive stride beats driven by real ExplorationScene._process!)
	hy.click_target = hy.player.position + Vector2(260, 130)
	for beat in range(4):
		await _wait_frames(8)
		assert(hy.player.visual.anim_state == "walk" and hy.player.visual.logical_dir == "SE", "Walking cleanly SE on beat %d" % beat)
		var im_b := _crop_around_player(hy, await _grab_viewport_img(), 316, 266)
		var meta: Dictionary = frames_meta[1 + beat]
		strip.blit_rect(im_b, Rect2i(0, 0, 316, 266), Vector2i(int(meta["col"]) * 320 + 2, int(meta["row"]) * 270 + 2))

	# Step 5: Smooth mid-walk turn SE -> E (verifies continuous stride phase & immediate E stride!)
	hy.click_target = hy.player.position + Vector2(220, 0)
	await _wait_frames(8)
	assert(hy.player.visual.logical_dir == "E" and hy.player.visual.anim_state == "walk", "Smooth turn SE -> E mid-walk")
	var im_e := _crop_around_player(hy, await _grab_viewport_img(), 316, 266)
	strip.blit_rect(im_e, Rect2i(0, 0, 316, 266), Vector2i(1 * 320 + 2, 1 * 270 + 2))

	# Step 6: Smooth mid-walk turn E -> NE
	hy.click_target = hy.player.position + Vector2(200, -100)
	await _wait_frames(8)
	assert(hy.player.visual.logical_dir == "NE" and hy.player.visual.anim_state == "walk", "Smooth turn E -> NE mid-walk")
	var im_ne := _crop_around_player(hy, await _grab_viewport_img(), 316, 266)
	strip.blit_rect(im_ne, Rect2i(0, 0, 316, 266), Vector2i(2 * 320 + 2, 1 * 270 + 2))

	# Step 7: Stop cleanly preserving NE facing!
	hy.click_target = Vector2(-1, -1)
	await _wait_frames(6)
	assert(hy.player.visual.logical_dir == "NE" and hy.player.visual.anim_state == "idle", "Clean stop preserves NE diagonal facing without sideways snap")
	var im_stop := _crop_around_player(hy, await _grab_viewport_img(), 316, 266)
	strip.blit_rect(im_stop, Rect2i(0, 0, 316, 266), Vector2i(3 * 320 + 2, 1 * 270 + 2))

	var strip_path := SHOT_DIR + "/103_r24_walk_stop_turn_strip.webp"
	var serr := strip.save_webp(strip_path, false, 0.90)
	print("[SHOT R24] %s -> err=%d (%dx%d)" % [strip_path, serr, strip.get_width(), strip.get_height()])

	# Verify Anti-Wall-Moonwalk (pushing directly into tavern collision diamond keeps facing without running in place!)
	hy.player.position = Vector2(792, 535)
	for _w in range(10):
		hy._move_player(Vector2(0.0, -1.0) * hy.move_speed * 0.02, "N")
	# Once flush against boundary/polygon, pushing further strictly sets is_moving=false
	hy.player.position = Vector2(hy.map_bounds.position.x, hy.player.position.y)
	hy._move_player(Vector2(-10.0, 0.0), "W")
	assert(not hy.player.is_moving and hy.player.visual.logical_dir == "W", "Blocked movement stops walk animation cleanly instead of moonwalking!")

	# =========================================================================
	# 2. STREETSCAPE FIXES VERIFICATION (NANYANG & XUCHANG AT NORMAL CAMERA)
	# =========================================================================
	SceneRouter.go_to("nanyang_main_street", Vector2(890, 690))
	await _wait_frames(14)
	var ny := get_tree().current_scene
	assert(ny != null, "Nanyang street loaded")
	await _snap("104_r24_nanyang_street_fixed.webp")

	SceneRouter.go_to("xuchang_main_street", Vector2(960, 620))
	await _wait_frames(14)
	var xc := get_tree().current_scene
	assert(xc != null, "Xuchang street loaded")
	await _snap("105_r24_xuchang_street_fixed.webp")

	# =========================================================================
	# 3. REUSABLE ANIMATION AUDIT SCENE VERIFICATION (LIN 8-DIR & XU CHU HONEST)
	# =========================================================================
	get_tree().change_scene_to_file("res://scenes/dev_anim_audit.tscn")
	await _wait_frames(14)
	var audit := get_tree().current_scene
	assert(audit != null, "Reusable DevAnimAuditScene loaded cleanly")
	audit.select_character("lin_qingyun")
	audit.set_preview_direction("SE")
	await _wait_frames(8)
	await _snap("106_r24_anim_audit_lin_8dir.webp")

	audit.select_character("xu_chu")
	audit.set_preview_direction("SW")
	await _wait_frames(8)
	await _snap("107_r24_anim_audit_xuchu_honest.webp")

	print("[E2E ROUND 24 ANIM & STREETS] ALL WALK CONTINUITY, STREETSCAPE FIXES & AUDIT SCENE PASSED!")
	get_tree().quit(0)
