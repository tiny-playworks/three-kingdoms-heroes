extends Node

# Full Real-Window Prologue E2E Test + WebP Visual Capture.
# Covers:
# 1. Custom Naming -> Empty rejection -> Valid Chinese name ("顾长风") clears validation notice
# 2. Opening Sequence (S01 real B1 art + S02 fallback slot) -> Capture 10_opening_storyboard.webp -> Skip Opening!
# 3. Cloud Valley Observatory -> Awakening dialogue + Three Hermits choice -> Capture 12_cloud_valley_hermits_dialogue.webp
# 4. One-Time Starter Kit grant & strict Anti-Duplicate check -> Capture 11_cloud_valley_observatory.webp
# 5. Skippable Tutorial Battle -> Verify Retreat enabled & returns cleanly to Cloud Valley
# 6. Exit SE stone stairs -> Local Overworld Map -> Capture 13_local_overworld_map.webp
# 7. Planned node notice + Free entry into Huaiyin Town WITHOUT forcing Xu Chu recruitment!
# 8. Isolated Save/Reload verification (NEVER touches user://save_slot_1.json!)

const SHOT_DIR := "res://docs/screenshots"
const TEST_SAVE := "user://test_e2e_prologue.json"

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
	print("[SHOT] %s -> err=%d (%dx%d)" % [full_path, err, img.get_width(), img.get_height()])

func _wait_frames(n: int = 8) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _run_e2e() -> void:
	GameState.active_save_path = TEST_SAVE
	GameState.reset_new_game()

	# 1. Title Screen -> Naming Modal -> Start New Game into Opening Sequence
	SceneRouter.go_to("main_menu")
	await _wait_frames(12)
	var menu := get_tree().current_scene
	menu.open_naming_modal()
	menu._name_input.text = "   "
	assert(not menu.confirm_start_new_game(), "Empty name must be rejected")
	assert(menu._name_err_lbl.text != "", "Empty name must show error")
	menu.set_name_text("顾长风")
	assert(menu._name_err_lbl.text == "", "Valid name must clear validation notice!")
	assert(menu.confirm_start_new_game(), "Confirming new game must enter opening_sequence")
	await _wait_frames(14)

	# 2. Opening Sequence: Capture S01 (Real B1 Museum Still!), advance to S02, then test Skip!
	var opening := get_tree().current_scene
	assert(opening.current_index == 0, "Opening starts on S01")
	assert(opening._body_lbl.text.contains("九曜青铜仪"), "S01 text loaded")
	await _snap("10_opening_storyboard.webp")
	opening.advance_beat()
	await _wait_frames(8)
	assert(opening.current_index == 1 and not opening._using_video_slot, "S02 gracefully uses still fallback when .ogv absent")
	opening.skip_opening()
	await _wait_frames(16)

	# 3. Cloud Valley Observatory: Auto-awakening dialogue + Three Hermits 智/仁/勇 choice
	var cv := get_tree().current_scene
	assert(GameState.current_scene == "cloud_valley_observatory", "Skipping opening lands in Cloud Valley Observatory")
	assert(cv.dialogue.is_open(), "Awakening dialogue opens automatically on first arrival")
	# Advance to the 3-way 智/仁/勇 choice line (line 6)
	for _i in range(5):
		cv.dialogue.advance()
		await _wait_frames(4)
	await _wait_frames(8)
	await _snap("12_cloud_valley_hermits_dialogue.webp")

	# Pick Wisdom choice -> plays debate -> finishes -> grants one-time starter kit!
	cv._on_dialogue_choice("cv_q_wisdom")
	await _wait_frames(6)
	while cv.dialogue.is_open():
		cv.dialogue.advance()
		await _wait_frames(4)
	await _wait_frames(8)

	assert(GameState.wisdom == 13, "Wisdom choice raised wisdom +3")
	assert(GameState.claimed_rewards.has("cv_starter_kit"), "Starter kit granted on completion")
	assert(GameState.gold == 180 and GameState.get_item_count("jinchuang_balm") == 2 and GameState.get_item_count("armillary_shard") == 1, "Starter kit items & silver exact")

	# Anti-duplicate check: re-calling grant & talking to Nanhua must NOT double silver/items!
	assert(not cv.grant_starter_kit_once(), "Second starter kit grant strictly blocked")
	cv._trigger_interact("nanhua")
	await _wait_frames(4)
	while cv.dialogue.is_open():
		cv.dialogue.advance()
		await _wait_frames(3)
	assert(GameState.gold == 180 and GameState.get_item_count("jinchuang_balm") == 2, "Re-talking to hermits never duplicates starter kit")

	# Position player cleanly in Cloud Valley plaza & capture modular scene overview!
	cv.player.position = GameState.Valley.AWAKEN
	cv.player.set_facing_dir("NE")
	await _wait_frames(10)
	await _snap("11_cloud_valley_observatory.webp")

	# 4. Skippable Tutorial Battle: start via choice -> verify Retreat enabled -> retreat cleanly back to Cloud Valley!
	cv._on_dialogue_choice("cv_start_tutorial")
	await _wait_frames(14)
	var tut_battle := get_tree().current_scene
	assert(tut_battle.battle_mode == "tutorial" and not tut_battle.is_story_battle, "Tutorial battle allows Retreat")
	while tut_battle._dialogue.is_open():
		tut_battle._dialogue.advance()
		await _wait_frames(4)
	await _wait_frames(10)
	assert(tut_battle._cmd_buttons.size() == 6 and not tut_battle._cmd_buttons[5].disabled, "Tutorial Retreat button must be ENABLED")
	tut_battle._execute_retreat()
	await _wait_frames(14)
	assert(GameState.current_scene == "cloud_valley_observatory" and GameState.tutorial_completed, "Retreating from tutorial returns to Cloud Valley & marks tutorial done")

	# 5. Exit Cloud Valley via SE Stone Stairs Portal -> Local Overworld Map!
	var cv2 := get_tree().current_scene
	cv2._on_portal_entered("exit_to_overworld")
	await _wait_frames(14)
	var ow := get_tree().current_scene
	assert(GameState.current_scene == "overworld_map" and GameState.prologue_completed, "Exiting SE stairs enters Local Overworld Map")
	ow.player.position = Vector2(445, 315)
	ow.player.set_facing_dir("SE")
	await _wait_frames(10)
	await _snap("13_local_overworld_map.webp")

	# Verify actual walking on local overworld map
	var pos_before_walk: Vector2 = ow.player.position
	ow._apply_step(Vector2(28, 12))
	assert(ow.player.position.distance_to(pos_before_walk) > 10.0, "Overworld map supports real walking movement")

	# Verify planned region shows honest notice without entering an empty map
	ow.trigger_location("planned_xuchang")
	await _wait_frames(6)
	assert(ow.dialogue.is_open(), "Clicking planned Xuchang shows honest planned-region notice")
	ow.dialogue._close()
	ow.hud.set_toolbar_visible(true)

	# 6. Freely enter Huaiyin Town -> Leave Town back to Overworld -> Re-enter Town WITHOUT forcing Xu Chu!
	ow.trigger_location("huaiyin_town")
	await _wait_frames(14)
	assert(GameState.current_scene == "huaiyin_town", "Overworld freely enters Huaiyin Town")
	var town_a := get_tree().current_scene
	town_a._on_portal_entered("exit_to_overworld")
	await _wait_frames(12)
	assert(GameState.current_scene == "overworld_map", "Leaving Huaiyin Town returns to Overworld Map")
	var ow_back := get_tree().current_scene
	ow_back.trigger_location("huaiyin_town")
	await _wait_frames(12)
	assert(GameState.current_scene == "huaiyin_town", "Re-entering Huaiyin Town succeeds cleanly")
	assert(not GameState.has_hero("xu_chu"), "Xu Chu recruitment is NOT forced before entering town")
	assert(GameState.player_name == "顾长风", "Custom player name persists seamlessly from Naming -> Opening -> Cloud Valley -> Overworld -> Town")

	# 7. Isolated Save & Reload Check
	assert(GameState.save_game(), "Isolated prologue save succeeds")
	GameState.reset_new_game()
	assert(GameState.load_game(), "Isolated prologue reload succeeds")
	assert(GameState.player_name == "顾长风" and GameState.prologue_completed and GameState.tutorial_completed and GameState.claimed_rewards.has("cv_starter_kit"), "Reloaded prologue save preserves all flags & anti-dup locks")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

	print("[E2E PROLOGUE] ALL CHECKS PASSED!")
	get_tree().quit(0)
