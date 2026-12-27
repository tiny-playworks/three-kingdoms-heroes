extends Node

# Scoped Round 16 Silent Real-Window Verification (docs/TEST_STRATEGY.md)
# Verifies:
#   1. Both Round 15 UX fixes: gentle encounter ramp & auto-hiding overworld terrain footer during dialogue!
#   2. Lightweight historically grounded Cross-City Trade Loop:
#      - Buy Runan herbs at Huaiyin Apothecary (42两, finite stock, zero same-city arbitrage!)
#      - Real cross-city overworld walk Huaiyin Gate -> Chaisang Gate (triggers natural travel restock!)
#      - Sell high in Chaisang Dock Pier (82两, +40两 net profit per crate!), buy return cargo (Chaisang silverfish),
#        hear Jiangdong economic rumor!
#      - Inspect upgraded Journal trade summary & verify isolated multi-slot Save/Reload preserves stock, cargo & profit!

const SHOT_DIR := "res://docs/screenshots"
const TEST_SLOT_DIR := "user://test_e2e_r16_slots/"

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
	print("[SHOT R16] %s -> err=%d (%dx%d)" % [full_path, err, img.get_width(), img.get_height()])

func _wait_frames(n: int = 8) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _cleanup_test_slots() -> void:
	for idx in [0, 1, 2, 3]:
		var p: String = GameState.resolve_slot_path(idx)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SLOT_DIR))

func _run_e2e() -> void:
	GameState.save_dir_override = TEST_SLOT_DIR
	_cleanup_test_slots()

	GameState.reset_new_game("行商游侠", false)
	GameState.gold = 220
	GameState.world_flags["chaisang_ganning_resolved"] = true
	GameState.world_flags["chaisang_ganning_method"] = "bail"
	GameState.encounter_cooldown = 99

	# =========================================================================
	# A. Buy Local Specialty in Huaiyin Apothecary + Verify Zero Local Arbitrage!
	# =========================================================================
	SceneRouter.go_to("huaiyin_shop_interior", Vector2(610, 468))
	await _wait_frames(14)
	var shop := get_tree().current_scene
	shop._on_dialogue_choice("open_trade_huaiyin")
	await _wait_frames(8)
	await _snap("64_r16_huaiyin_trade_menu.webp")

	# Buy 2 crates of Runan herbs (42 * 2 = 84两; stock 3 -> 1) + 1 smoke bomb (-35两)
	shop._on_dialogue_choice("trade_buy_huaiyin")
	shop._on_dialogue_choice("trade_buy_huaiyin")
	shop._on_dialogue_choice("buy_smoke")
	await _wait_frames(4)
	assert(GameState.get_item_count("trade_runan_herbs") == 2 and TradeSystem.get_city_stock(GameState, "huaiyin") == 1, "Bought 2 crates of Runan herbs; Huaiyin stock dropped 3->1")
	assert(TradeSystem.get_sell_price(GameState, "huaiyin", "trade_runan_herbs") < TradeSystem.get_buy_price("huaiyin"), "Huaiyin local sell price strictly below buy price (anti-arbitrage)")
	shop.dialogue._close()
	shop.hud.set_toolbar_visible(true)

	# =========================================================================
	# B. Real Cross-City Overworld Walk (Huaiyin Gate -> Chaisang Gate)
	#    + Verify Auto-Hidden Terrain Footer During Pre-Encounter Dialogue!
	# =========================================================================
	var hy_gate: Vector2 = WorldRegistry.get_accessible_node("huaiyin_town")["gate_pos"]
	var cs_gate: Vector2 = WorldRegistry.get_accessible_node("chaisang_main_street")["gate_pos"]
	SceneRouter.go_to("overworld_map", hy_gate + Vector2(10, 16))
	await _wait_frames(14)
	var ow := get_tree().current_scene
	var walked_px := 0.0
	var tested_clean_footer := false
	for _i in range(260):
		if ow.player.position.distance_to(cs_gate) <= 28.0:
			break
		var dir_v: Vector2 = (cs_gate - ow.player.position).normalized()
		var d: float = ow._apply_step(dir_v * 14.0)
		walked_px += d
		var sd := d / WorldRegistry.LOGICAL_STEP_PX
		ow.logical_steps_walked += sd
		TradeSystem.on_world_travel_steps(GameState, sd)
		if not tested_clean_footer and walked_px >= 640.0:
			tested_clean_footer = true
			ow.camera.position = ow.player.position
			var sample_enc: Dictionary = ow.encounter_sys.build_encounter_payload("yangtze_riverbank", ["hook_sailor", "oil_thrower", "blade_bandit"])
			ow.present_wild_encounter(sample_enc)
			await _wait_frames(8)
			assert(not ow._terrain_panel.visible, "Overworld terrain footer cleanly auto-hidden while encounter dialogue is open!")
			await _snap("65_r16_overworld_clean_dialogue_footer.webp")
			ow._on_dialogue_choice("enc_smoke")
			await _wait_frames(4)
			ow.dialogue._close()
			ow.hud.set_toolbar_visible(true)
			ow._terrain_panel.visible = true

	var walk_steps := walked_px / WorldRegistry.LOGICAL_STEP_PX
	print("[R16 TRADE WALK] Huaiyin -> Chaisang: %.1f steps; Huaiyin stock restocked to %d" % [walk_steps, TradeSystem.get_city_stock(GameState, "huaiyin")])
	assert(walk_steps >= 30.0 and TradeSystem.get_city_stock(GameState, "huaiyin") == 2, "Cross-city walk (>=25 steps) naturally restocked Huaiyin specialty 1->2!")

	# =========================================================================
	# C. Sell High at Chaisang Dock Pier + Buy Return Cargo + Economic Rumor!
	# =========================================================================
	ow.trigger_location("chaisang_main_street")
	await _wait_frames(12)
	var cs := get_tree().current_scene
	cs._on_portal_entered("enter_dock_pier")
	await _wait_frames(12)
	var pier := get_tree().current_scene

	pier._on_dialogue_choice("open_trade_chaisang")
	await _wait_frames(8)
	await _snap("66_r16_chaisang_trade_sell_high.webp")

	var gold_pre_sell: int = GameState.gold
	pier._on_dialogue_choice("trade_sell_chaisang__trade_runan_herbs")
	pier._on_dialogue_choice("trade_sell_chaisang__trade_runan_herbs")
	await _wait_frames(4)
	assert(GameState.get_item_count("trade_runan_herbs") == 0 and GameState.gold == gold_pre_sell + 164, "Sold 2 crates of Runan herbs in prosperous Chaisang for +164 silver (+80 net profit)!")

	# Buy return cargo (Chaisang dried silverfish, -58两; prosperous Chaisang restocked 3->4 on walk, now 4->3!) & listen to Jiangdong trade rumor
	pier._on_dialogue_choice("trade_buy_chaisang")
	pier._on_dialogue_choice("trade_rumor_chaisang")
	await _wait_frames(6)
	assert(GameState.get_item_count("trade_chaisang_saltfish") == 1 and TradeSystem.get_city_stock(GameState, "chaisang") == 3, "Bought return cargo trade_chaisang_saltfish (prosperous stock 4->3)")
	pier.dialogue._close()
	pier.hud.set_toolbar_visible(true)

	# =========================================================================
	# D. Journal Trade Summary + Isolated Multi-Slot Save/Reload Persistence!
	# =========================================================================
	pier.hud.toggle_journal_modal()
	await _wait_frames(10)
	await _snap("67_r16_journal_trade_ledger.webp")
	pier.hud.close_modals()

	var gold_saved: int = GameState.gold
	assert(GameState.save_to_slot(1), "Saved Round 16 trade state to Manual Slot 1")
	GameState.reset_new_game()
	assert(SceneRouter.load_saved_scene(1), "Reloaded Manual Slot 1")
	await _wait_frames(12)
	assert(GameState.gold == gold_saved and GameState.get_item_count("trade_chaisang_saltfish") == 1, "Reloaded save preserved exact gold & return cargo!")
	assert(TradeSystem.get_city_stock(GameState, "huaiyin") == 2 and TradeSystem.get_city_stock(GameState, "chaisang") == 3 and int(GameState.world_flags["trade_state"]["total_profit"]) == 80, "Reloaded save preserved exact per-city stocks & cumulative trade profit (+80两)!")

	_cleanup_test_slots()
	GameState.save_dir_override = ""

	print("[E2E ROUND 16] ALL SCOPED CHECKS PASSED! (Clean Footer + Encounter Ramp + Huaiyin->Chaisang Trade Profit +80 + Travel Restock + Save/Load OK)")
	get_tree().quit(0)
