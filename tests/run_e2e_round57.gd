extends Node

# Live input only. Read scene geometry to aim clicks and inspect results.
const OUT := "res://.godot/r57-health/"
var tree: SceneTree
var captured := {}
var origin := 0

func _ready() -> void:
	tree = get_tree()
	if "--r57-isolated" not in OS.get_cmdline_user_args() or not OS.get_environment("APPDATA").ends_with("r57-health"):
		tree.quit(2)
		return
	GameState.save_dir_override = OUT + "slots"
	origin = Time.get_ticks_msec()
	_run.call_deferred()

func _frames(n := 4) -> void:
	for i in n:
		await tree.process_frame

func _snap(label: String) -> void:
	if captured.has(label):
		return
	captured[label] = true
	await _frames(3)
	await RenderingServer.frame_post_draw
	var err := get_viewport().get_texture().get_image().save_webp(OUT + label + ".webp", false, 0.9)
	print("R57 ", label, " ", GameState.current_scene, " stage=", GameState.quest_stage, " silver=",GameState.gold, " capture=", err)

func _stop(why: String) -> void:
	print("R57 BLOCKED ", why)
	await _snap("blocked")
	tree.quit(1)
	await tree.create_timer(30).timeout

func _check(ok: bool, msg: String) -> void:
	if not ok:
		await _stop(msg)

func _key(key: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		await _frames(2)

func _click(p: Vector2, btn := MOUSE_BUTTON_LEFT) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = p
	motion.global_position = p
	get_viewport().push_input(motion,true)
	await _frames(1)
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = p
		e.global_position = p
		e.button_index = btn
		e.pressed = down
		get_viewport().push_input(e,true)
		await _frames(2)

func _button(ctrl: Control) -> void:
	await _frames(3)
	await _check(ctrl.is_visible_in_tree(), "hidden button "+str(ctrl))
	await _click(ctrl.get_global_rect().get_center())

func _press(caption: String) -> void:
	await _frames()
	for button in tree.current_scene.find_children("*","Button",true,false):
		if button.is_visible_in_tree() and caption in button.text and not button.disabled:
			await _button(button)
			return
	await _stop("no button " + caption)

func _scene(id: String) -> void:
	for i in 130:
		var s := tree.current_scene
		if s and s.scene_file_path.ends_with("/"+id+".tscn"):
			await _frames(14)
			return
		await _frames(1)
	await _stop("expected scene " + id + " got " + str(tree.current_scene))

func _advance(d) -> void:
	for n in 28:
		if not is_instance_valid(d) or not d.is_open() or d._waiting_choice:
			return
		await _key(KEY_SPACE)
	await _stop("dialogue stalled")

func _choose(id: String) -> void:
	var d = tree.current_scene.dialogue
	await _advance(d)
	for button in d._choices_box.get_children():
		if button.get_meta("choice_id","") == id and button.is_visible_in_tree():
			await _button(button)
			return
	await _stop("no choice "+id+" "+d._text_label.get_parsed_text())

func _close_lines() -> void:
	await _advance(tree.current_scene.dialogue)

func _gate(id: String) -> void:
	var s = tree.current_scene
	var pos: Vector2 = WorldRegistry.get_accessible_node(id).gate_pos
	for i in 60:
		if s.dialogue.is_open():
			await _choose("enc_bribe")
			await _advance(s.dialogue)
			continue
		if s._nearby_gate().get("id","") == id:
			await _key(KEY_E)
			return
		var path = s._path_to(pos)
		await _check(not path.is_empty(),"no route to "+id)
		var view: Transform2D = s.get_canvas_transform()
		var aim := view * Vector2(path[0])
		await _click(view*s.player.position + (aim-view*s.player.position).limit_length(270))
		for frame in 90:
			if s.dialogue.is_open() or s._walk_path.is_empty():
				break
			await _frames(1)
		await _frames(6)
	await _stop("gate " + id + " at "+str(s.player.position))

func _visit(id: String, photo := "") -> void:
	var s = tree.current_scene
	var target := Vector2(-1,-1)
	var approach := target
	for door in s.portals:
		if door.id == id:
			target = door.get("landing",door.rect.get_center())
			approach = target
	for it in s.interactables:
		if it.id == id:
			target = it.get("aim",it.pos if it.node == null else it.pos-Vector2(0,35))
			approach = s._approach_point(it)
	await _check(target.x > 0,"missing "+id)
	print("R57 walk ",id," ",s.player.position," -> ",target)
	var window := Rect2(26,52,1225,637)
	var last := Vector2.INF
	var stalled := 0
	for attempt in 26:
		stalled = stalled+1 if s.player.position.distance_to(last)<4 else 0
		if stalled >= 4:
			break
		last = s.player.position
		var view: Transform2D = s.get_canvas_transform()
		var p: Vector2 = view*target
		if not window.has_point(p) or (p.x > 919 and p.y < 145 and s.player.position.distance_to(approach)>245):
			p = view*approach
			if s.has_method("_nearest_cell"):
				var path = s._grid.get_point_path(s._nearest_cell(s.player.position),s._nearest_cell(approach))
				for pt in path:
					if not window.has_point(view*pt):
						break
					var clear := true
					for door in s.portals:
						if door.get("hit",door.rect).has_point(pt):
							clear = false
					for it in s.interactables:
						var center: Vector2 = it.get("aim",it.pos if it.node == null else it.pos-Vector2(0,35))
						if center.distance_to(pt) <= it.radius + 2:
							clear = false
					if clear and not ((view*pt).x > 919 and (view*pt).y < 145):
						p = view*pt
			if not window.has_point(p):
				p = Vector2(640,360) + (p-Vector2(640,360)).limit_length(265)
		if stalled > 0:
			p = (p + Vector2(0, [0,105,-95,160][stalled])).clamp(Vector2(12,130),Vector2(1260,687))
		await _click(p)
		for i in 145:
			if s.click_target.x < 0 or s._nearby_action().get("id","") == id:
				break
			await _frames(1)
		await _frames(7)
		if s.player.position.distance_to(last) < 4:
			print("R57 approach ",id," click ",view.affine_inverse()*p, " pending ", s.pending_interact_id," target ",s.click_target)
		# Nearby clicks may explicitly inspect the two hidden-object targets,
		# but must never auto-start dialogue with a resident or enter a door.
		if s.dialogue.is_open() and id in ["shrine_scroll", "curio_desk"] and s.pending_interact_id == id:
			return
		await _check(not s.dialogue.is_open(),"auto talk "+id)
		if s._nearby_action().get("id","") == id:
			if photo != "":
				await _snap(photo)
			await _key(KEY_E)
			return
	await _stop("unreachable "+id+" at "+str(s.player.position)+" "+str(s._nearby_action().get("id","")))

func _row(label: String, mouse := MOUSE_BUTTON_LEFT) -> void:
	await _frames(4)
	var menu = tree.current_scene.hud.menu_modal
	for row in menu._row_bindings:
		if not is_instance_valid(row) or not row.is_visible_in_tree():
			continue
		for child in row.find_children("*","Label",true,false):
			if label in child.text:
				var p: Vector2 = row.get_global_rect().get_center()
				for i in 12:
					if p.y < 593:
						break
					await _click(Vector2(p.x,501), MOUSE_BUTTON_WHEEL_DOWN)
					p = row.get_global_rect().get_center()
				await _click(p,mouse)
				await _check(is_instance_valid(menu._popup),"no popup "+label)
				return
	await _stop("no row "+label)

func _skills() -> void:
	var lin: Dictionary = GameState.party.lin_qingyun
	var xu: Dictionary = GameState.party.xu_chu
	var xp: int = xu.jp
	var deny := SkillTree.evaluate_node(lin,"jifeng_combo",GameState.world_flags)
	await _check("yunbu_step" in deny.missing_prereqs and not deny.ok and not SkillTree.evaluate_node(xu,"jifeng_combo",GameState.world_flags).ok,"prerequisite")
	await _key(KEY_TAB)
	await _press("技能")
	await _press("身法")
	await _snap("movement")
	await _press("招式")
	await _row("疾风连刺",MOUSE_BUTTON_RIGHT)
	await _snap("locked")
	await _key(KEY_ESCAPE)
	await _press("装备")
	await _snap("gear")
	await _press("物品")
	await _snap("bag")
	await _row("金疮药" if GameState.has_item("jinchuang_balm") else "云谷草药散",MOUSE_BUTTON_RIGHT)
	await _snap("bag_action")
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	await _check(xp == xu.jp and "jifeng_combo" not in lin.learned_skills,"tab leaked")

func _cell(s, c: Vector2i) -> void:
	var pos: Vector2 = s.cell_to_screen(c)
	for shift in [0,20,-20,31,-31]:
		var pt := pos + Vector2(shift,0)
		if s._pointer_cell(pt) == c:
			await _click(pt)
			return
	await _stop("occluded cell "+str(c))

func _fight() -> void:
	var s = tree.current_scene
	var turns := 0
	for tick in 1450:
		if s._dialogue.is_open():
			await _advance(s._dialogue)
		elif s.battle_phase == "victory":
			await _snap("victory")
			await _press("回渡口")
			return
		elif s.battle_phase == "defeat":
			await _stop("defeat")
		elif s.battle_phase == "player_input":
			var u: Dictionary = s.current_unit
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
			if s.input_mode != "main_menu":
				await _click(Vector2(590,320),MOUSE_BUTTON_RIGHT)
			await _check(s.input_mode == "main_menu","command menu "+s.input_mode)
			await _frames(5)
			print("R57 turn ", u.uid, " ", u.hp, " ", u.cell)
			if u.hp < 59 and GameState.has_item("jinchuang_balm"):
				await _button(s._cmd_buttons[2])
				await _button(s._submenu_buttons[0])
				await _frames(5)
				continue
			await _button(s._cmd_buttons[1])
			if s.input_mode == "main_menu":
				print("R57 menu second press ",s.current_unit.uid)
				for i in 7:
					if s._cmd_buttons[1].has_focus():
						break
					await _key(KEY_DOWN)
				await _key(KEY_ENTER)
			await _check(s.input_mode == "submenu_skill","attack submenu "+s.input_mode+" phase "+s.battle_phase)
			var hit := false
			for idx in ([2,1,0] if u.uid == "xu_chu" else [1,2,0]):
				if idx > u.equipped_active.size():
					continue
				if s._submenu_buttons[idx].disabled:
					continue
				var sk := DataRegistry.get_skill("basic_attack" if idx == 0 else u.equipped_active[idx-1])
				if sk.get("target_type","enemy") == "self_aoe" and s._skill_targets(s.units,u,sk,u.cell).size() > 1:
					await _button(s._submenu_buttons[idx])
					await _key(KEY_ENTER)
					hit = true
					break
				if sk.get("target_type","enemy") != "enemy":
					continue
				await _button(s._submenu_buttons[idx])
				await _check(s.input_mode == "target_select","target select "+s.input_mode)
				var victim := {}
				for cell in s._legal_targets():
					var unit: Dictionary = s._get_unit_at_cell(cell)
					if not unit.is_empty() and unit.team == "enemy" and (victim.is_empty() or unit.hp < victim.hp):
						victim = unit
				if not victim.is_empty():
					await _snap("target")
					print("R57 attack ",sk.id," -> ",victim.uid," ",victim.hp)
					await _cell(s,victim.cell)
					hit = true
					break
				await _key(KEY_ESCAPE)
			if not hit:
				await _key(KEY_ESCAPE)
				await _button(s._cmd_buttons[3])
			turns += 1
			await _check(turns < 70,"battle stuck")
		await _frames(4)
	await _stop("battle timeout")

func _run() -> void:
	reparent(tree.root)
	await _frames(14)
	if "--resume" in OS.get_cmdline_user_args():
		await _button(tree.current_scene._btn_cont)
		await _frames(28)
	else:
		await _press("启程入世")
		await _press("确认入世")
		await _scene("opening_sequence")
		await _key(KEY_ESCAPE)
		await _scene("cloud_valley_observatory")
		await _choose("cv_q_wisdom")
		await _close_lines()
		await _click(tree.current_scene.get_canvas_transform()*Vector2(1090,604))
		await _frames(64)
		await _visit("exit_to_overworld")
		await _scene("overworld_map")
	if GameState.quest_stage == 4 and GameState.has_item("jixing_scroll"):
		if FileAccess.file_exists(OUT+"check_residents"):
			await _residents()
		else:
			await _revisit()
		tree.quit()
		return
	if GameState.current_scene == "overworld_map":
		await _gate("huaiyin_town")
		await _scene("huaiyin_town")
	if GameState.quest_stage == 0:
		await _visit("elder_zhou","bowls")
		await _choose("zhou_accept_benevolent")
		await _close_lines()
		await _check(GameState.quest_stage == 1,"accept")
		await _snap("tracker")
		await _key(KEY_Q)
		await _check(not tree.current_scene.hud._lead.visible,"toggle")
		await _key(KEY_Q)
	if GameState.quest_stage == 1 and GameState.current_scene == "huaiyin_town":
		await _visit("mill")
		await _choose("bowl")
		await _key(KEY_SPACE)
		var d = tree.current_scene.dialogue
		await _check(d.is_open() and not d._waiting_choice,"answer and choices simultaneous")
		await _snap("reply")
		await _key(KEY_SPACE)
		await _snap("asked")
		await _choose("knot")
		await _choose("neighbor_leave")
		await _visit("enter_potter")
		await _scene("huaiyin_potter_yard")
		await _snap("yard")
		await _visit("enter_potter_house")
		await _scene("huaiyin_potter_house")
		await _snap("house")
		await _visit("exit_to_yard")
		await _scene("huaiyin_potter_yard")
		await _visit("exit_to_town")
		await _scene("huaiyin_town")
		await _visit("enter_tavern")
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
		await _check(GameState.quest_stage == 2 and GameState.has_hero("xu_chu"),"recruit")
	if GameState.quest_stage == 2 and GameState.current_scene == "zuiyue_tavern":
		await _skills()
		await _visit("exit_to_town")
		await _scene("huaiyin_town")
	if GameState.quest_stage == 2 and GameState.current_scene == "huaiyin_town":
		if not GameState.claimed_rewards.has("huaiyin_perilla"):
			if not GameState.has_item("perilla_seed"):
				await _visit("seeds")
				await _choose("seed_buy")
			await _visit("apprentice")
			await _choose("seed_test")
			await _close_lines()
			await _visit("weigher")
			await _choose("seed_sell")
			await _close_lines()
			await _check(not GameState.has_item("perilla_seed") and GameState.claimed_rewards.has("huaiyin_perilla"),"sale")
		await _visit("weigher")
		await _close_lines()
		await _visit("enter_shop")
		await _scene("huaiyin_shop_interior")
		await _snap("shop")
		await _visit("exit_shop")
		await _scene("huaiyin_town")
		await _visit("enter_forge")
		await _scene("huaiyin_forge_interior")
		await _snap("forge")
		await _visit("exit_forge")
		await _scene("huaiyin_town")
		await _visit("go_gudu_battle")
		await _scene("gudu_ford")
	if GameState.quest_stage == 2:
		await _visit("tracks","ford")
		await _close_lines()
		await _visit("tiezhua_xiong","cart")
		await _snap("encounter")
		await _choose("ford_leave")
		await _visit("tiezhua_xiong")
		await _choose("rescue")
		await _scene("gudu_battle")
		await _fight()
		await _scene("gudu_ford")
	if GameState.current_scene == "gudu_ford":
		await _close_lines()
		await _check(GameState.quest_stage == 3 and GameState.claimed_rewards.has("gudu_battle_victory"),"settle")
		await _visit("ropes","after")
		await _close_lines()
		var gold := GameState.gold
		await _visit("road")
		await _scene("overworld_map")
		await _gate("gudu_battle")
		await _scene("gudu_ford")
		await _check(GameState.gold == gold,"revisit reward")
		await _visit("town","return")
		await _scene("huaiyin_town")
	if GameState.quest_stage == 3:
		await _visit("elder_zhou","full")
		await _close_lines()
		await _check(GameState.quest_stage == 4,"report")
	if GameState.current_scene == "huaiyin_town" and not GameState.has_item("jixing_scroll"):
		var before: int = GameState.party.lin_qingyun.jp
		var other: int = GameState.party.xu_chu.jp
		await _key(KEY_TAB)
		await _press("技能")
		await _press("身法")
		await _row("流云身法")
		await _press("研习 · 80")
		await _check(GameState.party.lin_qingyun.jp == before - 80 and GameState.party.xu_chu.jp == other,"JP isolation")
		await _press("身法")
		await _row("流云身法")
		await _press("装配")
		await _check(GameState.party.lin_qingyun.equipped_movement == "yunbu_step","equip")
		await _press("装备")
		await _row("青玉佩",MOUSE_BUTTON_RIGHT)
		await _snap("change")
		await _press("换上")
		await _check(GameState.party.lin_qingyun.accessory == "qingyu_pendant","wear")
		await _key(KEY_ESCAPE)
		await _visit("heer","family")
		await _close_lines()
		if tree.current_scene.dialogue.is_open():
			await _key(KEY_ESCAPE)
		await _visit("enter_tavern")
		await _scene("zuiyue_tavern")
	var balance := GameState.gold
	await _visit("liu_erniang")
	await _choose("liu_rest")
	await _frames(52)
	await _snap("lodging")
	await _close_lines()
	await _check(GameState.gold == balance-20,"room charge")
	await _visit("liu_erniang")
	await _choose("liu_rest")
	await _check(GameState.gold == balance-20,"no second charge")
	await _visit("exit_to_town")
	await _scene("huaiyin_town")
	await _visit("shrine_scroll")
	await _close_lines()
	await _visit("shrine_scroll")
	await _close_lines()
	await _check(GameState.get_item_count("jixing_scroll") == 1 and "jifeng_combo" in GameState.party.lin_qingyun.learned_skills and "jifeng_combo" not in GameState.party.xu_chu.learned_skills,"scroll")
	print("R57 END stage=", GameState.quest_stage, " elapsed=", Time.get_ticks_msec()-origin)
	tree.quit(0)

func _revisit() -> void:
	# Optional cold-load inspection after the end of this route.
	await _scene("huaiyin_town")
	var lin: Dictionary = GameState.party.lin_qingyun
	var xu: Dictionary = GameState.party.xu_chu
	await _check(lin.equipped_movement == "yunbu_step" and lin.accessory == "qingyu_pendant" and lin.jp == 75 and xu.jp == 185 and "jifeng_combo" not in xu.learned_skills,"loadout on disk")
	var silver := GameState.gold
	await _key(KEY_TAB)
	await _press("技能")
	await _press("许褚·出")
	if tree.current_scene.hud.menu_modal.active_tab != "skills":
		await _press("技能")
	await _press("身法")
	await _snap("xu_movement")
	await _press(GameState.get_protagonist_name()+"·出")
	await _press("招式")
	await _row("疾风连刺",MOUSE_BUTTON_RIGHT)
	await _snap("taught")
	await _key(KEY_ESCAPE)
	await _press("装备")
	await _row("青玉佩")
	await _press("卸下并放回行囊")
	await _check(lin.accessory == "" and GameState.get_item_count("qingyu_pendant")==1,"unequip")
	await _row("青玉佩")
	await _press("换上")
	await _check(lin.accessory == "qingyu_pendant","wear again")
	await _key(KEY_ESCAPE)
	await _visit("refugee_woman","mother")
	await _close_lines()
	if tree.current_scene.dialogue.is_open():
		await _key(KEY_ESCAPE)
	await _visit("elder_zhou")
	await _close_lines()
	await _check(GameState.gold == silver,"repeat report")
	await _visit("enter_potter")
	await _scene("huaiyin_potter_yard")
	await _snap("threshold")
	await _visit("workbench","clay")
	await _close_lines()
	await _visit("exit_to_town")
	await _scene("huaiyin_town")
	print("R57 REVISIT END")

func _residents() -> void:
	await _scene("huaiyin_town")
	var cursor_scene = tree.current_scene
	for kind in ["default_hand","door","forbidden","grab_hand","inspect","pickup","treasure"]:
		var tex := load("res://assets/art_han25d/cursors/"+kind+".png") as Texture2D
		await _check(tex != null and tex.get_size() == Vector2(32,32),"cursor art "+kind)
	for it in cursor_scene.interactables:
		if it.id == "porter":
			await _check(cursor_scene._cursor_for(Vector2(it.pos)-Vector2(0,35)) == "default_hand","resident cursor")
		if it.id == "shrine_scroll":
			var aim: Vector2 = it.get("aim",it.pos)
			await _check(cursor_scene._cursor_for(aim) == ("treasure" if cursor_scene._hidden_unclaimed(it.id) else "inspect"),"shrine cursor")
	print("R57 CURSOR ASSETS AND ENTITY MAPPING OK")
	var subset := FileAccess.get_file_as_string(OUT+"check_residents").strip_edges()
	var residents := ["heer","writer","rope","porter","forge_master"]
	for id in residents:
		if subset in residents and id != subset:
			continue
		if id == "forge_master":
			await _visit("enter_forge")
			await _scene("huaiyin_forge_interior")
		var found := false
		for it in tree.current_scene.interactables:
			if it.id == id:
				var visual = it.node.visual
				found = visual.character_id == "huaiyin_"+id and visual.rendered_dir == ("NE" if id == "porter" else "SW") and "/residents/" in visual._sprite.texture.resource_path
		await _check(found,"wrong skin "+id)
		await _visit(id,"resident_"+id)
		await _close_lines()
		if tree.current_scene.dialogue.is_open():
			await _key(KEY_ESCAPE)
		if tree.current_scene.dialogue.is_open():
			await _advance(tree.current_scene.dialogue)
	if GameState.current_scene == "huaiyin_forge_interior":
		await _visit("exit_forge")
		await _scene("huaiyin_town")
	print("R57 RESIDENTS END")
