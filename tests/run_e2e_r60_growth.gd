extends "res://tests/run_e2e_r59_portals.gd"

# Each route starts at the title. No writes to party, inventory, flags or battle units.
var keyboard := false
var technique := ""
var actions := {}
var enemies_acted := 0
var last_enemy := ""
var checked_cancel := false
var used_pill := false
var checked_low := false
var used_build := false
var capture_size := Vector2i(1920,1080)

func _ready() -> void:
	tree = get_tree()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := OS.get_environment("APPDATA").simplify_path()
	phase = args[-1] if not args.is_empty() else ""
	if "--r60-verify" not in args or not root.begins_with(ProjectSettings.globalize_path("res://.godot/")) or not root.ends_with("/r60-verify") or AudioServer.get_driver_name() != "Dummy" or phase not in ["--spear","--saber","--reload","--peace","--resume"]:
		printerr("Require isolated .godot/.../r60-verify, Dummy audio and R60 route")
		tree.quit(2)
		return
	var group := {"--resume":"peace","--reload":"spear"}.get(phase,phase.trim_prefix("--")) as String
	GameState.save_dir_override = root + "/" + group
	Preferences.path = root + "/" + group + ".cfg"
	if DisplayServer.get_name() != "headless":
		get_window().unfocusable = true
	keyboard = phase == "--spear"
	technique = "point_spear" if keyboard else "river_cut"
	_run.call_deferred()

func _snap(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await _frames(4)
	RenderingServer.force_draw(false)
	var img := get_viewport().get_texture().get_image()
	var path := GameState.save_dir_override.get_base_dir() + "/%s_%s.webp" % [phase.trim_prefix("--"), label]
	await _check(img != null and img.get_size() == capture_size and img.save_webp(path,false,0.92) == OK, "capture %s %s" % [path, img.get_size()])

func _account(stage: String) -> void:
	var funds := {}
	for cid in GameState.party_order:
		var member: Dictionary = GameState.party[cid]
		funds[cid] = [member.jp, member.hp, member.mp, member.level, member.exp]
	print("R60 ACCOUNT ", stage, " silver=", GameState.gold, " [JP,HP,MP,Lv,EXP]=", funds, " bag=",GameState.inventory)

func _run() -> void:
	reparent(tree.root)
	await _frames(24)
	if phase == "--spear":
		capture_size = Vector2i(2560,1440)
	if DisplayServer.get_name() != "headless":
		get_window().size = capture_size
		await _frames(12)
	match phase:
		"--peace":
			await _run_main()
			_account("peace")
		"--resume":
			await _run_resume()
			_account("resume")
		"--reload":
			await _press("读取档位")
			await _press("读取此档")
			await _scene(TAVERN)
			await _check(GameState.party.lin_qingyun.equipped_active.has("point_spear") and GameState.party.lin_qingyun.jp == 95 and GameState.party.xu_chu.jp == 185, "cold load personal JP and learned loadout")
			await _check(GameState.claimed_rewards.has("gudu_battle_victory") and GameState.get_item_count("huben_bracer") == 1 and GameState.world_flags.forge_honed_charges == 0 and Ledger.has_event("huaiyin.ford_resolution.battle"), "cold load receipt, trophy, honed charge and ledger")
			await _click_portal("exit_to_town", TOWN)
			var before := GameState.gold
			await _click_talk_or_use("elder_zhou","grab_hand")
			await _close_lines()
			await _check(GameState.gold == before and GameState.get_item_count("qingshen_talisman") == 1, "no duplicate payment")
			_account("reload")
		_:
			await _prepare()
			await _fight()
			await _return_home()
	print("R60 PASS ",phase," checks=",checks_passed)
	await AudioManager.quit_game()

func _prepare() -> void:
	await _start_from_title()
	_account("start")
	await _click_portal("exit_to_overworld","overworld_map")
	await _overworld_gate(TOWN)
	await _scene(TOWN)
	_account("town")
	var purse := GameState.gold
	await _click_talk_or_use("elder_zhou","grab_hand")
	await _choose("zhou_accept_courage")
	await _close_lines()
	await _click_portal("enter_shop","huaiyin_shop_interior")
	await _click_talk_or_use("herbalist","grab_hand")
	await _choose("pouch_fill")
	await _close_lines()
	await _check(GameState.gold == purse - 45 and GameState.get_item_count("huiqi_pill") == 1,"one 45 silver pill")
	await _click_portal("exit_shop",TOWN)
	await _click_portal("enter_forge","huaiyin_forge_interior")
	var iid := "forge_spear" if keyboard else "forge_saber"
	var item := DataRegistry.get_item(iid)
	await _click_talk_or_use("forge_master","grab_hand")
	await _choose("forge_goods")
	await _choose(iid)
	await _close_lines()
	await _check(GameState.gold == purse - 45 - item.price and GameState.has_item(iid),"paid for " + iid)
	await _right()
	await _press("装备")
	for label in tree.current_scene.find_children("*","Label",true,false):
		if label.is_visible_in_tree() and item.name in label.text:
			await _click(label.get_global_rect().get_center())
			break
	await _snap("equip")
	await _press("换上")
	var hero: Dictionary = GameState.party.lin_qingyun
	await _check(hero.weapon == iid,"weapon equipped")
	await _press("技能")
	await _press("枪术" if keyboard else "刀法")
	var menu = tree.current_scene.hud.menu_modal
	var chart = menu._chart
	var toast = tree.current_scene.hud._toast_panel
	await _check(not toast.visible or toast.get_global_rect().end.y < 656,"switching tab keeps toast above loadout")
	var pt: Vector2 = chart.position_of(technique)
	await _check(chart._hit(pt) == technique,"chart hit")
	await _click(chart.global_position + pt)
	await _snap("study")
	await _press("研习 ·")
	await _check(technique in hero.learned_skills and technique not in hero.equipped_active and hero.jp == (0 if keyboard else 5),"learn and debit before equip")
	await _press("装配")
	await _check(hero.equipped_active[2] == technique,"third active slot")
	await _snap("equipped")
	await _right()
	await _click_talk_or_use("forge_master","grab_hand")
	await _choose("forge_hone")
	await _close_lines()
	await _click_portal("exit_forge",TOWN)
	await _click_portal("enter_tavern",TAVERN)
	await _frames(6)
	var s = tree.current_scene
	var plate: Rect2 = s.markers_overlay._canvas._name_rects.xu_chu
	var point := plate.position + Vector2(3,plate.size.y/2)
	await _hover(point)
	await _check(s.cursor_at(point) == "grab_hand" and s._pointer_entity(s.make_canvas_position_local(point)).id == "xu_chu","nameplate inner edge")
	await _snap("names")
	await _click(point)
	for i in 360:
		if s.dialogue.is_open():
			break
		await _frames(1)
	await _choose("route_assault")
	await _close_lines()
	await _click_portal("exit_to_town",TOWN)
	await _click_portal("go_gudu_battle","gudu_ford")
	await _click_talk_or_use("tracks")
	await _choose("snare_long")
	await _close_lines()
	await _click_talk_or_use("tiezhua_xiong","grab_hand")
	await _choose("rescue")
	await _scene("gudu_battle")
	_account("battle")

func _move(bs, dest: Vector2i) -> void:
	var start: Vector2i = bs.current_unit.cell
	if dest == start:
		return
	if keyboard:
		for i in 18:
			var cursor: Vector2i = bs.hovered_cell if bs.astar.region.has_point(bs.hovered_cell) else start
			if cursor == dest:
				break
			if cursor.x != dest.x:
				await _key(KEY_RIGHT if dest.x > cursor.x else KEY_LEFT)
			else:
				await _key(KEY_DOWN if dest.y > cursor.y else KEY_UP)
		await _check(bs.hovered_cell == dest and bs.input_mode == "move_select","keyboard cursor %s -> %s (%s)" % [bs.hovered_cell,dest,bs.input_mode])
		await _key(KEY_ENTER)
	else:
		await _click(bs.cell_to_screen(dest) + Vector2(34,0))
	for i in 100:
		if bs.battle_phase == "player_input":
			break
		await _frames(1)
	await _check(bs.current_unit.cell == dest,"move %s → %s actual %s, %s" % [start,dest,bs.current_unit.cell,bs.input_mode])

func _menu(bs) -> void:
	if bs.input_mode != "main_menu":
		if keyboard:
			await _key(KEY_ESCAPE)
		else:
			await _right()
	await _check(bs.input_mode == "main_menu","open commands")

func _attack(bs, slot: int) -> void:
	if keyboard:
		await _key([KEY_1, KEY_2, KEY_3, KEY_9][slot])
	else:
		await _menu(bs)
		await _press("攻击")
		await _button(bs._submenu_buttons[slot])

func _turn(bs) -> void:
	var u: Dictionary = bs.current_unit
	var lin: bool = u.uid == GameState.PROTAGONIST_ID
	var foes: Array = bs.units.filter(func(e): return e.alive and e.team == "enemy")
	foes.sort_custom(func(a,b): return BattleAI.manhattan(u.cell,a.cell) < BattleAI.manhattan(u.cell,b.cell))
	var foe: Dictionary = foes[0]
	var reach := 2 if lin and keyboard else 1
	var dest: Vector2i = u.cell
	var best := 1000
	for c in bs.reachable_cells:
		if c != u.cell and not bs._get_unit_at_cell(c).is_empty():
			continue
		var score := absi(BattleAI.manhattan(c,foe.cell)-reach)*10 + int(bs.reachable_cells[c])
		if score < best:
			best = score
			dest = c
	var distance := BattleAI.manhattan(dest,foe.cell)
	var slot := 3 if lin else 1
	var sk := DataRegistry.get_skill(u.equipped_active[slot-1])
	var before := float(u.next_time)
	var mp_before := int(u.mp)
	if not checked_cancel and keyboard:
		await _key(KEY_6)
		await _check("内力已满" in bs._quick_message and GameState.get_item_count("huiqi_pill") == 1 and u.next_time == before,"full MP refuses 6")
	if int(u.mp) < int(sk.mp_cost) and not used_pill:
		await _menu(bs)
		if keyboard:
			await _key(KEY_DOWN)
			await _key(KEY_ENTER)
		else:
			await _press("攻击")
		await _check(bs.input_mode == "submenu_skill" and bs._submenu_buttons[slot].disabled and "内力不足" in bs._submenu_buttons[slot].tooltip_text,"disabled row gives real MP shortfall")
		await _snap("low")
		if keyboard:
			await _key(KEY_9 if lin else KEY_2)
			await _check("内力不足" in bs._quick_message and bs.input_mode == "submenu_skill" and before == u.next_time,"shortcut refused without action")
			await _key(KEY_ESCAPE)
			await _key(KEY_6)
		else:
			await _right()
			await _press("道  具")
			await _button(bs._submenu_buttons[-1])
		await _check(GameState.get_item_count("huiqi_pill") == 0 and u.mp == mini(u.max_mp,mp_before+35) and is_equal_approx(u.next_time, before + TimelineEngine.compute_time_delta(u,0,70)),"one pill consumed and clock advanced")
		used_pill = true
		checked_low = true
		_count(u.uid,"pill")
		return
	if u.hp < u.max_hp * 0.42 and GameState.has_item("jinchuang_balm"):
		var balm := GameState.get_item_count("jinchuang_balm")
		if keyboard:
			await _key(KEY_4)
		else:
			await _menu(bs)
			await _press("道  具")
			await _button(bs._submenu_buttons[0])
		await _check(GameState.get_item_count("jinchuang_balm") == balm - 1 and u.next_time > before, "balm charged once")
		_count(u.uid,"balm")
		return
	await _move(bs,dest)
	if not lin and distance == 2 and u.mp >= 16:
		await _attack(bs,2)
		await _check(bs.input_mode == "target_select" and bs.hovered_cell == u.cell,"roar reaches blocked front")
		if keyboard:
			await _key(KEY_ENTER)
		else:
			await _click(bs.cell_to_screen(u.cell) + Vector2(34,0))
		await _check(bs.battle_phase == "animating","roar confirmed")
		_count(u.uid,"roar")
		return
	if distance > reach:
		if keyboard:
			await _key(KEY_8)
		else:
			await _menu(bs)
			await _press("待  机")
		await _check(u.next_time > before,"wait advances clock")
		_count(u.uid,"wait")
		return
	if not checked_cancel:
		await _attack(bs,0)
		await _check(bs.input_mode == "target_select","ordinary attack targeting")
		if not keyboard:
			await _hover(bs.cell_to_screen(foe.cell) + Vector2(34,0))
			await _check("预计伤" in bs._mode_badge_lbl.text and "破甲" not in bs._mode_badge_lbl.text,"ordinary attack without pierce")
			await _snap("basic")
			await _click(bs.cell_to_screen(u.cell) + Vector2(34,0))
			await _check(bs.input_mode == "target_select" and before == u.next_time and u.mp == mp_before,"invalid friendly target does not act")
		if keyboard:
			await _key(KEY_ESCAPE)
		else:
			await _right()
		await _check(bs.input_mode == "submenu_skill" and before == u.next_time,"cancel one layer without cost")
		if keyboard:
			await _key(KEY_ESCAPE)
		else:
			await _right()
		checked_cancel = true
	if u.mp < sk.mp_cost:
		slot = 0
		sk = DataRegistry.get_skill("basic_attack")
	await _attack(bs,slot)
	await _check(bs.input_mode == "target_select" and bs.selected_skill_id == sk.id,"selected " + sk.id)
	if keyboard:
		for i in bs.units.size():
			if bs.hovered_cell == foe.cell:
				break
			await _key(KEY_RIGHT)
	else:
		await _hover(bs.cell_to_screen(foe.cell) + Vector2(34,0))
	await _check(bs.hovered_cell == foe.cell,"focused legal enemy")
	var forecast: Dictionary = bs._preview_skill(sk,foe.cell)
	var hit: Dictionary = forecast.hits[foe.uid]
	var old_mp := int(u.mp)
	var clock := float(foe.next_time)
	if lin and not used_build:
		await _check("淬锋+5" in bs._mode_badge_lbl.text and ("震退+36" if keyboard else "破甲3") in bs._mode_badge_lbl.text,"spacing or pierce and honed preview")
		await _snap("target")
		used_build = true
	print("R60 STRIKE ",u.uid," ",sk.id," ",foe.uid," dist=",distance," dmg=",hit.damage," push=",hit.push," delay=",forecast.delta_time," rank=",forecast.next_rank)
	if keyboard:
		await _key(KEY_ENTER)
	else:
		await _click(bs.cell_to_screen(foe.cell) + Vector2(34,0))
	for i in 120:
		if bs.battle_phase != "animating":
			break
		await _frames(1)
	await _check(foe.hp == hit.hp and is_equal_approx(foe.next_time,clock + hit.delta) and u.mp == old_mp-sk.mp_cost and is_equal_approx(u.next_time,before + forecast.delta_time),"forecast HP, MP and both clocks match strike")
	if bs.battle_phase != "victory":
		await _check(bs.current_unit.uid == forecast.queue[0].uid,"predicted next actor")
	_count(u.uid,sk.id)

func _count(uid: String, action: String) -> void:
	var k := uid + "/" + action
	actions[k] = actions.get(k,0) + 1

func _fight() -> void:
	var bs = tree.current_scene
	var silver := GameState.gold
	for i in 6000:
		if bs._dialogue.is_open():
			if keyboard:
				await _key(KEY_ENTER)
			else:
				await _click(Vector2(70,160))
			await _frames(5)
		elif bs._result_modal.visible:
			break
		elif bs.battle_phase == "player_input":
			last_enemy = ""
			await _turn(bs)
		else:
			if bs.battle_phase == "enemy_turn" and last_enemy != bs.current_unit.uid:
				last_enemy = bs.current_unit.uid
				enemies_acted += 1
			await _frames(1)
	print("R60 RESULTS ",actions," enemy_actions=",enemies_acted," low=",checked_low)
	for u in bs.units:
		print("R60 FINAL ",u.uid," HP=",u.hp," MP=",u.mp)
	_account("victory")
	await _check(checked_cancel and checked_low and used_pill, "cancel, low MP and pill exercised")
	await _check(bs.battle_phase == "victory" and used_build and GameState.gold == silver + 120 and GameState.party.lin_qingyun.jp == (95 if keyboard else 100) and GameState.party.xu_chu.jp == 185,"victory pays both heroes")
	await _check(GameState.world_flags.forge_honed_charges == 0 and Ledger.has_event("huaiyin.ford_resolution.battle"),"hone spent and battle recorded")
	await _snap("result")
	if keyboard:
		await _key(KEY_ENTER)
	else:
		await _press("回渡口")
	await _scene("gudu_ford")

func _return_home() -> void:
	await _close_lines()
	await _click_portal("town",TOWN)
	await _choose("delegate_town")
	await _scene(TOWN)
	var before := GameState.gold
	await _click_talk_or_use("elder_zhou","grab_hand")
	await _close_lines()
	await _check(GameState.gold == before + 220 and GameState.quest_stage == 4,"Zhou payment")
	await _click_portal("enter_tavern",TAVERN)
	for i in 2:
		await _click_talk_or_use("liu_erniang","grab_hand")
		await _choose("liu_rest")
		await _close_lines()
		await _frames(110)
		await _check(GameState.gold == before + 200,"20 silver rest only once")
	_account("home")
	await _save(1)
