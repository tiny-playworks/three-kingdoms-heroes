extends "res://tests/run_e2e_r59_portals.gd"

# R61 Isolated End-to-End Verification Suite
# Drives genuine title-screen new saves via real mouse/keyboard inputs across:
#   --honest         : Reverse-order herb foraging -> damp rejection -> Tao Qing 4-silver sort retry -> Luo Po honest pay ->
#                      Jing Sao 4-silver discount & perilla -> Lan Gu 15-silver brew & Chen Huolang ->
#                      Zhao Weng ledger audit (wrong guess retry -> 3-worker testimonies -> accurate 20-silver payout & quotes) ->
#                      Journal/Ledger/Trade & Codex checks (Chen unlocked, Zhou Wen locked, cross-link/back/scroll/exit) -> Save Slot 1
#   --honest-reload  : Cold restart load Slot 1 -> verify persistence, anti-repeat, Chen-only codex -> travel to Xuchang ->
#                      Zhou Wen paginated dialogue Page 1->2 exit -> verify both independently unlocked
#   --zhouwen-only   : Fresh title save -> Xuchang Bookshop -> talk ONLY to Zhou Wen (paginated Page 1->2 exit) ->
#                      verify bookseller_zhou unlocked & merchant_chen NOT unlocked -> scene exit/re-enter -> Save Slot 1
#   --zhouwen-reload : Cold restart load Slot 1 -> verify bookseller_zhou STILL isolated from merchant_chen ->
#                      travel to Huaiyin Apothecary -> talk to Chen Huolang -> verify independent dual unlock
#   --negative       : Fresh title save -> damp herbs -> deliberate cheat Luo Po -> Jing Sao/Lan Gu fallout ->
#                      deliberate sloppy ledger audit -> Porter/Mill fallout -> J failed & ledger ->
#                      insufficient-silver guard (0 deduction) -> mend sloppy audit (6 silver) ->
#                      peace rescue to Stage 3 (empty bowls awaiting roll call + Stage 3 NPC shifts) ->
#                      report to Zhou Stage 4 (filled bowls + carter details + Stage 4 shifts + Brewer peace reaction +
#                      Zhao Weng Letter/Audit coexistence + Luo Po 18-silver atonement keeping original cheated ledger)

const R61_PHASES := ["--honest", "--honest-reload", "--zhouwen-only", "--zhouwen-reload", "--negative"]
const HerbMarket := preload("res://scripts/world/huaiyin_herb_market.gd")
const LedgerAudit := preload("res://scripts/world/huaiyin_ledger_audit.gd")

func _ready() -> void:
	tree = get_tree()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := OS.get_environment("APPDATA").simplify_path()
	phase = args[-1] if not args.is_empty() else ""
	if "--r61-verify" not in args or not root.begins_with(ProjectSettings.globalize_path("res://.godot/")) or not root.ends_with("/r61-verify") or AudioServer.get_driver_name() != "Dummy" or phase not in R61_PHASES:
		printerr("R61 REFUSED: require --r61-verify, isolated APPDATA under .godot/.../r61-verify, Dummy audio and valid R61 phase")
		tree.quit(2)
		return
	var group := {"--honest-reload": "honest", "--zhouwen-reload": "zhouwen-only"}.get(phase, phase.trim_prefix("--")) as String
	GameState.save_dir_override = root + "/" + group
	Preferences.path = root + "/" + group + ".cfg"
	if DisplayServer.get_name() != "headless":
		get_window().unfocusable = true
	tree.node_added.connect(_capture_route)
	_run.call_deferred()

func _fail(why: String) -> void:
	printerr("R61 FAIL ", phase, ": ", why, " scene=", GameState.current_scene, " gold=", GameState.gold, " stage=", GameState.quest_stage)
	tree.quit(1)
	await tree.process_frame

func _snap(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	screenshot_index += 1
	await _frames(4)
	RenderingServer.force_draw(false)
	var image := get_viewport().get_texture().get_image()
	var path := GameState.save_dir_override.get_base_dir() + "/%s_%02d_%s.webp" % [phase.trim_prefix("--"), screenshot_index, label]
	await _check(image != null and image.save_webp(path, false, 0.92) == OK, "R61 captured " + path)

func _click_overlay_button(caption: String) -> void:
	await _frames(4)
	var ov := Preferences.overlay
	await _check(is_instance_valid(ov), "overlay open for button " + caption)
	for b in ov.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and caption in b.text and not b.disabled:
			await _button(b)
			return
	await _fail("missing overlay button: " + caption)

func _verify_spacing(label: String) -> void:
	var s = tree.current_scene
	var pts: Array[Vector2] = []
	var ids: Array[String] = []
	for it in s.interactables:
		if is_instance_valid(it.node) and it.node.is_visible_in_tree():
			pts.append(it.node.position)
			ids.append(String(it.id))
	var min_d := INF
	var min_pair := ""
	var max_cluster := 0
	for i in pts.size():
		var near_cnt := 1
		for j in pts.size():
			if i == j:
				continue
			var d := pts[i].distance_to(pts[j])
			if d < min_d:
				min_d = d
				min_pair = ids[i] + "<->" + ids[j]
			if d < 180.0:
				near_cnt += 1
		max_cluster = maxi(max_cluster, near_cnt)
	await _check(min_d >= 68.0 and max_cluster < 5, "%s NPC spacing clean (min=%.1f %s, max_cluster=%d)" % [label, min_d, min_pair, max_cluster])

func _enter_huaiyin_from_title() -> void:
	await _start_from_title()
	await _click_portal("exit_to_overworld", "overworld_map")
	await _overworld_gate(TOWN)
	await _scene(TOWN)

func _run() -> void:
	reparent(tree.root)
	await _frames(24)
	match phase:
		"--honest":
			await _run_honest()
		"--honest-reload":
			await _run_honest_reload()
		"--zhouwen-only":
			await _run_zhouwen_only()
		"--zhouwen-reload":
			await _run_zhouwen_reload()
		"--negative":
			await _run_negative()
	print("R61 PASS ", phase, " checks=", checks_passed)
	await AudioManager.quit_game()

func _run_honest() -> void:
	await _enter_huaiyin_from_title()
	await _verify_spacing("honest_stage0")

	# 1. Verify clean fresh Journal & Codex boundaries via real Right-Click menu
	await _right()
	await _press("任务")
	await _check(not Journal.entries().has("herb_weigh") and not Journal.entries().has("ledger_audit") and Ledger.all_entries().is_empty(),
		"fresh J log hides undiscovered R61 side quests and ledger is empty")
	await _press("寻英志")
	var ov = Preferences.overlay
	await _check(is_instance_valid(ov) and ov.index.has("move") and ov.index.has("turn") and ov.index.has("study"),
		"base guides reachable via menu codex on fresh game")
	for hero_id in ["person.xu_chu", "person.guojia", "person.xunyu", "person.guanyu", "person.zhaoyun", "person.ganning", "person.lusu", "person.lumeng", "person.bookseller_zhou", "person.merchant_chen"]:
		await _check(not ov.index.has(hero_id), "fresh codex hides unvisited " + hero_id)
	await _right()
	await _check(not is_instance_valid(Preferences.overlay) and tree.current_scene.hud.is_modal_open(),
		"right-click closes codex only, returning to menu")
	await _right()
	await _check(not tree.current_scene.hud.is_modal_open(), "second right-click closes menu cleanly")

	# 2. Reverse-order herb foraging: 1 damp + 2 clean BEFORE talking to Luo Po
	await _click_talk_or_use("herb_spot_well", "inspect")
	await _choose("herb_pick_damp_herb_spot_well")
	await _close_lines()
	await _click_talk_or_use("herb_spot_south", "inspect")
	await _choose("herb_pick_clean_herb_spot_south")
	await _close_lines()
	await _click_talk_or_use("herb_spot_east", "inspect")
	await _choose("herb_pick_clean_herb_spot_east")
	await _close_lines()
	await _check(HerbMarket.counts().clean == 2 and HerbMarket.counts().damp == 1 and Journal.entries().has("herb_weigh"),
		"reverse-order foraging collected 2 clean + 1 damp and logged non-spoiler entry")

	# Attempt weigh -> verify 2-clean + 1-damp offers clean-only delivery alongside weigh_try -> reject -> postpone & retry via Tao Qing 4-silver sort!
	await _click_talk_or_use("weigher", "grab_hand")
	var w_mix_ids: Array[String] = []
	for btn in tree.current_scene.dialogue._choices_box.get_children():
		w_mix_ids.append(String(btn.get_meta("choice_id", "")))
	await _check("herb_deliver_clean_only" in w_mix_ids and "herb_weigh_try" in w_mix_ids,
		"2-clean + 1-damp sack offers clean-only delivery alongside weigh_try")
	await _choose("herb_weigh_try")
	await _snap("herb_rejected")
	await _choose("herb_leave")
	await _close_lines()
	await _check(HerbMarket.status() == "" and bool(GameState.world_flags["huaiyin_herb_market"]["rejected"]),
		"damp herbs rejected cleanly without dead end")

	var gold_before_sort := GameState.gold
	await _click_talk_or_use("apprentice", "grab_hand")
	await _choose("herb_inspect")
	await _close_lines()
	await _click_talk_or_use("apprentice", "grab_hand")
	await _choose("herb_sort_pay")
	await _close_lines()
	await _check(GameState.gold == gold_before_sort - 4 and HerbMarket.counts().clean == 3 and HerbMarket.counts().damp == 0,
		"Tao Qing 4-silver drying tray cleaned damp herbs to 3 clean")

	# Honest delivery to Luo Po -> +36 silver + 1 cloud_valley_herbs, zero virtue inflation
	var gold_pre_pay := GameState.gold
	var herbs_pre := GameState.get_item_count("cloud_valley_herbs")
	var v_before := Vector3i(GameState.wisdom, GameState.benevolence, GameState.courage)
	await _click_talk_or_use("weigher", "grab_hand")
	await _choose("herb_deliver_honest")
	await _close_lines()
	await _check(HerbMarket.status() == "honest" and GameState.gold == gold_pre_pay + 36
		and GameState.get_item_count("cloud_valley_herbs") == herbs_pre + 1
		and Vector3i(GameState.wisdom, GameState.benevolence, GameState.courage) == v_before,
		"honest 3-herb delivery paid 36 silver + cloud_valley_herbs without virtue spam")

	# Anti-repeat check on Luo Po
	await _click_talk_or_use("weigher", "grab_hand")
	await _choose("herb_leave")
	await _close_lines()
	await _check(GameState.gold == gold_pre_pay + 36, "revisiting Luo Po does not pay twice")

	# 3-person market/shop ripple: Jing Sao 4-silver seed discount -> Tao Qing verify -> Luo Po 16-silver perilla
	var gold_pre_seed := GameState.gold
	await _click_talk_or_use("seeds", "grab_hand")
	await _choose("seed_buy")
	await _close_lines()
	await _check(GameState.gold == gold_pre_seed - 4 and GameState.has_item("perilla_seed"),
		"Jing Sao granted honest-herb 4-silver regular price on perilla seed")
	await _click_talk_or_use("apprentice", "grab_hand")
	await _choose("seed_test")
	await _close_lines()
	await _click_talk_or_use("weigher", "grab_hand")
	await _choose("seed_sell")
	await _close_lines()
	await _check(GameState.claimed_rewards.has("huaiyin_perilla") and GameState.gold == gold_pre_seed - 4 + 16
		and "垫付种钱 4 两" in String(Ledger.get_event("huaiyin.perilla_seed.verified").get("cost", ""))
		and "净利 12 两" in String(Journal.entries().seed.reward),
		"existing perilla seed quest completes seamlessly and records exact 4-silver cost / 12-silver net")

	# Baigong Apothecary: Lan Gu 15-silver brew (once) + Chen Huolang praise & independent codex unlock
	await _portal("enter_shop", "huaiyin_shop_interior", Vector2(548, 502))
	var gold_pre_brew := GameState.gold
	await _click_talk_or_use("herbalist", "grab_hand")
	await _snap("langu_brew_offer")
	await _choose("herb_langu_brew")
	await _close_lines()
	await _check(GameState.gold == gold_pre_brew - 15 and not HerbMarket.can_langu_brew()
		and GameState.get_item_count("cloud_valley_herbs") == herbs_pre + 2,
		"Lan Gu honored clean herb reputation with one-time 15-silver brew")
	await _click_talk_or_use("merchant_chen", "grab_hand")
	await _choose("herbs")
	await _advance(tree.current_scene.dialogue)
	await _choose("merchant_leave")
	await _close_lines()
	await _check(GameState.has_met("merchant_chen") and not GameState.has_met("bookseller_zhou"),
		"talking to Chen Huolang unlocked merchant_chen ONLY, not bookseller_zhou")
	await _portal("exit_shop", TOWN, Paving.point(1404, 280), "SW")

	# Anti-omniscience check across unrelated districts
	await _check(not Ledger.npc_knows("watch_east", "huaiyin.herb_weigh.honest")
		and not Ledger.npc_knows("forge_master", "huaiyin.herb_weigh.honest"),
		"east gate and forge do not omnisciently know about herb market")

	# 3. Ledger Audit via real mouse: verify talking/leaving porter leaks 0 quotes,
	#    zero-clue & partial-clue guesses CANNOT skip evidence, local 2-city rumor stays distinct from 4-city verified reward!
	await _click_talk_or_use("porter", "grab_hand")
	await _choose("porter_leave")
	await _close_lines()
	await _check(Dictionary(GameState.world_flags.get("quotes", {})).is_empty(),
		"talking to porter and leaving does NOT pre-populate trade quotes")

	var gold_pre_audit := GameState.gold
	await _click_talk_or_use("writer", "grab_hand")
	await _choose("audit_open")
	await _choose("audit_review")
	var s1_has_spoiler := false
	for btn in tree.current_scene.dialogue._choices_box.get_children():
		if String(btn.get_meta("choice_id", "")) == "audit_step1_boat" and "未装船" in btn.text:
			s1_has_spoiler = true
	await _check(not s1_has_spoiler, "step 1 boat choice does not spoil uncollected clue")
	await _choose("audit_step1_boat") # 0-clue mouse counterexample -> MUST refuse!
	await _check(int(GameState.world_flags["huaiyin_ledger_audit"].get("step", 0)) == 0
		and LedgerAudit.status() == "" and GameState.gold == gold_pre_audit
		and Dictionary(GameState.world_flags.get("quotes", {})).is_empty(),
		"0-clue mouse attempt on audit_step1_boat is refused without advancing or rewarding")
	await _choose("audit_review")
	await _choose("audit_step1_pins") # Wrong guess -> retry
	await _choose("audit_leave")
	await _close_lines()
	await _check(int(GameState.world_flags["huaiyin_ledger_audit"]["mistakes"]) == 1 and LedgerAudit.status() == "",
		"wrong ledger audit guess retries cleanly and allows postpone")

	# Collect ONLY porter testimony first -> verify still 0 quotes, step 1 unlocks, step 2 STILL refuses without axle/mill!
	await _click_talk_or_use("porter", "grab_hand")
	await _choose("audit_ask_porter")
	await _close_lines()
	await _check(LedgerAudit.clue_count() == 1 and Dictionary(GameState.world_flags.get("quotes", {})).is_empty(),
		"asking porter testimony alone leaks 0 trade quotes")
	await _click_talk_or_use("writer", "grab_hand")
	await _choose("audit_review")
	await _choose("audit_step1_boat") # Now porter testimony exists -> advances to step 2!
	await _check(int(GameState.world_flags["huaiyin_ledger_audit"].get("step", 0)) == 1,
		"porter testimony allows advancing step 1 via mouse")
	await _choose("audit_step2_axle") # Partial clue (1/3) counterexample -> MUST refuse!
	await _check(LedgerAudit.status() == "" and GameState.gold == gold_pre_audit
		and Dictionary(GameState.world_flags.get("quotes", {})).is_empty(),
		"1/3-clue mouse attempt on audit_step2_axle is refused without paying or logging quotes")
	await _choose("audit_leave")
	await _close_lines()

	# Ask porter local south-road rumor explicitly via mouse -> records ONLY 3 local Huaiyin/Chaisang quotes (NO Xuchang/Nanyang!)
	await _click_talk_or_use("porter", "grab_hand")
	await _choose("porter_rumor")
	await _close_lines()
	var q_local: Dictionary = GameState.world_flags.get("quotes", {})
	await _check(q_local.size() == 3 and q_local.has("槐荫 · 汝南茯苓药材　买入")
		and not q_local.has("许昌 · 许昌精刻兵书　买入") and not q_local.has("南阳 · 南阳毛尖新茶　买入"),
		"selecting porter_rumor explicitly logs only 3 local Huaiyin/Chaisang quotes (no Xuchang/Nanyang)")

	# Collect axle (2/3, missing mill) -> mouse attempt on step 2 STILL refuses!
	await _click_talk_or_use("axle", "grab_hand")
	await _choose("audit_ask_axle")
	await _close_lines()
	await _click_talk_or_use("writer", "grab_hand")
	await _choose("audit_review")
	await _choose("audit_step2_axle") # Partial clue (2/3, missing mill) -> MUST refuse!
	await _check(LedgerAudit.status() == "" and GameState.gold == gold_pre_audit
		and Dictionary(GameState.world_flags.get("quotes", {})).size() == 3,
		"2/3-clue mouse attempt (missing mill) is refused without paying or unlocking 4-city quotes")
	await _choose("audit_leave")
	await _close_lines()

	# Collect final mill testimony (3/3) -> now step 2 succeeds and adds 5 NEW exclusive quotes (full 4 cities = 8 total)!
	await _click_talk_or_use("mill", "grab_hand")
	await _choose("audit_ask_mill")
	await _close_lines()
	await _check(LedgerAudit.clue_count() == 3, "collected all 3 freight worker testimonies via mouse")

	await _click_talk_or_use("writer", "grab_hand")
	await _choose("audit_review")
	await _snap("audit_deduction")
	await _choose("audit_step2_axle")
	await _close_lines()
	var q_full: Dictionary = GameState.world_flags.get("quotes", {})
	await _check(LedgerAudit.status() == "verified" and GameState.gold == gold_pre_audit + 20
		and q_full.size() == 8 and q_full.has("柴桑 · 柴桑江干银鱼　买入")
		and q_full.has("许昌 · 许昌精刻兵书　买入") and q_full.has("南阳 · 许昌精刻兵书　卖出")
		and q_full.has("南阳 · 南阳毛尖新茶　买入") and q_full.has("许昌 · 南阳毛尖新茶　卖出"),
		"accurate 3-clue ledger audit paid 20 silver and genuinely added 5 exclusive north/chaisang quotes (8 quotes across 4 cities)")
	await _check(Ledger.npc_knows("porter", "huaiyin.ledger_audit.verified")
		and Ledger.npc_knows("mill", "huaiyin.ledger_audit.verified")
		and Ledger.npc_knows("axle", "huaiyin.ledger_audit.verified")
		and not Ledger.npc_knows("liu_erniang", "huaiyin.ledger_audit.verified")
		and not Ledger.npc_knows("potter", "huaiyin.ledger_audit.verified")
		and not Ledger.npc_knows("weigher", "huaiyin.ledger_audit.verified"),
		"ledger audit propagates to freight workers only (no west-alley/tavern/market spillover)")

	# Revisit porter & verify grateful feedback + anti-repeat on writer
	await _click_talk_or_use("porter", "grab_hand")
	await _check("虚船钱" in tree.current_scene.dialogue._text_label.get_parsed_text(), "porter reflects verified ledger audit")
	await _choose("porter_leave")
	await _close_lines()
	await _click_talk_or_use("writer", "grab_hand")
	await _choose("audit_revisit")
	await _close_lines()
	await _check(GameState.gold == gold_pre_audit + 20, "revisiting Zhao Weng does not pay twice")

	# 4. Journal (已完成 / 行迹账 / 行商志) + Codex cross-volume link, back button, scroll & clean exit
	await _right()
	await _press("任务")
	await _press("已完成")
	await _snap("journal_done")
	await _press("行迹账")
	await _snap("journal_ledger")
	await _press("跨城行商志")
	await _check(not Dictionary(GameState.world_flags.get("quotes", {})).is_empty(), "trade journal populated from audit")
	await _press("寻英志")
	ov = Preferences.overlay
	await _check(ov.index.has("person.merchant_chen") and not ov.index.has("person.bookseller_zhou"),
		"codex shows merchant_chen and keeps bookseller_zhou locked")
	ov._volume(1, "person.weigher")
	await _frames(4)
	await _check("干爽净药" in String(ov.index["person.weigher"].body), "weigher codex reflects BehaviorLedger journey note")
	await _snap("codex_weigher")
	await _click_overlay_button("地理势力 · 百工药肆")
	await _check(ov.current == "place.huaiyin_shop_interior", "codex cross-volume link jumped to Baigong Apothecary")
	await _key(KEY_DOWN)
	await _key(KEY_UP)
	await _click_overlay_button("返回上篇")
	await _check(ov.current == "person.weigher", "codex back button returned to weigher article")
	await _right()
	await _check(not is_instance_valid(Preferences.overlay) and tree.current_scene.hud.is_modal_open(),
		"closing codex returns to menu layer only")
	await _right()

	# Save Manual Slot 1 in Huaiyin Town
	await _save(1)

func _run_honest_reload() -> void:
	await _press("读取档位")
	await _press("读取此档")
	await _scene(TOWN)
	await _check(HerbMarket.status() == "honest" and LedgerAudit.status() == "verified"
		and Ledger.has_event("huaiyin.herb_weigh.honest") and Ledger.has_event("huaiyin.ledger_audit.verified"),
		"cold reload preserved honest herb market, ledger audit, and BehaviorLedger")
	var known_after := Library.known(true)
	await _check(known_after.has("person.merchant_chen") and not known_after.has("person.bookseller_zhou"),
		"cold reload preserved Chen-only codex isolation")
	var g0 := GameState.gold
	await _click_talk_or_use("weigher", "grab_hand")
	await _choose("herb_leave")
	await _close_lines()
	await _click_talk_or_use("writer", "grab_hand")
	await _choose("audit_revisit")
	await _close_lines()
	await _check(GameState.gold == g0, "cold reload enforces anti-repeat on Luo Po and Zhao Weng")

	# Travel to Xuchang Bookshop to unlock Zhou Wen independently after Chen
	await _portal("exit_to_overworld", "overworld_map", Vector2(6855, 3575), "SW")
	SceneRouter.go_to("overworld_map", WorldRegistry.gate_return("xuchang_main_street"))
	await _scene("overworld_map")
	await _overworld_gate("xuchang_main_street")
	await _scene("xuchang_main_street")
	await _click_portal("enter_bookshop", "xuchang_bookshop_interior")
	await _click_talk_or_use("bookseller_zhou", "grab_hand")
	var d = tree.current_scene.dialogue
	await _advance(d)
	await _check(d._pager.visible and d._page == 0, "Zhou Wen dialogue opens on page 1/2")
	await _button(d._next)
	await _check(d._page == 1, "Zhou Wen dialogue flipped to page 2/2")
	await _right()
	await _check(not d.is_open(), "right-click exited Zhou Wen paginated dialogue cleanly")
	var known_both := Library.known(true)
	await _check(known_both.has("person.bookseller_zhou") and known_both.has("person.merchant_chen"),
		"both Zhou Wen and Chen Huolang unlocked independently after separate visits")

func _run_zhouwen_only() -> void:
	await _start_from_title()
	await _click_portal("exit_to_overworld", "overworld_map")
	SceneRouter.go_to("overworld_map", WorldRegistry.gate_return("xuchang_main_street"))
	await _scene("overworld_map")
	await _overworld_gate("xuchang_main_street")
	await _scene("xuchang_main_street")
	await _click_portal("enter_bookshop", "xuchang_bookshop_interior")
	var pre_k := Library.known(true)
	await _check(not pre_k.has("person.bookseller_zhou") and not pre_k.has("person.merchant_chen"),
		"entering Xuchang bookshop alone unlocks neither Zhou Wen nor Chen Huolang")

	# Talk ONLY to Zhou Wen, flip across pages, exit cleanly
	await _click_talk_or_use("bookseller_zhou", "grab_hand")
	var d = tree.current_scene.dialogue
	await _advance(d)
	await _check(d._pager.visible and d._page == 0, "Zhou Wen paginated dialogue starts on page 1")
	await _button(d._next)
	await _check(d._page == 1, "Zhou Wen paginated dialogue advanced to page 2")
	await _choose("leave")
	await _close_lines()

	# Open Codex via F1 -> verify Zhou Wen unlocked, Chen Huolang NOT unlocked, search & cross-link & exit
	await _key(KEY_F1)
	await _frames(6)
	var ov = Preferences.overlay
	await _check(is_instance_valid(ov) and GamePointer.kind != "forbidden"
		and ov.index.has("person.bookseller_zhou") and not ov.index.has("person.merchant_chen"),
		"Zhou-Wen-only visit unlocks person.bookseller_zhou ONLY and codex does not leak background forbidden cursor")
	ov.search.text = "陈货郎"
	await _frames(4)
	await _check(ov.results.is_empty(), "searching 陈货郎 returns 0 results when only Zhou Wen was met")
	ov.search.text = "周文"
	await _frames(4)
	await _check(ov.results == ["person.bookseller_zhou"] and ov.current == "person.bookseller_zhou",
		"searching 周文 selects person.bookseller_zhou cleanly")
	await _snap("codex_zhouwen_only")
	await _click_overlay_button("地理势力 · 文渊书肆")
	await _check(ov.current == "place.xuchang_bookshop_interior", "cross-link from Zhou Wen opened Wenyuan Bookshop")
	await _click_overlay_button("返回上篇")
	await _check(ov.current == "person.bookseller_zhou", "back button returned to Zhou Wen")
	await _key(KEY_F1)
	await _frames(4)
	await _check(not is_instance_valid(Preferences.overlay), "F1 closed codex cleanly")

	# Leave bookshop and re-enter -> still zero cross-contamination
	await _click_portal("exit_bookshop", "xuchang_main_street")
	await _click_portal("enter_bookshop", "xuchang_bookshop_interior")
	var mid_k := Library.known(true)
	await _check(mid_k.has("person.bookseller_zhou") and not mid_k.has("person.merchant_chen"),
		"exiting and re-entering bookshop keeps Zhou Wen isolated from Chen Huolang")
	await _save(1)

func _run_zhouwen_reload() -> void:
	await _press("读取档位")
	await _press("读取此档")
	await _scene("xuchang_bookshop_interior")
	var rel_k := Library.known(true)
	await _check(rel_k.has("person.bookseller_zhou") and not rel_k.has("person.merchant_chen")
		and not rel_k.has("person.guojia") and not rel_k.has("person.xunyu") and not rel_k.has("person.xu_chu"),
		"cold reload of Zhou-Wen-only save preserves strict isolation and hides unvisited heroes")
	await _click_portal("exit_bookshop", "xuchang_main_street")
	await _click_portal("exit_south_gate", "overworld_map")
	SceneRouter.go_to("overworld_map", WorldRegistry.gate_return(TOWN))
	await _scene("overworld_map")
	await _overworld_gate(TOWN)
	await _scene(TOWN)
	await _portal("enter_shop", "huaiyin_shop_interior", Vector2(548, 502))
	await _check(not Library.known(true).has("person.merchant_chen"),
		"entering Huaiyin shop does not auto-unlock Chen before talking")
	await _click_talk_or_use("merchant_chen", "grab_hand")
	await _choose("merchant_leave")
	await _close_lines()
	var final_k := Library.known(true)
	await _check(final_k.has("person.merchant_chen") and final_k.has("person.bookseller_zhou"),
		"talking to Chen Huolang after cold reload unlocks merchant_chen independently")

func _run_negative() -> void:
	await _enter_huaiyin_from_title()

	# 1. Negative herb market route: gather 2 damp herbs -> reject -> deliberate cheat (+18 silver)
	await _click_talk_or_use("herb_spot_well", "inspect")
	await _choose("herb_pick_damp_herb_spot_well")
	await _close_lines()
	await _click_talk_or_use("herb_spot_south", "inspect")
	await _choose("herb_pick_damp_herb_spot_south")
	await _close_lines()
	var g0 := GameState.gold
	await _click_talk_or_use("weigher", "grab_hand")
	await _choose("herb_weigh_try")
	await _choose("herb_cheat")
	await _close_lines()
	await _check(HerbMarket.status() == "cheated" and GameState.gold == g0 + 18
		and Ledger.has_event("huaiyin.herb_weigh.cheated") and Ledger.has_negative("herb_weigh"),
		"negative cheated herb route paid 18 and recorded negative BehaviorLedger")

	# Verify Jing Sao & Lan Gu negative fallout
	await _click_talk_or_use("seeds", "grab_hand")
	await _check(HerbMarket.seed_price() == 6 and "退回来了" in tree.current_scene.dialogue._text_label.get_parsed_text(),
		"Jing Sao reacts coldly and withholds seed discount after cheated herbs")
	await _choose("herb_leave")
	await _close_lines()
	await _portal("enter_shop", "huaiyin_shop_interior", Vector2(548, 502))
	await _click_talk_or_use("herbalist", "grab_hand")
	await _check(not HerbMarket.can_langu_brew() and "潮得粘团" in tree.current_scene.dialogue._text_label.get_parsed_text(),
		"Lan Gu calls out moldy herbs and refuses brew favor")
	await _choose("pouch_leave")
	await _close_lines()
	await _portal("exit_shop", TOWN, Paving.point(1404, 280), "SW")

	# 2. Negative sloppy ledger audit -> verify talking/leaving porter leaks 0 quotes & sloppy blocks rumor cleanly!
	await _click_talk_or_use("porter", "grab_hand")
	await _choose("porter_leave")
	await _close_lines()
	await _check(Dictionary(GameState.world_flags.get("quotes", {})).is_empty(),
		"negative route talking/leaving porter does NOT leak trade quotes")

	var g_before_slop := GameState.gold
	await _click_talk_or_use("writer", "grab_hand")
	await _choose("audit_open")
	await _choose("audit_review")
	await _choose("audit_sloppy")
	await _close_lines()
	await _check(LedgerAudit.status() == "sloppy" and GameState.gold == g_before_slop
		and Ledger.has_event("huaiyin.ledger_audit.sloppy") and Ledger.has_negative("ledger_audit"),
		"sloppy ledger audit paid 0 and recorded negative BehaviorLedger")
	await _click_talk_or_use("porter", "grab_hand")
	var p_choice_ids: Array[String] = []
	for pbtn in tree.current_scene.dialogue._choices_box.get_children():
		p_choice_ids.append(String(pbtn.get_meta("choice_id", "")))
	await _check("多报了六两" in tree.current_scene.dialogue._text_label.get_parsed_text()
		and not ("porter_rumor" in p_choice_ids) and Dictionary(GameState.world_flags.get("quotes", {})).is_empty(),
		"porter reflects sloppy audit fallout, withholds trade rumor, and quotes remain empty")
	await _choose("porter_leave")
	await _close_lines()
	await _click_talk_or_use("mill", "grab_hand")
	await _check("不敢再托外人" in tree.current_scene.dialogue._text_label.get_parsed_text(),
		"mill reflects sloppy audit fallout")
	await _choose("neighbor_leave")
	await _close_lines()

	# Check J Log 已失败 & 行迹账 display both negative entries
	await _right()
	await _press("任务")
	await _press("已失败")
	await _check(Journal.entries().herb_weigh.state == "failed" and Journal.entries().ledger_audit.state == "failed",
		"both negative R61 side outcomes appear in 已失败 tab")
	await _snap("negative_journal_failed")
	await _press("行迹账")
	await _snap("negative_behavior_ledger")
	await _right()

	# 3. Insufficient-silver guard (real purchases bring silver into [6, 17] < 18 needed for herb atonement)
	await _portal("enter_forge", "huaiyin_forge_interior", Vector2(543, 520))
	await _click_talk_or_use("forge_master", "grab_hand")
	await _choose("forge_goods")
	await _choose("forge_buy_sword") # -150 silver
	await _close_lines()
	await _portal("exit_forge", TOWN, Paving.point(1850, 727), "SW")
	if GameState.gold >= 35:
		await _portal("enter_shop", "huaiyin_shop_interior", Vector2(548, 502))
		await _click_talk_or_use("merchant_chen", "grab_hand")
		await _choose("wares")
		await _choose("buy_smoke") # -35 silver
		await _close_lines()
		await _portal("exit_shop", TOWN, Paving.point(1404, 280), "SW")
	if GameState.gold >= 18:
		await _click_talk_or_use("seeds", "grab_hand")
		await _choose("seed_buy") # -6 silver (no discount after cheat)
		await _close_lines()
	var low_gold := GameState.gold
	await _check(low_gold >= 6 and low_gold < 18, "real purchases brought silver to %d (in [6, 17], < 18 needed for herb atonement)" % low_gold)

	await _click_talk_or_use("weigher", "grab_hand")
	await _choose("herb_atone")
	await _close_lines()
	await _check(GameState.gold == low_gold and HerbMarket.status() == "cheated",
		"insufficient silver for herb atonement deducts 0 and keeps cheated state")

	await _click_talk_or_use("writer", "grab_hand")
	await _choose("audit_mend")
	await _close_lines()
	await _check(GameState.gold == low_gold - 6 and LedgerAudit.status() == "mended"
		and Ledger.has_event("huaiyin.ledger_audit.mended") and Ledger.has_event("huaiyin.ledger_audit.sloppy"),
		"6-silver audit mending succeeded while preserving original sloppy ledger record")
	# Mending restores porter's local 2-city rumor ONLY (not the exclusive 4-city verified reward)
	await _click_talk_or_use("porter", "grab_hand")
	await _choose("porter_rumor")
	await _close_lines()
	var q_mended: Dictionary = GameState.world_flags.get("quotes", {})
	await _check(q_mended.size() == 3 and q_mended.has("槐荫 · 汝南茯苓药材　买入")
		and not q_mended.has("许昌 · 许昌精刻兵书　买入") and not q_mended.has("南阳 · 南阳毛尖新茶　买入"),
		"mending sloppy audit restores only local 2-city porter rumor without granting verified 4-city master quotes")

	# 4. Walk real peace rescue to verify Stage 3 vs Stage 4 Five Bowls clarity, stage NPC shifts, Brewer peace line & Zhao Weng coexistence
	await _click_talk_or_use("elder_zhou", "grab_hand")
	await _choose("zhou_accept_benevolent")
	await _close_lines()
	await _portal("enter_tavern", TAVERN, Vector2(565, 490))
	await _click_talk_or_use("liu_erniang", "grab_hand")
	await _choose("liu_talk")
	await _choose("take_herbal_wine")
	await _close_lines()
	await _click_talk_or_use("wagon_table", "inspect")
	await _choose("model_hold")
	await _close_lines()
	await _click_talk_or_use("xu_chu", "grab_hand")
	await _choose("route_diplomacy")
	await _close_lines()
	await _portal("exit_to_town", TOWN, Paving.point(422, 336), "SE")
	await _click_portal("go_gudu_battle", "gudu_ford")
	await _click_talk_or_use("tracks", "inspect")
	await _choose("snare_short")
	await _close_lines()
	await _click_talk_or_use("pier", "inspect")
	await _close_lines()
	await _click_talk_or_use("tiezhua_xiong", "grab_hand")
	await _choose("snare_talk")
	await _choose("snare_terms")
	await _frames(26)
	await _close_lines()
	await _click_talk_or_use("cartman_shisheng", "grab_hand")
	await _choose("seat")
	await _close_lines()
	await _click_talk_or_use("cartman_alu", "grab_hand")
	await _choose("lift")
	await _close_lines()
	await _click_talk_or_use("xu_chu","grab_hand")
	await _choose("brace_ready")
	await _close_lines()
	await _click_talk_or_use("heer", "grab_hand")
	await _choose("send_home")
	await _close_lines()
	await _click_portal("town", TOWN)

	# Stage 3 check: cart is home, bowls are STILL empty awaiting Zhou roll call!
	var s3 = tree.current_scene
	await _check(GameState.quest_stage == 3 and s3._grain_cart_prop != null and s3._grain_cart_prop.visible
		and s3._cart_bowls[0].texture.resource_path.ends_with("zhou_empty.webp"),
		"Stage 3 shows returned cart while keeping Five Bowls empty awaiting Zhou roll call")
	await _click_talk_or_use("five_bowls", "inspect")
	await _check("点名盛饭" in s3.dialogue._text_label.get_parsed_text(), "Stage 3 five_bowls clearly prompts roll call with Zhou")
	await _close_lines()
	await _verify_spacing("negative_stage3")

	# Report to Zhou -> Stage 4 -> bowls fill with millet + 220 silver received!
	await _click_talk_or_use("elder_zhou", "grab_hand")
	await _close_lines()
	await _check(GameState.quest_stage == 4 and s3._cart_bowls[0].texture.resource_path.ends_with("zhou_millet.webp"),
		"Stage 4 fills Five Bowls with millet immediately after Zhou roll call")
	await _click_talk_or_use("five_bowls", "inspect")
	await _snap("stage4_five_bowls")
	await _choose("bowl_detail_carters")
	await _advance(s3.dialogue)
	await _choose("bowl_detail_tags")
	await _advance(s3.dialogue)
	await _choose("bowls_leave")
	await _close_lines()

	# Check Zhao Weng at Stage 4 seamlessly exposes BOTH Red-Thread Letter AND Ledger Audit revisit!
	await _click_talk_or_use("writer", "grab_hand")
	var w_choices: Array[String] = []
	for btn in tree.current_scene.dialogue._choices_box.get_children():
		w_choices.append(String(btn.get_meta("choice_id", "")))
	await _check("letter_paper" in w_choices and "audit_revisit" in w_choices
		and w_choices[-1] == "neighbor_leave" and w_choices[-2] == "audit_revisit",
		"Stage 4 Zhao Weng coexists Red-Thread Letter with Ledger Audit revisit placed before neighbor_leave")
	await _choose("neighbor_leave")
	await _close_lines()

	# Re-enter town via Tavern to verify Brewer peace reaction & Stage 4 NPC shift spacing
	await _portal("enter_tavern", TAVERN, Vector2(565, 490))
	await _click_talk_or_use("brewer", "grab_hand")
	await _advance(tree.current_scene.dialogue)
	await _check("干菊花" in str(tree.current_scene.dialogue._lines), "Brewer Gu Weng reflects tavern peace wine jar via BehaviorLedger")
	await _close_lines()
	await _portal("exit_to_town", TOWN, Paving.point(422, 336), "SE")
	await _verify_spacing("negative_stage4")

	# Now with 227 silver, atone to Luo Po (-18 silver) and confirm original cheated entry remains in BehaviorLedger
	var g_pre_atone := GameState.gold
	await _click_talk_or_use("weigher", "grab_hand")
	await _choose("herb_atone")
	await _close_lines()
	await _check(GameState.gold == g_pre_atone - 18 and HerbMarket.status() == "atoned"
		and Ledger.has_event("huaiyin.herb_weigh.atoned") and Ledger.has_event("huaiyin.herb_weigh.cheated"),
		"post-rescue 18-silver herb atonement succeeded while preserving original cheated ledger entry")
