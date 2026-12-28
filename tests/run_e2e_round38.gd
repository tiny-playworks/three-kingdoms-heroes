extends "res://tests/run_e2e_round33.gd"

const Ferry := preload("res://scripts/world/chaisang_ferry.gd")

func _run() -> void:
	get_tree().current_scene = null
	AudioManager._streams.clear()
	GameState.save_dir_override = "res://.godot/r38_%d/" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(GameState.save_dir_override))
	GameState.active_save_path = GameState.resolve_slot_path(1)
	print("R38 output ", ProjectSettings.globalize_path(GameState.save_dir_override))
	GameState.reset_new_game("陆遥")
	SceneRouter.go_to("overworld_map", Vector2(7295, 4585))
	await _wait()
	await _discover()
	if not failures:
		await _branch_shoal_beacon()
	if not failures:
		await _branch_rope_coop()
	if not failures:
		await _branch_companions()
	if not failures:
		await _alt_order()
	print("R38 COMPLETE failures=", failures)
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
	var market = await _gate("chaisang_main_street")
	_check(Ferry.journal().is_empty(), "No undiscovered Chaisang ferry journal hint")
	market.player.position = Vector2(785, 680)
	await _wait(4)
	_point(market, Vector2(785, 695))
	await _wait(30)
	_check(market.dialogue.is_open() and "船牌" in market.dialogue._text_label.text, "Clicked charity grain shed cleanly without hitting NPCs")
	if failures: return
	await _choose_index(market.dialogue, 0)
	_check(GameState.world_flags.get("ferry_shed_seen", false) and "石栏" in Ferry.journal() and "阿远" not in Ferry.journal() and "粮车" not in Ferry.journal(), "Shed tally recorded without spoiling answer")
	await _key(KEY_J)
	await _press(market.hud.menu_modal, "线索与秘技")
	_check(_has_text(market.hud.menu_modal, Ferry.journal()), "Discovered Chaisang clue shown on J page")
	await _key(KEY_ESCAPE)
	await _wait(6)

	var pier = await _door("enter_dock_pier", "chaisang_dock_pier")
	_check(not pier._beacon_glow.visible, "No beacon glow before resolution")
	pier.player.position = Vector2(760, 470)
	await _wait(4)
	_point(pier, Vector2(760, 381))
	await _wait(30)
	_check(pier.dialogue.is_open() and GameState.world_flags.get("ferry_matched", false) and "旧粮车" in pier.dialogue._text_label.text, "Clicked east pier stone railing cleanly and matched both halves")
	if failures: return
	await _read(pier.dialogue)

	pier.player.position = Vector2(545, 535)
	await _wait(4)
	_point(pier, Vector2(545, 453))
	await _wait(30)
	_check(pier.dialogue.is_open() and pier.dialogue._choices_box.get_child_count() == 4, "Clicked pier grain cart cleanly and opened deduction puzzle")
	if failures: return
	await _choose_index(pier.dialogue, 0)
	_check(not GameState.world_flags.has("ferry_truth"), "Wrong guess 1 keeps puzzle replayable")
	await _key(KEY_E)
	await _choose_index(pier.dialogue, 1)
	_check(not GameState.world_flags.has("ferry_truth"), "Wrong guess 2 keeps puzzle replayable")
	await _key(KEY_E)
	await _choose_index(pier.dialogue, 2)
	_check(GameState.world_flags.get("ferry_truth", false) and pier.dialogue.is_open() and pier.dialogue._choices_box.get_child_count() == 3, "Truth revealed; only 2 standard routes + defer without companions")
	await _key(KEY_ESCAPE)
	_check(Ferry.route() == "" and GameState.save_to_slot(1), "Defer cleanly and save manual branch point")
	GameState.reset_new_game()
	_check(SceneRouter.load_saved_scene(1), "Cold reload undecided grain cart state")
	pier = await _wait()
	_check(GameState.world_flags.get("ferry_truth", false) and Ferry.route() == "", "Ferry truth persists after reload")

func _branch_shoal_beacon() -> void:
	var pier = get_tree().current_scene
	GameState.gold = 20
	await _key(KEY_E)
	await _choose_index(pier.dialogue, 0)
	_check(Ferry.route() == "" and GameState.gold == 20, "Insufficient gold (<40) rejected cleanly")
	GameState.gold = 100
	await _key(KEY_E)
	await _choose_index(pier.dialogue, 0)
	_check(Ferry.route() == "shoal_beacon" and GameState.gold == 60 and pier._beacon_glow.visible and not GameState.world_flags.get("chaisang_ganning_resolved", false), "Shoal beacon paid 40 silver, lights railing independently of Gan Ning quest")

	GameState.encounter_cooldown = 0
	await _visit(pier, "ferry_railing")
	await _choose_index(pier.dialogue, 0)
	_check(GameState.encounter_cooldown == 16, "Shoal beacon protects 16 world steps")
	GameState.encounter_cooldown = 28
	await _visit(pier, "ferry_railing")
	await _choose_index(pier.dialogue, 0)
	_check(GameState.encounter_cooldown == 28, "Longer existing cooldown retained")

	await _visit(pier, "ferry_cart")
	_check("弟阿远再拜" in pier.dialogue._text_label.text, "Pier cart shows revisit note")
	await _read(pier.dialogue)

	var market = await _door("exit_to_chaisang", "chaisang_main_street")
	var jp0 := int(GameState.party.lin_qingyun.jp)
	var ben0 := int(GameState.benevolence)
	var bm0 := GameState.get_item_count("jinchuang_balm")
	await _visit(market, "dock_boatman")
	_check(market.dialogue._waiting_choice and "杉木船牌" in market.dialogue._choices_box.get_child(0).text, "Unresolved boatman offers ferry closure")
	await _choose_index(market.dialogue, 0)
	_check(GameState.get_item_count("jinchuang_balm") == bm0 + 1 and int(GameState.party.lin_qingyun.jp) == jp0 + 35 and int(GameState.benevolence) == ben0 + 4 and not Ferry.can_tell_boatman(), "Boatman grants one-time reward and virtue")

	_check(SceneRouter.load_saved_scene(0), "Reload autosave checkpoint after boatman closure")
	market = await _wait()
	_check(not Ferry.can_tell_boatman() and GameState.claimed_rewards.has("chaisang_ferry_thanks"), "Closure survives autosave reload")
	await _visit(market, "dock_boatman")
	_check(not market.dialogue._waiting_choice, "No duplicate closure choice on revisit")
	await _read(market.dialogue)
	await _visit(market, "ferry_shed")
	_check("白浪矶灯长明" in market.dialogue._text_label.text, "Grain shed shows shoal beacon revisit note")
	await _read(market.dialogue)

func _branch_rope_coop() -> void:
	_check(SceneRouter.load_saved_scene(1), "Reload manual branch point for rope coop route")
	var pier = await _wait()
	await _key(KEY_E)
	await _choose_index(pier.dialogue, 1)
	_check(Ferry.route() == "rope_coop" and Ferry.balm_price() == 35 and Ferry.smoke_price() == 25 and not pier._beacon_glow.visible, "Rope coop lowers balm to 35 and smoke to 25 without beacon glow")
	# Pre-Gan-Ning quartermaster discount
	var cash := GameState.gold
	var bm0 := GameState.get_item_count("jinchuang_balm")
	var sm0 := GameState.get_item_count("smoke_bomb")
	await _visit(pier, "dock_quartermaster")
	var bm_idx := -1
	var sm_idx := -1
	for i in pier.dialogue._choices_box.get_child_count():
		var txt: String = pier.dialogue._choices_box.get_child(i).text
		if "金疮药" in txt: bm_idx = i
		if "烟雾弹" in txt: sm_idx = i
	_check(bm_idx >= 0 and "35两" in pier.dialogue._choices_box.get_child(bm_idx).text and sm_idx >= 0 and "25两" in pier.dialogue._choices_box.get_child(sm_idx).text, "Pre-Gan-Ning quartermaster shows discounted 35 and 25 silver")
	await _choose_index(pier.dialogue, bm_idx)
	_check(GameState.gold == cash - 35 and GameState.get_item_count("jinchuang_balm") == bm0 + 1, "Pre-Gan-Ning balm deducts 35 silver")
	await _visit(pier, "dock_quartermaster")
	await _choose_index(pier.dialogue, sm_idx)
	_check(GameState.gold == cash - 60 and GameState.get_item_count("smoke_bomb") == sm0 + 1, "Pre-Gan-Ning smoke bomb deducts 25 silver")
	# Post-Gan-Ning quartermaster discount
	GameState.world_flags["chaisang_ganning_resolved"] = true
	await _visit(pier, "dock_quartermaster")
	var bm2 := -1
	var sm2 := -1
	for i in pier.dialogue._choices_box.get_child_count():
		var txt: String = pier.dialogue._choices_box.get_child(i).text
		if "金疮药" in txt: bm2 = i
		if "烟雾弹" in txt: sm2 = i
	_check(bm2 >= 0 and "35两" in pier.dialogue._choices_box.get_child(bm2).text and sm2 >= 0 and "25两" in pier.dialogue._choices_box.get_child(sm2).text, "Post-Gan-Ning quartermaster shows discounted 35 and 25 silver")
	await _key(KEY_ESCAPE)
	await _visit(pier, "ferry_railing")
	_check("修缆备药在船行" in pier.dialogue._text_label.text and not pier.dialogue._waiting_choice, "Railing shows rope coop revisit text")
	await _read(pier.dialogue)

func _branch_companions() -> void:
	# Both active vs both reserve vs Gan Ning only
	_check(SceneRouter.load_saved_scene(1), "Reload branch point for companion checks")
	var pier = await _wait()
	GameState.recruit_hero("ganning")
	GameState.recruit_hero("lusu")
	await _key(KEY_E)
	_check(pier.dialogue._name_label.text == "甘宁", "Both active: Gan Ning speaks first")
	await _key(KEY_ENTER)
	_check(pier.dialogue._name_label.text == "鲁肃", "Both active: Lu Su speaks second")
	await _read(pier.dialogue)
	_check(pier.dialogue._choices_box.get_child_count() == 5, "Both active: all 4 routes + defer visible")
	await _key(KEY_ESCAPE)
	GameState.toggle_squad_member("ganning")
	GameState.toggle_squad_member("lusu")
	await _key(KEY_E)
	_check(pier.dialogue._choices_box.get_child_count() == 3, "Both reserve: stay out of negotiation")
	await _key(KEY_ESCAPE)
	GameState.toggle_squad_member("ganning")
	await _key(KEY_E)
	_check(pier.dialogue._name_label.text == "甘宁", "Active Gan Ning speaks up at grain cart")
	await _read(pier.dialogue)
	_check(pier.dialogue._choices_box.get_child_count() == 4 and "铜铃" in pier.dialogue._choices_box.get_child(2).text, "Gan Ning unlocks bell beacon option")
	await _choose_index(pier.dialogue, 2)
	_check(Ferry.route() == "ganning_bells" and pier._beacon_glow.visible and Ferry.balm_price() == 40 and Ferry.smoke_price() == 35, "Gan Ning route lights railing, sets balm 40 and smoke 35")
	GameState.encounter_cooldown = 0
	await _visit(pier, "ferry_railing")
	await _choose_index(pier.dialogue, 0)
	_check(GameState.encounter_cooldown == 24, "Gan Ning bell beacon protects 24 world steps")

	var market = await _door("exit_to_chaisang", "chaisang_main_street")
	GameState.world_flags["chaisang_ganning_resolved"] = true
	await _visit(market, "dock_boatman")
	_check(market.dialogue._waiting_choice and "杉木船牌" in market.dialogue._choices_box.get_child(0).text, "Resolved Gan Ning boatman offers ferry closure")
	await _choose_index(market.dialogue, 0)
	_check(GameState.claimed_rewards.has("chaisang_ferry_thanks"), "Gan Ning route boatman reward granted")
	await _visit(market, "dock_boatman")
	var saw_revisit := false
	for _i in 6:
		if "锦帆铃声" in market.dialogue._text_label.text:
			saw_revisit = true
		if not market.dialogue.is_open():
			break
		await _key(KEY_ENTER)
	_check(saw_revisit, "Post-Gan-Ning boatman revisit recalls Gan Ning bells")

	# Lu Su only + TradeSystem +6 on top of Lu Su +4 passive + anti-arbitrage + ls_started boatman choice order
	_check(SceneRouter.load_saved_scene(1), "Reload branch point for Lu Su check")
	pier = await _wait()
	GameState.recruit_hero("lusu")
	var base_herbs_sell := TradeSystem.get_sell_price(GameState, "chaisang", "trade_runan_herbs")
	await _key(KEY_E)
	_check(pier.dialogue._name_label.text == "鲁肃", "Active Lu Su speaks up at grain cart")
	await _read(pier.dialogue)
	_check(pier.dialogue._choices_box.get_child_count() == 4 and "义修仓" in pier.dialogue._choices_box.get_child(2).text, "Lu Su unlocks repair fund option")
	await _choose_index(pier.dialogue, 2)
	_check(Ferry.route() == "lusu_fund" and Ferry.has_trade_bonus(), "Lu Su repair fund route set")
	var boosted_herbs := TradeSystem.get_sell_price(GameState, "chaisang", "trade_runan_herbs")
	var local_fish_sell := TradeSystem.get_sell_price(GameState, "chaisang", "trade_chaisang_saltfish")
	var local_fish_buy := TradeSystem.get_buy_price("chaisang")
	_check(boosted_herbs == base_herbs_sell + 6 and local_fish_sell < local_fish_buy, "Imported herbs +6 silver on top of Lu Su passive; local saltfish keeps anti-arbitrage guard")

	await _key(KEY_J)
	await _press(pier.hud.menu_modal, "跨城行商志")
	_check(_has_text(pier.hud.menu_modal, "柴桑义修仓生效"), "Trade journal tab shows Lu Su repair fund bonus")
	await _key(KEY_ESCAPE)
	await _wait(6)

	market = await _door("exit_to_chaisang", "chaisang_main_street")
	GameState.world_flags["chaisang_lusu_started"] = true
	await _visit(market, "dock_boatman")
	_check(market.dialogue._choices_box.get_child_count() == 3 and "联营义约" in market.dialogue._choices_box.get_child(0).text and "杉木船牌" in market.dialogue._choices_box.get_child(1).text, "Lu Su started boatman keeps pact choice at index 0 and adds closure at index 1")
	await _choose_index(market.dialogue, 1)
	_check(GameState.claimed_rewards.has("chaisang_ferry_thanks"), "Lu Su route boatman closure granted")

func _alt_order() -> void:
	GameState.reset_new_game("陆遥")
	SceneRouter.go_to("chaisang_dock_pier", Vector2(545, 530))
	var pier = await _wait()
	await _key(KEY_E)
	await _read(pier.dialogue)
	_check(GameState.world_flags.get("ferry_cart_early", false) and not GameState.world_flags.get("ferry_matched", false) and "双浪暗扣" in Ferry.journal() and "阿远" not in Ferry.journal(), "Cart first hints locked latch without spoiler")

	pier.player.position = Vector2(760, 465)
	await _wait(4)
	await _key(KEY_E)
	await _read(pier.dialogue)
	_check(GameState.world_flags.get("ferry_railing_seen", false) and not GameState.world_flags.get("ferry_matched", false), "Railing first hints shed without matching early")

	SceneRouter.go_to("chaisang_main_street", Vector2(785, 690))
	var market = await _wait()
	await _key(KEY_E)
	await _choose_index(market.dialogue, 0)
	_check(GameState.world_flags.get("ferry_shed_seen", false) and GameState.world_flags.get("ferry_matched", false), "Shed second half immediately matches both halves")

	SceneRouter.go_to("chaisang_dock_pier", Vector2(545, 530))
	pier = await _wait()
	await _key(KEY_E)
	_check(pier.dialogue.is_open() and pier.dialogue._choices_box.get_child_count() == 4, "Returning to pier cart opens deduction puzzle cleanly")
