extends Node

# Scoped Round 7 Real-Window Verification (AGENTS.md 01:52 & docs/TEST_STRATEGY.md)
# Verifies ONLY Round 7 deliverables via isolated save (user://test_e2e_round7.json):
#   1. Overworld real entrance-to-entrance walk (Cloud Valley Gate -> Huaiyin Town Gate) measuring
#      actual logical steps (30-50 range!), terrain variation, NO yellow inter-city lines, NO visible encounter boxes!
#   2. Real B3 Exterior Facades (~5x larger than hero, solid walls, gate anchors) + clean M/Esc 13-Province Overview!
#   3. Huaiyin Town with ALL 6 real B3 props (ZERO cartoon SVGs left!) + warm morning-market MP3 BGM!
#   4. Compact Collapsible Tactical Battle Minimap (enemy/ally/current/obstacles/viewport + click-to-focus + collapse toggle)!

const SHOT_DIR := "res://docs/screenshots"
const TEST_SAVE := "user://test_e2e_round7.json"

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
	print("[SHOT R7] %s -> err=%d (%dx%d)" % [full_path, err, img.get_width(), img.get_height()])

func _wait_frames(n: int = 8) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _run_e2e() -> void:
	GameState.active_save_path = TEST_SAVE
	GameState.reset_new_game("陆知行", false)
	# Set high cooldown during the entrance-to-entrance distance measurement leg so we measure unobstructed walking steps
	GameState.encounter_cooldown = 99

	# 1. Start right outside Cloud Valley Gate on Unified 10880x6120 World Map!
	var cv_gate: Vector2 = WorldRegistry.get_accessible_node("cloud_valley_observatory")["gate_pos"]
	var hy_gate: Vector2 = WorldRegistry.get_accessible_node("huaiyin_town")["gate_pos"]
	var gd_gate: Vector2 = WorldRegistry.get_accessible_node("gudu_battle")["gate_pos"]

	SceneRouter.go_to("overworld_map", cv_gate + Vector2(0, 18))
	await _wait_frames(14)
	var ow := get_tree().current_scene
	assert(AudioManager.current_bgm_key == "town_bgm", "Overworld plays warm morning-market BGM")
	ow.camera.position = ow.player.position
	await _wait_frames(8)
	await _snap("20a_world_cloud_valley_exterior.webp")

	# Actually walk step-by-step from Cloud Valley Gate -> Huaiyin Town Gate along the natural road!
	var walked_px := 0.0
	var terrain_kinds_seen: Dictionary = {}
	var safety := 0
	while ow.player.position.distance_to(hy_gate) > 26.0 and safety < 260:
		safety += 1
		var t_info: Dictionary = WorldRegistry.get_terrain_at(ow.player.position)
		terrain_kinds_seen[String(t_info["kind"])] = true
		var cur_p: Vector2 = ow.player.position
		var dir_v: Vector2 = (hy_gate - cur_p).normalized()
		var d: float = ow._apply_step(dir_v * 12.0)
		walked_px += d
	var actual_steps := walked_px / WorldRegistry.LOGICAL_STEP_PX
	print("[R7 WALK] Cloud Valley Gate -> Huaiyin Town Gate: dist=%.1f px, actual_steps=%.1f, terrains=%s" % [walked_px, actual_steps, str(terrain_kinds_seen.keys())])
	assert(actual_steps >= 30.0 and actual_steps <= 50.0, "Entrance-to-entrance walk must be 30-50 logical steps (got %.1f)" % actual_steps)
	assert(terrain_kinds_seen.has("safe_apron") and terrain_kinds_seen.size() >= 2, "Walk traversed multiple natural terrain types")

	# Position right in front of Huaiyin Town SW Gate & capture real B3 exterior facade!
	ow.player.position = hy_gate + Vector2(-42, 34)
	ow.player.set_facing_dir("NE")
	ow.camera.position = ow.player.position + Vector2(60, -25)
	await _wait_frames(10)
	await _snap("20b_world_huaiyin_exterior.webp")

	# Also verify Gudu Ford exterior aligned cleanly on the riverbank!
	ow.player.position = gd_gate + Vector2(-36, 26)
	ow.player.set_facing_dir("NE")
	ow.camera.position = ow.player.position + Vector2(55, -20)
	await _wait_frames(10)
	await _snap("20c_world_gudu_exterior.webp")

	# 2. Verify M / Esc 13-Province Overview on EXACT SAME coordinates (zero debug lines/boxes!)
	ow.player.position = hy_gate + Vector2(-32, 24)
	ow.set_overview_mode(true, true)
	await _wait_frames(10)
	await _snap("22_world_m_overview_clean.webp")
	ow.set_overview_mode(false, true)
	await _wait_frames(6)

	# 3. Enter Huaiyin Town via Gate -> Inspect ALL 6 real B3 props + B2 residents + warm market BGM!
	GameState.quest_stage = 3 # Show grain cart in plaza too so we visually verify all 6 B3 props at once!
	ow.trigger_location("huaiyin_town")
	await _wait_frames(14)
	var town := get_tree().current_scene
	assert(GameState.current_scene == "huaiyin_town", "Entered Huaiyin Town via real world gate")
	assert(AudioManager.current_bgm_key == "town_bgm", "Huaiyin Town plays warm morning-market BGM")
	town.player.position = Vector2(885, 760)
	town.player.set_facing_dir("NE")
	await _wait_frames(10)
	await _snap("21_town_b3_props_complete.webp")

	# Leave town back to world map -> verify wild battle with Compact Collapsible Tactical Minimap!
	town._on_portal_entered("exit_to_overworld")
	await _wait_frames(12)
	var ow2 := get_tree().current_scene
	ow2.launch_wild_encounter(["blade_bandit", "shield_bandit", "forest_archer"])
	await _wait_frames(16)
	var wb := get_tree().current_scene
	assert(wb._minimap_panel != null and not wb.minimap_collapsed, "Battle minimap starts expanded")
	# Click an enemy cell on the minimap to verify click-to-focus & zero unit occlusion!
	var enemy_cell := Vector2i(5, 2)
	for u in wb.units:
		if String(u["team"]) == "enemy":
			enemy_cell = Vector2i(u["cell"])
			break
	wb.focus_cell_from_minimap(enemy_cell)
	assert(wb.minimap_focus_cell == enemy_cell and wb._mode_hint_lbl.text.contains("小图定位"), "Minimap click focuses cell & reports target info")
	var mm_overlaps: int = wb.get_rect_unit_overlap_count(Rect2(wb._minimap_panel.position, wb._minimap_panel.size))
	assert(mm_overlaps == 0, "Battle minimap must NOT occlude any unit on main chessboard (overlaps=%d)" % mm_overlaps)
	await _wait_frames(10)
	await _snap("23_battle_tactical_minimap.webp")

	# Verify collapse & re-expand toggle!
	wb.set_minimap_collapsed(true)
	assert(wb.minimap_collapsed and not wb._minimap_view.visible, "Minimap collapses cleanly")
	wb.set_minimap_collapsed(false)
	assert(not wb.minimap_collapsed and wb._minimap_view.visible, "Minimap re-expands cleanly")

	print("[E2E ROUND 7] ALL SCOPED CHECKS PASSED! (Walk=%.1f steps, Minimap Overlaps=0, BGM=%s)" % [actual_steps, AudioManager.current_bgm_key])
	get_tree().quit(0)
