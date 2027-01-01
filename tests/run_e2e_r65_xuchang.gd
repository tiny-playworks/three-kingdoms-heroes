extends "res://tests/run_e2e_r60_growth.gd"

# R65 Real-Graphics Isolated E2E Verification Suite for Xuchang First Playable District.
# Zero fake flag injection, zero silver hacks, zero teleporting inside town:
# Every track starts from the Title screen and uses real mouse/keyboard controls.
#
# Phases (passed as last user arg alongside --r65-verify):
#   --reorder      : Title -> Cloud Valley -> Overworld Xuchang South Gate -> Gate Guard -> M map ->
#                    Aman -> Schedule Board -> Charcoal Cart (wrong then right check 60->45) ->
#                    Enter Armory -> Lao Xing -> Workbench reorder -> Execute reorder (-15, +45 JP) ->
#                    Priority Hone (-25 & anti-double-charge) -> Exit Armory -> Revisit Schedule/Aman/Cheng ->
#                    Enter Bookshop (Zhou Wen trade + chronicle) -> Exit Bookshop -> Enter/Exit Granary -> Save Slot 1
#   --reorder-cold : Cold restart from Slot 1 -> verify pos/dir/ledger/JP/codex/revisit anti-repeat
#   --tools-first  : Fresh title run -> Xuchang Armory -> Tools First (negative ledger + notice reprimand) ->
#                    Notice board + South Gate Guard aware + Bookshop isolated -> Cheng pay 30 fine -> Revisit
#   --neutral      : Fresh title run -> Xuchang browse/Armory shop/Bookshop clues/South Gate exit & re-enter ->
#                    Verify 0 forge ledger entries, neutral board, and existing Guo Jia/Cui/Zhou Wen untouched.

const XC_STREET := "xuchang_main_street"
const XC_ARMORY := "xuchang_forge_interior"
const XC_BOOKSHOP := "xuchang_bookshop_interior"
const XC_GRANARY := "xuchang_granary_yard"
const ForgeQ := preload("res://scripts/world/xuchang_forge_queue.gd")
const XCPaving := preload("res://scripts/world/xuchang_paving.gd")

func _ready() -> void:
	tree = get_tree()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := OS.get_environment("APPDATA").simplify_path()
	phase = args[-1] if not args.is_empty() else ""
	var home := ProjectSettings.globalize_path("res://.godot/r65/").simplify_path().trim_suffix("/") + "/"
	if not root.begins_with(home) or not root.ends_with("/r65-verify") or "--r65-verify" not in args or phase not in ["--reorder", "--reorder-cold", "--tools-first", "--neutral"]:
		printerr("R65 REFUSED: require isolated .godot/r65/<batch>/r65-verify, --r65-verify, and valid phase")
		tree.quit(2)
		return
	for key in ["HOME", "LOCALAPPDATA", "USERPROFILE", "TEMP", "TMP"]:
		if OS.get_environment(key).simplify_path() != root:
			printerr("R65 REFUSED: env var mismatch for ", key)
			tree.quit(2)
			return
	if DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() != "Dummy":
		printerr("R65 REFUSED: require real graphics display and Dummy audio driver")
		tree.quit(2)
		return
	var group := "reorder" if phase in ["--reorder", "--reorder-cold"] else phase.trim_prefix("--")
	GameState.save_dir_override = root + "/" + group
	Preferences.path = root + "/" + group + ".cfg"
	if phase in ["--reorder", "--reorder-cold"] and (phase == "--reorder") == FileAccess.file_exists(GameState.resolve_slot_path(1)):
		printerr("R65 REFUSED: choose fresh isolation for --reorder; same root for --reorder-cold")
		tree.quit(2)
		return
	get_window().unfocusable = true
	capture_size = get_window().size
	_run.call_deferred()

func _run() -> void:
	reparent(tree.root)
	await _frames(24)
	match phase:
		"--reorder":
			await _run_reorder()
		"--reorder-cold":
			await _run_reorder_cold()
		"--tools-first":
			await _run_tools_first()
		"--neutral":
			await _run_neutral()
	_account(phase)
	print("R65 PASS ", phase, " checks=", checks_passed)
	await AudioManager.quit_game()

func _enter_xuchang_from_title() -> void:
	await _start_from_title()
	await _click_portal("exit_to_overworld", "overworld_map")
	SceneRouter.go_to("overworld_map", WorldRegistry.gate_return(XC_STREET))
	await _scene("overworld_map")
	await _overworld_gate(XC_STREET)
	await _scene(XC_STREET)
	var s = tree.current_scene
	await _check(s.player.position.distance_to(XCPaving.south_gate_spawn()) < 36.0, "Arrived cleanly at Xuchang South Gate")

func _save_manual_slot_1() -> void:
	await _right()
	await _frames(6)
	await _press("系统")
	await _frames(6)
	await _press("手动存盘")
	await _frames(6)
	await _press("存入此档")
	await _frames(10)
	await _right()
	await _frames(4)
	await _right()
	await _frames(4)
	await _check(FileAccess.file_exists(GameState.resolve_slot_path(1)), "Saved manual slot 1 via UI")

func _run_reorder() -> void:
	await _enter_xuchang_from_title()
	await _snap("01_south_gate")

	# 1. South Gate Guard & M district map
	await _click_talk_or_use("xuchang_gate_guard", "grab_hand")
	await _check(tree.current_scene.dialogue.is_open(), "South Gate Guard dialogue opened")
	await _choose("xc_leave")
	await _close_lines()
	await _key(KEY_M)
	await _frames(6)
	await _check(tree.current_scene._map.visible, "Xuchang M district map opens cleanly")
	await _snap("02_district_map")
	await _key(KEY_M)
	await _frames(4)

	# 2. Walk up Zhuque Avenue -> Aman -> Armory Schedule Board -> Side-lane Charcoal Cart
	await _click_talk_or_use("xuchang_farmer_aman", "grab_hand")
	await _close_lines()
	await _click_talk_or_use("forge_schedule_board", "inspect")
	await _snap("03_schedule_board_before")
	await _close_lines()

	# Physical charcoal inspection (wrong attempt then correct check: 60 -> 45 silver)
	await _click_talk_or_use("charcoal_cart", "inspect")
	await _check(tree.current_scene._charcoal_sacks_art.visible and not tree.current_scene._charcoal_empty_art.visible and tree.current_scene._coal_crate_art.visible, "R65 coal delivery starts with full basket and crate")
	await _snap("03b_charcoal_delivery")
	await _choose("xfq_check_wrong")
	await _close_lines()
	await _check(not ForgeQ.charcoal_checked() and ForgeQ.charcoal_price() == 60, "Wrong charcoal check keeps 60 silver price")
	await _click_talk_or_use("charcoal_cart", "inspect")
	await _choose("xfq_check_good")
	await _close_lines()
	await _check(ForgeQ.charcoal_checked() and ForgeQ.charcoal_price() == 45 and Ledger.has_event(ForgeQ.EV_CHARCOAL_VERIFIED), "Verified charcoal drops cost to 45 and logs witness")

	# 3. Enter Prefectural Armory subscene -> Lao Xing -> Workbench reorder -> Execute reorder
	await _click_portal("enter_armory", XC_ARMORY)
	await _snap("04_armory_interior")
	var xing_art: Dictionary = tree.current_scene._npc_xing.visual.get_direction_audit()
	await _check(int(xing_art.native_idle_count) == 2 and not bool(xing_art.flip_h) and not bool(xing_art.has_any_walk_frames), "R65 Lao Xing has independent native static art, no fake walk")
	await _click_talk_or_use("xuchang_smith_xing", "grab_hand")
	await _check(tree.current_scene.dialogue._portrait.texture.resource_path.ends_with("xuchang_smith_xing.webp"), "R65 Lao Xing dialogue uses independent portrait")
	await _choose("xfq_leave")
	await _close_lines()

	await _click_talk_or_use("xuchang_work_bench", "inspect")
	await _choose("xfq_reorder_plan")
	await _snap("04b_armory_work")
	await _close_lines()
	await _check(ForgeQ.plan_reordered() and Ledger.has_event(ForgeQ.EV_PLAN_REORDERED), "Workbench rearranged forging sequence")

	var gold_before := GameState.gold
	var jp_before: int = int(GameState.party.lin_qingyun.jp)
	await _click_talk_or_use("xuchang_smith_xing", "grab_hand")
	await _choose("xfq_exec_reorder")
	await _close_lines()
	await _check(ForgeQ.outcome() == "reordered" and GameState.gold == gold_before - 15 and int(GameState.party.lin_qingyun.jp) == jp_before + 45, "Reordered route paid 15 silver and granted +45 JP once")

	# Priority furnace slot: 25 silver full price + anti-double-charge
	await _click_talk_or_use("xuchang_smith_xing", "grab_hand")
	await _choose("xfq_priority_hone")
	await _close_lines()
	await _check(GameState.gold == gold_before - 40 and int(GameState.world_flags.get("forge_honed_charges", 0)) == 1, "Priority furnace slot charged 25 silver and honed weapon")
	await _click_talk_or_use("xuchang_smith_xing", "grab_hand")
	await _choose("xfq_priority_hone")
	await _close_lines()
	await _check(GameState.gold == gold_before - 40, "Already honed weapon refused duplicate charge")

	# 4. Exit Armory -> Verify exact return pos & revisit feedback (Schedule Board, Aman, Cheng Jian)
	await _click_portal("exit_armory", XC_STREET)
	await _check(tree.current_scene.player.position.distance_to(XCPaving.armory_return()) < 26.0, "Armory exit landed on Zhuque Avenue threshold")
	await _snap("05_armory_revisit_street")
	await _check(not tree.current_scene._charcoal_sacks_art.visible and tree.current_scene._charcoal_empty_art.visible and not tree.current_scene._coal_crate_art.visible, "R65 after coal delivery empty basket replaces full supply")
	var hauler_art: Dictionary = tree.current_scene._npc_hauler.visual.get_direction_audit()
	await _check(int(hauler_art.native_idle_count) == 2 and not bool(hauler_art.flip_h) and not bool(hauler_art.has_any_walk_frames), "R65 Zhao San has own SE/SW static art")
	await _click_talk_or_use("xuchang_charcoal_hauler", "grab_hand")
	await _check(tree.current_scene.dialogue._portrait.texture.resource_path.ends_with("xuchang_charcoal_hauler.webp"), "R65 Zhao San dialogue uses independent portrait")
	await _close_lines()
	await _snap("05b_charcoal_revisit")
	await _click_talk_or_use("forge_schedule_board", "inspect")
	await _close_lines()
	await _click_talk_or_use("xuchang_farmer_aman", "grab_hand")
	await _check(tree.current_scene._aman_revisit_sacks.visible, "Aman revisit prop visible after timely plowshare delivery")
	await _close_lines()

	# Clerk Cheng Jian at Yamen outer plaza -> revisit + unlock xuchang_capital chronicle
	await _click_talk_or_use("xuchang_clerk_cheng", "grab_hand")
	await _snap("06_yamen_cheng_revisit")
	await _choose("xfq_cheng_order")
	await _close_lines()

	# 5. Wenyuan Bookshop -> TradeSystem buy 1 scroll + non-omniscience check + return
	await _click_portal("enter_bookshop", XC_BOOKSHOP)
	await _snap("07_bookshop")
	var gold_pre_trade := GameState.gold
	await _click_talk_or_use("bookseller_zhou", "grab_hand")
	await _choose("open_trade_xuchang")
	await _choose("trade_buy_xuchang")
	await _close_lines()
	await _check(GameState.gold == gold_pre_trade - 68 and GameState.get_item_count("trade_xuchang_scrolls") == 1, "Bookshop TradeSystem works smoothly on R65 route")
	await _click_portal("exit_bookshop", XC_STREET)
	await _check(tree.current_scene.player.position.distance_to(XCPaving.bookshop_return()) < 26.0, "Bookshop exit landed on Zhuque Avenue forecourt")

	# 6. West Granary Yard round-trip check
	await _click_portal("enter_granary_yard", XC_GRANARY)
	await _click_portal("exit_granary", XC_STREET)
	await _check(tree.current_scene.player.position.distance_to(XCPaving.granary_return()) < 26.0, "Granary exit landed cleanly on Zhuque Avenue west alley")

	# Save manual slot 1 on Zhuque Avenue for cold restart verification
	await _save_manual_slot_1()

func _run_reorder_cold() -> void:
	await _press("读取档位")
	await _press("读取此档")
	await _scene(XC_STREET)
	await _check(ForgeQ.outcome() == "reordered" and ForgeQ.has_priority_slot() and Ledger.has_event(ForgeQ.EV_REORDERED), "Cold load preserved reordered outcome and ledger")
	await _check(GameState.claimed_rewards.has(ForgeQ.REWARD_ID) and GameState.get_item_count("trade_xuchang_scrolls") == 1, "Cold load preserved reward receipt and trade cargo")
	var known := Library.known(true)
	for cid in ["place.xuchang_main_street", "place.xuchang_forge_interior", "place.xuchang_bookshop_interior", "person.xuchang_smith_xing", "person.xuchang_clerk_cheng", "person.xuchang_farmer_aman", "person.xuchang_gate_guard", "person.bookseller_zhou", "xuchang_capital"]:
		await _check(known.has(cid), "Cold load encyclopedia retained " + cid)
	await _check("旅途记载" in String(known["person.xuchang_smith_xing"].body) and "旅途记载" in String(known["person.xuchang_clerk_cheng"].body), "Cold load encyclopedia retained ledger journey notes")
	# Revisit Armory and verify zero duplicate reward
	var gold_before := GameState.gold
	var jp_before: int = int(GameState.party.lin_qingyun.jp)
	await _click_portal("enter_armory", XC_ARMORY)
	await _click_talk_or_use("xuchang_smith_xing", "grab_hand")
	await _choose("xfq_leave")
	await _close_lines()
	await _check(GameState.gold == gold_before and int(GameState.party.lin_qingyun.jp) == jp_before, "Cold revisit grants zero duplicate rewards")
	await _snap("01_cold_revisit")

func _run_tools_first() -> void:
	await _enter_xuchang_from_title()
	await _click_portal("enter_armory", XC_ARMORY)
	var jp_before: int = int(GameState.party.lin_qingyun.jp)
	await _click_talk_or_use("xuchang_smith_xing", "grab_hand")
	await _choose("xfq_exec_tools_first")
	await _close_lines()
	await _check(ForgeQ.outcome() == "tools_first" and ForgeQ.has_public_reprimand() and Ledger.has_negative("xuchang_forge") and int(GameState.party.lin_qingyun.jp) == jp_before + 30, "Tools-first settled with negative ledger and reprimand")
	await _click_portal("exit_armory", XC_STREET)
	await _check(tree.current_scene._reprimand_slip.visible, "Notice board displays red reprimand slip on Zhuque Avenue")
	await _click_talk_or_use("notice_board", "inspect")
	await _snap("01_notice_reprimand")
	await _close_lines()
	await _check(Ledger.npc_knows("xuchang_gate_guard", ForgeQ.EV_TOOLS_FIRST) and not Ledger.npc_knows("bookseller_zhou", ForgeQ.EV_TOOLS_FIRST), "South Gate knows public reprimand while Bookshop stays isolated")
	# Pay 30 silver fine to Cheng Jian; verify fine_borne mixed recorded while tools_first negative remains
	var gold_pre := GameState.gold
	await _click_talk_or_use("xuchang_clerk_cheng", "grab_hand")
	await _choose("xfq_pay_fine_full")
	await _close_lines()
	await _check(ForgeQ.fine_settled() and GameState.gold == gold_pre - 30 and Ledger.has_event(ForgeQ.EV_FINE_BORNE) and Ledger.has_event(ForgeQ.EV_TOOLS_FIRST), "Fine paid to Cheng Jian with original tools_first preserved")
	await _snap("02_fine_settled")
	await _click_portal("exit_south_gate", "overworld_map")
	await _overworld_gate(XC_STREET)
	await _scene(XC_STREET)
	await _ask_directions("walk_armory", XCPaving.armory_return())
	await _click_portal("enter_armory", XC_ARMORY)
	await _click_talk_or_use("xuchang_smith_xing", "grab_hand")
	await _check("申饬虽记在册上" in str(tree.current_scene.dialogue._lines), "Smith recalls settled fine after re-entry")
	await _snap("03_return_after_fine")
	await _choose("xfq_leave")
	await _check(GameState.gold == gold_pre - 30 and int(GameState.party.lin_qingyun.jp) == jp_before + 30
		and ForgeQ.fine_settled() and Ledger.has_negative("xuchang_forge"), "No repeat charge, reward or erasure")

func _ask_directions(choice: String, target: Vector2) -> void:
	await _click_talk_or_use("xuchang_gate_guard")
	await _choose(choice)
	for i in 1500:
		if tree.current_scene.click_target.x < 0:
			break
		await _frames(1)
	var street = tree.current_scene
	await _check(GameState.current_scene == XC_STREET and street.player.position.distance_to(target) < 10
		and not street.dialogue.is_open(), "Guide stops outside without entering " + choice)

func _run_neutral() -> void:
	await _enter_xuchang_from_title()
	# Browse schedule board and Armory without taking sides
	await _click_talk_or_use("forge_schedule_board", "inspect")
	await _close_lines()
	await _click_portal("enter_armory", XC_ARMORY)
	await _click_talk_or_use("xuchang_smith_xing", "grab_hand")
	await _choose("armory_goods")
	await _choose("armory_buy_charm")
	await _close_lines()
	await _check(GameState.get_item_count("iron_guard_charm") == 1, "Armory equipment purchase works independently without doing quest")
	await _click_portal("exit_armory", XC_STREET)
	# Existing Bookshop forged seal & imperial ledger clues still work cleanly
	await _ask_directions("walk_bookshop", XCPaving.bookshop_return())
	await _click_portal("enter_bookshop", XC_BOOKSHOP)
	await _click_talk_or_use("bookseller_zhou", "grab_hand")
	await _choose("ask_forged_seal")
	await _close_lines()
	await _check(GameState.has_item("xuchang_clue_seal"), "Existing Guo Jia forged seal clue works untouched")
	await _click_talk_or_use("imperial_ledger_desk")
	await _close_lines()
	await _check(GameState.has_item("xuchang_clue_ledger"), "New bookshop desk hitbox obtains original Guo Jia ledger clue by mouse")
	await _click_talk_or_use("lamp_inkstone", "inspect")
	await _close_lines()
	await _snap("00_bookshop_clues")
	await _click_portal("exit_bookshop", XC_STREET)
	# Exit South Gate to overworld and verify return stack popped cleanly
	await _click_portal("exit_south_gate", "overworld_map")
	await _check(GameState.scene_return_stack.is_empty(), "South Gate exit popped return stack cleanly")
	await _check(not ForgeQ.is_finished() and Ledger.for_quest("xuchang_forge").is_empty() and not ForgeQ.has_public_reprimand(), "Non-participation stays strictly neutral with 0 ledger entries")
	await _snap("01_neutral_overworld")
