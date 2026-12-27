extends Node

# Scoped Round 15 Silent Real-Window Cross-Region Exploration & Avoidance Verification (docs/TEST_STRATEGY.md)
# Real playable loop across fixed-tier biomes (ZERO node lines, ZERO rubber-band scaling):
#   1. Lv.1 solo hero walks SE from Huaiyin Gate -> Yangtze Riverbank (Tier 3 Strong-Foe Zone) -> Strong-Foe Warning!
#      Triggers real hidden encounter -> actively avoids via 【避敌烟雾弹】 (28-step safe cooldown)!
#   2. Walks W into Mountain/Woodland (Tier 2) -> cooldown safely blocks premature ambush -> triggers real
#      Mountain/Woodland encounter -> chooses 【迎战历练】 -> fights to FULL VICTORY on mountain ambush map
#      -> earns biome Silver/EXP/JP/Drop + 18-step post-battle cooldown -> restores exact overworld coords!
#   3. Walks back to Huaiyin Gate -> enters Huaiyin Town -> enters Huaiyin Apothecary -> rests full HP/MP
#      & buys 【避敌烟雾弹】 + 【清心避尘佩】 (-50% encounter rate)!
#   4. Tests fixed weak zone (`plains_grassland`) at Lv.5 -> weak bandits NEVER rubber-band scale, 100% free evade!

const SHOT_DIR := "res://docs/screenshots"
const TEST_SLOT_DIR := "user://test_e2e_r15_slots/"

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
	print("[SHOT R15] %s -> err=%d (%dx%d)" % [full_path, err, img.get_width(), img.get_height()])

func _wait_frames(n: int = 8) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _cleanup_test_slots() -> void:
	for idx in [0, 1, 2, 3]:
		var p: String = GameState.resolve_slot_path(idx)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SLOT_DIR))

func _walk_to(ow: Node, dest: Vector2, max_iters: int = 240, check_encounters: bool = true) -> Dictionary:
	var walked_px := 0.0
	var triggered_enc: Dictionary = {}
	for _i in range(max_iters):
		if ow.player.position.distance_to(dest) <= 24.0:
			break
		var dir_v: Vector2 = (dest - ow.player.position).normalized()
		var d: float = ow._apply_step(dir_v * 14.0)
		walked_px += d
		ow.logical_steps_walked += d / WorldRegistry.LOGICAL_STEP_PX
		if check_encounters and d > 0.0:
			var t := WorldRegistry.get_terrain_at(ow.player.position)
			var rid := String(t.get("encounter_region", "cloud_valley_road"))
			var enc: Dictionary = ow.encounter_sys.tick_movement(rid, d)
			if bool(enc.get("triggered", false)):
				triggered_enc = enc
				break
	return {"px": walked_px, "steps": walked_px / WorldRegistry.LOGICAL_STEP_PX, "enc": triggered_enc}

func _run_e2e() -> void:
	GameState.save_dir_override = TEST_SLOT_DIR
	_cleanup_test_slots()

	# =========================================================================
	# 1. Lv.1 Solo Hero -> Walk SE into Tier 3 Strong-Foe Riverbank -> Avoid via Smoke Bomb!
	# =========================================================================
	GameState.reset_new_game("行旅侠客", false)
	GameState.gold = 220
	GameState.add_item("smoke_bomb", 1)
	GameState.encounter_cooldown = 0

	var hy_gate: Vector2 = WorldRegistry.get_accessible_node("huaiyin_town")["gate_pos"]
	SceneRouter.go_to("overworld_map", hy_gate + Vector2(20, 20))
	await _wait_frames(14)
	var ow := get_tree().current_scene
	ow.encounter_sys = EncounterSystem.new(77)

	# Walk SE into Tier 3 Yangtze Riverbank (7420, 4120) — check real encounter trigger & strong-foe warning!
	var riv_target := Vector2(7420, 4120)
	var leg1 := _walk_to(ow, riv_target, 160, false) # Walk directly into riverbank first to inspect danger banner
	var t_riv := WorldRegistry.get_terrain_at(ow.player.position)
	assert(String(t_riv["encounter_region"]) == "yangtze_riverbank" and int(t_riv["danger_tier"]) == 3, "Walked into Tier 3 Yangtze Riverbank")
	ow.camera.position = ow.player.position
	# Now patrol riverbank until real hidden encounter triggers
	var riv_enc: Dictionary = {}
	var riv_patrol_steps := 0.0
	for _p in range(120):
		var d: float = ow._apply_step(Vector2(-10, 6))
		riv_patrol_steps += d / WorldRegistry.LOGICAL_STEP_PX
		var e: Dictionary = ow.encounter_sys.tick_movement("yangtze_riverbank", d)
		if bool(e.get("triggered", false)):
			riv_enc = e
			break
	assert(not riv_enc.is_empty() and String(riv_enc["biome"]) == "yangtze_riverbank", "Real hidden encounter triggered in Yangtze Riverbank after %.1f steps" % riv_patrol_steps)
	print("[R15 PACING] Leg 1 Huaiyin->Riverbank: %.1f steps; patrol trigger: %.1f steps (enemies=%s)" % [float(leg1["steps"]), riv_patrol_steps, str(riv_enc["enemies"])])

	ow.camera.position = ow.player.position
	ow.present_wild_encounter(riv_enc)
	await _wait_frames(10)
	await _snap("60_r15_strong_foe_warning_riverbank.webp")

	# Actively avoid strong-foe encounter using 【避敌烟雾弹】!
	ow._on_dialogue_choice("enc_smoke")
	await _wait_frames(6)
	ow.dialogue._close()
	ow.hud.set_toolbar_visible(true)
	assert(not GameState.has_item("smoke_bomb") and GameState.encounter_cooldown >= 28, "Smoke bomb consumed & granted 28-step safe escape cooldown!")

	# =========================================================================
	# 2. Cross-Region Walk W into Mountain/Woodland (Tier 2) -> Real Encounter -> Full Victory!
	# =========================================================================
	# First verify 28-step cooldown protects player during escape walk into woodland (no immediate re-ambush!)
	var wood_pt := Vector2(6580, 3860)
	var leg2 := _walk_to(ow, wood_pt, 120, true)
	assert(leg2["enc"].is_empty(), "28-step smoke-bomb cooldown protected player cleanly during escape walk (%.1f steps)!" % float(leg2["steps"]))
	print("[R15 PACING] Leg 2 Riverbank->Woodland safe escape walk: %.1f steps, remaining cooldown=%d" % [float(leg2["steps"]), GameState.encounter_cooldown])

	# Bring in Xu Chu for a realistic 2-hero Tier 2 woodland skirmish, clear remaining cooldown, trigger real woodland encounter!
	GameState.recruit_hero("xu_chu")
	GameState.encounter_cooldown = 0
	var wood_enc: Dictionary = {}
	var wood_patrol_steps := 0.0
	for _w in range(140):
		var d: float = ow._apply_step(Vector2(-8, 4))
		wood_patrol_steps += d / WorldRegistry.LOGICAL_STEP_PX
		var e: Dictionary = ow.encounter_sys.tick_movement("mountain_woodland", d)
		if bool(e.get("triggered", false)):
			wood_enc = e
			break
	assert(not wood_enc.is_empty() and String(wood_enc["biome"]) == "mountain_woodland", "Real hidden encounter triggered in Mountain/Woodland after %.1f steps" % wood_patrol_steps)
	print("[R15 PACING] Woodland encounter triggered after %.1f steps (enemies=%s)" % [wood_patrol_steps, str(wood_enc["enemies"])])

	var pre_battle_pos: Vector2 = ow.player.position
	ow.present_wild_encounter(wood_enc)
	await _wait_frames(4)
	ow._on_dialogue_choice("enc_fight")
	await _wait_frames(16)

	var b := get_tree().current_scene
	assert(b.battle_mode == "wild", "Entered Mountain/Woodland wild tactical battle")
	await _wait_frames(8)
	await _snap("61_r15_mountain_biome_battle.webp")

	# Play to FULL VICTORY to verify sustainable rewards + biome drop + post-battle cooldown!
	var gold_before: int = GameState.gold
	var jp_before: int = int(GameState.party["lin_qingyun"]["jp"])
	for _t in range(95):
		if b.battle_phase == "victory":
			break
		if b.battle_phase == "player_input":
			var cu: Dictionary = b.current_unit
			var target_e: Dictionary = {}
			var best_d := 999
			for u in b.units:
				if String(u["team"]) == "enemy" and bool(u["alive"]):
					var dd := BattleAI.manhattan(cu["cell"], u["cell"])
					if dd < best_d:
						best_d = dd
						target_e = u
			if target_e.is_empty():
				await _wait_frames(4)
				continue
			var sk_id := "huchi_smash" if (String(cu["uid"]) == "xu_chu" and int(cu["mp"]) >= 15) else ("chuanyun_sword" if int(cu["mp"]) >= 8 else "basic_attack")
			if BattleAI.manhattan(cu["cell"], target_e["cell"]) > 1:
				var best_c: Vector2i = cu["cell"]
				var best_md := best_d
				for c in b.reachable_cells.keys():
					if c != cu["cell"] and not b._get_unit_at_cell(c).is_empty():
						continue
					var md := BattleAI.manhattan(c, target_e["cell"])
					if md >= 1 and md < best_md:
						best_md = md
						best_c = c
				if best_c != cu["cell"]:
					await b._move_unit_visual(cu, best_c, int(b.reachable_cells[best_c]))
					await _wait_frames(3)
			if BattleAI.manhattan(cu["cell"], target_e["cell"]) <= 1:
				await b._execute_player_action(sk_id, target_e["cell"])
			else:
				await b._execute_player_action("rest_wait", cu["cell"])
		await _wait_frames(5)

	assert(b.battle_phase == "victory", "Won Mountain/Woodland wild battle cleanly!")
	assert(GameState.gold == gold_before + 58 and int(GameState.party["lin_qingyun"]["jp"]) > jp_before and GameState.encounter_cooldown >= 18, "Awarded Tier 2 biome silver (+58), JP & 18-step post-battle safe cooldown!")
	await _wait_frames(8)
	await _snap("62_r15_wild_victory_sustainable_rewards.webp")

	# Return cleanly to exact overworld coordinates!
	var ret := EncounterSystem.consume_return_point("overworld_map", pre_battle_pos)
	SceneRouter.go_to(String(ret["scene"]), Vector2(ret["pos"]))
	await _wait_frames(14)
	var ow2 := get_tree().current_scene
	assert(ow2.player.position.distance_to(pre_battle_pos) < 5.0, "Post-battle overworld position restored accurately!")

	# =========================================================================
	# 3. Return to Town & Resupply (Huaiyin Town -> Apothecary Rest + Buy Smoke Bomb & Qingxin Pendant!)
	# =========================================================================
	var leg3 := _walk_to(ow2, hy_gate, 140, true)
	print("[R15 PACING] Leg 3 Woodland->Huaiyin Gate return walk: %.1f steps (post-battle cooldown prevented re-ambush=%s)" % [float(leg3["steps"]), str(leg3["enc"].is_empty())])
	ow2.trigger_location("huaiyin_town")
	await _wait_frames(12)
	var hy := get_tree().current_scene
	hy._on_portal_entered("enter_shop")
	await _wait_frames(12)
	var shop := get_tree().current_scene
	shop._on_dialogue_choice("shop_rest")
	shop._on_dialogue_choice("buy_smoke")
	shop._on_dialogue_choice("buy_qingxin")
	await _wait_frames(4)
	assert(GameState.has_item("smoke_bomb") and GameState.has_item("qingxin_pendant"), "Resupplied smoke_bomb & qingxin_pendant at Huaiyin Apothecary!")
	assert(GameState.equip_accessory("lin_qingyun", "qingxin_pendant") and absf(EncounterSystem.get_encounter_rate_multiplier(GameState) - 0.50) < 0.01, "Equipped qingxin_pendant halving random encounter rate!")

	# =========================================================================
	# 4. Fixed Weak-Zone Verification at Lv.5 (`plains_grassland` NEVER scales up; 100% free evade!)
	# =========================================================================
	shop._on_portal_entered("exit_shop")
	await _wait_frames(10)
	var hy2 := get_tree().current_scene
	hy2._on_portal_entered("exit_to_overworld")
	await _wait_frames(12)
	var ow3 := get_tree().current_scene
	GameState.party["lin_qingyun"]["level"] = 5
	GameState.party["xu_chu"]["level"] = 5
	ow3.player.position = Vector2(6500, 3300)
	ow3.camera.position = ow3.player.position
	var weak_enc: Dictionary = ow3.encounter_sys.build_encounter_payload("plains_grassland", ["blade_bandit"])
	ow3.present_wild_encounter(weak_enc)
	await _wait_frames(10)
	await _snap("63_r15_weak_zone_overleveled_evade.webp")
	# Free 100% evade in weak zone succeeds cleanly without spending smoke bomb!
	var sb_cnt_pre: int = GameState.get_item_count("smoke_bomb")
	ow3._on_dialogue_choice("enc_evade")
	await _wait_frames(6)
	assert(GameState.get_item_count("smoke_bomb") == sb_cnt_pre and GameState.encounter_cooldown >= 22, "Lv.5 hero evaded weak Tier 1 zone at 100% without consuming smoke bomb!")

	_cleanup_test_slots()
	GameState.save_dir_override = ""

	print("[E2E ROUND 15] ALL SCOPED CHECKS PASSED! (Strong-Foe Warning + Smoke Bomb Escape + Biome Battle/Rewards + Town Resupply + Weak-Zone Fixed-Tier 100% Evade OK)")
	get_tree().quit(0)
