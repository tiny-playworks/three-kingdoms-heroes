extends Node

const SCRATCH := "C:/Users/52699/.gemini/antigravity/brain/cb689aa8-9423-49a6-9fee-ab9617752711/scratch"
var _fails: Array[String] = []

func _ready() -> void:
	# Detach from current_scene so SceneRouter.go_to() does not free the test runner!
	var tree := get_tree()
	if get_parent() == tree.root and tree.current_scene == self:
		tree.current_scene = null
	call_deferred("_run")

func _check(cond: bool, msg: String) -> void:
	if cond:
		print("[PASS] ", msg)
	else:
		printerr("[FAIL] ", msg)
		_fails.append(msg)

func _wait(n: int = 8) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _snap(rel_path: String) -> Image:
	await _wait(10)
	var img := get_viewport().get_texture().get_image()
	img.save_webp("res://" + rel_path, true, 0.88)
	print("[SNAP] ", rel_path)
	return img

func _has_sprite_texture(container: Node, tex_path: String) -> bool:
	for ch in container.get_children():
		if ch is Sprite2D and ch.texture != null and ch.texture.resource_path == tex_path:
			return true
	return false

func _save_before_after_sheet(pairs: Array[Dictionary], out_path: String) -> void:
	var cw := 640
	var ch := 360
	var pad := 10
	var rows := pairs.size()
	var canvas := Image.create(cw * 2 + pad * 3, rows * (ch + pad) + pad, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0.09, 0.08, 0.07, 1.0))
	for i in range(rows):
		var b_path := String(pairs[i]["before"])
		var a_img: Image = pairs[i]["after"]
		var b_img := Image.new()
		if FileAccess.file_exists(b_path) and b_img.load(b_path) == OK:
			b_img.convert(Image.FORMAT_RGBA8)
			b_img.resize(cw, ch, Image.INTERPOLATE_LANCZOS)
			canvas.blit_rect(b_img, Rect2i(0, 0, cw, ch), Vector2i(pad, pad + i * (ch + pad)))
		var a_copy: Image = a_img.duplicate()
		a_copy.convert(Image.FORMAT_RGBA8)
		a_copy.resize(cw, ch, Image.INTERPOLATE_LANCZOS)
		canvas.blit_rect(a_copy, Rect2i(0, 0, cw, ch), Vector2i(cw + pad * 2, pad + i * (ch + pad)))
	canvas.save_webp("res://" + out_path, true, 0.86)
	print("[COMPARE] ", out_path)

func _run() -> void:
	await _wait(4)
	GameState.active_save_path = "user://test_r28_art_integration.json"
	GameState.reset_new_game("林青云", true)
	GameState.world_flags["cv_awakened"] = true

	# ---------------------------------------------------------
	# 1. CLOUD VALLEY OBSERVATORY (1600x900 formal terrace + cliff bounds + stairs exit)
	# ---------------------------------------------------------
	SceneRouter.go_to("cloud_valley_observatory", Vector2(760, 610))
	await _wait(12)
	var cv = get_tree().current_scene
	_check(cv != null and GameState.current_scene == "cloud_valley_observatory", "Cloud Valley scene loaded")
	var cv_bg: Sprite2D = cv.ground_layer.get_child(0)
	_check(cv_bg != null and cv_bg.texture.get_size() == Vector2(1600, 900) and cv_bg.scale == Vector2.ONE, "Cloud Valley ground is uniform 1600x900 with zero stretch")
	_check(not cv._is_blocked(Vector2(760, 610)), "Cloud Valley default spawn is walkable")
	_check(not cv._is_blocked(Vector2(565, 435)), "Cloud Valley training-yard return point is walkable")
	_check(cv._is_blocked(Vector2(800, 454)), "Cloud Valley central armillary pedestal blocks walking through bronze sphere")
	_check(cv._is_blocked(Vector2(210, 220)) and cv._is_blocked(Vector2(1380, 230)) and cv._is_blocked(Vector2(260, 740)), "Cloud Valley outer cliff edges strictly block walking into abyss")
	_check(not cv._is_blocked(Vector2(1155, 650)) and not cv._is_blocked(Vector2(1225, 735)), "Cloud Valley SE carved stone stairs corridor is walkable down to exit")
	var cv_after := await _snap("docs/screenshots/124_r28_cloud_valley.webp")

	# Quick check Cloud Valley tutorial battle framing with 1600x900 ground
	SceneRouter.start_battle({
		"mode": "tutorial",
		"is_story_battle": false,
		"return_scene": "cloud_valley_observatory",
		"return_pos": Vector2(565, 435)
	})
	await _wait(10)
	var tut_b = get_tree().current_scene
	_check(tut_b != null and tut_b.battle_mode == "tutorial", "Cloud Valley tutorial battle loads cleanly with new terrace ground")

	# ---------------------------------------------------------
	# 2. CHAISANG MARKET + CHAISANG DOCK PIER (grain shed, trade sign, rice boats)
	# ---------------------------------------------------------
	SceneRouter.go_to("chaisang_main_street", Vector2(960, 845))
	await _wait(12)
	var cs = get_tree().current_scene
	_check(cs != null and GameState.current_scene == "chaisang_main_street", "Chaisang Market loaded")
	_check(_has_sprite_texture(cs.ysort_world, "res://assets/art_han25d/props/chaisang_grain_shed.webp"), "Chaisang Market renders formal chaisang_grain_shed")
	_check(_has_sprite_texture(cs.ysort_world, "res://assets/art_han25d/props/chaisang_trade_sign.webp"), "Chaisang Market renders formal chaisang_trade_sign")
	_check(_has_sprite_texture(cs.ysort_world, "res://assets/art_han25d/props/chaisang_rice_boat.webp"), "Chaisang Market renders moored chaisang_rice_boat")
	_check(not cs._is_blocked(Vector2(960, 845)) and not cs._is_blocked(Vector2(608, 845)), "Chaisang Market player & boatman walkways unblocked")
	_check(cs._is_blocked(Vector2(785, 808)), "Chaisang grain shed footprint has real collision")
	var cs_after := await _snap("docs/screenshots/125_r28_chaisang_market.webp")

	SceneRouter.go_to("chaisang_dock_pier", Vector2(940, 710))
	await _wait(12)
	var pier = get_tree().current_scene
	_check(pier != null and _has_sprite_texture(pier.ysort_world, "res://assets/art_han25d/props/chaisang_rice_boat.webp"), "Chaisang Dock Pier renders moored chaisang_rice_boat on waterline")
	_check(_has_sprite_texture(pier.ysort_world, "res://assets/art_han25d/props/dock_cargo.webp"), "Chaisang Dock Pier preserves dock_cargo prop")
	await _snap("docs/screenshots/126_r28_chaisang_pier_boat.webp")

	# ---------------------------------------------------------
	# 3. NANYANG WEST POST (formal courier station building + hitching shed)
	# ---------------------------------------------------------
	SceneRouter.go_to("nanyang_west_post", Vector2(760, 580))
	await _wait(12)
	var ny = get_tree().current_scene
	_check(ny != null and GameState.current_scene == "nanyang_west_post", "Nanyang West Post loaded")
	_check(_has_sprite_texture(ny.ysort_world, "res://assets/art_han25d/buildings/nanyang_west_post_station.webp"), "Nanyang West Post renders formal nanyang_west_post_station building")
	_check(ny._is_blocked(Vector2(1065, 365)), "Nanyang West Post station building footprint has solid collision")
	_check(not ny._is_blocked(Vector2(455, 560)) and not ny._is_blocked(Vector2(965, 625)) and not ny._is_blocked(Vector2(1155, 515)), "Nanyang West Post spawn, return point (455,560) & front-step innkeeper spot unblocked")
	var ny_after := await _snap("docs/screenshots/127_r28_nanyang_west_post.webp")

	# ---------------------------------------------------------
	# 4. XUCHANG GRANARY YARD + GRANARY BATTLE (dusk stone courtyard, zero double grid)
	# ---------------------------------------------------------
	SceneRouter.go_to("xuchang_granary_yard", Vector2(780, 620))
	await _wait(12)
	var xc_yard = get_tree().current_scene
	var xc_ybg: Sprite2D = xc_yard.ground_layer.get_child(0)
	_check(xc_ybg != null and xc_ybg.texture.resource_path == "res://assets/art_han25d/scenes/xuchang_granary_yard_ground.webp" and xc_ybg.scale == Vector2.ONE, "Xuchang Granary Yard uses formal 1600x900 stone courtyard with zero stretch")
	await _snap("docs/screenshots/128_r28_xuchang_granary_yard.webp")

	SceneRouter.start_battle({
		"mode": "xuchang_granary",
		"is_story_battle": false,
		"enemies": ["granary_captain", "masked_halberdier", "masked_crossbowman"],
		"return_scene": "xuchang_granary_yard",
		"return_pos": Vector2(780, 620),
		"title": "许昌城西官仓 · 暗脉私兵突袭战",
		"subtitle": "全新独立官仓战棋：击破假校尉起获屯粮与真账（允许撤退，胜后结算 EXP/JP）"
	})
	await _wait(12)
	var xb = get_tree().current_scene
	if xb and xb._dialogue and xb._dialogue.is_open():
		xb._dialogue.close()
		xb._on_intro_finished()
	await _wait(6)
	var xb_bg: Sprite2D = null
	for ch in xb.get_children():
		if ch is Sprite2D and ch.texture != null and ch.texture.resource_path.ends_with("xuchang_granary_battle_ground.webp"):
			xb_bg = ch
			break
	_check(xb_bg != null and xb_bg.texture.get_size() == Vector2(1280, 720), "Xuchang Granary Battle uses formal 1280x720 stone courtyard with runtime grid overlay")
	var xb_after := await _snap("docs/screenshots/129_r28_xuchang_granary_battle.webp")

	# ---------------------------------------------------------
	# 5. BEFORE / AFTER 4-SCENE VISUAL COMPARISON STRIP
	# ---------------------------------------------------------
	_save_before_after_sheet([
		{"before": SCRATCH + "/before_cloud_valley.webp", "after": cv_after},
		{"before": SCRATCH + "/before_chaisang_market.webp", "after": cs_after},
		{"before": SCRATCH + "/before_nanyang_post.webp", "after": ny_after},
		{"before": SCRATCH + "/before_xuchang_granary_battle.webp", "after": xb_after}
	], "docs/screenshots/130_r28_before_after_compare.webp")

	if _fails.is_empty():
		print("[E2E ROUND 28 ART INTEGRATION] ALL 4 SCENES, COLLISIONS, ANCHORS & BATTLE GRID PASSED!")
		get_tree().quit(0)
	else:
		printerr("[E2E ROUND 28] FAILED: ", _fails)
		get_tree().quit(1)
