extends Node

var failures := 0

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	get_tree().current_scene = null
	# A fixed-FPS headless run can finish before Dummy mixes its last sound.
	if DisplayServer.get_name() == "headless":
		AudioManager._streams.clear()
	GameState.save_dir_override = "user://tests/r25_%d/" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(GameState.save_dir_override)
	GameState.active_save_path = GameState.resolve_slot_path(1)
	await _shop()
	await _reverse_exploration()
	await _defeat()
	await _forecast()
	print("R25 COMPLETE failures=", failures)
	get_tree().quit(1 if failures else 0)

func _wait(n := 6):
	for i in n:
		await get_tree().process_frame
	return get_tree().current_scene

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
	print("[PASS] " if ok else "[FAIL] ", label)

func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := GameState.save_dir_override + name + ".webp"
	_check(img.get_size() == Vector2i(1280, 720) and img.save_webp(path, false, 0.92) == OK, "SHOT " + ProjectSettings.globalize_path(path))

func _key(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.pressed = down
		get_viewport().push_input(ev, true)
	await _wait(3)

func _click(button: Button) -> void:
	var pt := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = pt
	motion.global_position = pt
	get_viewport().push_input(motion, true)
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = pt
		ev.global_position = pt
		ev.pressed = down
		get_viewport().push_input(ev, true)
	await _wait()

func _check_page(d: DialogueBox, page: int) -> void:
	var count := 0
	var bounds := d._choices_scroll.get_global_rect()
	var ok := d._page == page and bounds.end.y <= d._pager.global_position.y and d._pager.get_global_rect().end.y <= d._panel.global_position.y
	for btn in d._choices_box.get_children():
		if btn.is_visible_in_tree():
			ok = ok and bounds.encloses(btn.get_global_rect())
			count += 1
	_check(ok and count == 5, "Five complete buttons above dialogue on page %d" % (page + 1))

func _shop() -> void:
	GameState.reset_new_game()
	SceneRouter.go_to("huaiyin_shop_interior", Vector2(746, 485))
	var shop = await _wait()
	var d: DialogueBox = shop.dialogue
	await _key(KEY_E)
	_check(d._choices_box.get_child_count() == 10, "E opens apothecary with ten choices")
	if d._choices_box.get_child_count() != 10:
		return
	_check_page(d, 0)
	await _shot("108_r25_shop_first")
	await _click(d._next)
	_check_page(d, 1)
	await _shot("109_r25_shop_last")
	await _click(d._choices_box.get_child(9))
	_check(not d.is_open() and GameState.gold == 180, "Mouse reaches last option without spending gold")
	await _key(KEY_E)
	await _key(KEY_END)
	_check(get_viewport().gui_get_focus_owner() == d._choices_box.get_child(9), "End focuses last choice")
	await _key(KEY_ENTER)
	_check(not d.is_open(), "Enter leaves shop")
	await _key(KEY_E)
	await _key(KEY_RIGHT)
	await _key(KEY_UP)
	_check(d._page == 0 and get_viewport().gui_get_focus_owner() == d._choices_box.get_child(4), "Keyboard crosses page boundary")
	await _key(KEY_ESCAPE)
	_check(not d.is_open(), "Esc takes explicit leave action")
	await _key(KEY_E)
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	_check(GameState.gold == 130 and GameState.get_item_count("jinchuang_balm") == 3, "Keyboard buys exactly one balm")
	d.start_dialogue([{"text": "Mandatory", "choices": [{"id": "forced", "label": "确认"}]}])
	await _key(KEY_ESCAPE)
	_check(d._waiting_choice, "Esc cannot bypass a mandatory decision")
	await _key(KEY_ENTER)

func _reverse_exploration() -> void:
	GameState.reset_new_game()
	GameState.world_flags["cv_awakened"] = true
	SceneRouter.go_to("cloud_valley_observatory")
	var cv = await _wait()
	cv._trigger_interact("scroll_table")
	SceneRouter.go_to("huaiyin_shop_interior")
	var shop = await _wait()
	shop._trigger_interact("curio_desk")
	await _key(KEY_ENTER)
	SceneRouter.go_to("overworld_map", Vector2(6490, 3995))
	var world = await _wait()
	world.trigger_location("runan_star_stele")
	_check(GameState.world_flags.get("qual_tri_star_rubbings", false), "Cloud valley, apothecary and Runan unlock secret first")
	var jp := int(GameState.party[GameState.PROTAGONIST_ID].jp)
	world.trigger_location("chaisang_main_street")
	var cs = await _wait()
	cs._trigger_interact("chaisang_star_pillar")
	await _key(KEY_ENTER)
	_check(GameState.has_star_trial(3), "Chaisang still offers pillar trial")
	await _shot("110_r25_chaisang_reward")
	SceneRouter.go_to("nanyang_west_post")
	var post = await _wait()
	GameState.benevolence = 14
	post._trigger_interact("nanyang_star_stele")
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	GameState.world_flags["xunyu_tuntian_started"] = true
	SceneRouter.go_to("xuchang_bookshop_interior")
	var bs = await _wait()
	bs._trigger_interact("bookseller_zhou)
	await _wait()
	_check_page(bs.dialogue, 0)
	await _key(KEY_RIGHT)
	_check_page(bs.dialogue, 1)
	await _key(KEY_LEFT)
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	await _key(KEY_ENTER)
	for i in range(1, 4):
		_check(GameState.has_star_trial(i) and GameState.get_item_count(GameState.STAR_TRIAL_GEAR[i]) == 1 and GameState.get_item_count("star_rubbing_%d" % i) == 1, "One gear and one rubbing %d" % i)
	_check(GameState.party[GameState.PROTAGONIST_ID].jp == jp + 90, "Three trial JP awards")

func _lose(b) -> void:
	if b.battle_mode == "bowang_rescue":
		b.current_unit.hp -= 30
		await b._use_healing_item("jinchuang_balm", "金疮药", 65)
		_check(GameState.get_item_count("jinchuang_balm") == 1, "Balm consumed before defeat")
	GameState.party[GameState.PROTAGONIST_ID].hp = 1
	for u in b.units:
		if u.team == "ally":
			u.alive = false
			u.hp = 0
	b._check_battle_end()
	b._check_battle_end()
	await _wait(3)
	_check(b.battle_phase == "defeat" and b._result_btn_box.get_child_count() == 2, "Defeat settles once")

func _defeat() -> void:
	GameState.reset_new_game()
	GameState.party[GameState.PROTAGONIST_ID].hp -= 23
	var hp := int(GameState.party[GameState.PROTAGONIST_ID].hp)
	SceneRouter.go_to("overworld_map", WorldRegistry.gate_return("nanyang_main_street"))
	var world = await _wait()
	world.trigger_location("nanyang_main_street")
	var city = await _wait()
	city._on_portal_entered("enter_west_post")
	var post = await _wait()
	var stack := GameState.scene_return_stack.duplicate(true)
	_check(stack.size() == 2 and GameState.save_to_slot(1), "Before Bowang save isolated two-level stack")
	var before := FileAccess.get_file_as_string(GameState.resolve_slot_path(1))
	_check(GameState.save_autosave(), "Seed isolated autosave")
	var auto_before := FileAccess.get_file_as_string(GameState.resolve_slot_path(0))
	post._on_dialogue_choice("zy_path_assault_cou")
	var b = await _wait()
	await _lose(b)
	_check("宛西古驿" in b._result_btn_box.get_child(1).text, "Defeat offers actual origin")
	await _shot("111_r25_bowang_defeat")
	await _click(b._result_btn_box.get_child(0))
	b = get_tree().current_scene
	_check(b.battle_mode == "bowang_rescue" and b.units.any(func(u): return u.uid == "zhaoyun" and u.alive), "Retry keeps guest and encounter")
	_check(GameState.get_item_count("jinchuang_balm") == 2 and GameState.party[GameState.PROTAGONIST_ID].hp == hp and GameState.scene_return_stack == stack, "Retry restores combat resources and parents")
	await _lose(b)
	await _click(b._result_btn_box.get_child(1))
	post = get_tree().current_scene
	_check(GameState.current_scene == "nanyang_west_post" and post.player.position == Vector2(455, 560) and GameState.player_dir == "NW", "Return to post facing NW")
	_check(GameState.pre_battle_snapshot.is_empty() and GameState.scene_return_stack == stack and GameState.get_item_count("jinchuang_balm") == 2 and GameState.party[GameState.PROTAGONIST_ID].hp == hp, "Second defeat rolls back to original state")
	_check(before == FileAccess.get_file_as_string(GameState.resolve_slot_path(1)), "Manual save bytes untouched")
	_check(auto_before == FileAccess.get_file_as_string(GameState.resolve_slot_path(0)), "Autosave bytes untouched")
	post._on_portal_entered("exit_to_nanyang")
	city = await _wait()
	city._on_portal_entered("exit_south_gate")
	world = await _wait()
	_check(GameState.scene_return_stack.is_empty() and world.player.position == WorldRegistry.gate_return("nanyang_main_street"), "Leave post and city at original world gate")
	SceneRouter.start_battle({"mode": "wild", "enemies": ["shield_bandit"]})
	b = await _wait()
	await _lose(b)
	await _click(b._result_btn_box.get_child(1))
	_check(GameState.current_scene == "overworld_map" and GameState.encounter_cooldown >= 14, "Wild defeat returns with encounter protection")
	GameState.recruit_hero("xu_chu")
	SceneRouter.go_to("huaiyin_town")
	var town = await _wait()
	town._on_portal_entered("go_gudu_battle")
	b = await _wait()
	while b._dialogue.is_open():
		b._dialogue.advance()
	await _lose(b)
	await _click(b._result_btn_box.get_child(1))
	town = await _wait()
	_check(GameState.current_scene == "huaiyin_town" and town.player.position == Vector2(1260, 815) and not SceneRouter.is_in_battle, "Gudu returns outside portal")

func _forecast() -> void:
	GameState.reset_new_game()
	SceneRouter.start_battle({"mode": "chaisang_dock", "title": "柴桑水坞 · 时序验证", "subtitle": "测试阵形 · 核对推条与火油连锁", "enemies": ["blade_bandit", "shield_bandit"]})
	var b = await _wait()
	_check(b.battle_phase == "player_input", "Player opens clock fixture")
	GameState.remove_item("jinchuang_balm", 2)
	GameState.add_item("huiqi_pill")
	b._preview_first_item()
	_check("回气丸" in b._preview_lbl.text and "耗时70" in b._preview_lbl.text, "Item preview uses first available medicine")
	b._open_item_submenu()
	await _key(KEY_ESCAPE)
	_check("普通攻击" in b._preview_lbl.text, "Cancel clears item estimate")
	var actor: Dictionary = b.current_unit
	var target: Dictionary = b.units[1]
	actor.cell = Vector2i(5, 1)
	b.unit_nodes[actor.uid].position = b.cell_to_screen(actor.cell)
	for sid in ["star_reversal_blade", "jinfan_raid", "qimen_slow", "wangzuo_ce", "basic_attack"]:
		var sk := DataRegistry.get_skill(sid)
		var cell: Vector2i = actor.cell if sid == "wangzuo_ce" else target.cell
		actor.mp = actor.max_mp
		actor.slow_turns = 1 if sid == "wangzuo_ce" else 0
		target.hp = 1 if sid == "basic_attack" else 500
		target.max_hp = 500
		# Keep the next turn under player control while comparing all eight entries.
		for u in b.units:
			u.next_time = 100.0 if u.team == "ally" else 280.0
		b.moved_steps_this_turn = 2
		var before := JSON.stringify(b.units)
		b._enter_target_select(sid)
		if sid == "star_reversal_blade":
			_check("待选目标" in b._preview_lbl.text, "Untargeted skill labels provisional estimate")
		b._update_hover_inspector(cell)
		await _wait(3)
		_check(not "待选目标" in b._preview_lbl.text, sid + " hover resolves target")
		var preview: Dictionary = b._preview_skill(sk, cell)
		_check(JSON.stringify(b.units) == before, sid + " preview does not mutate units")
		if sid == "star_reversal_blade":
			_check(preview.total_cost == 118 and "耗时118" in b._preview_lbl.text, "Star reversal displays 112 - 18 + 24")
			await _shot("112_r25_timeline")
		if sid == "jinfan_raid":
			_check(preview.total_cost == 86, "Timeline steal uses 88 - 26 + 24")
		await b._execute_player_action(sid, cell)
		_check(preview.queue == TimelineEngine.build_upcoming_queue(b.units), sid + " eight forecast entries match settled clocks")
		if sid == "star_reversal_blade":
			_check(not b.fire_barrels.has(Vector2i(4, 2)) and is_equal_approx(target.next_time, 280.0 + 9200.0 / target.spd), "Push 54 plus barrel 38")
		if sid == "qimen_slow":
			_check(target.slow_turns == 2, "Slow applied")
		if sid == "wangzuo_ce":
			_check(actor.slow_turns == 0, "Support clears slow")
	_check(not target.alive, "Lethal target dropped from queue")
