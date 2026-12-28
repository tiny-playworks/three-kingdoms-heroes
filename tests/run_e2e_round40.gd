extends "res://tests/run_e2e_round26.gd"

func _run() -> void:
	get_tree().current_scene = null
	AudioManager._streams.clear()
	GameState.save_dir_override = "res://.godot/r40_%d/" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(GameState.save_dir_override))
	GameState.active_save_path = GameState.resolve_slot_path(1)
	print("R40 output ", ProjectSettings.globalize_path(GameState.save_dir_override))
	await _test_san_she_real_cast()
	if not failures:
		await _test_heirloom_builds()
	print("R40 COMPLETE failures=", failures)
	get_tree().quit(1 if failures else 0)

func _setup_san_she_hero() -> void:
	GameState.reset_new_game("陆遥")
	GameState.unlock_qualification("wanxi_zuozhuan", "")
	GameState.party.lin_qingyun.jp = 120
	var res := GameState.learn_skill_with_jp("lin_qingyun", "san_she_counter")
	_check(bool(res.get("ok", false)), "Learn san_she_counter before battle")
	_check(GameState.toggle_equip_skill("lin_qingyun", "san_she_counter") == "ok", "Equip san_she_counter in active slot 3")

func _test_san_she_real_cast() -> void:
	_setup_san_she_hero()
	SceneRouter.start_battle({
		"mode": "wild",
		"enemies": ["shield_bandit", "blade_bandit"],
		"return_scene": "nanyang_west_post",
		"return_pos": Vector2(965, 625)
	})
	var b = await _wait()
	_check(b.battle_phase == "player_input" and b.current_unit.uid == "lin_qingyun", "Entered normal battle on protagonist turn")
	if failures: return

	var hero: Dictionary = b.current_unit
	var shield: Dictionary = b.units[1]
	var blade: Dictionary = b.units[2]
	# Place hero at (3,3), shield_bandit at Manhattan dist 2 -> (5,3), blade_bandit at dist 3 -> (6,3)
	hero.cell = Vector2i(3, 3)
	b.turn_start_cell = Vector2i(3, 3)
	b.unit_nodes[hero.uid].position = b.cell_to_screen(hero.cell)
	shield.cell = Vector2i(5, 3)
	b.unit_nodes[shield.uid].position = b.cell_to_screen(shield.cell)
	blade.cell = Vector2i(6, 3)
	b.unit_nodes[blade.uid].position = b.cell_to_screen(blade.cell)
	hero.next_time = 0.0
	shield.next_time = 200.0
	blade.next_time = 240.0

	var sk := DataRegistry.get_skill("san_she_counter")
	var mp0 := int(hero.mp)
	var shield_hp0 := int(shield.hp)
	var expected_dmg: int = b._estimate_skill_damage(hero, sk, shield, b.units)
	var no_pierce_sk := sk.duplicate(true)
	no_pierce_sk["effect"] = "none"
	var unpierced_dmg: int = b._estimate_skill_damage(hero, no_pierce_sk, shield, b.units)
	_check(expected_dmg > unpierced_dmg, "Armor pierce (8 DEF) strictly increases damage vs shield_bandit (%d > %d)" % [expected_dmg, unpierced_dmg])

	var expected_cost: float = TimelineEngine.compute_time_delta(hero, 0, int(sk.delay))
	var expected_next: float = float(hero.next_time) + expected_cost

	# Open Skill submenu via real keyboard & select 4th entry (0=basic, 1=chuanyun, 2=qimen, 3=san_she_counter)
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	_check(b.input_mode == "submenu_skill", "Opened skill submenu")
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	_check(b.input_mode == "target_select" and b.selected_skill_id == "san_she_counter", "Selected san_she_counter into target_select")
	await _key(KEY_RIGHT)
	var first_target: Vector2i = b.hovered_cell
	await _key(KEY_RIGHT)
	var second_target: Vector2i = b.hovered_cell
	_check(first_target == Vector2i(5, 3) and second_target == Vector2i(5, 3), "Range 2 targets dist-2 (5,3) cleanly and excludes dist-3 (6,3)")
	if failures: return

	await _key(KEY_SPACE)
	await _wait(45)

	_check(int(hero.mp) == mp0 - 14, "Deducted exact 14 MP")
	_check(int(shield.hp) == shield_hp0 - expected_dmg, "Settled exact armor-pierce damage (%d)" % expected_dmg)
	_check(int(hero.get("def_buff", 0)) == 6 and int(hero.get("def_buff_turns", 0)) == 1, "Applied self DEF ward (+6; ticked 2->1 upon hero's immediate next turn)")
	_check(absf(float(hero.next_time) - expected_next) < 0.05, "Timeline delay 98 settled to exact next_time (%.2f)" % expected_next)

	# Verify DEF ward actually mitigates incoming enemy damage
	var basic := DataRegistry.get_skill("basic_attack")
	var dmg_with_ward: int = b._estimate_skill_damage(shield, basic, hero, b.units)
	var hero_no_ward := hero.duplicate(true)
	hero_no_ward["def_buff"] = 0
	var dmg_without_ward: int = b._estimate_skill_damage(shield, basic, hero_no_ward, b.units)
	_check(dmg_with_ward < dmg_without_ward, "Self DEF +6 ward strictly mitigates enemy damage (%d < %d)" % [dmg_with_ward, dmg_without_ward])

func _measure_build(acc_id: String) -> Dictionary:
	_setup_san_she_hero()
	if acc_id != "":
		GameState.add_item(acc_id, 1)
		_check(GameState.equip_accessory("lin_qingyun", acc_id), "Equip " + acc_id)
	SceneRouter.start_battle({
		"mode": "wild",
		"enemies": ["shield_bandit"],
		"return_scene": "nanyang_west_post",
		"return_pos": Vector2(965, 625)
	})
	var b = await _wait()
	var hero: Dictionary = b.units[0]
	var shield: Dictionary = b.units[1]
	b.obstacles.clear()
	hero.cell = Vector2i(3, 3)
	shield.cell = Vector2i(7, 3)
	b._compute_reachable_cells(hero)
	var sk := DataRegistry.get_skill("san_she_counter")
	var out := {
		"hp": int(hero.max_hp),
		"mp": int(hero.max_mp),
		"atk": int(hero.atk),
		"def": int(hero.def),
		"spd": int(hero.spd),
		"move": int(hero.move),
		"reach": b.reachable_cells.size(),
		"dmg": int(b._estimate_skill_damage(hero, sk, shield, b.units)),
		"cost": float(TimelineEngine.compute_time_delta(hero, 0, int(sk.delay)))
	}
	SceneRouter.go_to("main_menu")
	await _wait(3)
	return out

func _test_heirloom_builds() -> void:
	var base := await _measure_build("")
	var gy := await _measure_build("chunqiu_yijie_seal")
	var zy := await _measure_build("changshan_xinma_fu")
	var kp := await _measure_build("wanxi_courier_knot")
	print("R40 builds base=", base, " gy=", gy, " zy=", zy, " kp=", kp)

	_check(gy.atk == base.atk + 7 and gy.def == base.def + 6 and gy.hp == base.hp + 20 and gy.dmg > zy.dmg and gy.dmg > kp.dmg, "chunqiu_yijie_seal delivers highest ATK/DEF & san_she_counter damage")
	_check(zy.spd == base.spd + 10 and zy.move == base.move + 1 and zy.def == base.def + 4 and zy.reach > base.reach and zy.cost < kp.cost and zy.cost < gy.cost, "changshan_xinma_fu delivers +1 move, larger grid reach & fastest timeline cost")
	_check(kp.hp == base.hp + 24 and kp.mp == base.mp + 16 and kp.spd == base.spd + 6 and kp.hp > gy.hp and kp.mp > gy.mp and kp.cost < gy.cost, "wanxi_courier_knot delivers highest HP/MP sustain & faster tempo than seal")
