extends Node

var _fails: Array[String] = []

func _ready() -> void:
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

func _snap(rel_path: String) -> void:
	await _wait(10)
	var img := get_viewport().get_texture().get_image()
	img.save_webp("res://" + rel_path, true, 0.88)
	print("[SNAP] ", rel_path)

func _verify_battle_enemies(battle: Node, expected_ids: Array[String], label: String) -> void:
	var found: Array[String] = []
	for u in battle.units:
		if String(u.get("team", "")) != "enemy":
			continue
		var cid := String(u.get("char_id", ""))
		found.append(cid)
		var holder: Node2D = battle.unit_nodes.get(String(u["uid"]), null)
		var ds: DirectionalSprite2D = holder.get_node("DirSprite") if holder else null
		var sw_tex_ok := ds != null and ds._sprite != null and ds._sprite.texture != null and ds._sprite.texture.resource_path.ends_with("/chars/%s/idle_SW.webp" % cid)
		var no_flip_sw := ds != null and ds._sprite != null and not ds._sprite.flip_h
		var port_ok := String(u.get("portrait", "")).ends_with("/portraits/%s.webp" % cid)
		# Verify NE native back pose also loads without flip_h, then restore SW for normal screenshot
		var ne_ok := false
		if ds != null:
			ds.set_direction("NE")
			ne_ok = ds._sprite.texture != null and ds._sprite.texture.resource_path.ends_with("/chars/%s/idle_NE.webp" % cid) and not ds._sprite.flip_h
			ds.set_direction("SW")
		_check(sw_tex_ok and ne_ok and no_flip_sw and port_ok, "%s enemy %s renders native SW/NE, zero flip_h & independent portrait" % [label, cid])
	for eid in expected_ids:
		_check(found.has(eid), "%s spawned expected enemy %s" % [label, eid])

func _run() -> void:
	await _wait(4)
	GameState.active_save_path = "user://test_r29_regional_enemies.json"
	GameState.reset_new_game("林青云", true)

	# 1. Xuchang West Granary Battle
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
	var b1 = get_tree().current_scene
	if b1 and b1._dialogue and b1._dialogue.is_open():
		b1._dialogue.close()
		b1._on_intro_finished()
	await _wait(6)
	_verify_battle_enemies(b1, ["granary_captain", "masked_halberdier", "masked_crossbowman"], "XuchangGranary")
	await _snap("docs/screenshots/132_r29_battle_xuchang_granary.webp")

	# 2. Nanyang Wan West Post Pursuit Battle (with Guest Ally Guan Yu)
	SceneRouter.is_in_battle = false
	GameState.pre_battle_snapshot.clear()
	SceneRouter.start_battle({
		"mode": "nanyang_pursuit",
		"is_story_battle": false,
		"guest_allies": ["guanyu"],
		"enemies": ["hedong_pursuer_cap", "hedong_spearman", "hedong_scout"],
		"return_scene": "nanyang_west_post",
		"return_pos": Vector2(680, 560),
		"title": "南阳宛西古驿 · 义护关羽破围战",
		"subtitle": "关羽助阵新战棋：击退河东追捕步卒与校尉（允许撤退，胜后结算 EXP/JP）"
	})
	await _wait(12)
	var b2 = get_tree().current_scene
	if b2 and b2._dialogue and b2._dialogue.is_open():
		b2._dialogue.close()
		b2._on_intro_finished()
	await _wait(6)
	_verify_battle_enemies(b2, ["hedong_pursuer_cap", "hedong_spearman", "hedong_scout"], "NanyangPursuit")
	var sp_units: Array = b2.units.filter(func(u): return String(u.get("char_id", "")) == "hedong_spearman")
	_check(sp_units.size() == 1 and String(sp_units[0]["name"]) == "河东长矛步卒", "Nanyang battle displays unmounted spearman honestly as 河东长矛步卒")
	await _snap("docs/screenshots/133_r29_battle_nanyang_pursuit.webp")

	# 3. Chaisang Dock Pier Battle (with Guest Ally Gan Ning)
	SceneRouter.is_in_battle = false
	GameState.pre_battle_snapshot.clear()
	SceneRouter.start_battle({
		"mode": "chaisang_dock",
		"is_story_battle": false,
		"guest_allies": ["ganning"],
		"enemies": ["smuggler_captain", "hook_sailor", "oil_thrower"],
		"return_scene": "chaisang_dock_pier",
		"return_pos": Vector2(720, 560),
		"title": "柴桑水坞栈桥 · 锦帆火油突袭战",
		"subtitle": "甘宁助阵 · 打击火油桶可触发 3x3 烈焰连爆！（允许撤退，胜后结算 EXP/JP）"
	})
	await _wait(12)
	var b3 = get_tree().current_scene
	if b3 and b3._dialogue and b3._dialogue.is_open():
		b3._dialogue.close()
		b3._on_intro_finished()
	await _wait(6)
	_verify_battle_enemies(b3, ["smuggler_captain", "hook_sailor", "oil_thrower"], "ChaisangDock")
	await _snap("docs/screenshots/134_r29_battle_chaisang_dock.webp")

	if _fails.is_empty():
		print("[E2E ROUND 29 REGIONAL ENEMIES] ALL 3 BATTLES, 9 INDEPENDENT ENEMIES (18 SW/NE + 9 PORTRAITS) PASSED!")
		get_tree().quit(0)
	else:
		printerr("[E2E ROUND 29] FAILED: ", _fails)
		get_tree().quit(1)
