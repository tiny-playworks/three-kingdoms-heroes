extends "res://tests/run_e2e_round57.gd"

const CAP := "res://.godot/r58-health/"

func _ready() -> void:
	tree = get_tree()
	process_mode = Node.PROCESS_MODE_ALWAYS
	if "--r58-isolated" not in OS.get_cmdline_user_args() or not OS.get_environment("APPDATA").ends_with("r58-health"):
		tree.quit(2)
		return
	GameState.save_dir_override = CAP + ("delivery" if "--delivery" in OS.get_cmdline_user_args() else "slots")
	origin = Time.get_ticks_msec()
	_run.call_deferred()

func _snap(label: String) -> void:
	if captured.has(label):
		return
	captured[label] = true
	await _frames(3)
	await RenderingServer.frame_post_draw
	var err := get_viewport().get_texture().get_image().save_webp(CAP + label + ".webp", false, 0.9)
	print("R58 ", label, " ", GameState.current_scene, " stage=", GameState.quest_stage, " silver=",GameState.gold, " capture=", err)

func _stop(why: String) -> void:
	print("R58 BLOCKED ", why)
	await _snap("blocked")
	tree.quit(1)
	await tree.create_timer(30).timeout

func _option(caption: String) -> void:
	await _frames()
	await _check(is_instance_valid(Preferences.overlay),"missing overlay "+caption)
	for btn in Preferences.overlay.find_children("*","Button",true,false):
		if btn.is_visible_in_tree() and btn.text == caption and not btn.disabled:
			await _button(btn)
			return
	await _stop("option "+caption)

func _hover(p: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = p
	motion.global_position = p
	get_viewport().push_input(motion,true)
	await _frames(4)
	print("pointer ",p," kind ",GamePointer.kind," shown ", GamePointer.icon.visible)
	await _check(GamePointer.icon.visible and Input.mouse_mode == Input.MOUSE_MODE_HIDDEN,"system cursor")

func _config() -> void:
	await _hover(Vector2(630,640))
	await _snap("title")
	await _press("系统设置")
	await _option("恢复本页默认")
	await _snap("screen")
	await _option("即时跟随")
	await _option("锐利 · 最近邻")
	await _option("声音")
	await _frames()
	var slider: HSlider = Preferences.overlay.find_children("*","HSlider",true,false)[0]
	await _button(slider)
	await _snap("audio")
	await _check(Preferences.options.master < 70 and AudioServer.get_bus_volume_db(0) < -2,"mixer")
	await _option("操作键位")
	await _option("恢复本页默认")
	await _option("E")
	await _key(KEY_W)
	await _snap("conflict")
	await _check("冲突" in Preferences.overlay.note.text and Preferences.keys.interact == KEY_E,"conflict")
	await _option("E")
	await _key(KEY_F)
	await _check(Preferences.keys.interact == KEY_F,"rebind")
	await _option("战斗快捷")
	await _option("9　主动三")
	await _option("清除")
	await _check(Preferences.binding("lin_qingyun",8) == "","clear")
	await _option("恢复本页默认")
	await _key(KEY_ESCAPE)
	await _press("帮助 · 寻英志")
	await _snap("guide")
	await _check(Preferences.overlay.volumes.size()==8 and not Preferences.overlay.index.has("person.xu_chu"),"knowledge boundary")
	await _option("收藏")
	await _option("最近")
	await _key(KEY_ESCAPE)
	print("R58 CONFIG PASS")

func _restart() -> void:
	await _check(Preferences.keys.interact == KEY_F and not Preferences.options.smooth and not Preferences.options.camera and Preferences.options.master == 50,"cold config")
	await _key(KEY_F1)
	await _option("人物传记")
	await _check(Preferences.overlay.results.is_empty(),"title leaks")
	await _key(KEY_ESCAPE)
	await _press("系统设置")
	await _option("恢复本页默认")
	await _option("声音")
	await _option("恢复本页默认")
	await _key(KEY_ESCAPE)
	print("R58 RESTART PASS")

func _step(at: Vector2) -> void:
	var s = tree.current_scene
	await _click(s.get_canvas_transform()*at)
	await _frames(56)
	print("step ",s.player.position," -> ",at)

func _valley() -> void:
	var s = tree.current_scene
	var scroll := Vector2(800,176)
	await _step(Vector2(1090,604))
	await _step(Vector2(1074,400))
	await _hover(s.get_canvas_transform()*scroll)
	await _snap("bamboo_far")
	await _check(GamePointer.kind=="treasure","bamboo hover")
	await _click(s.get_canvas_transform()*scroll)
	await _check(not GameState.has_item("star_rubbing_1"),"remote grant")
	await _frames(88)
	print("approach ",s.player.position)
	await _check(not GameState.has_item("star_rubbing_1"),"auto grant")
	await _hover(s.get_canvas_transform()*(scroll+Vector2(64,0)))
	await _check(GamePointer.kind not in ["pickup","treasure"],"overreach")
	await _hover(s.get_canvas_transform()*scroll)
	await _snap("bamboo_near")
	await _check(GamePointer.kind=="pickup","near hover")
	await _click(s.get_canvas_transform()*scroll)
	await _close_lines()
	await _check(GameState.get_item_count("star_rubbing_1")==1,"pickup")
	await _hover(s.get_canvas_transform()*scroll)
	await _check(GamePointer.kind not in ["pickup","treasure"],"spent")
	await _snap("bamboo_spent")
	await _key(KEY_ESCAPE)
	await _press("系统")
	await _press("系统设置")
	await _option("操作键位")
	if Preferences.keys.interact == KEY_F:
		await _option("恢复本页默认")
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	await _step(Vector2(1005,307))
	await _step(Vector2(1082,557))
	await _step(Vector2(1090,604))
	await _visit("exit_to_overworld")
	await _scene("overworld_map")
	await _hover(Vector2(502,406))
	await _snap("roads")
	print("R58 VALLEY PASS")

func _town() -> void:
	if GameState.current_scene == "overworld_map":
		await _gate("huaiyin_town")
		await _scene("huaiyin_town")
	if GameState.quest_stage == 0:
		await _snap("street")
		await _visit("elder_zhou","bowls")
		await _choose("zhou_accept_benevolent")
		await _close_lines()
	if GameState.quest_stage == 1 and GameState.current_scene == "huaiyin_town":
		if not GameState.world_flags.has("bowl_tags"):
			await _visit("five_bowls")
			await _choose("tags_accept")
			await _close_lines()
		await _key(KEY_J)
		await _snap("current")
		await _press("追踪此事")
		await _key(KEY_ESCAPE)
		await _frames(14)
		await _check(tree.current_scene.hud._lead.visible,"tracking")
		await _key(KEY_Q)
		await _key(KEY_F1)
		await _option("人物传记")
		await _snap("known")
		await _check(Preferences.overlay.index.has("person.elder_zhou") and not Preferences.overlay.index.has("person.xu_chu"),"met")
		await _key(KEY_ESCAPE)
		await _visit("enter_tavern","road")
		await _scene("zuiyue_tavern")
	if GameState.quest_stage == 1:
		await _visit("liu_erniang","tavern")
		await _choose("liu_talk")
		await _choose("take_herbal_wine")
		await _visit("wagon_table")
		await _choose("model_hold")
		await _close_lines()
		await _visit("xu_chu")
		await _choose("route_diplomacy")
		await _close_lines()
		await _check(GameState.quest_stage==2 and GameState.has_hero("xu_chu"),"recruit")
	print("R58 TOWN PASS")

func _node(sid: String) -> void:
	var menu = tree.current_scene.hud.menu_modal
	await _frames(5)
	if menu._chart.focus != "" and not menu._chart.route.has(sid):
		await _press(menu._chart.branches[sid])
	var at: Vector2 = menu._chart.global_position + menu._chart.position_of(sid)
	await _check(menu._chart.get_global_rect().has_point(at),"chart aim "+sid+" "+str(at))
	await _click(at)
	await _check(menu._selected_skill_id==sid,"select "+sid)

func _study() -> void:
	var menu = tree.current_scene.hud.menu_modal
	var hero: Dictionary = GameState.party.lin_qingyun
	var xu: Dictionary = GameState.party.xu_chu
	await _key(KEY_F1)
	await _option("人物传记")
	await _check("person.xu_chu" in Preferences.overlay.index,"Xu biography")
	await _check(Preferences.overlay.current=="person.xu_chu","first biography")
	await _option("收入收藏")
	await _snap("biography")
	await _key(KEY_ESCAPE)
	await _key(KEY_TAB)
	await _press("技能")
	await _snap("chart")
	await _node("jifeng_combo")
	await _snap("combo")
	await _check(menu._chart.statuses.jifeng_combo=="locked","missing movement")
	await _node("willow_shot")
	await _check(menu._chart.statuses.willow_shot=="locked","Lin bow needs weapon")
	await _press("许褚·出")
	await _snap("restricted")
	await _check(menu._selected_skill_id=="willow_shot" and menu._chart.statuses.willow_shot=="restricted","Xu no bow")
	await _node("yunbu_step")
	var before: int = hero.jp
	var paid: int = xu.jp
	if "yunbu_step" not in xu.learned_skills:
		await _press("研习 · 80")
		await _check(xu.jp == paid-80 and hero.jp==before and "yunbu_step" in xu.learned_skills,"pay owner")
		await _press("装配")
	await _check(xu.equipped_movement=="yunbu_step","equip")
	await _press(hero.name+"·出")
	await _node("jifeng_combo")
	await _press("物品")
	await _press("技能")
	await _frames()
	var ev := SkillTree.evaluate_node(hero,"jifeng_combo",GameState.world_flags,GameState.inventory)
	await _check("yunbu_step" in ev.missing_prereqs and menu._chart.statuses.jifeng_combo=="locked","tab leaked prerequisites")
	await _click(menu._chart.get_global_rect().get_center(),MOUSE_BUTTON_WHEEL_UP)
	await _check(menu._chart.zoom>1,"zoom")
	await _snap("zoom")
	await _press("战斗快捷")
	await _option("恢复本页默认")
	await _option("9　主动三")
	await _option(Preferences.caption("chuanyun_sword"))
	await _snap("quick")
	await _check(Preferences.binding(hero.id,8)=="chuanyun_sword" and Preferences.binding(xu.id,8)=="slot3","quick ownership")
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	print("R58 STUDY PASS")

func _district() -> void:
	if GameState.current_scene == "zuiyue_tavern":
		await _visit("exit_to_town")
		await _scene("huaiyin_town")
	if "--shop" not in OS.get_cmdline_user_args():
		await _key(KEY_M)
		await _snap("map")
		await _key(KEY_M)
		await _visit("enter_potter","gate")
		await _scene("huaiyin_potter_yard")
		await _snap("yard")
		await _visit("exit_to_town")
		await _scene("huaiyin_town")
	await _visit("enter_shop","apothecary")
	await _scene("huaiyin_shop_interior")
	print("shop transform ",tree.current_scene.get_canvas_transform())
	await _snap("shop")
	var s = tree.current_scene
	var curio := Vector2(735,365)
	await _hover(s.get_canvas_transform()*curio)
	await _check(GamePointer.kind=="treasure","counter aim")
	await _click(s.get_canvas_transform()*curio)
	await _frames(66)
	await _check(not GameState.has_item("star_rubbing_2"),"remote counter")
	await _hover(s.get_canvas_transform()*curio)
	await _snap("scrolls")
	await _check(GamePointer.kind=="pickup","counter approach")
	await _click(s.get_canvas_transform()*curio)
	await _choose("riddle_tianxuan")
	await _close_lines()
	await _check(GameState.has_item("star_rubbing_2"),"counter claim")
	await _visit("merchant_chen")
	await _choose("wares")
	await _choose("open_trade_huaiyin")
	await _choose("trade_close")
	await _key(KEY_J)
	await _press("跨城行商志")
	await _snap("prices")
	await _check(GameState.world_flags.quotes.size()>=3,"quotes")
	await _key(KEY_ESCAPE)
	await _visit("exit_shop")
	await _scene("huaiyin_town")
	await _visit("go_gudu_battle","highroad")
	await _scene("gudu_ford")
	print("R58 DISTRICT PASS")

func _check_supplies(_s, _u: Dictionary, _used: Dictionary) -> bool:
	return false

func _fight() -> void:
	var s = tree.current_scene
	var used := {}
	var bow_route := "--delivery" in OS.get_cmdline_user_args()
	var checked_bow := false
	var turns := 0
	for tick in 1700:
		if s._dialogue.is_open():
			await _advance(s._dialogue)
		elif s.battle_phase == "victory":
			await _snap("victory")
			print("R58 BATTLE used ",used)
			await _press("回渡口")
			return
		elif s.battle_phase == "defeat":
			await _stop("defeat")
		elif s.battle_phase == "player_input":
			var u: Dictionary = s.current_unit
			if await _check_supplies(s,u,used):
				continue
			if bow_route and u.uid == "lin_qingyun" and not checked_bow:
				await _key(KEY_2)
				await _check("需持剑" in s._quick_message and s.input_mode != "target_select","wrong weapon")
				await _key(KEY_M)
				await _check(s.minimap_collapsed,"battle map")
				await _key(KEY_9)
				await _check(s.input_mode=="target_select" and s.selected_skill_id=="willow_shot","bow hotkey")
				await _snap("bow_target")
				checked_bow = true
				if not s._legal_targets().is_empty():
					await _key(KEY_ENTER)
					continue
				await _key(KEY_ESCAPE)
			if not bow_route and not used.has(1):
				await _hover(s.cell_to_screen(u.cell))
				await _snap("battle")
				var count := GameState.get_item_count("jinchuang_balm")
				await _key(KEY_4)
				await _check(GameState.get_item_count("jinchuang_balm")==count and "已满" in s._quick_message,"full bag")
				await _key(KEY_1)
				await _check(s.input_mode=="target_select" and s.selected_skill_id=="basic_attack","attack")
				await _key(KEY_ESCAPE)
				await _check(s.input_mode=="submenu_skill","cancel")
				await _key(KEY_8)
				await _check(s.battle_phase!="player_input","wait")
				used[1] = true
				used[8] = true
				continue
			if not bow_route and not used.has(7):
				await _key(KEY_7)
				await _check(s.battle_phase!="player_input","rest")
				used[7] = true
				continue
			var best := -999
			var dest: Vector2i = u.cell
			for c in s.reachable_cells:
				if s._pointer_cell(s.cell_to_screen(c)) != c:
					continue
				var reach := 99
				var crowd := 0
				for enemy in s.units:
					if enemy.team != "enemy" or not enemy.alive:
						continue
					var dist := BattleAI.manhattan(c,enemy.cell)
					reach = mini(reach,dist)
					if dist <= 2:
						crowd += 1
				var score: int = -12*reach - s.reachable_cells[c]
				if u.uid == "xu_chu" and u.mp >= 16:
					score += 20*crowd
				if score > best:
					best = score
					dest = c
			if s.moved_steps_this_turn == 0 and dest != u.cell and s.input_mode == "move_select":
				await _cell(s,dest)
				await _frames(12)
				continue
			print("R58 turn ",u.uid," ",u.hp," ",u.mp," ",u.cell)
			if (not used.has(4) or u.hp < 59) and u.hp < u.max_hp and GameState.has_item("jinchuang_balm"):
				var count := GameState.get_item_count("jinchuang_balm")
				var hp: int = u.hp
				await _key(KEY_4)
				await _check(GameState.get_item_count("jinchuang_balm")==count-1 and u.hp > hp,"healing")
				used[4] = true
				continue
			var hit := false
			for number in ([3,2,1] if u.uid == "xu_chu" else [9,3,1]):
				var sid := Preferences.resolved(u.uid,number-1,u.equipped_active)
				var sk := DataRegistry.get_skill(sid)
				if sk.is_empty() or (sid!="basic_attack" and sid not in u.equipped_active) or sk.mp_cost > u.mp:
					continue
				if sk.target_type=="self_aoe" and s._skill_targets(s.units,u,sk,u.cell).size() < 2:
					continue
				await _key(KEY_0+number)
				await _check(s.input_mode=="target_select" and s.selected_skill_id==sid,"quick "+sid)
				if sk.target_type=="self_aoe":
					await _key(KEY_ENTER)
					hit = true
				else:
					var victim := {}
					for cell in s._legal_targets():
						var unit: Dictionary = s._get_unit_at_cell(cell)
						if not unit.is_empty() and unit.team == "enemy" and (victim.is_empty() or unit.hp < victim.hp):
							victim = unit
					if not victim.is_empty():
						await _snap("target")
						await _cell(s,victim.cell)
						hit = true
				if hit:
					print("R58 fired ",number," ",sid)
					used[number] = true
					break
				await _key(KEY_ESCAPE)
			if not hit:
				await _key(KEY_8)
			turns += 1
			await _check(turns < 70,"battle stalled")
		await _frames(4)
	await _stop("timeout")

func _ford() -> void:
	var f := GameState.world_flags
	if GameState.quest_stage == 2:
		if "--save-tags" in OS.get_cmdline_user_args() and f.get("bowl_tags","")=="asked":
			await _visit("hut")
			await _choose("tags_pick")
			await _check(f.bowl_tags=="taken","tags")
		await _visit("tiezhua_xiong","ford")
		await _choose("rescue")
		await _scene("gudu_battle")
		await _fight()
		await _scene("gudu_ford")
		await _check(GameState.quest_stage==3 and GameState.claimed_rewards.has("gudu_battle_victory"),"settle")
	await _close_lines()
	if f.get("ford_rescue_pending",false):
		if not f.has("ford_west"):
			await _visit("cartman_shisheng","west")
			await _choose("splint")
			await _close_lines()
			await _check(f.has("ford_west"),"west")
			await _snap("seated")
			if "--pause-west" in OS.get_cmdline_user_args():
				print("R58 MIDPOINT PASS")
				return
		if not f.has("ford_east"):
			await _visit("cartman_alu","east")
			await _choose("rein")
			await _close_lines()
			await _check(not f.has("ford_east"),"retry")
			await _visit("cartman_alu")
			await _choose("lift")
			await _close_lines()
		await _snap("lifted")
		await _visit("heer")
		await _choose("send_home")
		await _close_lines()
		await _check(f.ford_counted and not f.has("ford_rescue_pending"),"count")
		await _snap("departed")
	await _visit("town","homebound")
	await _scene("huaiyin_town")

func _home() -> void:
	var f := GameState.world_flags
	if GameState.quest_stage == 3:
		var money := GameState.gold
		await _visit("elder_zhou","full")
		await _close_lines()
		await _check(GameState.quest_stage==4 and GameState.gold==money+220,"report")
		await _visit("elder_zhou")
		await _close_lines()
		if tree.current_scene.dialogue.is_open():
			await _key(KEY_ESCAPE)
		await _check(GameState.gold==money+220,"repeat reward")
	await _key(KEY_J)
	await _press("已完成")
	await _snap("done")
	await _press("已失败")
	await _snap("failed")
	var log := preload("res://scripts/systems/journey_log.gd").entries()
	await _check(log.grain.state=="done" and log.tags.state==("done" if f.bowl_tags=="home" else "failed"),"log")
	await _key(KEY_ESCAPE)
	if not f.has("axle_return"):
		await _visit("axle")
		await _choose("axle_take")
		await _close_lines()
	if f.axle_return == "asked":
		if GameState.current_scene=="huaiyin_town":
			await _visit("enter_forge")
			await _scene("huaiyin_forge_interior")
		await _visit("forge_master","rubbing")
		await _close_lines()
	if GameState.current_scene=="huaiyin_forge_interior":
		await _visit("exit_forge")
		await _scene("huaiyin_town")
	if f.axle_return=="measured":
		await _visit("axle")
		await _choose("axle_finish")
		await _close_lines()
	await _check(f.axle_return=="home","axle")
	var hero: Dictionary = GameState.party.lin_qingyun
	if not GameState.has_item("jixing_scroll"):
		await _visit("shrine_scroll","shrine")
		await _close_lines()
	await _check(GameState.get_item_count("jixing_scroll")==1 and "jifeng_combo" not in hero.learned_skills,"bypass")
	if "yunbu_step" not in hero.learned_skills:
		await _key(KEY_TAB)
		await _press("技能")
		var initial: int = hero.jp
		await _node("jifeng_combo")
		await _check(tree.current_scene.hud.menu_modal._chart.statuses.jifeng_combo=="locked","cross unlock")
		await _node("yunbu_step")
		await _press("研习 · 80")
		await _node("jifeng_combo")
		await _snap("qualified")
		await _press("研习 · 70")
		await _check(hero.jp == initial-150 and "jifeng_combo" in hero.learned_skills and "jifeng_combo" not in GameState.party.xu_chu.learned_skills,"combo cost")
		await _press("装配")
		await _snap("learned")
		await _check("jifeng_combo" in hero.equipped_active,"combo slot")
		await _key(KEY_ESCAPE)
	print("R58 END stage=",GameState.quest_stage," tags=",f.bowl_tags," axle=",f.axle_return," hero JP=",hero.jp)

func _text_search(term: String, id: String) -> void:
	var book = Preferences.overlay
	await _button(book.search)
	get_viewport().push_text_input(term)
	await _frames(8)
	await _check(book.search.text==term and ((id in book.results) if not id.is_empty() else book.results.is_empty()),"search "+term)

func _forge() -> void:
	var hero: Dictionary = GameState.party.lin_qingyun
	var before: int = GameState.gold
	await _key(KEY_F1)
	await _option("收藏")
	await _check(Preferences.overlay.current=="person.xu_chu","favorite reload")
	await _text_search("赵云","")
	await _snap("no_leak")
	await _option("九州势力与地理")
	await _text_search("槐荫归车","ford_memory")
	await _snap("history")
	await _key(KEY_ESCAPE)
	await _visit("enter_forge")
	await _scene("huaiyin_forge_interior")
	await _visit("forge_master")
	await _choose("forge_goods")
	await _choose("forge_bow")
	await _check(GameState.gold==before-72 and GameState.has_item("forge_bow"),"buy bow")
	await _key(KEY_TAB)
	await _press("装备")
	await _row("桑木弓",MOUSE_BUTTON_RIGHT)
	await _press("查阅寻英志")
	await _snap("bow_page")
	await _check(Preferences.overlay.current=="item.forge_bow","item link")
	await _key(KEY_ESCAPE)
	await _row("桑木弓",MOUSE_BUTTON_RIGHT)
	await _press("换上")
	await _check(hero.weapon=="forge_bow","bow worn")
	await _press("技能")
	await _node("willow_shot")
	await _snap("bow_train")
	await _check(tree.current_scene.hud.menu_modal._chart.statuses.willow_shot=="learnable","armed")
	var balance: int = hero.jp
	await _press("研习 · 55")
	await _press("装配")
	await _check(hero.jp==balance-55 and "willow_shot" in hero.equipped_active,"bow acquired")
	await _node("willow_shot_2")
	await _snap("bow_upgrade")
	await _check(SkillTree.weapon_reason(hero,DataRegistry.get_skill("chuanyun_sword"))!="" and SkillTree.weapon_reason(hero,DataRegistry.get_skill("willow_shot"))=="","weapon gate")
	await _press("研习须知")
	await _check(Preferences.overlay.current=="study","manual jump")
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	print("R58 FORGE PASS")

func _key(key: Key) -> void:
	# The shared R57 walking driver asks to interact by its original E key.
	await super._key(Preferences.keys.interact if key==KEY_E else key)

func _delivery_start() -> void:
	await _press("系统设置")
	await _option("1024×576")
	await _frames(8)
	await _check(get_window().size==Vector2i(1024,576),"resolution")
	await _snap("resized")
	await _option("恢复本页默认")
	await _frames(8)
	await _check(get_window().size==Vector2i(1280,720),"restore")
	await _option("操作键位")
	await _option("恢复本页默认")
	await _option("E")
	await _key(KEY_F)
	await _key(KEY_ESCAPE)
	await _key(KEY_F1)
	await _text_search("赵云","")
	await _check(not Preferences.overlay.index.has("guandu"),"starting world")
	await _option("操作指南")
	await _option("· 叩门与交谈")
	await _snap("rebound")
	await _check("按 F" in Preferences.overlay.index.talk.body,"guide rebind")
	await _key(KEY_ESCAPE)

func _delivery_route() -> void:
	if GameState.current_scene=="cloud_valley_observatory":
		await _step(Vector2(1090,604))
		await _visit("exit_to_overworld")
		await _scene("overworld_map")
	if GameState.current_scene=="overworld_map":
		await _key(KEY_M)
		await _frames(28)
		await _check(tree.current_scene.overview_mode,"atlas")
		await _key(KEY_ESCAPE)
		await _frames(28)
		await _check(not tree.current_scene.overview_mode,"return")
		await _gate("huaiyin_town")
		await _scene("huaiyin_town")
		await _check(Preferences.keys.interact==KEY_F,"map remap")
		await _key(KEY_ESCAPE)
		await _press("系统")
		await _press("系统设置")
		await _option("操作键位")
		await _option("恢复本页默认")
		await _key(KEY_ESCAPE)
		await _key(KEY_ESCAPE)
		print("R58 DISPLAY MAP REMAP PASS")
	var f := GameState.world_flags
	if GameState.quest_stage<2:
		if GameState.current_scene=="huaiyin_town":
			if not f.has("bowl_tags"):
				await _visit("five_bowls")
				await _choose("tags_accept")
			await _visit("enter_tavern")
			await _scene("zuiyue_tavern")
		await _visit("xu_chu")
		await _choose("route_assault")
		await _close_lines()
	if GameState.current_scene=="zuiyue_tavern":
		await _visit("exit_to_town")
		await _scene("huaiyin_town")
	if GameState.current_scene=="huaiyin_town" and GameState.quest_stage==2:
		await _visit("enter_forge")
		await _scene("huaiyin_forge_interior")
		await _visit("forge_master")
		await _choose("forge_goods")
		await _choose("forge_bow")
		await _key(KEY_TAB)
		await _press("装备")
		await _row("桑木弓",MOUSE_BUTTON_RIGHT)
		await _press("换上")
		await _press("技能")
		await _node("willow_shot")
		await _press("研习 · 55")
		await _press("装配")
		await _press("战斗快捷")
		await _option("恢复本页默认")
		await _option("9　主动三")
		await _option("穿柳箭")
		await _key(KEY_ESCAPE)
		await _key(KEY_ESCAPE)
		await _visit("exit_forge")
		await _scene("huaiyin_town")
		await _visit("go_gudu_battle")
		await _scene("gudu_ford")
	if GameState.quest_stage==2:
		if f.bowl_tags=="asked":
			await _visit("hut")
			await _choose("tags_pick")
			await _check(f.bowl_tags=="taken","hut")
		await _visit("tiezhua_xiong")
		await _choose("rescue")
		await _scene("gudu_battle")
		await _fight()
		await _scene("gudu_ford")
	if GameState.current_scene=="gudu_ford":
		await _close_lines()
		await _visit("town")
		await _choose("delegate_town")
		await _scene("huaiyin_town")
	if GameState.quest_stage==3:
		await _visit("elder_zhou")
		await _close_lines()
	await _check(GameState.quest_stage==4 and f.bowl_tags=="home" and not f.ford_counted,"tags home")
	await _key(KEY_J)
	await _press("已完成")
	await _snap("delivered")
	print("R58 DELIVERY PASS")

func _run() -> void:
	reparent(tree.root)
	await _frames(15)
	var args := OS.get_cmdline_user_args()
	if "--prefs-only" in args:
		await _config()
		await AudioManager.quit_game()
		return
	if "--resume" in args:
		await _button(tree.current_scene._btn_cont)
		await _frames(32)
		print("R58 reload ",GameState.current_scene," stage=",GameState.quest_stage)
		if GameState.quest_stage==3 and GameState.current_scene=="gudu_ford" and GameState.world_flags.has("ford_west"):
			await _check("person.lin_qingyun" in GameState.world_flags.reading.reads,"reading retained")
			await _key(KEY_F1)
			await _option("人物传记")
			if not "person.xu_chu" in GameState.world_flags.reading.stars:
				await _option("收入收藏")
			await _key(KEY_ESCAPE)
			await _key(KEY_J)
			await _snap("resumed")
			await _key(KEY_ESCAPE)
	else:
		if "--delivery" in args:
			await _delivery_start()
		if "--check-settings" in args:
			await _restart()
		await _press("启程入世")
		await _press("确认入世")
		await _scene("opening_sequence")
		await _key(KEY_ESCAPE)
		await _scene("cloud_valley_observatory")
		await _choose("cv_q_wisdom")
		await _close_lines()
	if "--delivery" in args:
		await _delivery_route()
		await AudioManager.quit_game()
		return
	if "--forge-only" in args:
		await _forge()
		await AudioManager.quit_game()
		return
	if GameState.current_scene == "cloud_valley_observatory":
		await _valley()
	if GameState.quest_stage < 2:
		await _town()
	if GameState.quest_stage == 2 and GameState.current_scene != "gudu_ford":
		if "--shop" in args:
			await _check(Preferences.binding("lin_qingyun",8)=="chuanyun_sword","quick reload")
			await _key(KEY_TAB)
			await _press("技能")
			await _press("许褚·出")
			await _node("yunbu_step")
			await _press("研习 · 80")
			await _press("装配")
			await _key(KEY_ESCAPE)
		else:
			await _study()
		await _district()
	if GameState.current_scene=="gudu_ford":
		await _ford()
	if GameState.quest_stage >= 3 and GameState.current_scene!="gudu_ford":
		await _home()
	await AudioManager.quit_game()
