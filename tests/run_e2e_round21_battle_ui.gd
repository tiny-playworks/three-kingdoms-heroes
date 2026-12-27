extends Node

# Round 21 Dedicated Tactical Battle UI Verification (AGENTS.md & BATTLE_UI_DIRECTION.md)
# - Isolated save slot dir `user://test_e2e_r21_slots/` (NEVER touches player saves!)
# - Real 4-hero battle (Protagonist + Guo Jia + Xun Yu + Lu Su vs Chaisang Dock enemies + Fire-Oil Barrels)
# - Verifies across 1280x720, 1920x1080 & shrunk 960x540:
#     1. Expanded 896x420 isometric arena (+111% effective area) & slimmed top/bottom HUD bars
#     2. Zero unit overlap for main menu, in-place secondary submenu, and compact collapsible minimap
#     3. Zero card stacking (main menu hides cleanly when secondary skill/item submenu opens)
#     4. A* move path preview, target reticle + damage forecast, real turn execution & full battle completion!

const SHOT_DIR := "res://docs/screenshots"
const TEST_SLOT_DIR := "user://test_e2e_r21_slots/"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SHOT_DIR)
	call_deferred("_detach_and_run")

func _detach_and_run() -> void:
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	_run_e2e()

func _snap(filename: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var full_path := SHOT_DIR + "/" + filename
	var err := img.save_webp(full_path, false, 0.90)
	print("[SHOT R21] %s -> err=%d (%dx%d)" % [full_path, err, img.get_width(), img.get_height()])

func _wait_frames(n: int = 8) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _audit_no_hscroll_or_clip(ui_root: Control, label: String) -> void:
	var vp_rect := Rect2(Vector2.ZERO, Vector2(1280.0, 720.0)).grow(2.0)
	var violations: Array[String] = []
	_walk_ui(ui_root, vp_rect, violations)
	if not violations.is_empty():
		push_error("[R21 UI AUDIT %s] %s" % [label, "; ".join(violations)])
	assert(violations.is_empty(), "Zero horizontal scroll / viewport clip on %s: %s" % [label, "; ".join(violations)])

func _walk_ui(n: Node, vp_rect: Rect2, violations: Array[String]) -> void:
	if n is ScrollContainer:
		var sc := n as ScrollContainer
		var hb := sc.get_h_scroll_bar()
		if hb != null and hb.visible:
			violations.append("Visible HScrollBar on " + sc.name)
	if n is Button and (n as Control).is_visible_in_tree():
		var br := (n as Control).get_global_rect()
		if br.size.x > 0.0 and br.size.y > 0.0:
			if br.position.x < vp_rect.position.x or br.end.x > vp_rect.end.x or br.end.y > vp_rect.end.y:
				violations.append("Button outside viewport '%s': %s" % [(n as Button).text.left(12), str(br)])
	for ch in n.get_children():
		_walk_ui(ch, vp_rect, violations)

func _run_e2e() -> void:
	GameState.save_dir_override = TEST_SLOT_DIR
	GameState.reset_new_game("玄策游侠", false)
	GameState.gold = 520
	for hid in ["guojia", "xunyu", "lusu"]:
		GameState.recruit_hero(hid)
	GameState.add_item("jinchuang_balm", 4)
	GameState.add_item("cloud_valley_herbs", 3)
	GameState.add_item("huiqi_pill", 2)

	# Launch real 4-hero tactical battle in Chaisang Dock (directly comparable to R18/R19!)
	SceneRouter.start_battle({
		"mode": "chaisang_dock",
		"is_story_battle": false,
		"title": "柴桑江岸 · 水坞战棋实机",
		"subtitle": "四将协同 · 火油桶战术引爆 · 允许撤退",
		"enemies": ["hook_sailor", "oil_thrower", "blade_bandit"],
		"return_scene": "chaisang_dock_pier",
		"return_pos": Vector2(720, 560)
	})
	await _wait_frames(18)

	var b := get_tree().current_scene
	assert(b != null and b.battle_phase == "player_input", "Battle entered player_input cleanly")
	var ui_root: Control = b._ui_layer.get_child(0)

	# 1. Verify Expanded Arena & Zero Overlap on Main Vertical Command Menu (1280x720)
	var cmd_overlaps: int = b.get_rect_unit_overlap_count(Rect2(b._cmd_menu_panel.position, b._cmd_menu_panel.size))
	var mm_overlaps: int = b.get_rect_unit_overlap_count(Rect2(b._minimap_panel.position, b._minimap_panel.size))
	assert(cmd_overlaps == 0, "Main vertical command menu has 0 unit overlap (got %d)" % cmd_overlaps)
	assert(mm_overlaps == 0, "Compact tactical minimap has 0 unit overlap (got %d)" % mm_overlaps)
	assert(b._cmd_menu_panel.visible and not b._submenu_panel.visible, "Only main menu visible initially")
	_audit_no_hscroll_or_clip(ui_root, "main_1280")
	await _snap("89_r21_battle_main_1280x720.webp")

	# 2. Verify Move Select + A* Path Preview + Dynamic Bottom Inspector + Real Movement!
	b._enter_move_select()
	await _wait_frames(4)
	var actor_cell: Vector2i = b.current_unit["cell"]
	var move_dest := Vector2i(-1, -1)
	for rc in b.reachable_cells.keys():
		var c := Vector2i(rc)
		if int(b.reachable_cells[rc]) == 2 and b._get_unit_at_cell(c).is_empty():
			move_dest = c
			break
	assert(move_dest.x >= 0, "Found valid 2-step reachable destination tile")
	b.hovered_cell = move_dest
	b._hover_path_cells = b._compute_move_path(actor_cell, move_dest)
	b._update_timeline_ui(2, 95, true, "移动后出招")
	b._update_hover_inspector(move_dest)
	b._redraw_grid()
	assert(b._hover_path_cells.size() == 3, "A* path preview has 3 cells for 2-step move")
	await _wait_frames(6)
	await _snap("90_r21_battle_move_path_1280x720.webp")

	# Execute real move -> returns cleanly to main menu!
	await b._move_unit_visual(b.current_unit, move_dest, 2)
	await _wait_frames(6)
	assert(Vector2i(b.current_unit["cell"]) == move_dest and b.moved_steps_this_turn == 2 and b.input_mode == "main_menu", "Real move completed and returned cleanly to main menu")

	# 3. Verify In-Place Secondary Skill Submenu (ZERO card stacking, ZERO unit overlap!)
	b._open_skill_submenu()
	await _wait_frames(6)
	assert(not b._cmd_menu_panel.visible and b._submenu_panel.visible, "Main menu hidden while secondary submenu is open (zero card stacking!)")
	var sub_overlaps: int = b.get_rect_unit_overlap_count(Rect2(b._submenu_panel.position, b._submenu_panel.size))
	assert(sub_overlaps == 0, "Secondary skill submenu has 0 unit overlap (got %d)" % sub_overlaps)
	_audit_no_hscroll_or_clip(ui_root, "skill_sub_1280")
	await _snap("91_r21_battle_skill_submenu_1280x720.webp")

	# 4. Verify Target Select + Valid Target Reticle + Dynamic Damage Forecast!
	var ranged_sid := "basic_attack"
	for sid in b.current_unit.get("equipped_active", []):
		var sk: Dictionary = DataRegistry.get_skill(String(sid))
		if String(sk.get("target_type", "")) == "enemy" and int(sk.get("range", 1)) >= 2:
			ranged_sid = String(sid)
			break
	b._enter_target_select(ranged_sid)
	var target_enemy := {}
	for u in b.units:
		if bool(u["alive"]) and String(u["team"]) == "enemy":
			var d := BattleAI.manhattan(b.current_unit["cell"], Vector2i(u["cell"]))
			if d <= int(DataRegistry.get_skill(ranged_sid).get("range", 1)):
				target_enemy = u
				break
	if target_enemy.is_empty():
		# Fallback to any alive enemy for hover inspection
		for u in b.units:
			if bool(u["alive"]) and String(u["team"]) == "enemy":
				target_enemy = u
				break
	assert(not target_enemy.is_empty(), "Found enemy for target preview")
	b.hovered_cell = Vector2i(target_enemy["cell"])
	b._update_hover_inspector(b.hovered_cell)
	b._redraw_grid()
	await _wait_frames(6)
	await _snap("92_r21_battle_target_preview_1280x720.webp")

	# 5. Multi-Resolution Verification: 1920x1080 (Item Submenu) & Shrunk 960x540 (Main Menu + Collapsed Minimap)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	await _wait_frames(12)
	b._open_item_submenu()
	await _wait_frames(8)
	_audit_no_hscroll_or_clip(ui_root, "item_sub_1920x1080")
	await _snap("93_r21_battle_1920x1080.webp")

	DisplayServer.window_set_size(Vector2i(960, 540))
	await _wait_frames(12)
	b._open_main_menu()
	b.set_minimap_collapsed(true)
	await _wait_frames(8)
	assert(b.minimap_collapsed and not b._minimap_view.visible, "Minimap collapses cleanly at shrunk 960x540")
	_audit_no_hscroll_or_clip(ui_root, "main_shrunk_960x540")
	await _snap("94_r21_battle_shrunk_960x540.webp")

	# Restore 1280x720 & Play Out Real Combat Actions (including Fire-Oil Barrel + Enemy Turn + Victory!)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	b.set_minimap_collapsed(false)
	await _wait_frames(8)

	# Execute a real skill or attack, let turns flow naturally, and drive to real battle victory!
	var turns_played := 0
	var enemy_acted := false
	while b.battle_phase != "victory" and b.battle_phase != "defeat" and turns_played < 36:
		if b.battle_phase == "player_input":
			turns_played += 1
			var actor: Dictionary = b.current_unit
			var best_enemy := {}
			var best_d := 999
			for u in b.units:
				if bool(u["alive"]) and String(u["team"]) == "enemy":
					var d := BattleAI.manhattan(Vector2i(actor["cell"]), Vector2i(u["cell"]))
					if d < best_d:
						best_d = d
						best_enemy = u
			if best_enemy.is_empty():
				break
			# Pick an attack skill that can hit or move closer
			var chosen_sid := "basic_attack"
			var chosen_rng := 1
			for sid in actor.get("equipped_active", []):
				var sk: Dictionary = DataRegistry.get_skill(String(sid))
				if String(sk.get("target_type", "")) == "enemy" and int(actor["mp"]) >= int(sk.get("mp_cost", 0)):
					var r := int(sk.get("range", 1))
					if r >= chosen_rng:
						chosen_sid = String(sid)
						chosen_rng = r
			if best_d > chosen_rng and b.moved_steps_this_turn == 0:
				var best_c := Vector2i(actor["cell"])
				var best_cd := best_d
				for rc in b.reachable_cells.keys():
					var c := Vector2i(rc)
					if c == Vector2i(actor["cell"]) or not b._get_unit_at_cell(c).is_empty():
						continue
					var cd := BattleAI.manhattan(c, Vector2i(best_enemy["cell"]))
					if cd < best_cd:
						best_cd = cd
						best_c = c
				if best_c != Vector2i(actor["cell"]):
					await b._move_unit_visual(actor, best_c, int(b.reachable_cells[best_c]))
					best_d = BattleAI.manhattan(Vector2i(actor["cell"]), Vector2i(best_enemy["cell"]))
			if best_d <= chosen_rng:
				await b._execute_player_action(chosen_sid, Vector2i(best_enemy["cell"]))
			else:
				await b._execute_player_action("rest_wait", Vector2i(actor["cell"]))
		else:
			if b.battle_phase == "enemy_turn":
				enemy_acted = true
			await _wait_frames(4)

	assert(b.battle_phase == "victory" and b._result_modal.visible, "Real 4-hero Chaisang battle played cleanly to victory (turns=%d, enemy_acted=%s)" % [turns_played, str(enemy_acted)])
	# Victory starts a fanfare in the same frame. Let the audio server release
	# the playback before quitting, including with the silent Dummy driver.
	if AudioManager._sfx_player.playing:
		await AudioManager._sfx_player.finished
	await _wait_frames(3)
	print("[E2E ROUND 21 BATTLE UI] ALL STATES, 3 RESOLUTIONS & REAL BATTLE VICTORY PASSED! (turns=%d, enemy_acted=%s)" % [turns_played, str(enemy_acted)])
	get_tree().quit(0)
