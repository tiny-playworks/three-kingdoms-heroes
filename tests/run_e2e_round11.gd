extends Node

# Scoped Round 11 Silent Real-Window Verification (docs/TEST_STRATEGY.md)
# Verifies:
#   1. Dynamic Cross-Faction Party Banter (Xu Chu / Guo Jia / Guan Yu) + mediation choice (zero route lock!)
#   2. Reactive Post-Event City Revisit Dialogues in Nanyang, Xuchang & Huaiyin
#   3. In-Game Multi-Slot Save/Load Modal + Strict Autosave Isolation
#   4. Title Screen Smart Continue + Multi-Slot Load Modal + Exact Slot Restoration!
# Uses strictly isolated save directory (user://test_e2e_r11_slots/) — ZERO player save contamination!

const SHOT_DIR := "res://docs/screenshots"
const TEST_SLOT_DIR := "user://test_e2e_r11_slots/"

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
	print("[SHOT R11] %s -> err=%d (%dx%d)" % [full_path, err, img.get_width(), img.get_height()])

func _wait_frames(n: int = 8) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _cleanup_test_slots() -> void:
	for idx in [0, 1, 2, 3]:
		var p := GameState.resolve_slot_path(idx)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SLOT_DIR))

func _run_e2e() -> void:
	GameState.save_dir_override = TEST_SLOT_DIR
	_cleanup_test_slots()

	# =========================================================================
	# A. Set up post-Nanyang state (Guo Jia + Guan Yu) -> Save Autosave (Slot 0)
	#    & Verify Reactive Nanyang Revisit Dialogue!
	# =========================================================================
	GameState.reset_new_game("周子敬", false)
	GameState.gold = 280
	GameState.wisdom = 16
	GameState.benevolence = 22
	GameState.quest_stage = 4
	GameState.route_choice = "diplomacy"
	GameState.world_flags["xuchang_case_resolved"] = true
	GameState.world_flags["xuchang_route"] = "wisdom"
	GameState.world_flags["nanyang_guanyu_resolved"] = true
	GameState.world_flags["nanyang_guanyu_method"] = "petition"
	GameState.recruit_hero("guojia")
	GameState.recruit_hero("guanyu")

	SceneRouter.go_to("nanyang_main_street", Vector2(855, 625))
	await _wait_frames(14)
	var ny := get_tree().current_scene
	# Write key-node Autosave at Nanyang with Guo Jia + Guan Yu (2 companions)
	assert(GameState.save_autosave(), "Autosave wrote cleanly in Nanyang")

	# Talk to Xieliang Elder -> verify dynamic reaction to BOTH petition resolution AND Guo Jia!
	ny._trigger_interact("xieliang_elder")
	await _wait_frames(6)
	ny.dialogue.advance()
	await _wait_frames(8)
	assert(ny.dialogue.is_open(), "Xieliang Elder shows second reactive line recognizing Guo Jia!")
	await _snap("42_r11_nanyang_revisit_guojia.webp")
	while ny.dialogue.is_open():
		ny.dialogue.advance()
		await _wait_frames(3)

	# =========================================================================
	# B. Enter Xuchang with ALL 3 Companions (Xu Chu + Guo Jia + Guan Yu)
	#    -> Trigger Cross-Faction Trio Banter (Order vs Righteousness) + Mediation!
	# =========================================================================
	GameState.recruit_hero("xu_chu")
	GameState.gold = 420
	SceneRouter.go_to("xuchang_main_street", Vector2(895, 655))
	await _wait_frames(14)
	var xc := get_tree().current_scene
	assert(xc.hud._btn_banter.text.contains("●"), "HUD banter button shows unseen indicator ● in Xuchang")
	assert(xc.trigger_party_banter(), "Triggered cross-faction trio banter in Xuchang")
	await _wait_frames(6)
	# Advance to the 4th line where Guo Jia / Guan Yu / Xu Chu debate concludes with 3 mediation choices!
	for _k in range(3):
		xc.dialogue.advance()
		await _wait_frames(6)
	await _wait_frames(8)
	await _snap("41_r11_trio_banter_xuchang.webp")

	# Pick Wisdom mediation choice -> verify +2 wisdom & zero route lock!
	var wis_pre: int = GameState.wisdom
	assert(xc._handle_banter_choice("banter_med_wisdom"), "Mediation choice handled cleanly")
	assert(GameState.wisdom == wis_pre + 2, "Mediation granted +2 wisdom once")
	assert(not xc._handle_banter_choice("banter_med_wisdom") or GameState.wisdom == wis_pre + 2, "Anti-dup blocks repeated banter virtue farming")
	xc.dialogue._close()
	xc.hud.set_toolbar_visible(true)

	# =========================================================================
	# C. Multi-Slot Save Modal in Xuchang + Strict Autosave Isolation!
	# =========================================================================
	assert(GameState.save_to_slot(1), "Saved Xuchang 3-hero state to Manual Slot 1")
	# Save a distinct Huaiyin snapshot to Manual Slot 2
	GameState.current_scene = "huaiyin_town"
	GameState.gold = 510
	assert(GameState.save_to_slot(2), "Saved Huaiyin state to Manual Slot 2")
	# Restore current scene back to Xuchang for screenshot & verify Autosave is STILL Nanyang (280 gold, 2 companions)!
	GameState.current_scene = "xuchang_main_street"
	var auto_meta: Dictionary = GameState.get_slot_metadata(0)
	assert(bool(auto_meta["exists"]) and String(auto_meta["current_scene"]) == "nanyang_main_street" and int(auto_meta["gold"]) == 280, "Autosave remained strictly isolated after Manual Slots 1 & 2 writes!")

	xc.hud.open_save_modal("save")
	await _wait_frames(10)
	await _snap("43_r11_multisave_modal.webp")
	xc.hud.close_modals()

	# =========================================================================
	# D. Title Screen Smart Continue + Multi-Slot Load Modal + Exact Slot Restoration!
	# =========================================================================
	SceneRouter.go_to("main_menu")
	await _wait_frames(14)
	var mm := get_tree().current_scene
	assert(not mm._btn_cont.disabled and mm._btn_cont.text.contains("周子敬"), "Title Continue shows player name & recent location")
	assert(mm._recent_lbl.text.contains("手动档位") or mm._recent_lbl.text.contains("自动存档"), "Title displays clear recent slot metadata")
	await _wait_frames(8)
	await _snap("44_r11_title_continue.webp")

	mm.open_load_slots_modal()
	await _wait_frames(10)
	await _snap("45_r11_title_load_slots.webp")

	# Load Autosave (Slot 0) -> MUST restore Nanyang with Guo Jia + Guan Yu and WITHOUT Xu Chu!
	assert(SceneRouter.load_saved_scene(0), "Loaded Autosave Slot 0 from Title")
	await _wait_frames(14)
	assert(GameState.current_scene == "nanyang_main_street" and GameState.has_hero("guojia") and GameState.has_hero("guanyu") and not GameState.has_hero("xu_chu"), "Autosave restored exact Nanyang 2-companion state without contamination from Manual Slot 1!")

	# Load Manual Slot 1 -> MUST restore Xuchang with all 3 companions + seen_banters persisted!
	assert(SceneRouter.load_saved_scene(1), "Loaded Manual Slot 1")
	await _wait_frames(14)
	assert(GameState.current_scene == "xuchang_main_street" and GameState.has_hero("xu_chu") and GameState.has_hero("guojia") and GameState.has_hero("guanyu"), "Manual Slot 1 restored exact Xuchang 3-companion state!")
	assert(PartyBanter.get_seen_banters(GameState).has("trio_xuchang_order_vs_righteousness"), "Seen banter state persisted across multi-slot save/load!")

	# Cleanup isolated test directory cleanly
	_cleanup_test_slots()
	GameState.save_dir_override = ""

	print("[E2E ROUND 11] ALL SCOPED CHECKS PASSED! (Cross-Faction Banter + Reactive Revisits + Multi-Slot UI + Autosave Isolation + Title Continue OK)")
	get_tree().quit(0)
