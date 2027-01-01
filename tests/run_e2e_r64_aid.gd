extends "res://tests/run_e2e_r60_growth.gd"

# R64 real-graphics verification driver. Uses the R60 title, shop, forge, movement
# and attack driver with zero fake state injection, flag hacks or forced damage.
# Phases:
#   --aid         : Title custom name "许褚" -> Huaiyin prep -> bench/talk/recall ->
#                   Xu learns Huichun -> same-name bag popup -> disabled retreat & rest hover ->
#                   full-HP heal refusal -> real wounded heal -> victory -> return -> save slot 1
#   --cold        : Cold reload slot 1 -> verify same-name & JP/loadout persistence & revisit anti-repeat
#   --xuchang-art : Title -> Xuchang street (Cui Steward) & bookshop (Zhou Wen) ->
#                   verify independent SE/SW static sprites, portraits & codex isolation
var healed_once := false
var healed_near_full := false
var tested_cancel := false
var tested_rest := false
var tested_disabled_hover := false
var turns := 0
var capped_checked := false

func _ready() -> void:
	tree = get_tree()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := OS.get_environment("APPDATA").simplify_path()
	phase = args[-1] if not args.is_empty() else ""
	var home := ProjectSettings.globalize_path("res://.godot/r64/").simplify_path().trim_suffix("/") + "/"
	if not root.begins_with(home) or not root.ends_with("/r64-verify") or "--r64-verify" not in args or phase not in ["--aid", "--cold", "--xuchang-art"]:
		tree.quit(2)
		return
	for key in ["HOME", "LOCALAPPDATA", "USERPROFILE", "TEMP", "TMP"]:
		if OS.get_environment(key).simplify_path() != root:
			tree.quit(2)
			return
	if DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() != "Dummy":
		tree.quit(2)
		return
	var group := "xuchang_art" if phase == "--xuchang-art" else "aid"
	GameState.save_dir_override = root + "/" + group
	Preferences.path = root + "/" + group + ".cfg"
	if phase in ["--aid", "--cold"] and (phase == "--aid") == FileAccess.file_exists(GameState.resolve_slot_path(1)):
		printerr("R64 REFUSED: choose fresh isolation for aid; same root for cold")
		tree.quit(2)
		return
	get_window().unfocusable = true
	capture_size = get_window().size
	technique = "river_cut"
	_run.call_deferred()

func _start_from_title() -> void:
	await _press("启程入世")
	if phase == "--aid":
		var title = tree.current_scene
		if "_name_input" in title and is_instance_valid(title._name_input):
			title._name_input.text = "许褚"
			await _frames(2)
	await _press("确认入世")
	await _scene("opening_sequence")
	await _press("跳过开场")
	await _scene("cloud_valley_observatory")
	await _choose("cv_q_wisdom")
	await _close_lines()
	await _check(GameState.gold == 180 and GameState.claimed_rewards.has("cv_starter_kit"), "Title -> Cloud Valley starter kit granted")
	if phase == "--aid":
		await _check(GameState.player_name == "许褚", "same-name protagonist configured on title screen")

func _run() -> void:
	reparent(tree.root)
	await _frames(24)
	if phase == "--cold":
		await _press("读取档位")
		await _press("读取此档")
		await _scene(TAVERN)
		await _check(GameState.player_name == "许褚", "same-name protagonist persisted after cold start")
		await _check(GameState.claimed_rewards.has("gudu_battle_victory"), "battle receipt persisted")
		await _check(GameState.party.xu_chu.jp == 105 and "huichun_heal" in GameState.party.xu_chu.equipped_active, "Xu personal loadout after cold start")
		await _check(GameState.party.lin_qingyun.jp == 100 and "huichun_heal" not in GameState.party.lin_qingyun.learned_skills, "leader independent")
		await _click_portal("exit_to_town", TOWN)
		var purse := GameState.gold
		await _click_talk_or_use("elder_zhou", "grab_hand")
		await _close_lines()
		await _check(GameState.gold == purse and GameState.get_item_count("huben_bracer") == 1 and GameState.get_item_count("qingshen_talisman") == 1, "revisit no second reward")
	elif phase == "--xuchang-art":
		await _verify_xuchang_art()
	else:
		await _prepare()
		await _aid_battle()
		await _return_home()
	_account(phase)
	print("R64 PASS ", phase, " checks=", checks_passed)
	await AudioManager.quit_game()

func _click_portal(id: String, expected_scene: String) -> void:
	if id == "go_gudu_battle":
		await _party_probe()
	await super._click_portal(id, expected_scene)

func _party_probe() -> void:
	await _check(GameState.party.xu_chu.jp == 90 and GameState.party.lin_qingyun.jp == 5, "pre-study balances")
	await _right()
	await _press("队伍")
	await _press("待命")
	await _check(not GameState.is_in_battle_squad("xu_chu") and PartyBanter.pick_next_banter(GameState, TOWN).is_empty(), "benched Xu cannot offer to lead the march")
	var menu_party = tree.current_scene.hud.menu_modal
	var banter_disabled := false
	for b in menu_party.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and "同行闲谈" in b.text:
			banter_disabled = b.disabled and ("[%s]" % Preferences.key_name("talk")) in b.text
	await _check(banter_disabled, "party banter button disabled when sole companion is benched and shows dynamic key")
	await _snap("bench")
	await _right()
	await _key(Preferences.keys.talk)
	await _check(not tree.current_scene.dialogue.is_open() and not PartyBanter.get_seen_banters(GameState).has("road_xuchu_spirit"), "talk key cannot mark absent speaker seen")
	await _right()
	await _press("队伍")
	await _press("出战")
	await _press("同行闲谈")
	await _check(tree.current_scene.dialogue.is_open() and PartyBanter.get_seen_banters(GameState).has("road_xuchu_spirit"), "recalled Xu speaks via mouse")
	await _close_lines()
	await _right()
	await _press("技能")
	await _press("许褚·出")
	await _press("阵法")
	await _press("研习 · 80 JP")
	await _press("装配")
	await _check(GameState.party.xu_chu.jp == 10 and GameState.party.xu_chu.equipped_active[2] == "huichun_heal" and GameState.party.lin_qingyun.jp == 5, "only Xu spends 80 JP")
	await _snap("study-xu")
	await _press("物品")
	await _press("丹药消耗")
	var menu = tree.current_scene.hud.menu_modal
	var stock := GameState.get_item_count("huiqi_pill")
	for label in menu.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and label.text == "回气丸":
			await _click(label.get_global_rect().get_center())
			break
	await _check(is_instance_valid(menu._popup), "pill popup")
	var full_leader := false
	var full_xu := false
	for button in menu._popup.find_children("*", "Button", true, false):
		if "1 领队·许褚" in button.text and "内力已满" in button.text and button.disabled:
			full_leader = true
		if "2 出战·许褚" in button.text and "内力已满" in button.text and button.disabled:
			full_xu = true
	await _check(full_leader and full_xu, "both same-name heroes appear distinctly and full gauges stay disabled in bag")
	await _snap("bag")
	await _right()
	await _check(menu.visible and not is_instance_valid(menu._popup) and GameState.get_item_count("huiqi_pill") == stock, "one layer, no charge")
	await _right()

func _aid_battle() -> void:
	var bs = tree.current_scene
	var silver := GameState.gold
	for i in 8000:
		if bs._dialogue.is_open():
			await _click(Vector2(70,160))
			await _frames(5)
		elif bs._result_modal.visible:
			break
		elif bs.battle_phase == "player_input":
			turns += 1
			if not tested_rest:
				await _menu(bs)
				var disabled_retreat = bs._cmd_buttons[5]
				var m_dis := InputEventMouseMotion.new()
				m_dis.position = disabled_retreat.get_global_rect().get_center()
				m_dis.global_position = m_dis.position
				m_dis.relative = Vector2(2, 1)
				get_viewport().push_input(m_dis, true)
				await _frames(3)
				tested_disabled_hover = disabled_retreat.disabled and "不可撤退" in bs._preview_lbl.text and get_viewport().gui_get_focus_owner() == null
				await _check(tested_disabled_hover, "hovering disabled story retreat updates reason and releases focus")
				var row = bs._cmd_buttons[4]
				var motion := InputEventMouseMotion.new()
				motion.position = row.get_global_rect().get_center()
				motion.global_position = motion.position
				motion.relative = Vector2(2, 1)
				get_viewport().push_input(motion, true)
				await _frames(3)
				await _check("休息" in bs._preview_lbl.text and "净计时" in bs._preview_lbl.text, "hover rest forecast")
				await _snap("rest")
				await _right()
				tested_rest = true
			var used_aid: bool = await _try_aid(bs)
			if not used_aid:
				await _turn(bs)
		else:
			await _frames(1)
	await _check(tested_cancel and tested_disabled_hover and healed_once and healed_near_full and used_build and bs.battle_phase == "victory", "actual saber, disabled hover, cancellation, restorative + near-full capped cast and victory required")
	await _check(GameState.gold == silver + 120 and GameState.party.xu_chu.jp == 105 and GameState.party.lin_qingyun.jp == 100, "victory ledger with spent JP")
	_account("victory")
	print("R64 TURNS ", turns, " ", actions, " capped_full_click=", capped_checked, " disabled_hover=", tested_disabled_hover, " near_full_healed=", healed_near_full)
	await _snap("victory")
	await _press("回渡口")
	await _scene("gudu_ford")

func _try_aid(bs) -> bool:
	var xu: Dictionary = bs.current_unit
	if xu.uid != "xu_chu" or (healed_once and healed_near_full) or xu.mp < 14:
		return false
	var before := float(xu.next_time)
	var mana := int(xu.mp)
	if not tested_cancel:
		await _key(KEY_9)
		await _check(bs.input_mode == "target_select" and bs.selected_skill_id == "huichun_heal", "slot 3 targets")
		if xu.hp == xu.max_hp:
			capped_checked = true
			await _click(bs.cell_to_screen(xu.cell) + Vector2(34,0))
			await _check(bs.input_mode == "target_select" and not bs._can_target(xu.cell) and xu.mp == mana and xu.next_time == before, "capped click spends nothing")
		await _right()
		await _check(bs.input_mode == "submenu_skill" and xu.mp == mana and xu.next_time == before, "cancel once")
		await _key(KEY_ESCAPE)
		await _right()
		tested_cancel = true
	var wounded: Dictionary = {}
	for ally in bs.units:
		if ally.team == "ally" and ally.alive and ally.hp < ally.max_hp and BattleAI.manhattan(xu.cell, ally.cell) <= 2:
			var missing := int(ally.max_hp) - int(ally.hp)
			if healed_once and missing >= 52:
				continue
			wounded = ally
			break
	if wounded.is_empty():
		return false
	var hp := int(wounded.hp)
	var missing_hp := int(wounded.max_hp) - hp
	var gain := mini(52, missing_hp)
	var is_near_full := missing_hp < 52
	await _attack(bs, 3)
	var pt: Vector2 = bs.cell_to_screen(wounded.cell) + Vector2(34,0)
	await _hover(pt)
	var forecast: Dictionary = bs._preview_skill(DataRegistry.get_skill("huichun_heal"), wounded.cell)
	await _check(bs.hovered_cell == wounded.cell and not bool(forecast.get("blocked", false))
		and forecast.assists[wounded.uid].hp == gain and int(forecast.actor_mp_after) == mana - 14
		and float(forecast.delta_time) > 0.0 and float(forecast.net_time) > 0.0
		and "气血已满" not in bs._preview_lbl.text and "预估【回春散】" in bs._preview_lbl.text
		and ("血+%d" % gain) in bs._mode_hint_lbl.text
		and ("内力 %d→%d" % [mana, mana - 14]) in bs._mode_hint_lbl.text,
		"hover shows unblocked capped healing (+%d), net MP and non-zero net_time" % gain)
	await _check(xu.next_time == before and xu.mp == mana and wounded.hp == hp, "preview did not mutate")
	await _snap("heal-cap" if is_near_full else "heal")
	await _click(pt)
	await _check(wounded.hp == hp + gain and xu.mp == mana - 14 and is_equal_approx(xu.next_time, before + float(forecast.net_time)), "one heal, one MP charge, one turn")
	for i in 100:
		if bs.battle_phase != "animating":
			break
		await _frames(1)
	await _check(bs.current_unit.uid == forecast.queue[0].uid, "predicted next actor")
	_count(xu.uid, "huichun_heal")
	healed_once = true
	if is_near_full:
		healed_near_full = true
	return true

func _verify_xuchang_art() -> void:
	await _start_from_title()
	await _click_portal("exit_to_overworld", "overworld_map")
	SceneRouter.go_to("overworld_map", WorldRegistry.gate_return("xuchang_main_street"))
	await _scene("overworld_map")
	await _overworld_gate("xuchang_main_street")
	await _scene("xuchang_main_street")
	var street = tree.current_scene
	var cui_audit: Dictionary = street._npc_cui.visual.get_direction_audit()
	await _check(int(cui_audit.native_idle_count) == 2 and not bool(cui_audit.flip_h) and not bool(cui_audit.has_any_walk_frames), "Cui Steward audit: 2 native idle dirs, no flip, no walk")
	await _snap("cui_street")
	await _click_talk_or_use("cui_steward", "grab_hand")
	if street.dialogue._portrait.texture == null or street.dialogue._portrait.texture.resource_path != "res://assets/art_han25d/portraits/cui_steward.webp":
		# First click on fresh save plays Xun Yu origin recall; close and talk to Cui Steward directly.
		await _close_lines()
		await _click_talk_or_use("cui_steward", "grab_hand")
	await _check(street.dialogue.is_open() and street.dialogue._portrait.texture != null and street.dialogue._portrait.texture.resource_path == "res://assets/art_han25d/portraits/cui_steward.webp", "Cui Steward dialogue uses independent portrait")
	await _snap("cui_talk")
	await _close_lines()
	# Verify both native SE/SW directions load cleanly without mirroring
	street._npc_cui.visual.set_direction("SW")
	await _frames(2)
	await _check(not street._npc_cui.visual._sprite.flip_h and street._npc_cui.visual._sprite.texture.resource_path.ends_with("cui_steward/idle_SW.webp"), "Cui Steward SW native sprite")
	street._npc_cui.visual.set_direction("SE")
	await _frames(2)
	await _check(not street._npc_cui.visual._sprite.flip_h and street._npc_cui.visual._sprite.texture.resource_path.ends_with("cui_steward/idle_SE.webp"), "Cui Steward SE native sprite")
	await _click_portal("enter_bookshop", "xuchang_bookshop_interior")
	var shop = tree.current_scene
	var zhou_audit: Dictionary = shop._npc_keeper.visual.get_direction_audit()
	await _check(int(zhou_audit.native_idle_count) == 2 and not bool(zhou_audit.flip_h) and not bool(zhou_audit.has_any_walk_frames), "Zhou Wen audit: 2 native idle dirs, no flip, no walk")
	shop._npc_keeper.visual.set_direction("SE")
	await _frames(2)
	await _check(not shop._npc_keeper.visual._sprite.flip_h and shop._npc_keeper.visual._sprite.texture.resource_path.ends_with("bookseller_zhou/idle_SE.webp"), "Zhou Wen SE native sprite")
	shop._npc_keeper.visual.set_direction("SW")
	await _frames(2)
	await _check(not shop._npc_keeper.visual._sprite.flip_h and shop._npc_keeper.visual._sprite.texture.resource_path.ends_with("bookseller_zhou/idle_SW.webp"), "Zhou Wen SW native sprite")
	await _snap("zhou_shop")
	await _click_talk_or_use("bookseller_zhou", "grab_hand")
	await _check(shop.dialogue.is_open() and shop.dialogue._portrait.texture != null and shop.dialogue._portrait.texture.resource_path == "res://assets/art_han25d/portraits/bookseller_zhou.webp", "Zhou Wen dialogue uses independent portrait")
	await _snap("zhou_talk")
	await _choose("leave")
	await _close_lines()
	var known_map: Dictionary = Library.known(true)
	await _check(known_map.has("person.bookseller_zhou") and known_map["person.bookseller_zhou"].portrait == "res://assets/art_han25d/portraits/bookseller_zhou.webp" and not known_map.has("person.merchant_chen"), "Codex resolves Zhou Wen portrait independently and leaves Chen Huolang locked")
