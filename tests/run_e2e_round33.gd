extends "res://tests/run_e2e_round26.gd"

func _run() -> void:
	get_tree().current_scene = null
	AudioManager._streams.clear()
	var root := "res://.godot/" if DisplayServer.get_name() == "headless" else "user://tests/"
	GameState.save_dir_override = root + "r33_%d/" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(GameState.save_dir_override))
	GameState.active_save_path = GameState.resolve_slot_path(1)
	GameState.reset_new_game("陆遥")
	SceneRouter.go_to("overworld_map", Vector2(7295, 4585))
	await _wait()
	await _river()
	if not failures:
		await _books()
	if not failures:
		await _growth()
	if not failures:
		await _wei_note()
	print("R33 COMPLETE failures=", failures)
	get_tree().quit(1 if failures else 0)

# Shorten travel only. Use real E input, portal rectangles and dialogue buttons.
func _gate(id: String):
	var world = get_tree().current_scene
	for n in WorldRegistry.ACCESSIBLE_NODES:
		if n.id == id:
			world.player.position = n.gate_pos + Vector2(0, 20)
	await _key(KEY_E)
	var city = await _wait()
	_check(GameState.current_scene == id and GameState.scene_return_stack.size() == 1, "Enter " + id)
	return city

func _door(id: String, target: String):
	var scene = get_tree().current_scene
	for portal in scene.portals:
		if portal.id == id:
			scene.player.position = portal.rect.get_center()
			break
	var result = await _wait(28)
	_check(GameState.current_scene == target, "Portal " + id)
	return result

func _talk(scene, id: String, choices: Array = []) -> void:
	await _visit(scene, id)
	await _read(scene.dialogue)
	for index in choices:
		await _choose_index(scene.dialogue, index)
	_check(not scene.dialogue.is_open(), "Finished " + id)

func _press(menu: GameMenuModal, label: String, skip := 0) -> void:
	for button in menu.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and button.text == label:
			if skip > 0:
				skip -= 1
				continue
			_check(not button.disabled and menu.get_frame_rect().encloses(button.get_global_rect()), "Click " + label)
			await _click(button)
			return
	_check(false, "No button " + label)

func _has_text(menu: GameMenuModal, phrase: String) -> bool:
	for label in menu.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and phrase in label.text:
			return true
	return false

func _river() -> void:
	var market = await _gate("chaisang_main_street")
	await _talk(market, "lusu_witness", [1, 0])
	_check(GameState.world_flags.get("chaisang_lusu_started", false) and not GameState.has_item("lusu_cargo_manifest"), "Lu Su first without manifest")
	if failures: return
	await _visit(market, "lusu_witness")
	await _read(market.dialogue)
	_check("指囷解囊" in market.dialogue._choices_box.get_child(0).text, "Return to relief choices instead of repeating introduction")
	if failures: return
	await _shot("145_r33_lusu")
	await _choose_index(market.dialogue, 0)
	await _choose_index(market.dialogue, 0)
	_check(GameState.has_hero("lusu") and GameState.gold == 20 and GameState.get_item_count("lusu_cargo_manifest") == 1 and "火油货箱" in market.hud._objective_lbl.text, "Relief paid once, witness leaves manifest and lead")
	if failures: return
	var dock = await _door("enter_dock_pier", "chaisang_dock_pier")
	await _talk(dock, "oil_crate_spot")
	await _talk(dock, "ganning", [1])
	_check(GameState.has_hero("ganning") and GameState.world_flags.get("chaisang_ganning_method") == "bail", "Noncombat bail remains available")
	await _talk(dock, "lumeng", [1])
	_check(not GameState.has_hero("lumeng") and "潮信木桩" in dock.hud._objective_lbl.text, "Rescue is not recruitment")
	await _talk(dock, "tide_marker_spot")
	market = await _door("exit_to_chaisang", "chaisang_main_street")
	await _talk(market, "lumeng_study", [0])
	_check(GameState.lumeng_delivered_books() == ["book_river_tides"] and not GameState.has_item("book_river_tides"), "First delivery consumes just tide book")
	await _door("exit_north_gate", "overworld_map")

func _books() -> void:
	var town = await _gate("nanyang_main_street")
	_check("茶肆阿娘" in town.hud._objective_lbl.text, "Local lead before Huaiyin")
	await _talk(town, "nanyang_tea_host", [1])
	_check(GameState.save_to_slot(1), "Save between books")
	GameState.reset_new_game()
	_check(SceneRouter.load_saved_scene(1), "Load midway")
	town = await _wait()
	await _key(KEY_J)
	var menu: GameMenuModal = town.hud.menu_modal
	_check(_has_text(menu, "《江防潮信图志》已读"), "J shows delivered book")
	await _press(menu, "线索与秘技")
	_check(_has_text(menu, "《六韬奇正抄本》在行囊") and _has_text(menu, "待寻 · 许昌文渊书肆"), "Journal distinguishes carried and missing books")
	await _shot("146_r33_books")
	await _key(KEY_ESCAPE)
	await _door("exit_south_gate", "overworld_map")
	await _gate("xuchang_main_street")
	var shop = await _door("enter_bookshop", "xuchang_bookshop_interior")
	_check("周文" in shop.hud._objective_lbl.text, "Bookshop clue via world and street")
	await _talk(shop, "bookseller_zhou, [2, 0])
	_check(GameState.has_item("book_sunzi_scroll") and "三卷已齐" in shop.hud._objective_lbl.text, "Correct answer, return to market")
	await _door("exit_bookshop", "xuchang_main_street")
	await _door("exit_south_gate", "overworld_map")
	var market = await _gate("chaisang_main_street")
	await _talk(market, "lumeng_study", [1])
	await _talk(market, "lumeng_study", [0])
	_check(GameState.has_hero("lumeng") and GameState.get_item_count("baiyi_tactics_manual") == 1 and GameState.quest_stage == 0 and GameState.party_order.size() == 4, "Three Wu heroes with Wei and Shu untouched")
	_check(GameState.lumeng_delivered_books().size() == 3 and "急使" in market.hud._objective_lbl.text and not market._npc_lumeng_study.visible, "Study interaction retires, envoy available")

func _growth() -> void:
	var market = get_tree().current_scene
	await _key(KEY_J)
	var menu: GameMenuModal = market.hud.menu_modal
	await _press(menu, "队伍")
	await _press(menu, "转为待命", 2)
	_check(not GameState.get_battle_squad().has("lumeng"), "Reserve Lu Meng")
	await _press(menu, "调入出战")
	await _press(menu, "技能")
	await _press(menu, "吕蒙·出")
	await _press(menu, "技能研习（JP）")
	await _press(menu, "选中")
	_check(menu._selected_skill_id == "shibie_sanri", "Select dual prerequisite skill")
	if failures: return
	var before := GameState.get_effective_stats("lumeng")
	await _press(menu, "消耗 120 JP 习得此技")
	var after := GameState.get_effective_stats("lumeng")
	var m: Dictionary = GameState.party.lumeng
	_check(m.jp == 0 and not m.equipped_active.has("shibie_sanri") and after.atk == before.atk + 2 and after.def == before.def + 2 and after.spd == before.spd + 4 and after.max_hp == before.max_hp + 8 and _has_text(menu, "1/6 层"), "Spend own JP, see actual growth before equipping")
	await _press(menu, "已习得 · 前往装配")
	_check(menu._selected_skill_id == "shibie_sanri", "Exact selection retained")
	await _press(menu, "装配至技能槽")
	_check(m.equipped_active[2] == "shibie_sanri", "Third slot equipped")
	await _shot("147_r33_growth")
	await _press(menu, "装备")
	await _press(menu, "选择此槽", 1)
	_check(_has_text(menu, "+0% → +15%"), "Preview JP reward bonus")
	await _shot("148_r33_gear")
	await _press(menu, "确认换装【白衣兵法囊】")
	_check(m.accessory == "baiyi_tactics_manual" and not GameState.has_item(m.accessory), "Wear reward from bag")
	await _key(KEY_ESCAPE)
	await _talk(market, "jianye_envoy")
	_check(m.jp == 46, "40 base JP pays 46")
	GameState.reset_new_game()
	SceneRouter.go_to("main_menu")
	var title = await _wait()
	_check("柴桑" in title._btn_cont.text, "Continue points to market")
	await _click(title._btn_cont)
	market = await _wait()
	_check(GameState.has_item("zhou_yu_qin_letter") and GameState.get_slot_metadata(1).get("current_scene") == "nanyang_main_street", "Envoy reward checkpointed separately from Nanyang manual save")
	if failures: return
	await _talk(market, "jianye_envoy")
	m = GameState.party.lumeng
	_check(m.jp == 46 and m.equipped_active.has("shibie_sanri") and m.accessory == "baiyi_tactics_manual" and GameState.get_battle_squad().has("lumeng") and GameState.get_item_count("zhou_yu_qin_letter") == 1 and GameState.party_order.count("lumeng") == 1 and not market._npc_lumeng_study.visible, "Reload preserves squad, gear, skill and one-time rewards")

func _wei_note() -> void:
	GameState.reset_new_game()
	for id in GameState.WEI_HERO_IDS:
		GameState.recruit_hero(id)
	SceneRouter.go_to("overworld_map", WorldRegistry.gate_return("xuchang_main_street"))
	await _wait()
	var town = await _gate("xuchang_main_street")
	_check("许昌驿使" in town.hud._objective_lbl.text, "Wei envoy with seeded Wei trio")
	await _talk(town, "xuchang_courier")
	_check(SceneRouter.load_saved_scene(0), "Reload Wei envoy checkpoint")
	town = await _wait()
	_check(GameState.get_item_count("sima_yi_sealed_note") == 1 and GameState.world_flags.get("sima_yi_note_received", false), "Wei lead saved")
