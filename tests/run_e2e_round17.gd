extends Node

# Scoped Round 17 Silent Real-Window Verification (docs/TEST_STRATEGY.md)
# Verifies WITHOUT faking faction numbers or auto-recruiting Sima Yi:
#   1. Starting with Xu Chu + Guo Jia (genuine Wei 2/3, Sima Yi lead LOCKED!).
#   2. Xun Yu's original cross-town Tuntian Land-Registry Falsification quest:
#      - Meet Xun Yu at Xuchang Yamen frontage -> start Tuntian audit
#      - Confront Steward Cui & deduce chronological boundary forgery -> cui_forged_deed_note
#      - Travel to Huaiyin Town & obtain untouched Runan land counterfoil from Elder Zhou -> runan_land_counterfoil
#      - Return to Xuchang -> Lawful Audit public resolution -> Xun Yu joins party!
#   3. Wei count naturally ticks 2 -> 3 (Xu Chu + Guo Jia + Xun Yu), naturally triggering Sima Yi's lead!
#      - Shu (0/3) and Wu (0/3) remain strictly independent.
#      - Xuchang Courier naturally delivers [河内司马氏封缄密札] (Sima Yi is NOT forced into party!).
#   4. Journal displays Wei 3/3 + Sima Yi lead + Xun Yu Tuntian resolution.
#   5. Live Tactical Battle verification (`xuchang_tuntian`):
#      - Xun Yu's unique `qingyi_cleanse` (ally_aoe cleanse+HP+MP+DEF ward), `wangzuo_ce` (pull+ATK buff),
#        and `qingyi_mingbian` battlefield aura negating enemy `enemy_shackle_blow` slow!
#   6. Huaiyin Elder Zhou revisit state + Isolated Multi-Slot Save & Cold Reload persistence!

const SHOT_DIR := "res://docs/screenshots"
const TEST_SLOT_DIR := "user://test_e2e_r17_slots/"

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
	print("[SHOT R17] %s -> err=%d (%dx%d)" % [full_path, err, img.get_width(), img.get_height()])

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

	# Start with 2 genuine Wei heroes already recruited (Xu Chu + Guo Jia), Wei = 2/3, Shu = 0/3, Wu = 0/3
	GameState.reset_new_game("清流侠客", false)
	GameState.quest_stage = 4
	GameState.world_flags["xuchang_case_resolved"] = true
	GameState.world_flags["xuchang_route"] = "wisdom"
	GameState.recruit_hero("xu_chu")
	GameState.recruit_hero("guojia")
	assert(GameState.get_faction_hero_count("wei") == 2, "Wei starts at genuine 2/3 (Xu Chu + Guo Jia)")
	assert(not bool(GameState.world_flags.get("sima_yi_lead_unlocked", false)), "Sima Yi lead MUST NOT unlock at Wei 2/3")

	# =========================================================================
	# A. Xuchang: Meet Xun Yu & Start Tuntian Yellow-Register Audit + Expose Cui's Forged Deed
	# =========================================================================
	SceneRouter.go_to("xuchang_main_street", Vector2(960, 560))
	await _wait_frames(14)
	var xc := get_tree().current_scene
	assert(xc._npc_xunyu != null and xc._npc_xunyu.visible, "Xun Yu NPC visible at Xuchang Yamen plaza")
	assert(xc._npc_cui != null and xc._npc_cui.visible, "Steward Cui NPC visible at Xuchang south plaza")
	assert(xc._npc_guard.bubble_lbl.text != "！河内密札", "Xuchang Courier must NOT show Sima Yi lead before Wei reaches 3/3")

	xc._trigger_interact("xunyu")
	await _wait_frames(8)
	await _snap("68_r17_xuchang_xunyu_case.webp")
	xc._on_dialogue_choice("xy_accept_audit")
	xc.dialogue._close()
	xc.hud.set_toolbar_visible(true)
	assert(bool(GameState.world_flags.get("xunyu_tuntian_started", false)), "Xun Yu Tuntian case started")

	# Audit Steward Cui's deed chronology -> deduce anachronism -> earn cui_forged_deed_note
	xc._trigger_interact("cui_steward")
	await _wait_frames(4)
	xc._on_dialogue_choice("cui_inspect_deed")
	await _wait_frames(4)
	xc._on_dialogue_choice("cui_flaw_correct")
	await _wait_frames(4)
	xc.dialogue._close()
	xc.hud.set_toolbar_visible(true)
	assert(GameState.has_item("cui_forged_deed_note"), "Deduced chronological forgery -> obtained cui_forged_deed_note")

	# =========================================================================
	# B. Cross-Town Audit in Huaiyin Town: Obtain Authentic Runan Land Counterfoil from Elder Zhou
	# =========================================================================
	SceneRouter.go_to("huaiyin_town", Vector2(610, 740))
	await _wait_frames(14)
	var hy := get_tree().current_scene
	assert(hy._npc_zhou.bubble_lbl.text == "！鱼鳞原簿", "Elder Zhou shows cross-town land counterfoil bubble")
	hy._trigger_interact("elder_zhou")
	await _wait_frames(4)
	hy._on_dialogue_choice("zhou_give_counterfoil")
	await _wait_frames(4)
	hy.dialogue._close()
	hy.hud.set_toolbar_visible(true)
	assert(GameState.has_item("runan_land_counterfoil"), "Obtained untouched Runan land counterfoil from Elder Zhou")

	# =========================================================================
	# C. Return to Xuchang -> Lawful Audit Resolution -> Xun Yu Joins -> Natural Wei 3/3 Sima Yi Lead!
	# =========================================================================
	SceneRouter.go_to("xuchang_main_street", Vector2(960, 560))
	await _wait_frames(14)
	xc = get_tree().current_scene
	xc._trigger_interact("xunyu")
	await _wait_frames(4)
	xc._on_dialogue_choice("xy_resolve_lawful")
	await _wait_frames(8)
	xc.dialogue._close()
	xc.hud.set_toolbar_visible(true)

	assert(bool(GameState.world_flags.get("xunyu_tuntian_resolved", false)), "Xun Yu Tuntian case resolved via Lawful Audit")
	assert(GameState.has_hero("xunyu"), "Xun Yu genuinely joined party")
	assert(GameState.has_item("wangzuo_tablet"), "Received Lawful Audit accessory wangzuo_tablet")
	assert(not xc._npc_xunyu.visible and not xc._npc_cui.visible, "Xun Yu joins party & Steward Cui leaves plaza after resolution")
	assert(GameState.get_faction_hero_count("wei") == 3, "Wei count naturally reached 3/3 (Xu Chu + Guo Jia + Xun Yu)")
	assert(bool(GameState.world_flags.get("sima_yi_lead_unlocked", false)), "Sima Yi lead naturally unlocked at Wei 3/3")
	assert(not GameState.has_hero("simayi") and not GameState.has_hero("sima_yi"), "Sima Yi is NOT forced into party")
	assert(xc._npc_guard.bubble_lbl.text == "！河内密札", "Xuchang Courier immediately displays Sima Yi sealed letter bubble!")

	# Talk to Xuchang Courier to naturally receive Sima Yi's sealed letter
	xc.player.position = Vector2(1140, 690)
	xc.camera.position = xc.player.position
	xc._trigger_interact("xuchang_courier")
	await _wait_frames(8)
	# Advance to Sima Yi's actual letter text (page 2) for screenshot!
	xc.dialogue.advance()
	await _wait_frames(6)
	await _snap("69_r17_sima_yi_lead_courier.webp")
	xc.dialogue._close()
	xc.hud.set_toolbar_visible(true)
	assert(GameState.has_item("sima_yi_sealed_note") and bool(GameState.world_flags.get("sima_yi_note_received", false)), "Received Sima Yi sealed note naturally from Xuchang Courier")

	# Open Journal to verify Wei 3/3 + Sima Yi lead + Xun Yu Tuntian + Independent Shu/Wu (0/3)
	xc.hud.toggle_journal_modal()
	await _wait_frames(8)
	await _snap("70_r17_journal_wei_three_heroes.webp")
	xc.hud.close_modals()

	# =========================================================================
	# D. Verify Xun Yu in Live 4-Hero Tactical Combat (Cleanse Ward AoE + Wangzuo Ce + Mingbian Aura!)
	# =========================================================================
	assert(GameState.is_in_battle_squad("xunyu"), "Xun Yu fits directly into 4-hero battle squad (Lin+Xu+Guo+Xun)")
	SceneRouter.start_battle({
		"mode": "xuchang_tuntian",
		"is_story_battle": false,
		"enemies": ["cui_retainer_cap", "cui_shield_guard", "cui_bow_guard"],
		"return_scene": "xuchang_main_street",
		"return_pos": Vector2(960, 560),
		"title": "许昌城郊屯田 · 驱逐崔氏豪奴战",
		"subtitle": "荀彧王佐上阵：清议明辨光环免缓行/降攻，清议明心与王佐策算护阵赋能（允许撤退）"
	})
	await _wait_frames(18)
	var bt := get_tree().current_scene
	assert(bt._team_has_passive("ally", "qingyi_mingbian"), "Xun Yu's Qingyi Mingbian battlefield aura is active")

	# Verify Mingbian Aura blocks enemy_shackle_blow slow_turns on an ally!
	var lin_u: Dictionary = {}
	var xy_u: Dictionary = {}
	var enemy_u: Dictionary = {}
	for u in bt.units:
		if String(u["uid"]) == "lin_qingyun": lin_u = u
		elif String(u["uid"]) == "xunyu": xy_u = u
		elif String(u["team"]) == "enemy" and enemy_u.is_empty(): enemy_u = u
	assert(not xy_u.is_empty() and not lin_u.is_empty() and not enemy_u.is_empty(), "Battle spawned Protagonist, Xun Yu & Cui Retainers")
	var shackle_sk: Dictionary = DataRegistry.get_skill("enemy_shackle_blow")
	await bt._apply_skill_effect(enemy_u, shackle_sk, Vector2i(lin_u["cell"]))
	await _wait_frames(4)
	assert(int(lin_u["slow_turns"]) == 0, "Xun Yu's Qingyi Mingbian aura negated enemy_shackle_blow slow!")

	# Test Xun Yu's unique ally_aoe `qingyi_cleanse` (heals HP+MP & grants +6 DEF ward to nearby allies!)
	lin_u["hp"] = maxi(20, int(lin_u["hp"]) - 30)
	lin_u["mp"] = maxi(5, int(lin_u["mp"]) - 15)
	var pre_lin_hp: int = int(lin_u["hp"])
	var pre_lin_mp: int = int(lin_u["mp"])
	xy_u["cell"] = Vector2i(1, 2) # Adjacent to lin_qingyun (1,1), xu_chu (2,3), guojia (1,3)!
	bt.unit_nodes[String(xy_u["uid"])].position = bt.cell_to_screen(Vector2i(1, 2))
	bt.current_unit = xy_u
	bt._refresh_status_strip()
	var qy_sk: Dictionary = DataRegistry.get_skill("qingyi_cleanse")
	await bt._apply_skill_effect(xy_u, qy_sk, Vector2i(xy_u["cell"]))
	await _wait_frames(4)
	assert(int(lin_u["hp"]) > pre_lin_hp and int(lin_u["mp"]) > pre_lin_mp and int(lin_u["def_buff"]) == 6, "Xun Yu's Qingyi Cleanse restored HP+MP and granted +6 DEF ward across nearby allies!")

	# Test Xun Yu's unique `wangzuo_ce` (pulls ally timeline & grants +7 ATK buff!)
	var pre_t: float = float(lin_u["next_time"])
	var wz_sk: Dictionary = DataRegistry.get_skill("wangzuo_ce")
	await bt._apply_skill_effect(xy_u, wz_sk, Vector2i(lin_u["cell"]))
	assert(float(lin_u["next_time"]) < pre_t and int(lin_u["atk_buff"]) == 7, "Xun Yu's Wangzuo Ce pulled ally timeline and granted +7 ATK buff!")
	# Show Xun Yu's own action turn & unique skill submenu (王佐策算 I + 清议明心) with clear buffs in log!
	bt.current_unit = xy_u
	bt._refresh_status_strip()
	bt._open_main_menu()
	bt._open_skill_submenu()
	await _wait_frames(18)
	await _snap("71_r17_xunyu_tactical_support.webp")

	# Clean retreat back to Xuchang so manual save is enabled outside battle
	bt._execute_retreat()
	await _wait_frames(14)

	# =========================================================================
	# E. Huaiyin Revisit State & Isolated Multi-Slot Save / Cold Reload Check
	# =========================================================================
	SceneRouter.go_to("huaiyin_town", Vector2(610, 740))
	await _wait_frames(12)
	hy = get_tree().current_scene
	hy._trigger_interact("elder_zhou")
	await _wait_frames(6)
	assert(hy.dialogue._lines.size() >= 2, "Elder Zhou displays reactive post-Tuntian revisit praise for Xun Yu")
	hy.dialogue._close()
	hy.hud.set_toolbar_visible(true)

	assert(GameState.save_to_slot(1), "Save Round 17 state to Manual Slot 1")
	var meta1: Dictionary = GameState.get_slot_metadata(1)
	assert(String(meta1["faction_summary"]) == "魏 3 · 蜀 0 · 吴 0", "Slot metadata accurately reports Wei 3 · Shu 0 · Wu 0")

	GameState.reset_new_game("临时空档", false)
	assert(not GameState.has_hero("xunyu") and GameState.get_faction_hero_count("wei") == 0, "Cold reset cleared Xun Yu and Wei count")
	assert(GameState.load_from_slot(1), "Reloaded Manual Slot 1")
	assert(GameState.has_hero("xunyu") and GameState.get_faction_hero_count("wei") == 3, "Cold reload restored Xun Yu & Wei 3/3")
	assert(bool(GameState.world_flags.get("xunyu_tuntian_resolved", false)) and GameState.has_item("sima_yi_sealed_note"), "Cold reload restored Tuntian resolution & Sima Yi sealed note")

	_cleanup_test_slots()
	print("[E2E ROUND 17] ALL SCOPED CHECKS PASSED!")
	get_tree().quit(0)
