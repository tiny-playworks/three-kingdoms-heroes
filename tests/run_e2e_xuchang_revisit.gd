extends "res://tests/run_e2e_r65_xuchang.gd"

# Same gate placement fixture as R65. Everything after the gate uses viewport
# input, including recruitment, party rotation, manual saving and re-entry.
const Rations := preload("res://scripts/world/xuchang_rations.gd")

func _ready() -> void:
	tree = get_tree()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := OS.get_environment("APPDATA").simplify_path()
	phase = args[-1] if not args.is_empty() else ""
	if phase not in ["--browse", "--guo", "--cold", "--xun"] or "--xc-verify" not in args or not root.begins_with(ProjectSettings.globalize_path("res://.godot/")) or not root.ends_with("/xc-verify") or DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() != "Dummy":
		tree.quit(2)
		return
	for key in ["HOME", "LOCALAPPDATA", "USERPROFILE", "TMPDIR", "TEMP", "TMP"]:
		if OS.get_environment(key).simplify_path() != root:
			tree.quit(2)
			return
	GameState.save_dir_override = root + ("/guo" if phase == "--cold" else "/" + phase.trim_prefix("--"))
	Preferences.path = GameState.save_dir_override + ".cfg"
	if (phase == "--cold") != FileAccess.file_exists(GameState.resolve_slot_path(1)):
		tree.quit(2)
		return
	get_window().unfocusable = true
	_run.call_deferred()

func _run() -> void:
	reparent(tree.root)
	get_window().size = Vector2i(2560, 1440) if phase in ["--browse", "--cold"] else Vector2i(1920, 1080)
	await _frames(24)
	capture_size = get_window().size
	print("DISPLAY ", capture_size, " screen=", DisplayServer.screen_get_size(), " dpi=", DisplayServer.screen_get_dpi(), " scale=", DisplayServer.screen_get_scale())
	if phase == "--cold":
		await _press("读取档位")
		await _press("读取此档")
		await _scene(XC_STREET)
		await _check(_both() and not Rations.loaded("relief") and Rations.loaded("seed"), "cold storage layout and four receipts")
		var before := _funds()
		await _click_talk_or_use("xuchang_refugee")
		await _check("荀先生也来了" not in str(tree.current_scene.dialogue._lines), "reserve Xun Yu absent on cold revisit")
		await _close_lines()
		await _snap("cold")
		await _register("xc_leave")
		await _check(before == _funds() and _both(), "cold register check pays nothing")
	else:
		await _enter_xuchang_from_title()
		match phase:
			"--browse": await _browse()
			"--guo": await _both_cases()
			"--xun":
				await _xun()
				await _check(not Rations.available("relief") and tree.current_scene._npc_clerk.visible, "seed alone keeps Wang and relief on hold")
				await _distribute("seed")
				await _return_city()
				await _check(tree.current_scene._tea_goods.size() == 1 and Rations.delivered("seed") and not Rations.issued("relief"), "seed-only revisit")
				await _click_talk_or_use("xuchang_refugee")
				await _check("七成田" in str(tree.current_scene.dialogue._lines) and "xc_help_silver" in str(tree.current_scene.dialogue._lines), "seed-only compromise keeps relief aid available")
				await _snap("seed_only")
				await _choose("xc_leave")
				await _lamp()
	_account(phase)
	print("XUCHANG PASS ", phase, " checks=", checks_passed)
	await AudioManager.quit_game()

func _funds() -> Array:
	return [GameState.gold, GameState.inventory, GameState.party, GameState.claimed_rewards, GameState.wisdom, GameState.benevolence, GameState.courage].duplicate(true)

func _both() -> bool:
	return tree.current_scene._tea_goods.size() == 2 and not tree.current_scene._npc_clerk.visible and not tree.current_scene._npc_cui.visible and Ledger.for_quest(Rations.QUEST).size() == 4 and Rations.delivered("seed") and Rations.delivered("relief")

func _return_city() -> void:
	await _click_portal("exit_south_gate", "overworld_map")
	await _check(GameState.scene_return_stack.is_empty(), "no stale return")
	await _overworld_gate(XC_STREET)
	await _scene(XC_STREET)

func _register(action: String) -> void:
	await _click_talk_or_use("xuchang_clerk_cheng", "grab_hand")
	await _choose("check_register")
	var s = tree.current_scene
	await _check(s._npc_cheng.visual.is_stationary_event_playing(), "ledger gesture at clerk")
	await _check(s.dialogue._text_label.get_content_height() <= s.dialogue._text_label.size.y, "register fits")
	await _snap("ledger_" + action + ("_side" if s.player.position.x > s._npc_cheng.position.x else ""))
	await _choose(action)

func _distribute(book: String) -> void:
	var before := _funds()
	await _register("issue_" + book)
	await _check(Rations.issued(book) and not Rations.delivered(book) and not Ledger.npc_knows(Rations.AUNT, Rations.event(book, "issued")), "clerk alone sees signature")
	await _click_talk_or_use("xuchang_refugee", "grab_hand")
	await _choose("deliver_" + book)
	await _close_lines()
	await _check(Rations.delivered(book) and not Ledger.npc_knows("bookseller_zhou", Rations.event(book, "delivered")), "tea receipt and private witnesses")
	await _snap(book + "_received")
	var loaded := Rations.loaded(book)
	for i in 3:
		await _click_talk_or_use("tea_" + book, "inspect")
		await _choose("load_" + book)
		loaded = not loaded
		var bay: Dictionary = tree.current_scene._tea_goods[book]
		await _check(bay.cart.visible == loaded and bay.sacks.visible != loaded, "load changed on site")
	await _snap(book + "_restacked")
	await _check(before == _funds(), "no reward or expense")

func _xun() -> void:
	await _click_talk_or_use("cui_steward")
	await _close_lines()
	await _click_talk_or_use("xunyu")
	await _choose("xy_accept_audit")
	await _click_talk_or_use("cui_steward")
	await _choose("cui_negotiate_compromise")
	await _click_talk_or_use("xunyu")
	await _choose("xy_resolve_compromise_test")
	await _choose("xy_comp_pass")
	await _close_lines()
	await _check(GameState.is_in_battle_squad("xunyu") and "七成" in Rations.note("seed"), "Xun Yu joined by signed compromise")

func _both_cases() -> void:
	await _click_talk_or_use("xuchang_refugee")
	await _choose("xc_help_silver")
	await _click_talk_or_use("guojia")
	await _choose("xc_solve_benevolence")
	await _close_lines()
	await _check(not tree.current_scene._npc_clerk.visible and not Rations.available("seed"), "Guo alone removes Wang, no seeds")
	await _distribute("relief")
	await _return_city()
	await _check(Rations.delivered("relief") and tree.current_scene._tea_goods.size() == 1, "relief-only return")
	await _xun()
	await _distribute("seed")
	await _return_city()
	await _check(_both(), "second city return has both lots")
	await _click_talk_or_use("xuchang_refugee")
	await _check("荀先生也来了" in str(tree.current_scene.dialogue._lines), "Xun present")
	await _close_lines()
	await _snap("both")
	await _right()
	await _press("队伍")
	await _press("待命")
	await _press("待命")
	await _check(not GameState.is_in_battle_squad("xunyu") and GameState.has_hero("xunyu"), "reserve via menu")
	await _right()
	await _frames(8)
	await _save_manual_slot_1()

func _browse() -> void:
	var before := _funds()
	await _click_talk_or_use("xuchang_gate_guard")
	await _choose("walk_bookshop")
	await _frames(12)
	await _right()
	await _check(tree.current_scene.click_target.x < 0 and not tree.current_scene.hud.is_modal_open(), "right stop guide")
	await _click_talk_or_use("xuchang_gate_guard")
	await _choose("walk_clerk")
	for i in 1500:
		if tree.current_scene.click_target.x < 0:
			break
		await _frames(1)
	var s = tree.current_scene
	await _check(s.player.position.distance_to(s._npc_cheng.position) < 90 and not s.dialogue.is_open(), "guide walks to desk, no forced interaction")
	await _register("xc_leave")
	# Approach the old rail overlap by hand. Close-range clicks must not
	# teleport the player to the preferred distant approach.
	var side: Vector2 = s._npc_cheng.position + Vector2(52, 38)
	await _click(_world_to_screen(side))
	for i in 160:
		if s.click_target.x < 0:
			break
		await _frames(1)
	await _frames(30)
	await _check(s.player.position.distance_to(side) < 5, "walk to the former railing overlap")
	await _register("xc_leave")
	await _check(s.player.position.distance_to(side) < 5, "side conversation without auto-reposition")
	await _check(Ledger.for_quest(Rations.QUEST).is_empty() and before == _funds(), "neutral checks leave no history")
	await _courier_body("from_desk")
	await _choose("quote_nanyang")
	await _check("没带商货" in str(s.dialogue._lines), "quote without cargo")
	await _snap("empty_quote")
	await _close_lines()
	await _click_portal("enter_bookshop", XC_BOOKSHOP)
	await _edge("bookseller_zhou", Rect2i(721, 389, 42, 56))
	var plate: Rect2 = tree.current_scene.markers_overlay._canvas._name_rects.bookseller_zhou
	await _check(plate.size.y >= 24 and tree.current_scene.cursor_at(plate.get_center()) == "grab_hand", "Zhou nameplate")
	await _click(plate.get_center())
	for i in 320:
		if tree.current_scene.dialogue.is_open():
			break
		await _frames(1)
	await _check(tree.current_scene.dialogue.is_open(), "Zhou by name")
	await _snap("bookseller")
	await _choose("open_trade_xuchang")
	await _choose("trade_buy_xuchang")
	await _close_lines()
	await _click_portal("exit_bookshop", XC_STREET)
	before = _funds()
	await _courier_body("from_shop")
	await _choose("quote_nanyang")
	await _check("整担" in str(tree.current_scene.dialogue._lines) and before == _funds(), "quote carried cargo without sale")
	await _snap("cargo_quote")
	await _close_lines()
	await _click_portal("enter_armory", XC_ARMORY)
	await _snap("forge_entry")
	await _edge("xuchang_smith_xing", Rect2i(613, 392, 58, 53))
	await _click_talk_or_use("xuchang_order_ledger", "inspect")
	await _close_lines()
	await _click_talk_or_use("xuchang_smith_xing", "grab_hand")
	await _snap("forge_talk")
	await _choose("xfq_leave")
	await _click_portal("exit_armory", XC_STREET)
	await _return_city()
	await _courier_body("reentry")
	await _choose("xc_leave")
	await _check(before == _funds() and not ForgeQ.is_finished() and Ledger.all_entries().is_empty() and tree.current_scene._tea_goods.is_empty(), "no invisible progress, penalties or deliveries")

func _lamp() -> void:
	await _click_talk_or_use("lamp_lantern")
	await _choose("lamp_look")
	await _close_lines()
	await _click_portal("enter_granary_yard", XC_GRANARY)
	await _click_talk_or_use("lamp_sacks")
	await _close_lines()
	await _click_portal("exit_granary", XC_STREET)
	await _click_portal("enter_bookshop", XC_BOOKSHOP)
	await _click_talk_or_use("lamp_inkstone")
	await _choose("lamp_guess_study")
	await _choose("lamp_xunyu_school")
	await _close_lines()
	await _click_portal("exit_bookshop", XC_STREET)
	await _click_talk_or_use("xuchang_refugee")
	await _choose("lamp_tell_auntie")
	await _close_lines()
	await _check(GameState.claimed_rewards.has("xuchang_lamp_thanks"), "old lamp closure after seed handover")
	var before := _funds()
	await _click_talk_or_use("xuchang_refugee")
	await _check("义塾" in str(tree.current_scene.dialogue._lines) and "lamp_tell_auntie" not in str(tree.current_scene.dialogue._lines), "lamp revisit without second claim")
	await _choose("xc_leave")
	await _check(before == _funds(), "old lamp pays once")

func _courier_body(label: String) -> void:
	await _bring_onscreen("xuchang_courier")
	var s = tree.current_scene
	var actor: CharacterActor = s._npc_guard
	var sprite := actor.visual._sprite
	await _check(sprite.texture != null and sprite.texture.resource_path.ends_with("courier_ashun/idle_SE.webp") and not sprite.flip_h and sprite.offset == Vector2(-42, -213), "authored courier and foot")
	var chest := actor.position - Vector2(0, 51)
	var screen := _world_to_screen(chest)
	await _check(actor.visual.hit_body(chest) and s.markers_overlay.name_at(screen).is_empty() and s.cursor_at(screen) == "grab_hand", "opaque courier body, outside nameplate")
	await _snap("courier_" + label)
	await _click(screen)
	for i in 420:
		if s.dialogue.is_open():
			break
		await _frames(1)
	await _check(s.dialogue.is_open() and s.dialogue._name_label.text == "许昌驿使", "body opens courier service")

func _edge(id: String, bounds: Rect2i) -> void:
	var s = tree.current_scene
	var actor: CharacterActor = s._npc_keeper if id == "bookseller_zhou" else s._npc_xing
	var hits := 0
	var point := Vector2.ZERO
	for x in range(bounds.position.x, bounds.end.x):
		for y in range(bounds.position.y, bounds.end.y):
			var pt := Vector2(x, y)
			if actor.visual.hit_body(pt) and s.occlusion.hides_actor(pt, actor.position.y):
				hits += 1
				if s._pointer_entity(pt).get("id", "") == id:
					await _fail("foreground picked " + id)
				point = pt
	if id == "bookseller_zhou":
		for at in [Vector2(724,410), Vector2(723,417)]:
			await _check(s._pointer_entity(at).get("id", "") != id, "documented edge " + str(at))
	if id == "xuchang_smith_xing":
		await _check(hits < 80, "stump clears apron and boots, overlap %d" % hits)
		point = Vector2(623, 423)
	else:
		await _check(hits > 0, "covered body points %s: %d" % [id, hits])
	var scr := _world_to_screen(point)
	await _hover(scr)
	await _check(s.cursor_at(scr) != "grab_hand", "edge cursor")
	await _click(scr)
	for i in 320:
		if s.dialogue.is_open() or s.click_target.x < 0:
			break
		await _frames(1)
	if id == "xuchang_smith_xing":
		await _check(s.dialogue.is_open() and "工序台" in s.dialogue._title_label.text, "anvil opens workbench")
	await _check(s.pending_interact_id != id and (not s.dialogue.is_open() or actor.display_name not in str(s.dialogue._lines)), "no hidden resident at " + str(point))
	if s.click_target.x >= 0:
		await _right()
	if s.dialogue.is_open():
		await _close_lines()
		if s.dialogue.is_open():
			await _right()
