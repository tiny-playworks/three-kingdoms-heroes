extends "res://tests/run_e2e_round58.gd"

const DAWN := "res://.godot/r58-dawn/"
var args := OS.get_cmdline_user_args()

func _ready() -> void:
	tree = get_tree()
	process_mode = Node.PROCESS_MODE_ALWAYS
	if "--r58-dawn" not in args or not OS.get_environment("APPDATA").ends_with("r58-dawn") or DisplayServer.get_name() == "headless":
		tree.quit(2)
		return
	GameState.save_dir_override = DAWN + ("first_trip" if "--direct" in args else "route")
	origin = Time.get_ticks_msec()
	_run.call_deferred()

func _snap(label: String) -> void:
	if captured.has(label):
		return
	captured[label] = true
	await RenderingServer.frame_post_draw
	var err := get_viewport().get_texture().get_image().save_webp(DAWN+label+".webp",false,0.92)
	print("DAWN ",label," ",GameState.current_scene," stage=",GameState.quest_stage," silver=",GameState.gold," capture=",err)
	if err!=OK:
		tree.quit(3)

func _run() -> void:
	reparent(tree.root)
	await _frames(16)
	var sample := {"a":{"equipped_passive":"dunhou_zhangzhe"},"b":{"equipped_passive":"dunhou_zhangzhe"}}
	await _check(SkillTree.party_bonus(sample,"silver_bonus_pct")==25 and SkillTree.party_bonus(sample,"import_bonus")==4,"passive duplicate")
	await _check(not SkillTree.allowed("xu_chu",DataRegistry.get_skill("willow_shot")),"exclusive skills")
	if "--resume" in args:
		await _button(tree.current_scene._btn_cont)
		await _frames(40)
		print("Reloaded ", GameState.current_scene, " stage=",GameState.quest_stage)
	else:
		await _press("启程入世")
		await _press("确认入世")
		await _scene("opening_sequence")
		await _key(KEY_ESCAPE)
		await _scene("cloud_valley_observatory")
		await _choose("cv_q_wisdom")
		await _close_lines()
	if GameState.current_scene=="cloud_valley_observatory":
		await _step(Vector2(1090,604))
		await _visit("exit_to_overworld")
		await _scene("overworld_map")
	if "--direct" in args:
		await _direct()
	else:
		await _route()
	await AudioManager.quit_game()

func _direct() -> void:
	if GameState.current_scene=="overworld_map" and not GameState.has_met("tiezhua_xiong"):
		await _gate("gudu_battle")
		await _scene("gudu_ford")
	if GameState.current_scene=="gudu_ford":
		await _visit("tiezhua_xiong")
		var speech := str(tree.current_scene.dialogue._lines)
		await _check("许褚" not in speech and "酒肆" not in speech and not GameState.has_met("xu_chu"),"early hint")
		await _advance(tree.current_scene.dialogue)
		await _snap("stranger")
		await _choose("ford_leave")
		await _close_lines()
		await _key(KEY_F1)
		await _text_search("许褚","")
		await _key(KEY_ESCAPE)
		print("DAWN STRANGER PASS")
		await _visit("road")
		await _scene("overworld_map")
	if GameState.current_scene=="overworld_map":
		await _gate("xuchang_main_street")
		await _scene("xuchang_main_street")
	if GameState.current_scene=="xuchang_main_street":
		await _step(Vector2(911,583))
		await _step(Vector2(1152,547))
		await _visit("enter_bookshop")
		await _scene("xuchang_bookshop_interior")
	await _visit("bookseller_zhou")
	await _choose("leave")
	await _close_lines()
	await _key(KEY_F1)
	await _text_search("周文","person.bookseller_zhou")
	await _check("person.merchant_chen" not in Preferences.overlay.index,"borrowed face leaked identity")
	await _snap("bookseller")
	await _key(KEY_ESCAPE)
	print("DAWN BOOKSELLER PASS")

func _choose(id: String) -> void:
	if id=="enc_bribe":
		var d = tree.current_scene.dialogue
		await _advance(d)
		for action in ["enc_intimidate","enc_bribe","enc_smoke","enc_evade"]:
			for b in d._choices_box.get_children():
				if b.get_meta("choice_id","")==action and b.is_visible_in_tree():
					await _button(b)
					return
	var box = tree.current_scene.dialogue
	await _advance(box)
	for i in 5:
		for button in box._choices_box.get_children():
			if button.get_meta("choice_id","")==id and button.is_visible_in_tree():
				await _button(button)
				return
		if not box._next.is_visible_in_tree() or box._next.disabled:
			break
		await _button(box._next)
	await super._choose(id)

func _process(_delta: float) -> void:
	if tree==null or not is_instance_valid(tree.current_scene):
		return
	var scene = tree.current_scene
	if not scene.scene_file_path.ends_with("/gudu_battle.tscn") or not scene.unit_nodes.has("lin_qingyun"):
		return
	var art = scene.unit_nodes.lin_qingyun.get_node("DirSprite")
	if art.weapon_art=="bow" and art.pose_count(art.anim_state)>0:
		_snap("bow_"+art.anim_state+str(art._frame_idx))

func _check_supplies(s, u: Dictionary, used: Dictionary) -> bool:
	if u.uid=="lin_qingyun" and not used.has(7):
		await _key(KEY_7)
		await _check("已卸下" in s._quick_message,"removed hotkey "+s._quick_message)
		used[7] = true
		print("DAWN UNBOUND PASS")
	if not used.has(5) and u.hp < u.max_hp:
		var before := GameState.get_item_count("cloud_valley_herbs")
		var hp: int = u.hp
		await _key(KEY_5)
		await _check(u.hp==mini(hp+45,u.max_hp) and GameState.get_item_count("cloud_valley_herbs")==before-1,"herbs")
		used[5] = true
		used[4] = true
		print("DAWN 5 PASS ",hp," -> ",u.hp)
		return true
	if not used.has(6) and ((u.uid=="xu_chu" and u.mp<15) or (u.uid=="lin_qingyun" and u.mp<10)):
		var before := GameState.get_item_count("huiqi_pill")
		var mp: int = u.mp
		await _key(KEY_2 if u.uid=="xu_chu" else KEY_9)
		await _check("内力不足" in s._quick_message and u.mp==mp and s.battle_phase=="player_input","low mp "+s._quick_message)
		await _snap("short")
		await _key(KEY_6)
		await _check(u.mp==mini(mp+35,u.max_mp) and GameState.get_item_count("huiqi_pill")==before-1,"pill")
		print("DAWN LOW AND 6 PASS ",mp," -> ",u.mp)
		used[6] = true
		return true
	return false

func _wear_weapon(family: String, label: String) -> void:
	await _key(KEY_TAB)
	await _press("装备")
	if tree.current_scene.hud.menu_modal.selected_char_id!="lin_qingyun":
		await _press(GameState.get_protagonist_name()+"·出")
	await _frames(6)
	await _snap("bag_"+family)
	await _row(label,MOUSE_BUTTON_RIGHT)
	await _press("换上")
	await _key(KEY_ESCAPE)
	await _frames(6)
	await _check(tree.current_scene.player.visual.weapon_art==family,"weapon "+family)
	await _snap("worn_"+family)

func _prepare() -> void:
	if GameState.current_scene=="overworld_map":
		await _gate("huaiyin_town")
		await _scene("huaiyin_town")
	if GameState.current_scene=="huaiyin_town" and GameState.quest_stage<2:
		await _snap("street")
		if GameState.quest_stage==0:
			await _visit("elder_zhou")
			await _choose("zhou_accept_benevolent")
			await _close_lines()
		if not GameState.world_flags.has("bowl_tags"):
			await _visit("five_bowls")
			await _choose("tags_accept")
			await _close_lines()
		await _visit("enter_potter","gate")
		await _scene("huaiyin_potter_yard")
		await _snap("yard")
		await _visit("exit_to_town")
		await _scene("huaiyin_town")
		await _visit("enter_tavern")
		await _scene("zuiyue_tavern")
	if GameState.current_scene=="zuiyue_tavern":
		if GameState.quest_stage<2:
			await _visit("xu_chu")
			await _choose("route_assault")
			await _close_lines()
		await _key(KEY_TAB)
		await _press("技能")
		await _node("jifeng_combo")
		await _snap("combo")
		await _press("全图")
		await _snap("overview")
		await _node("willow_shot")
		await _press("许褚·出")
		await _check(tree.current_scene.hud.menu_modal._chart.statuses.willow_shot=="restricted","school")
		await _snap("restricted")
		await _node("yunbu_step")
		if "yunbu_step" not in GameState.party.xu_chu.learned_skills:
			await _press("研习 · 80")
			await _press("装配")
			await _press("卸下")
		await _check(GameState.party.xu_chu.equipped_movement=="","unwear")
		await _press(GameState.get_protagonist_name()+"·出")
		await _key(KEY_ESCAPE)
		await _visit("exit_to_town")
		await _scene("huaiyin_town")
	if GameState.current_scene=="huaiyin_town" and not GameState.has_item("huiqi_pill"):
		await _visit("enter_shop")
		await _scene("huaiyin_shop_interior")
	if GameState.current_scene=="huaiyin_shop_interior":
		await _visit("merchant_chen")
		await _choose("wares")
		await _choose("buy_huiqi")
		await _close_lines()
		await _check(GameState.has_item("huiqi_pill") and not GameState.has_met("bookseller_zhou"),"provisions")
		await _visit("exit_shop")
		await _scene("huaiyin_town")
	if GameState.current_scene=="huaiyin_town" and GameState.party.lin_qingyun.weapon!="forge_bow":
		await _visit("enter_forge")
		await _scene("huaiyin_forge_interior")
	if GameState.current_scene=="huaiyin_forge_interior":
		await _visit("forge_master")
		await _choose("forge_goods")
		await _choose("forge_bow")
		await _wear_weapon("bow","桑木弓")
		await _key(KEY_TAB)
		await _press("技能")
		await _node("willow_shot")
		await _press("研习 · 55")
		await _press("装配")
		await _press("战斗快捷")
		await _option("恢复本页默认")
		await _option("9　主动三")
		await _option("穿柳箭")
		await _option("7　休息")
		await _option("奇门缓行")
		await _key(KEY_ESCAPE)
		await _node("qimen_slow")
		await _press("卸下")
		await _key(KEY_ESCAPE)
		await _visit("exit_forge")
		await _scene("huaiyin_town")
	if GameState.current_scene=="huaiyin_town":
		await _visit("go_gudu_battle")
		await _scene("gudu_ford")

func _route() -> void:
	if GameState.quest_stage<3:
		await _prepare()
	if GameState.current_scene=="gudu_ford":
		var f := GameState.world_flags
		await _check(tree.current_scene.player.visual.weapon_art=="bow","persistent bow")
		if f.get("ford_west","")=="splint" and f.get("ford_rescue_pending",false):
			await _check(tree.current_scene._cart.visible and tree.current_scene._cart_floor in tree.current_scene.obstacle_polygons,"physical cart")
			await _check(GameState.party.xu_chu.equipped_movement=="","movement reload")
			await _key(KEY_F1)
			await _text_search("石生","person.cartman_shisheng")
			await _check("断桨" in Preferences.overlay.index["person.cartman_shisheng"].body,"memoir")
			await _snap("memoir")
			await _key(KEY_ESCAPE)
			await _snap("restored")
			print("DAWN RESUME PASS")
		await _ford()
		if "--pause-west" in args:
			return
	if GameState.quest_stage==3:
		var money := GameState.gold
		await _visit("elder_zhou")
		await _close_lines()
		await _check(GameState.quest_stage==4 and GameState.gold==money+220 and GameState.world_flags.bowl_tags=="home","report")
		await _visit("elder_zhou")
		await _close_lines()
		if tree.current_scene.dialogue.is_open():
			await _key(KEY_ESCAPE)
		await _check(GameState.gold==money+220,"repeat report")
		await _key(KEY_J)
		await _press("已完成")
		await _snap("home")
		await _key(KEY_ESCAPE)
		print("DAWN RETURN PASS")
	if GameState.current_scene=="huaiyin_town":
		await _visit("enter_forge")
		await _scene("huaiyin_forge_interior")
	for arm in ["spear","saber","hammer"]:
		await _visit("forge_master")
		await _choose("forge_goods")
		await _choose("forge_"+arm)
		await _wear_weapon(arm, DataRegistry.get_item("forge_"+arm).name)
	await _wear_weapon("sword","青锋游侠剑")
	print("DAWN ROUTE PASS")
