extends "res://tests/run_e2e_round33.gd"

const Lamp := preload("res://scripts/world/xuchang_lamp.gd")

func _run() -> void:
	get_tree().current_scene = null
	AudioManager._streams.clear()
	GameState.save_dir_override = "res://.godot/r37_%d/" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(GameState.save_dir_override))
	GameState.active_save_path = GameState.resolve_slot_path(1)
	print("R37 output ", ProjectSettings.globalize_path(GameState.save_dir_override))
	GameState.reset_new_game("陆遥")
	SceneRouter.go_to("overworld_map", WorldRegistry.gate_return("xuchang_main_street"))
	await _wait()
	await _discover()
	if not failures:
		await _branch_bright_lamp()
	if not failures:
		await _branch_apprentice()
	if not failures:
		await _branch_companions()
	if not failures:
		await _alt_order()
	print("R37 COMPLETE failures=", failures)
	get_tree().quit(1 if failures else 0)

func _point(scene: Node2D, p: Vector2) -> void:
	var pt := scene.get_global_transform_with_canvas() * p
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = pt
		ev.global_position = pt
		ev.pressed = pressed
		get_viewport().push_input(ev, true)

func _discover() -> void:
	var street = await _gate("xuchang_main_street")
	_check(Lamp.journal().is_empty() and not street._lamp_glow.visible, "No undiscovered journal hint or lantern glow")
	street.player.position = Vector2(1075, 560)
	await _wait(4)
	_point(street, Vector2(1075, 450))
	await _wait(30)
	_check(street.dialogue.is_open() and "竹签" in street.dialogue._text_label.text, "Clicked east stone lantern cleanly without hitting Xun Yu")
	if failures: return
	await _choose_index(street.dialogue, 0)
	_check(GameState.world_flags.get("lamp_lantern_seen", false) and "西仓粮袋" in Lamp.journal() and "大娃" not in Lamp.journal(), "Lantern tally recorded without spoiling answer")
	await _key(KEY_J)
	await _press(street.hud.menu_modal, "线索与秘技")
	_check(_has_text(street.hud.menu_modal, Lamp.journal()), "Discovered Xuchang clue shown on J page")
	await _key(KEY_ESCAPE)
	await _wait(6)

	var yard = await _door("enter_granary_yard", "xuchang_granary_yard")
	_point(yard, Vector2(972, 475))
	await _wait(55)
	_check(yard.dialogue.is_open() and "急就篇" in yard.dialogue._text_label.text, "Clicked granary sacks without fighting captain")
	if failures: return
	await _read(yard.dialogue)
	_check(GameState.world_flags.get("lamp_parcel_open", false) and "文渊废简" in Lamp.journal(), "Parcel opened and journal updated")

	street = await _door("exit_granary", "xuchang_main_street")
	var shop = await _door("enter_bookshop", "xuchang_bookshop_interior")
	_point(shop, Vector2(666, 500))
	await _wait(28)
	_check(shop.dialogue.is_open() and shop.dialogue._choices_box.get_child_count() == 4, "Inkstone hit independently of Zhou Wen and ledger desk")
	if failures: return
	await _choose_index(shop.dialogue, 0)
	_check(not GameState.world_flags.has("lamp_truth"), "Wrong guess 1 keeps puzzle replayable")
	await _key(KEY_E)
	await _choose_index(shop.dialogue, 1)
	_check(not GameState.world_flags.has("lamp_truth"), "Wrong guess 2 keeps puzzle replayable")
	await _key(KEY_E)
	await _choose_index(shop.dialogue, 2)
	_check(GameState.world_flags.get("lamp_truth", false) and shop.dialogue.is_open() and shop.dialogue._choices_box.get_child_count() == 3, "Truth revealed; only 2 standard routes + defer without companions")
	await _key(KEY_ESCAPE)
	_check(Lamp.route() == "" and GameState.save_to_slot(1), "Defer cleanly and save manual branch point")
	GameState.reset_new_game()
	_check(SceneRouter.load_saved_scene(1), "Cold reload undecided inkstone state")
	shop = await _wait()
	_check(GameState.world_flags.get("lamp_truth", false) and Lamp.route() == "", "Lamp truth persists after reload")

func _branch_bright_lamp() -> void:
	var shop = get_tree().current_scene
	GameState.gold = 20
	await _key(KEY_E)
	await _choose_index(shop.dialogue, 0)
	_check(Lamp.route() == "" and GameState.gold == 20, "Insufficient gold (<40) rejected cleanly")
	GameState.gold = 100
	await _key(KEY_E)
	await _choose_index(shop.dialogue, 0)
	_check(Lamp.route() == "bright_lamp" and GameState.gold == 60 and not GameState.world_flags.get("xuchang_case_resolved", false), "Bright lamp paid 40 silver independently of main crisis")

	var street = await _door("exit_bookshop", "xuchang_main_street")
	_check(street._lamp_glow.visible and Lamp.can_tell_auntie(), "East lantern glows warm on street and Auntie ready")
	GameState.party.lin_qingyun.hp = 5
	GameState.party.lin_qingyun.mp = 2
	await _visit(street, "lamp_lantern")
	await _choose_index(street.dialogue, 0)
	var eff := GameState.get_effective_stats("lin_qingyun")
	_check(GameState.party.lin_qingyun.hp == eff.max_hp and GameState.party.lin_qingyun.mp == eff.max_mp, "Bright lantern restores HP and MP for free")

	var jp0 := int(GameState.party.lin_qingyun.jp)
	var ben0 := int(GameState.benevolence)
	await _visit(street, "xuchang_refugee")
	_check("红绳抄卷" in street.dialogue._choices_box.get_child(2).text, "Unresolved Auntie keeps relief choices and offers lamp closure")
	await _choose_index(street.dialogue, 2)
	_check(GameState.get_item_count("huiqi_pill") == 1 and int(GameState.party.lin_qingyun.jp) == jp0 + 35 and int(GameState.benevolence) == ben0 + 4 and not Lamp.can_tell_auntie(), "Auntie grants one-time reward and virtue")

	_check(SceneRouter.load_saved_scene(0), "Reload autosave checkpoint after Auntie closure")
	street = await _wait()
	_check(street._lamp_glow.visible and not Lamp.can_tell_auntie() and GameState.claimed_rewards.has("xuchang_lamp_thanks"), "Closure and lantern glow survive autosave reload")
	await _visit(street, "xuchang_refugee")
	_check(street.dialogue._choices_box.get_child_count() == 3, "No duplicate lamp closure choice on revisit")
	await _key(KEY_ESCAPE)

	var yard = await _door("enter_granary_yard", "xuchang_granary_yard")
	await _visit(yard, "lamp_sacks")
	_check("方胜" in yard.dialogue._text_label.text and "书囊" in yard.dialogue._text_label.text, "Granary sacks show revisit note")
	await _read(yard.dialogue)

func _branch_apprentice() -> void:
	_check(SceneRouter.load_saved_scene(1), "Reload manual branch point for apprentice route")
	var shop = await _wait()
	await _key(KEY_E)
	await _choose_index(shop.dialogue, 1)
	_check(Lamp.route() == "apprentice" and Lamp.huiqi_price() == 35 and Lamp.smoke_price() == 25, "Apprentice route lowers both pill and smoke prices")
	var cash := GameState.gold
	await _visit(shop, "bookseller_zhou)
	var hq_idx := -1
	var sm_idx := -1
	for i in shop.dialogue._choices_box.get_child_count():
		var txt: String = shop.dialogue._choices_box.get_child(i).text
		if "回气丸" in txt: hq_idx = i
		if "烟雾弹" in txt: sm_idx = i
	_check(hq_idx >= 0 and "35两" in shop.dialogue._choices_box.get_child(hq_idx).text and sm_idx >= 0 and "25两" in shop.dialogue._choices_box.get_child(sm_idx).text, "Zhou Wen shop labels show 35 and 25 silver")
	await _choose_index(shop.dialogue, hq_idx)
	_check(GameState.gold == cash - 35 and GameState.get_item_count("huiqi_pill") == 1, "Huiqi pill deducts 35 silver")
	await _visit(shop, "bookseller_zhou)
	await _choose_index(shop.dialogue, sm_idx)
	_check(GameState.gold == cash - 60 and GameState.get_item_count("smoke_bomb") == 1, "Smoke bomb deducts 25 silver")
	_point(shop, Vector2(665, 377))
	await _wait(12)
	_check(shop.dialogue.is_open() and "底簿" in shop.dialogue._text_label.text, "Ledger desk remains clickable")
	await _read(shop.dialogue)
	var street = await _door("exit_bookshop", "xuchang_main_street")
	await _visit(street, "lamp_lantern")
	_check("半斗小米" in street.dialogue._text_label.text and not street.dialogue._waiting_choice, "Apprentice revisit tally at east lantern")
	await _read(street.dialogue)

func _branch_companions() -> void:
	# 1. Xun Yu: reserve vs active squad
	_check(SceneRouter.load_saved_scene(1), "Reload branch point for Xun Yu check")
	var shop = await _wait()
	GameState.recruit_hero("xunyu")
	GameState.toggle_squad_member("xunyu")
	await _key(KEY_E)
	_check(shop.dialogue._choices_box.get_child_count() == 3, "Reserve Xun Yu stays out of negotiation")
	await _key(KEY_ESCAPE)
	GameState.toggle_squad_member("xunyu")
	await _key(KEY_E)
	_check(shop.dialogue._name_label.text == "荀彧", "Active Xun Yu speaks up at inkstone")
	await _read(shop.dialogue)
	_check(shop.dialogue._choices_box.get_child_count() == 4 and "义塾" in shop.dialogue._choices_box.get_child(2).text, "Xun Yu unlocks school option")
	await _choose_index(shop.dialogue, 2)
	_check(Lamp.route() == "xunyu_school" and Lamp.huiqi_price() == 35 and Lamp.smoke_price() == 35, "Xun Yu route discounts huiqi_pill only and sets school route")

	var street = await _door("exit_bookshop", "xuchang_main_street")
	GameState.party.lin_qingyun.hp = 10
	GameState.party.lin_qingyun.mp = 3
	await _visit(street, "lamp_lantern")
	_check("义塾" in street.dialogue._title_label.text, "East lantern reflects Xun Yu school")
	await _choose_index(street.dialogue, 0)
	var eff := GameState.get_effective_stats("lin_qingyun")
	_check(GameState.party.lin_qingyun.hp == eff.max_hp and GameState.party.lin_qingyun.mp == eff.max_mp, "Xun Yu school lantern restores HP and MP")

	# Verify resolved-crisis Auntie branch + revisit line
	GameState.world_flags["xuchang_case_resolved"] = true
	await _visit(street, "xuchang_refugee")
	await _read(street.dialogue)
	_check(street.dialogue._waiting_choice and "红绳抄卷" in street.dialogue._choices_box.get_child(0).text, "Resolved Auntie offers lamp closure")
	await _choose_index(street.dialogue, 0)
	_check(GameState.claimed_rewards.has("xuchang_lamp_thanks"), "Xun Yu route Auntie reward granted")
	await _visit(street, "xuchang_refugee")
	var saw_revisit := false
	for _i in 6:
		if "义塾" in street.dialogue._text_label.text:
			saw_revisit = true
		if not street.dialogue.is_open():
			break
		await _key(KEY_ENTER)
	_check(saw_revisit, "Resolved Auntie revisit recalls Xun Yu school")

	# 2. Guo Jia: reserve vs active squad + TradeSystem bonus + anti-arbitrage
	_check(SceneRouter.load_saved_scene(1), "Reload branch point for Guo Jia check")
	shop = await _wait()
	var base_tea_sell := TradeSystem.get_sell_price(GameState, "xuchang", "trade_nanyang_tea")
	GameState.recruit_hero("xunyu")
	GameState.recruit_hero("guojia")
	await _key(KEY_E)
	_check(shop.dialogue._name_label.text == "荀彧", "Both active: Xun Yu speaks first")
	await _key(KEY_ENTER)
	_check(shop.dialogue._name_label.text == "郭嘉", "Both active: Guo Jia speaks second")
	await _read(shop.dialogue)
	_check(shop.dialogue._choices_box.get_child_count() == 5, "Both active: all 4 routes + defer visible")
	await _key(KEY_ESCAPE)
	GameState.toggle_squad_member("xunyu")
	GameState.toggle_squad_member("guojia")
	await _key(KEY_E)
	_check(shop.dialogue._choices_box.get_child_count() == 3, "Both reserve: stay out of negotiation")
	await _key(KEY_ESCAPE)
	GameState.toggle_squad_member("guojia")
	await _key(KEY_E)
	_check(shop.dialogue._name_label.text == "郭嘉", "Active Guo Jia speaks up at inkstone")
	await _read(shop.dialogue)
	_check(shop.dialogue._choices_box.get_child_count() == 4 and "商情" in shop.dialogue._choices_box.get_child(2).text, "Guo Jia unlocks trade ledger option")
	await _choose_index(shop.dialogue, 2)
	_check(Lamp.route() == "guojia_ledger" and Lamp.has_trade_bonus(), "Guo Jia trade ledger route set")
	var boosted_tea := TradeSystem.get_sell_price(GameState, "xuchang", "trade_nanyang_tea")
	var local_scroll_sell := TradeSystem.get_sell_price(GameState, "xuchang", "trade_xuchang_scrolls")
	var local_scroll_buy := TradeSystem.get_buy_price("xuchang")
	_check(boosted_tea == base_tea_sell + 6 and local_scroll_sell < local_scroll_buy, "Imported tea +6 silver in Xuchang; local scrolls keep anti-arbitrage guard")

	await _key(KEY_J)
	await _press(shop.hud.menu_modal, "跨城行商志")
	_check(_has_text(shop.hud.menu_modal, "许昌活账房生效"), "Trade journal tab shows Guo Jia ledger bonus")
	await _key(KEY_ESCAPE)
	await _wait(6)

	street = await _door("exit_bookshop", "xuchang_main_street")
	await _visit(street, "lamp_lantern")
	_check("多议六两" in street.dialogue._text_label.text, "East lantern shows Guo Jia market note")
	await _read(street.dialogue)
	# Verify calmed-people Auntie branch too
	GameState.world_flags["xuchang_people_calmed"] = true
	await _visit(street, "xuchang_refugee")
	_check(street.dialogue._waiting_choice and "红绳抄卷" in street.dialogue._choices_box.get_child(0).text, "Calmed Auntie offers lamp closure")
	await _choose_index(street.dialogue, 0)
	_check(GameState.claimed_rewards.has("xuchang_lamp_thanks"), "Guo Jia route Auntie closure granted")

func _alt_order() -> void:
	GameState.reset_new_game("陆遥")
	SceneRouter.go_to("xuchang_bookshop_interior", Vector2(600, 490))
	var shop = await _wait()
	await _key(KEY_E)
	await _read(shop.dialogue)
	_check(GameState.world_flags.get("lamp_ink_early", false) and "石槽" in Lamp.journal() and "大娃" not in Lamp.journal(), "Bookshop first hints without spoiler")

	SceneRouter.go_to("xuchang_granary_yard", Vector2(920, 540))
	var yard = await _wait()
	await _key(KEY_E)
	await _read(yard.dialogue)
	_check(GameState.world_flags.get("lamp_sack_seen", false) and not GameState.world_flags.get("lamp_parcel_open", false) and "灯下借光" in Lamp.journal(), "Granary first hints red-string parcel without opening early")

	SceneRouter.go_to("xuchang_main_street", Vector2(1075, 535))
	var street = await _wait()
	await _key(KEY_E)
	await _choose_index(street.dialogue, 0)
	_check(GameState.world_flags.get("lamp_lantern_seen", false) and not GameState.world_flags.get("lamp_parcel_open", false), "Lantern links back to granary without magical telepathy")

	SceneRouter.go_to("xuchang_granary_yard", Vector2(920, 540))
	yard = await _wait()
	await _key(KEY_E)
	await _read(yard.dialogue)
	_check(GameState.world_flags.get("lamp_parcel_open", false) and "急就篇" in Lamp.journal(), "Returning to granary opens parcel cleanly")
