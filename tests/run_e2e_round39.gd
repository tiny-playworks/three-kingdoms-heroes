extends "res://tests/run_e2e_round33.gd"

const Scroll := preload("res://scripts/world/nanyang_scroll.gd")

func _run() -> void:
	get_tree().current_scene = null
	AudioManager._streams.clear()
	GameState.save_dir_override = "res://.godot/r39_%d/" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(GameState.save_dir_override))
	GameState.active_save_path = GameState.resolve_slot_path(1)
	print("R39 output ", ProjectSettings.globalize_path(GameState.save_dir_override))
	GameState.reset_new_game("陆遥")
	SceneRouter.go_to("overworld_map", WorldRegistry.gate_return("nanyang_main_street"))
	await _wait()
	await _stage1_discover()
	if not failures:
		await _stage2_xuchang_verify()
	if not failures:
		await _stage3_endings_and_echoes()
	print("R39 COMPLETE failures=", failures)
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

func _stage1_discover() -> void:
	await _gate("nanyang_main_street")
	var post = await _door("enter_west_post", "nanyang_west_post")
	_check(Scroll.journal().is_empty(), "No undiscovered Nanyang scroll hint")
	var locked_ev := SkillTree.evaluate_node(GameState.party.lin_qingyun, "san_she_counter", GameState.world_flags, GameState.inventory)
	_check(String(locked_ev.get("status", "")) == "locked" and String(locked_ev.get("missing_qualification", "")) == "wanxi_zuozhuan", "san_she_counter locked before discovery")

	post.player.position = Vector2(1255, 620)
	await _wait(4)
	_point(post, Vector2(1255, 531))
	await _wait(30)
	_check(post.dialogue.is_open() and "左氏" in post.dialogue._text_label.text and post.dialogue._choices_box.get_child_count() == 2, "Clicked post scroll table cleanly without hitting innkeeper")
	if failures: return
	await _choose_index(post.dialogue, 0)
	_check(Scroll.is_found() and "许昌文渊书肆" in Scroll.journal() and "三舍蓄锋斩" not in Scroll.journal() and "常山" not in Scroll.journal(), "Stage 1 recorded with Xuchang lead and zero ending spoilers")
	await _key(KEY_J)
	await _press(post.hud.menu_modal, "线索与秘技")
	_check(_has_text(post.hud.menu_modal, Scroll.journal()), "Discovered Nanyang clue shown on J page")
	await _key(KEY_ESCAPE)
	await _wait(6)

	# Confirm revisiting desk before Xuchang returns waiting line
	await _visit(post, "post_scroll_desk")
	_check("等从许昌文渊书肆" in post.dialogue._text_label.text, "Waiting line shown before visiting Xuchang")
	await _read(post.dialogue)

func _stage2_xuchang_verify() -> void:
	SceneRouter.go_to("xuchang_bookshop_interior", Vector2(600, 490))
	var shop = await _wait()
	await _visit(shop, "bookseller_zhou)
	var cnt: int = shop.dialogue._choices_box.get_child_count()
	var ask_idx := cnt - 2
	_check(cnt >= 3 and "宛西托付" in shop.dialogue._choices_box.get_child(ask_idx).text, "Zhou Wen appends cross-city scroll choice right before leave")
	_check("多谢掌柜" in shop.dialogue._choices_box.get_child(cnt - 1).text, "Existing bookshop choice order ending intact")
	await _key(KEY_ESCAPE)
	_check(GameState.save_to_slot(1), "Save manual slot 1 in Xuchang before verification")

	# 1. Solo path: triggers《左氏》quiz with 2 replayable wrong choices + 1 right choice
	var wis0 := int(GameState.wisdom)
	await _visit(shop, "bookseller_zhou)
	await _choose_index(shop.dialogue, ask_idx)
	_check(shop.dialogue._choices_box.get_child_count() == 4 and "退避三舍" in shop.dialogue._text_label.text, "Solo visitor faces Zuo Zhuan trust quiz")
	await _choose_index(shop.dialogue, 0)
	_check(not Scroll.is_reunited(), "Quiz wrong answer 1 keeps verification replayable")
	await _visit(shop, "bookseller_zhou)
	await _choose_index(shop.dialogue, ask_idx)
	await _choose_index(shop.dialogue, 1)
	_check(not Scroll.is_reunited(), "Quiz wrong answer 2 keeps verification replayable")
	await _visit(shop, "bookseller_zhou)
	await _choose_index(shop.dialogue, ask_idx)
	await _choose_index(shop.dialogue, 2)
	_check(Scroll.is_reunited() and int(GameState.wisdom) == wis0 + 3 and not Scroll.can_ask_zhouwen(), "Quiz right answer reunites scroll and adds wisdom +3")

	# 2. Companion path: reserve stays out (still quiz); both active skip quiz and speak in order!
	_check(SceneRouter.load_saved_scene(1), "Reload slot 1 for companion verification check")
	shop = await _wait()
	GameState.recruit_hero("guanyu")
	GameState.recruit_hero("zhaoyun")
	GameState.toggle_squad_member("guanyu")
	GameState.toggle_squad_member("zhaoyun")
	await _visit(shop, "bookseller_zhou)
	await _choose_index(shop.dialogue, ask_idx)
	_check(shop.dialogue._waiting_choice and "退避三舍" in shop.dialogue._text_label.text, "Benched Guan Yu and Zhao Yun stay out of Zhou Wen check")
	await _key(KEY_ESCAPE)

	GameState.toggle_squad_member("guanyu")
	GameState.toggle_squad_member("zhaoyun")
	await _visit(shop, "bookseller_zhou)
	for _i in ask_idx:
		await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	_check(shop.dialogue._name_label.text == "关羽", "Both active at Zhou Wen: Guan Yu speaks first")
	await _key(KEY_ENTER)
	_check(shop.dialogue._name_label.text == "赵云", "Both active at Zhou Wen: Zhao Yun speaks second")
	await _read(shop.dialogue)
	_check(Scroll.is_reunited(), "Both active companions vouch cleanly and reunite scroll")

	# Also test single active companion (Zhao Yun only) skips quiz cleanly
	_check(SceneRouter.load_saved_scene(1), "Reload slot 1 for solo Zhao Yun verification")
	shop = await _wait()
	GameState.recruit_hero("zhaoyun")
	await _visit(shop, "bookseller_zhou)
	for _i in ask_idx:
		await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	_check(shop.dialogue._name_label.text == "赵云", "Single active Zhao Yun vouches at Zhou Wen")
	await _read(shop.dialogue)
	_check(Scroll.is_reunited(), "Zhao Yun alone reunites scroll")

func _stage3_endings_and_echoes() -> void:
	SceneRouter.go_to("nanyang_west_post", Vector2(1255, 620))
	var post = await _wait()
	GameState.recruit_hero("guanyu")
	_check(GameState.save_to_slot(2), "Save manual slot 2 reunited at Wan West Post with Guan Yu + Zhao Yun")

	# Ending 1: Solo Keeper + heirloom accessory + delayed companion enlightenment + secret skill learning!
	GameState.toggle_squad_member("guanyu")
	GameState.toggle_squad_member("zhaoyun")
	var eff0 := GameState.get_effective_stats("lin_qingyun")
	var jp0 := int(GameState.party.lin_qingyun.jp)
	await _visit(post, "post_scroll_desk")
	_check(post.dialogue._choices_box.get_child_count() == 2, "Neither companion active: only keeper ending + defer")
	await _choose_index(post.dialogue, 0)
	_check(Scroll.ending() == "keeper" and GameState.get_item_count("wanxi_courier_knot") == 1 and int(GameState.party.lin_qingyun.jp) == jp0 + 40 and not Scroll.has_secret_art(), "Keeper ending grants unique knot + 40 JP while keeping secret art lead pending")
	_check(GameState.equip_accessory("lin_qingyun", "wanxi_courier_knot"), "Equip wanxi_courier_knot")
	var eff_knot := GameState.get_effective_stats("lin_qingyun")
	_check(eff_knot.max_hp == eff0.max_hp + 24 and eff_knot.max_mp == eff0.max_mp + 16 and eff_knot.spd == eff0.spd + 6, "wanxi_courier_knot stat bonuses verified")

	_check(SceneRouter.load_saved_scene(0), "Reload autosave checkpoint after keeper ending")
	post = await _wait()
	_check(Scroll.ending() == "keeper" and GameState.claimed_rewards.has("nanyang_zuozhuan_done") and GameState.get_item_count("wanxi_courier_knot") == 1, "Autosave preserves keeper ending, reward lock and heirloom knot in bag")
	await _visit(post, "post_scroll_desk")
	_check("尚差一层火候" in post.dialogue._text_label.text or "携关羽或赵云" in post.dialogue._text_label.text, "Solo revisit hints at bringing Guan Yu or Zhao Yun")
	await _read(post.dialogue)

	# Bring Guan Yu active later -> non-missable enlightenment unlocks san_she_counter!
	GameState.toggle_squad_member("guanyu")
	await _visit(post, "post_scroll_desk")
	_check(post.dialogue._name_label.text == "关羽", "Revisit with active Guan Yu triggers enlightenment")
	await _read(post.dialogue)
	_check(Scroll.has_secret_art(), "Revisit enlightenment unlocks qual_wanxi_zuozhuan")
	var ev_short := SkillTree.evaluate_node(GameState.party.lin_qingyun, "san_she_counter", GameState.world_flags, GameState.inventory)
	_check(String(ev_short.get("missing_qualification", "")) == "" and "JP 不足" in String(ev_short.get("reason", "")), "Unlocked san_she_counter only awaits 105 JP (currently 100)")
	GameState.party.lin_qingyun.jp = int(GameState.party.lin_qingyun.jp) + 10
	var lres := GameState.learn_skill_with_jp("lin_qingyun", "san_she_counter")
	_check(bool(lres.get("ok", false)) and int(lres.get("remaining_jp", -1)) == 5, "Learn san_she_counter with 105 JP")
	_check(GameState.toggle_equip_skill("lin_qingyun", "san_she_counter") == "ok" and GameState.party.lin_qingyun.equipped_active.has("san_she_counter"), "Equip san_she_counter into active slot 3")

	# Ending 2: Guan Yu ending + heirloom seal + immediate secret art + cross-city echoes!
	_check(SceneRouter.load_saved_scene(2), "Reload slot 2 for Guan Yu ending")
	post = await _wait()
	GameState.toggle_squad_member("zhaoyun")
	var eff_g0 := GameState.get_effective_stats("lin_qingyun")
	await _visit(post, "post_scroll_desk")
	_check(post.dialogue._name_label.text == "关羽", "Active Guan Yu speaks on return")
	await _read(post.dialogue)
	_check(post.dialogue._choices_box.get_child_count() == 3 and "春秋义节印" in post.dialogue._choices_box.get_child(0).text, "Guan Yu ending offered alongside keeper + defer")
	await _choose_index(post.dialogue, 0)
	_check(Scroll.ending() == "guanyu" and GameState.get_item_count("chunqiu_yijie_seal") == 1 and Scroll.has_secret_art(), "Guan Yu ending grants chunqiu_yijie_seal and unlocks secret art")
	_check(GameState.equip_accessory("lin_qingyun", "chunqiu_yijie_seal"), "Equip chunqiu_yijie_seal")
	var eff_g1 := GameState.get_effective_stats("lin_qingyun")
	_check(eff_g1.atk == eff_g0.atk + 7 and eff_g1.def == eff_g0.def + 6 and eff_g1.max_hp == eff_g0.max_hp + 20, "chunqiu_yijie_seal stat bonuses verified")

	await _visit(post, "west_post_keeper")
	_check("河东乡亲" in post.dialogue._text_label.text, "Innkeeper echoes Guan Yu ending")
	await _key(KEY_ESCAPE)
	var ny = await _door("exit_to_nanyang", "nanyang_main_street")
	GameState.world_flags["nanyang_guanyu_resolved"] = true
	await _visit(ny, "xieliang_elder")
	var saw_elder_echo := false
	for _i in 6:
		if "开锁救义" in ny.dialogue._text_label.text:
			saw_elder_echo = true
		if not ny.dialogue.is_open():
			break
		await _key(KEY_ENTER)
	_check(saw_elder_echo, "Xieliang elder echoes Guan Yu honoring Elder Han")
	await _visit(ny, "nanyang_tea_host")
	_check("韩老丈" in ny.dialogue._text_label.text, "Nanyang tea host echoes Guan Yu ending")
	await _key(KEY_ESCAPE)
	SceneRouter.go_to("xuchang_bookshop_interior", Vector2(600, 490))
	var shop = await _wait()
	await _visit(shop, "bookseller_zhou)
	_check("韩老丈" in shop.dialogue._text_label.text and "关云长" in shop.dialogue._text_label.text, "Zhou Wen in Xuchang echoes Guan Yu ending")
	await _key(KEY_ESCAPE)

	# Ending 3: Zhao Yun ending + heirloom talisman + Bowang refugee echo!
	_check(SceneRouter.load_saved_scene(2), "Reload slot 2 for Zhao Yun ending")
	post = await _wait()
	GameState.toggle_squad_member("guanyu")
	var eff_z0 := GameState.get_effective_stats("lin_qingyun")
	await _visit(post, "post_scroll_desk")
	_check(post.dialogue._name_label.text == "赵云", "Active Zhao Yun speaks on return")
	await _read(post.dialogue)
	_check(post.dialogue._choices_box.get_child_count() == 3 and "常山信马符" in post.dialogue._choices_box.get_child(0).text, "Zhao Yun ending offered alongside keeper + defer")
	await _choose_index(post.dialogue, 0)
	_check(Scroll.ending() == "zhaoyun" and GameState.get_item_count("changshan_xinma_fu") == 1 and Scroll.has_secret_art(), "Zhao Yun ending grants changshan_xinma_fu and unlocks secret art")
	_check(GameState.equip_accessory("lin_qingyun", "changshan_xinma_fu"), "Equip changshan_xinma_fu")
	var eff_z1 := GameState.get_effective_stats("lin_qingyun")
	_check(eff_z1.spd == eff_z0.spd + 10 and eff_z1.move == eff_z0.move + 1 and eff_z1.def == eff_z0.def + 4, "changshan_xinma_fu stat bonuses verified")
	GameState.world_flags["nanyang_zhaoyun_resolved"] = true
	await _visit(post, "bowang_refugee")
	var saw_ref_echo := false
	for _i in 6:
		if "驿路避险图" in post.dialogue._text_label.text:
			saw_ref_echo = true
		if not post.dialogue.is_open():
			break
		await _key(KEY_ENTER)
	_check(saw_ref_echo, "Bowang refugee echoes Zhao Yun hanging the route map")

	# Both active simultaneously at resolution -> 4 choices + defer cleanly
	_check(SceneRouter.load_saved_scene(2), "Reload slot 2 for both-active check")
	post = await _wait()
	await _visit(post, "post_scroll_desk")
	_check(post.dialogue._name_label.text == "关羽", "Both active at resolution: Guan Yu speaks first")
	await _key(KEY_ENTER)
	_check(post.dialogue._name_label.text == "赵云", "Both active at resolution: Zhao Yun speaks second")
	await _read(post.dialogue)
	_check(post.dialogue._choices_box.get_child_count() == 4, "Both active at resolution: all 3 endings + defer visible")
	await _key(KEY_ESCAPE)
	_check(Scroll.ending() == "", "Esc defers cleanly when both companions present")
