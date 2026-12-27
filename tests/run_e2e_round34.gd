extends "res://tests/run_e2e_round26.gd"

# Launch a fresh engine for each phase. Never write to the player's user://.
func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or not args[0].is_valid_int() or not args[1] in ["invite", "wei", "wu", "verify"]:
		get_tree().quit(2)
		return
	get_tree().current_scene = null
	AudioManager._streams.clear()
	GameState.save_dir_override = "res://.godot/r34_%d/" % int(args[0])
	GameState.active_save_path = GameState.resolve_slot_path(1)
	print("R34 ", args[1], " pid=", OS.get_process_id())
	if args[1] == "invite":
		await _invite_checkpoint()
	else:
		await _resume(args[1])
	print("R34 ", args[1], " failures=", failures)
	get_tree().quit(1 if failures else 0)

func _invite_checkpoint() -> void:
	var path := ProjectSettings.globalize_path(GameState.save_dir_override)
	_check(not DirAccess.dir_exists_absolute(path), "Fresh isolated directory")
	if failures: return
	DirAccess.make_dir_recursive_absolute(path)
	GameState.reset_new_game("陆遥")
	GameState.player_dir = "NE"
	SceneRouter.enter_subscene("huaiyin_town", Vector2(905, 575), "overworld_map", Vector2(6855, 3575))
	await _wait()
	SceneRouter.enter_subscene("zuiyue_tavern", Vector2(565, 490), "huaiyin_town", Vector2(905, 575), "SE", "tavern_door")
	var inn = await _wait()
	_check(GameState.save_to_slot(1), "Pre-invite manual save")
	var copy := FileAccess.open(GameState.save_dir_override + "original.bin", FileAccess.WRITE)
	copy.store_buffer(FileAccess.get_file_as_bytes(GameState.resolve_slot_path(1)))
	copy.close()
	await _key(KEY_E)
	await _choose_index(inn.dialogue, 1)
	_check(GameState.has_hero("xu_chu") and GameState.route_choice == "assault", "Invited Xu Chu by dialogue")

func _resume(phase: String) -> void:
	var expected := {"wei":"zuiyue_tavern", "wu":"xuchang_main_street", "verify":"chaisang_main_street"}
	SceneRouter.go_to("main_menu")
	var title = await _wait()
	_check(not title._btn_cont.disabled and GameState.get_scene_display_name(expected[phase]) in title._btn_cont.text, title._btn_cont.text)
	if failures: return
	await _click(title._btn_cont)
	var scene = await _wait()
	_check(GameState.current_scene == expected[phase] and GameState.party_order.count("xu_chu") == 1 and GameState.route_choice == "assault" and GameState.quest_stage == 2, "Continue restores route and one Xu Chu")
	if failures: return
	if phase == "wei":
		_check(scene.player.position == Vector2(565, 490) and scene.player.visual.logical_dir == "NE" and GameState.scene_return_stack.size() == 2 and not scene._npc_xuchu.visible, "Tavern position, NE facing, two anchors and no duplicate NPC")
		GameState.scene_return_stack.clear()
		# Fixture for R32 settlement. Skip combat, keep the production receipt.
		SceneRouter.start_battle({"mode": "xuchang_granary", "enemies": ["blade_bandit"]})
		var battle = await _wait()
		battle._show_victory()
		_check(GameState.claimed_rewards.has("xuchang_granary_victory"), "Settled granary once")
		GameState.recruit_hero("guojia")
		GameState.recruit_hero("xunyu")
		await _letter("xuchang_main_street", "xuchang_courier", Vector2(1110, 695), "SW")
	elif phase == "wu":
		await _revisit(scene, "xuchang_courier", "sima_yi_note_received", "sima_yi_lead_note_grant", "sima_yi_sealed_note", "SW")
		for id in GameState.WU_HERO_IDS:
			GameState.recruit_hero(id)
		GameState.toggle_squad_member("guojia")
		GameState.toggle_squad_member("lumeng")
		GameState.add_item("baiyi_tactics_manual")
		_check(GameState.equip_accessory("lumeng", "baiyi_tactics_manual"), "Accessory equipped")
		_check(GameState.learn_skill_with_jp("lumeng", "shibie_sanri").ok and GameState.toggle_equip_skill("lumeng", "shibie_sanri") == "ok", "Learn and equip with personal JP")
		await _letter("chaisang_main_street", "jianye_envoy", Vector2(1010, 605), "SE")
	else:
		await _revisit(scene, "jianye_envoy", "zhou_yu_letter_received", "wu_zhou_yu_lead_letter", "zhou_yu_qin_letter", "SE")
		var m: Dictionary = GameState.party.lumeng
		_check(m.jp == 46 and m.accessory == "baiyi_tactics_manual" and m.equipped_active[2] == "shibie_sanri" and m.learned_skills.count("shibie_sanri") == 1, "46 JP, equipment and third active slot")
		_check(GameState.party_order.size() == 7 and GameState.get_battle_squad().has("lumeng") and not GameState.get_battle_squad().has("guojia") and GameState.has_item("sima_yi_sealed_note"), "Squad, reserve, earlier Wei letter")
		var before := _balances()
		SceneRouter.start_battle({"mode": "xuchang_granary", "enemies": ["blade_bandit"]})
		var battle = await _wait()
		battle._show_victory()
		_check("此前" in battle._result_lbl.text and before == _balances(), "Cold restart blocks repeat R32 settlement")
	var original := FileAccess.get_file_as_bytes(GameState.save_dir_override + "original.bin")
	_check(not original.is_empty() and original == FileAccess.get_file_as_bytes(GameState.resolve_slot_path(1)), "Manual slot byte identical")
	if phase == "verify":
		_check(SceneRouter.load_saved_scene(1), "Load original manual slot")
		var inn = await _wait()
		_check(GameState.party_order.size() == 1 and inn._npc_xuchu.visible and GameState.route_choice == "", "Manual slot still playable before invitation")

func _balances() -> Array:
	var values := [GameState.gold, GameState.wisdom, GameState.inventory.duplicate()]
	for id in GameState.party_order:
		var m: Dictionary = GameState.party[id]
		values.append([m.jp, m.exp, m.level])
	return values

func _letter(city: String, npc: String, pos: Vector2, facing: String) -> void:
	GameState.player_dir = facing
	SceneRouter.go_to(city, pos)
	var scene = await _wait()
	await _visit(scene, npc)
	await _read(scene.dialogue)
	_check(GameState.get_slot_metadata(0).get("current_scene") == city, "Automatic checkpoint at " + city)

func _revisit(scene, npc: String, flag: String, receipt: String, item: String, facing: String) -> void:
	_check(scene.player.visual.logical_dir == facing and GameState.world_flags.get(flag, false) and GameState.claimed_rewards.has(receipt) and GameState.get_item_count(item) == 1, "Facing and receipt " + flag)
	var before := _balances()
	await _visit(scene, npc)
	await _read(scene.dialogue)
	_check(before == _balances(), "No repeat rewards at " + npc)
