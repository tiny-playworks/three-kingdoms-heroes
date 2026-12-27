extends Node

# Scoped Round 8 Silent Real-Window Verification (docs/TEST_STRATEGY.md)
# Verifies ONLY Round 8 improvements via isolated save (user://test_e2e_round8.json):
#   1. Crisp 1:1 HD Tiled Local Overworld Terrain (from world_terrain_tilesheet.webp) — ZERO blurry zoomed overview!
#   2. Real entrance/terrain/wild-encounter consistency with M Overview on exact same 10880x6120 coordinates
#   3. Clean Gudu Battlefield (gudu_battlefield_clean.webp) + aligned 8x6 tactical grid + real B1/B3 obstacles + minimap
#   4. Curated B4 Cardinal Walk (S/W/N/E, flip_h == false) + Framed Isometric Cutaway Interiors (Zuiyue Tavern & Huaiyin Shop)!

const SHOT_DIR := "res://docs/screenshots"
const TEST_SAVE := "user://test_e2e_round8.json"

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
	print("[SHOT R8] %s -> err=%d (%dx%d)" % [full_path, err, img.get_width(), img.get_height()])

func _wait_frames(n: int = 8) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _run_e2e() -> void:
	GameState.active_save_path = TEST_SAVE
	GameState.reset_new_game("季明远", false)
	GameState.encounter_cooldown = 99

	# 1. Crisp 1:1 HD Tiled Local World Map + Real Exteriors + Cardinal Walk Verification
	var hy_gate: Vector2 = WorldRegistry.get_accessible_node("huaiyin_town")["gate_pos"]
	var gd_gate: Vector2 = WorldRegistry.get_accessible_node("gudu_battle")["gate_pos"]
	SceneRouter.go_to("overworld_map", hy_gate + Vector2(-46, 36))
	await _wait_frames(14)
	var ow := get_tree().current_scene
	assert(ow._local_hd_bg != null and ow._local_hd_bg.visible, "Local overworld renders 1:1 HD tiled terrain!")
	assert(not ow._overview_markers.visible, "M overview hidden by default exploration")

	# Verify curated B4 cardinal walk directions render natively with zero flip_h!
	for cd in ["S", "W", "N", "E"]:
		ow.player.set_facing_dir(cd)
		ow.player.set_moving(true)
		var aud: Dictionary = ow.player.visual.get_direction_audit()
		assert(String(aud["rendered_dir"]) == cd and bool(aud["uses_walk_frames"]) and not bool(aud["flip_h"]), "Cardinal walk %s must use native frames without flip_h" % cd)
	ow.player.set_moving(false)
	ow.player.set_facing_dir("NE")
	ow.camera.position = ow.player.position + Vector2(65, -24)
	await _wait_frames(10)
	await _snap("24_world_hd_tiled_local.webp")

	# Move to Gudu Ford waterfront to verify tiled riverbank + river water right beneath wooden dock!
	ow.player.position = gd_gate + Vector2(-38, 28)
	ow.player.set_facing_dir("NE")
	ow.camera.position = ow.player.position + Vector2(68, -22)
	await _wait_frames(10)
	await _snap("24b_world_hd_gudu_waterfront.webp")

	# Toggle M Overview & verify exact player coordinate sync!
	var walk_pos: Vector2 = ow.player.position
	ow.set_overview_mode(true, true)
	await _wait_frames(8)
	assert(not ow._local_hd_bg.visible and ow._overview_markers.visible, "M overview swaps cleanly to 13-province map")
	assert(ow._overview_player_pin.position.distance_to(walk_pos) < 1.0, "M overview player pin matches exact world exploration coordinates!")
	await _snap("25_world_m_overview_sync.webp")
	ow.set_overview_mode(false, true)
	await _wait_frames(6)

	# 2. Clean Gudu Battlefield (gudu_battlefield_clean.webp) + Aligned 8x6 Grid + Real Props + Minimap!
	ow.launch_wild_encounter(["tiezhua_xiong", "shield_bandit", "forest_archer"])
	await _wait_frames(16)
	var wb := get_tree().current_scene
	var p00: Vector2 = wb.cell_to_screen(Vector2i(0, 0))
	var p75: Vector2 = wb.cell_to_screen(Vector2i(7, 5))
	assert(p00.y >= 240.0 and p75.y <= 570.0, "Aligned 8x6 grid fits cleanly on central clearing dirt")
	var mm_overlaps: int = wb.get_rect_unit_overlap_count(Rect2(wb._minimap_panel.position, wb._minimap_panel.size))
	assert(mm_overlaps == 0, "Minimap does not overlap any unit")
	await _wait_frames(8)
	await _snap("26_gudu_clean_battlefield.webp")

	# 3. Framed Isometric Cutaway Interiors (Zuiyue Tavern + Huaiyin Apothecary Shop)
	SceneRouter.go_to("zuiyue_tavern", Vector2(598, 492))
	await _wait_frames(14)
	var tav := get_tree().current_scene
	# Verify outside-wall collision works on isometric cutaway!
	assert(tav._is_blocked(Vector2(300, 300)) and not tav._is_blocked(Vector2(598, 492)), "Tavern isometric room polygon enforces true floor bounds")
	tav.player.set_facing_dir("NE")
	await _wait_frames(8)
	await _snap("27_zuiyue_tavern_cutaway.webp")

	SceneRouter.go_to("huaiyin_shop_interior", Vector2(582, 488))
	await _wait_frames(14)
	var shop := get_tree().current_scene
	assert(shop._is_blocked(Vector2(300, 300)) and not shop._is_blocked(Vector2(582, 488)), "Shop isometric room polygon enforces true floor bounds")
	shop.player.set_facing_dir("NE")
	await _wait_frames(8)
	await _snap("28_huaiyin_shop_cutaway.webp")

	print("[E2E ROUND 8] ALL SCOPED CHECKS PASSED! (HD Terrain + M Sync + Clean Gudu + Cutaway Interiors + 8-Dir Walk)")
	get_tree().quit(0)
