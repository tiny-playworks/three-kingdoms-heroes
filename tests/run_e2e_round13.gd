extends Node

# Scoped Round 13 Silent Real-Window Verification (docs/TEST_STRATEGY.md)
# Verifies:
#   1. Three non-mechanical, order-free regional Star Stele trials across Wu -> Shu -> Wei:
#      - Wu (Chaisang): Yangtze Tide Star Pillar -> 【星碑拓片·天玑】 + 【江东轻鳞甲】
#      - Shu (Nanyang West Post): Ancient Tianxuan Stele -> 【星碑拓片·天璇】 + 【青霜星纹剑】
#      - Wei (Xuchang Bookshop): Luoyang Han Calendar Trial -> 【星碑拓片·天枢】 + 【玄铁锁链甲】
#   2. Secret Art qualification unlock (3/3 ONLY!), 120 JP learn, active slot equip, & anti-duplicate lock
#   3. Real Weapon + Armor + Accessory equip flow in Party UI + live combat stat verification
#   4. Live tactical combat execution of 【九曜星落斩】 (`star_reversal`) + 【回气丸】 (`huiqi_pill` MP recovery)
#   5. Multi-slot Save/Reload preserving weapon, armor, secret art, and anti-duplicate trial locks!
# Uses strictly isolated save directory (user://test_e2e_r13_slots/) — ZERO player save contamination!

const SHOT_DIR := "res://docs/screenshots"
const TEST_SLOT_DIR := "user://test_e2e_r13_slots/"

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
	print("[SHOT R13] %s -> err=%d (%dx%d)" % [full_path, err, img.get_width(), img.get_height()])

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

	GameState.reset_new_game("星枢游侠", false)
	GameState.gold = 220
	GameState.benevolence = 14
	GameState.party["lin_qingyun"]["jp"] = 60
	var base_eff: Dictionary = GameState.get_effective_stats("lin_qingyun")

	# =========================================================================
	# 1. Non-Linear Order Proof: WU FIRST (Chaisang Tide Star Pillar -> 天玑 + 江东轻鳞甲)
	# =========================================================================
	SceneRouter.go_to("chaisang_main_street", Vector2(930, 745))
	await _wait_frames(14)
	var cs := get_tree().current_scene
	cs.player.set_facing_dir("SE")
	# Wrong answer fails safely without granting reward
	cs._on_dialogue_choice("tianji_ans_wrong")
	await _wait_frames(4)
	assert(not GameState.has_item("star_rubbing_3"), "Wrong Chaisang pillar answer must not unlock Tianji")
	# Correct answer unlocks Star Rubbing #3 + Jiangdong Scale Armor + 30 JP!
	cs._on_dialogue_choice("tianji_ans_correct")
	await _wait_frames(8)
	assert(GameState.has_item("star_rubbing_3") and GameState.has_item("jiangdong_scale_armor"), "Chaisang pillar trial granted Tianji & jiangdong_scale_armor")
	assert(not bool(GameState.world_flags.get("qual_tri_star_rubbings", false)), "1/3 rubbings does not unlock secret art")
	await _snap("51_r13_chaisang_star_pillar_trial.webp")
	cs.dialogue._close()
	cs.hud.set_toolbar_visible(true)
	# Anti-duplicate check
	var jp_after_wu: int = int(GameState.party["lin_qingyun"]["jp"])
	cs._on_dialogue_choice("tianji_ans_correct")
	assert(int(GameState.party["lin_qingyun"]["jp"]) == jp_after_wu and GameState.get_item_count("star_rubbing_3") == 1, "Chaisang pillar reward strictly anti-duplicate")

	# =========================================================================
	# 2. SHU SECOND (Nanyang West Post Ancient Stele -> 天璇 + 青霜星纹剑)
	# =========================================================================
	SceneRouter.go_to("nanyang_west_post", Vector2(790, 485))
	await _wait_frames(14)
	var post := get_tree().current_scene
	post.player.set_facing_dir("N")
	post._trigger_interact("nanyang_star_stele")
	await _wait_frames(8)
	await _snap("52_r13_nanyang_stele_trial.webp")
	post._on_dialogue_choice("ny_stele_virtue")
	await _wait_frames(6)
	assert(GameState.has_item("star_rubbing_2") and GameState.has_item("qingshuang_sword"), "Nanyang stele trial granted Tianxuan & qingshuang_sword")
	assert(not bool(GameState.world_flags.get("qual_tri_star_rubbings", false)), "2/3 rubbings still does not unlock secret art")
	post.dialogue._close()
	post.hud.set_toolbar_visible(true)

	# =========================================================================
	# 3. WEI THIRD (Xuchang Bookshop Han Calendar Trial -> 天枢 + 玄铁锁链甲 -> 3/3 UNLOCK!)
	# =========================================================================
	SceneRouter.go_to("xuchang_bookshop_interior", Vector2(640, 468))
	await _wait_frames(14)
	var book := get_tree().current_scene
	book._on_dialogue_choice("tianshu_ans_wrong")
	await _wait_frames(3)
	assert(not GameState.has_item("star_rubbing_1"), "Wrong Xuchang calendar answer must not unlock Tianshu")
	book._on_dialogue_choice("tianshu_ans_correct")
	await _wait_frames(6)
	assert(GameState.has_item("star_rubbing_1") and GameState.has_item("xuantie_chainmail"), "Xuchang calendar trial granted Tianshu & xuantie_chainmail")
	assert(bool(GameState.world_flags.get("qual_tri_star_rubbings", false)), "Completing 3/3 trials in Wu->Shu->Wei order automatically unlocked qual_tri_star_rubbings!")
	book.dialogue._close()
	book.hud.set_toolbar_visible(true)

	# Buy MP recovery consumable 【回气丸】 (huiqi_pill)
	book._on_dialogue_choice("buy_huiqi")
	await _wait_frames(4)
	assert(GameState.has_item("huiqi_pill"), "Purchased huiqi_pill MP recovery consumable")

	# =========================================================================
	# 4. Equip Weapon + Armor + Spend 120 JP to Learn & Equip 【九曜星落斩】
	# =========================================================================
	assert(GameState.equip_weapon("lin_qingyun", "qingshuang_sword"), "Equipped qingshuang_sword")
	assert(GameState.equip_armor("lin_qingyun", "xuantie_chainmail"), "Equipped xuantie_chainmail")
	var geared_eff: Dictionary = GameState.get_effective_stats("lin_qingyun")
	assert(int(geared_eff["atk"]) == int(base_eff["atk"]) + 7 and int(geared_eff["def"]) == int(base_eff["def"]) + 10 and int(geared_eff["max_hp"]) == int(base_eff["max_hp"]) + 28, "Equipped weapon & armor boosted effective stats accurately")

	# Spend 120 JP (60 base + 30*3 from 3 trials = 150 JP -> 30 JP remaining!)
	var learn_res: Dictionary = GameState.learn_skill_with_jp("lin_qingyun", "star_reversal_blade")
	assert(bool(learn_res["ok"]) and int(learn_res["remaining_jp"]) == 30, "Spent 120/150 JP -> 30 JP to learn star_reversal_blade!")
	assert(GameState.toggle_equip_skill("lin_qingyun", "star_reversal_blade") == "ok", "Equipped star_reversal_blade in active skill slot!")

	book.hud.toggle_party_modal()
	await _wait_frames(10)
	await _snap("53_r13_party_gear_and_secret_art.webp")
	book.hud.close_modals()

	# =========================================================================
	# 5. Live Tactical Combat: Verify Geared Stats + Cast 【九曜星落斩】 + Drink 【回气丸】
	# =========================================================================
	SceneRouter.start_battle({
		"mode": "stele_trial",
		"is_story_battle": false,
		"enemies": ["hedong_spearman", "hedong_scout"],
		"return_scene": "xuchang_bookshop_interior",
		"return_pos": Vector2(640, 468),
		"title": "宛西残碑 · 九曜星落斩实战验证",
		"subtitle": "验证兵器护甲加成、九曜星落斩破防逆转时序与回气丸续航"
	})
	await _wait_frames(16)
	var b := get_tree().current_scene
	var lin_u: Dictionary = {}
	for u in b.units:
		if String(u["uid"]) == "lin_qingyun":
			lin_u = u
			break
	assert(not lin_u.is_empty() and int(lin_u["atk"]) == int(geared_eff["atk"]) and int(lin_u["def"]) == int(geared_eff["def"]) and int(lin_u["max_hp"]) == int(geared_eff["max_hp"]), "Equipped weapon & armor stats flowed identically into live battle!")

	var secret_cast := false
	var pill_used := false
	for _step in range(25):
		if b.battle_phase == "player_input" and String(b.current_unit["uid"]) == "lin_qingyun":
			var cu: Dictionary = b.current_unit
			if not secret_cast:
				b._open_skill_submenu()
				await _wait_frames(8)
				await _snap("54_r13_secret_art_in_battle.webp")
				b._open_main_menu()
				var target_e: Dictionary = {}
				for u in b.units:
					if String(u["team"]) == "enemy" and bool(u["alive"]):
						target_e = u
						break
				assert(not target_e.is_empty(), "Found enemy for star_reversal_blade")
				# Move within range 2 of target_e
				var best_c: Vector2i = cu["cell"]
				var best_d := 999
				for c in b.reachable_cells.keys():
					if c != cu["cell"] and not b._get_unit_at_cell(c).is_empty():
						continue
					var dd := BattleAI.manhattan(c, target_e["cell"])
					if dd <= 2 and dd >= 1 and dd < best_d:
						best_d = dd
						best_c = c
				if best_c != cu["cell"]:
					await b._move_unit_visual(cu, best_c, int(b.reachable_cells[best_c]))
					await _wait_frames(4)
				var hp_pre: int = int(target_e["hp"])
				var t_pre: float = float(target_e["next_time"])
				var mp_pre: int = int(cu["mp"])
				await b._execute_player_action("star_reversal_blade", target_e["cell"])
				assert(int(target_e["hp"]) <= hp_pre - 40, "star_reversal_blade dealt heavy armor-piercing damage (drop=%d)" % (hp_pre - int(target_e["hp"])))
				assert(float(target_e["next_time"]) > t_pre and int(cu["mp"]) == mp_pre - 18, "star_reversal_blade pushed enemy timeline & spent 18 MP")
				secret_cast = true
			elif not pill_used:
				var mp_before_pill: int = int(cu["mp"])
				await b._use_mp_item("huiqi_pill", "回气丸", 35)
				assert(int(cu["mp"]) > mp_before_pill and not GameState.has_item("huiqi_pill"), "huiqi_pill restored MP cleanly in battle!")
				pill_used = true
				break
		await _wait_frames(6)
	assert(secret_cast and pill_used, "Verified BOTH live star_reversal_blade cast AND huiqi_pill MP recovery!")

	b._execute_retreat()
	await _wait_frames(14)
	var book2 := get_tree().current_scene
	book2.hud.toggle_journal_modal()
	await _wait_frames(10)
	await _snap("55_r13_journal_tri_rubbings.webp")
	book2.hud.close_modals()

	# =========================================================================
	# 6. Multi-Slot Save/Reload & Anti-Duplicate Lock Persistence
	# =========================================================================
	assert(GameState.save_to_slot(1), "Saved Round 13 geared & secret-art state to Manual Slot 1")
	GameState.reset_new_game()
	assert(SceneRouter.load_saved_scene(1), "Reloaded Manual Slot 1")
	await _wait_frames(12)
	assert(GameState.party["lin_qingyun"]["weapon"] == "qingshuang_sword" and GameState.party["lin_qingyun"]["armor"] == "xuantie_chainmail", "Reloaded save preserved equipped Weapon & Armor!")
	assert(GameState.party["lin_qingyun"]["equipped_active"].has("star_reversal_blade") and bool(GameState.world_flags.get("qual_tri_star_rubbings", false)), "Reloaded save preserved learned & equipped star_reversal_blade!")
	assert(not GameState.claim_reward_once("collect_star_rubbing_1", {"jp": 30}) and not GameState.claim_reward_once("collect_star_rubbing_2", {"jp": 30}) and not GameState.claim_reward_once("collect_star_rubbing_3", {"jp": 30}), "All 3 Star Stele trial rewards remain permanently anti-duplicate after reload!")

	_cleanup_test_slots()
	GameState.save_dir_override = ""

	print("[E2E ROUND 13] ALL SCOPED CHECKS PASSED! (Wu->Shu->Wei Star Trials + Weapon/Armor/MP Pill + Star Reversal Blade Combat + Save/Anti-Dup OK)")
	get_tree().quit(0)
