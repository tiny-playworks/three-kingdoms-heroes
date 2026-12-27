extends Node

# Scoped Round 18 Silent Real-Window Verification (docs/TEST_STRATEGY.md)
# Verifies:
#   1. Lu Su (鲁肃 · 东吴第二名将) grows organically from Chaisang witness into independent recruitment arc
#      without touching Gan Ning's original case or leaking across Wei/Shu/Wu thresholds!
#   2. Multi-item trade UI copy clearly distinguishes single unit price (单价) vs bulk total price (全售×N · 总计)!
#   3. Real cross-city cargo (`trade_runan_herbs` bought in Huaiyin) breaks Chaisang grain cartel -> Lu Su joins!
#   4. 6-hero roster + 4-hero battle squad rotation (`toggle_squad_member`) + Lu Su JP upgrade (`指囷济军 II`)!
#   5. Live tactical battle verification of Lu Su's unique skills (`指囷济军 II` wide AoE HP/MP/pull + `和衷调停` push/weaken/self-MP)!
#   6. Chaisang revisit + Lu Su `+4两` imported trade bonus + Multi-slot Save/Cold Reload persistence!

const SHOT_DIR := "res://docs/screenshots"
const TEST_SLOT_DIR := "user://test_e2e_r18_slots/"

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
	print("[SHOT R18] %s -> err=%d (%dx%d)" % [full_path, err, img.get_width(), img.get_height()])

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

	# Setup realistic post-R17 state: Wei 3/3 (Xu Chu+Guo Jia+Xun Yu), Shu 1/3 (Guan Yu), Wu 1/3 (Gan Ning)
	GameState.reset_new_game("江东商侠", false)
	GameState.gold = 260
	GameState.quest_stage = 4
	GameState.world_flags["xuchang_case_resolved"] = true
	GameState.world_flags["xunyu_tuntian_resolved"] = true
	GameState.world_flags["nanyang_guanyu_resolved"] = true
	GameState.world_flags["chaisang_ganning_resolved"] = true
	GameState.world_flags["chaisang_ganning_method"] = "bail"
	GameState.recruit_hero("xu_chu")
	GameState.recruit_hero("guojia")
	GameState.recruit_hero("xunyu")
	GameState.recruit_hero("guanyu")
	GameState.recruit_hero("ganning")
	assert(GameState.get_faction_hero_count("wei") == 3 and GameState.get_faction_hero_count("shu") == 1 and GameState.get_faction_hero_count("wu") == 1, "Initial 3-faction counts exact: Wei 3, Shu 1, Wu 1")

	# Legitimately purchase 2 crates of Runan herbs from Huaiyin stock for cross-city trade & Lu Su relief!
	assert(bool(TradeSystem.buy_local_good(GameState, "huaiyin")["ok"]) and bool(TradeSystem.buy_local_good(GameState, "huaiyin")["ok"]), "Purchased 2 crates of Runan herbs from Huaiyin")
	assert(GameState.get_item_count("trade_runan_herbs") == 2, "Carrying 2 crates of Runan herbs")

	# =========================================================================
	# A. Chaisang Riverfront: Meet Lu Su -> Independent Grain-Cartel Dilemma
	# =========================================================================
	SceneRouter.go_to("chaisang_main_street", Vector2(825, 595))
	await _wait_frames(14)
	var cs := get_tree().current_scene
	assert(cs._npc_lusu != null and cs._npc_lusu.visible and cs._npc_lusu.bubble_lbl.text == "！指囷商困", "Lu Su visible in Chaisang with grain-cartel bubble after Gan Ning resolution")
	cs._trigger_interact("lusu_witness")
	await _wait_frames(8)
	await _snap("72_r18_chaisang_lusu_crisis.webp")
	cs._on_dialogue_choice("ls_start_crisis")
	cs.dialogue._close()
	cs.hud.set_toolbar_visible(true)
	assert(bool(GameState.world_flags.get("chaisang_lusu_started", false)), "Lu Su independent crisis started cleanly")

	# =========================================================================
	# B. Chaisang Dock Pier: Verify Crystal-Clear Unit/Total Trade Copy (x2) & Sell 1 Crate
	# =========================================================================
	SceneRouter.go_to("chaisang_dock_pier", Vector2(1010, 520))
	await _wait_frames(14)
	var pier := get_tree().current_scene
	pier._on_dialogue_choice("open_trade_chaisang")
	await _wait_frames(8)
	await _snap("73_r18_trade_unit_total_copy.webp")
	# Sell 1 crate cleanly (leaving 1 crate for Lu Su's relief clinic!)
	var pre_gold_s1: int = GameState.gold
	pier._on_dialogue_choice("trade_sell_chaisang__trade_runan_herbs")
	await _wait_frames(4)
	assert(GameState.get_item_count("trade_runan_herbs") == 1 and GameState.gold == pre_gold_s1 + 82, "Sold 1 crate of Runan herbs at prosperous Chaisang unit price 82")
	pier.dialogue._close()
	pier.hud.set_toolbar_visible(true)

	# =========================================================================
	# C. Return to Chaisang Market -> Deliver North Cargo to Lu Su -> Lu Su Joins (Wu 2/3, Zhou Yu Locked!)
	# =========================================================================
	SceneRouter.go_to("chaisang_main_street", Vector2(825, 595))
	await _wait_frames(14)
	cs = get_tree().current_scene
	assert(cs._npc_lusu.bubble_lbl.text == "！平粜定约", "Lu Su bubble updates when carrying north specialty")
	cs._trigger_interact("lusu_witness")
	await _wait_frames(4)
	cs._on_dialogue_choice("ls_resolve_trade__trade_runan_herbs")
	await _wait_frames(8)
	cs.dialogue._close()
	cs.hud.set_toolbar_visible(true)

	assert(bool(GameState.world_flags.get("chaisang_lusu_resolved", false)) and GameState.has_hero("lusu"), "Lu Su joined party via cross-city north cargo relief")
	assert(not cs._npc_lusu.visible, "Lu Su NPC leaves street after joining party")
	assert(GameState.has_item("zhiqun_jade_abacus"), "Received Zhiqun Jade Abacus reward")
	assert(GameState.get_faction_hero_count("wu") == 2 and not bool(GameState.get_faction_progress()["wu"]["strategist_unlocked"]), "Wu is now 2/3 (Gan Ning + Lu Su) and Zhou Yu stays strictly locked")
	assert(GameState.get_faction_hero_count("wei") == 3 and GameState.get_faction_hero_count("shu") == 1, "Wei (3/3) and Shu (1/3) remain completely independent")
	assert(TradeSystem.get_sell_price(GameState, "chaisang", "trade_runan_herbs") == 86, "Lu Su passive immediately boosts imported Chaisang herbs price 82 -> 86")

	# =========================================================================
	# D. 4-Hero Squad Rotation & Lu Su JP Upgrade (指囷济军 I -> II) in Party Modal
	# =========================================================================
	assert(not GameState.is_in_battle_squad("lusu"), "7th total hero Lu Su safely starts on standby bench when 4-hero squad is full")
	assert(bool(GameState.toggle_squad_member("xu_chu")["ok"]), "Moved Xu Chu to standby bench")
	assert(bool(GameState.toggle_squad_member("lusu")["ok"]) and GameState.is_in_battle_squad("lusu"), "Rotated Lu Su into 4-hero active battle squad")
	var up_res: Dictionary = GameState.learn_skill_with_jp("lusu", "zhiqun_supply_2")
	assert(bool(up_res["ok"]) and GameState.party["lusu"]["equipped_active"].has("zhiqun_supply_2"), "Lu Su spent 100 JP to upgrade Zhiqun Supply I -> II")
	cs.hud._selected_char_id = "lusu"
	cs.hud.toggle_party_modal()
	await _wait_frames(8)
	await _snap("74_r18_lusu_party_squad_jp.webp")
	cs.hud.close_modals()

	# =========================================================================
	# E. Live Tactical Battle Verification of Lu Su's Logistics & Mediation Skills!
	# =========================================================================
	SceneRouter.start_battle({
		"mode": "wild",
		"biome": "yangtze_riverbank",
		"region_id": "yangtze_riverbank",
		"is_story_battle": false,
		"enemies": ["hook_sailor", "oil_thrower", "blade_bandit"],
		"return_scene": "chaisang_main_street",
		"return_pos": Vector2(825, 595),
		"title": "柴桑江岸 · 鲁肃后勤调停实战",
		"subtitle": "检验「指囷济军 II」3格群补血蓝微拉条与「和衷调停」推条降攻回蓝"
	})
	await _wait_frames(18)
	var bt := get_tree().current_scene
	var ls_u: Dictionary = {}
	var lin_u: Dictionary = {}
	var en_u: Dictionary = {}
	for u in bt.units:
		if String(u["uid"]) == "lusu": ls_u = u
		elif String(u["uid"]) == "lin_qingyun": lin_u = u
		elif String(u["team"]) == "enemy" and en_u.is_empty(): en_u = u
	assert(not ls_u.is_empty() and not lin_u.is_empty() and not en_u.is_empty(), "Battle spawned Protagonist, Lu Su & river enemies")

	# Test Lu Su's unique `zhiqun_supply_2` (3-tile Ally AoE: +58 HP, +30 MP, -16 pull!)
	lin_u["hp"] = maxi(20, int(lin_u["hp"]) - 50)
	lin_u["mp"] = maxi(5, int(lin_u["mp"]) - 28)
	var pre_hp: int = int(lin_u["hp"])
	var pre_mp: int = int(lin_u["mp"])
	var pre_nt: float = float(lin_u["next_time"])
	ls_u["cell"] = Vector2i(1, 2)
	bt.unit_nodes[String(ls_u["uid"])].position = bt.cell_to_screen(Vector2i(1, 2))
	var zq_sk: Dictionary = DataRegistry.get_skill("zhiqun_supply_2")
	await bt._apply_skill_effect(ls_u, zq_sk, Vector2i(ls_u["cell"]))
	await _wait_frames(4)
	assert(int(lin_u["hp"]) > pre_hp and int(lin_u["mp"]) > pre_mp and float(lin_u["next_time"]) < pre_nt, "Zhiqun Supply II restored HP+MP and pulled timeline across allies!")

	# Test Lu Su's unique `hezhong_mediate` (Range 3 diplomatic pacify: enemy push +40, atk_debuff -8, Lu Su +10 MP!)
	ls_u["mp"] = maxi(10, int(ls_u["mp"]) - 20)
	var ls_mp_pre: int = int(ls_u["mp"])
	var en_nt_pre: float = float(en_u["next_time"])
	en_u["cell"] = Vector2i(3, 2) # Within range 3 of Lu Su (1,2)
	bt.unit_nodes[String(en_u["uid"])].position = bt.cell_to_screen(Vector2i(3, 2))
	var hz_sk: Dictionary = DataRegistry.get_skill("hezhong_mediate")
	await bt._apply_skill_effect(ls_u, hz_sk, Vector2i(en_u["cell"]))
	assert(float(en_u["next_time"]) > en_nt_pre and int(en_u["atk_debuff"]) == 8 and int(ls_u["mp"]) == ls_mp_pre + 10, "Hezhong Mediate pushed enemy, dropped ATK -8, and restored +10 MP to Lu Su!")

	bt.current_unit = ls_u
	bt._refresh_status_strip()
	bt._open_main_menu()
	bt._open_skill_submenu()
	await _wait_frames(18)
	await _snap("75_r18_lusu_tactical_logistics.webp")

	# Retreat cleanly & verify Save/Cold Reload persistence!
	bt._execute_retreat()
	await _wait_frames(14)

	# Revisit Boatman in Chaisang Market -> verifies post-resolution dialogue
	cs = get_tree().current_scene
	cs._trigger_interact("dock_boatman")
	await _wait_frames(4)
	cs.dialogue._close()
	cs.hud.set_toolbar_visible(true)

	assert(GameState.save_to_slot(1), "Save Round 18 state to Manual Slot 1")
	var meta1: Dictionary = GameState.get_slot_metadata(1)
	assert(String(meta1["faction_summary"]) == "魏 3 · 蜀 1 · 吴 2", "Slot metadata accurately reports Wei 3 · Shu 1 · Wu 2")

	GameState.reset_new_game("临时空档", false)
	assert(not GameState.has_hero("lusu") and GameState.get_faction_hero_count("wu") == 0, "Cold reset cleared Lu Su")
	assert(GameState.load_from_slot(1), "Reloaded Manual Slot 1")
	assert(GameState.has_hero("lusu") and GameState.is_in_battle_squad("lusu") and GameState.get_faction_hero_count("wu") == 2, "Cold reload restored Lu Su, 4-hero squad & Wu 2/3")
	assert(GameState.party["lusu"]["equipped_active"].has("zhiqun_supply_2") and bool(GameState.world_flags.get("chaisang_lusu_resolved", false)), "Cold reload restored Lu Su JP upgrade & quest resolution")

	_cleanup_test_slots()
	print("[E2E ROUND 18] ALL SCOPED CHECKS PASSED!")
	get_tree().quit(0)
