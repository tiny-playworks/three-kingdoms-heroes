extends Node

const Forge := preload("res://scripts/world/xuchang_forge_queue.gd")
var failures := 0
var tree: SceneTree

func _ready() -> void:
	tree = get_tree()
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1

func settle() -> void:
	for i in 8:
		await tree.process_frame

func expect_event(actor: CharacterActor, action: String, original: Vector2) -> void:
	var v := actor.visual
	check(v.is_stationary_event_playing() and v._sprite.texture.resource_path.contains(action + "_0"), action + " starts actual resource frame")
	if not v.is_stationary_event_playing():
		return
	await tree.create_timer(0.36).timeout
	check(v.is_stationary_event_playing() and not v._sprite.texture.resource_path.contains(action + "_0") and v._sprite.texture.resource_path.contains(action), action + " advances authored frame")
	if not v.is_stationary_event_playing():
		return
	var completed: bool = await v.stationary_event_finished
	check(completed and not v.is_stationary_event_playing(), action + " completes once")
	check(v._sprite.texture.resource_path.contains("/idle_") and actor.position == original and not v._sprite.flip_h, action + " restores idle without displacement/mirror")

func _run() -> void:
	reparent(tree.root)
	var iso := ProjectSettings.globalize_path("res://.godot/r68-xuchang-unit-" + str(Time.get_ticks_usec()))
	GameState.save_dir_override = iso
	Preferences.path = iso + "/prefs.cfg"
	GameState.reset_new_game("R68验图", false)
	SceneRouter.go_to("xuchang_main_street")
	await settle()
	var s = tree.current_scene
	var checks := [
		[s._npc_cheng, "xuchang_clerk_cheng", "SE", Forge.P_CHENG],
		[s._npc_aman, "xuchang_farmer_aman", "NE", Forge.P_AMAN],
		[s._npc_gate_guard, "xuchang_gate_guard", "SE", Forge.P_GUARD],
	]
	for pair in checks:
		var actor: CharacterActor = pair[0]
		check(actor.actor_id == pair[1] and actor.visual.character_id == pair[1], pair[1] + " independent actor/visual")
		check(actor.visual._sprite.texture.resource_path.contains("/" + pair[1] + "/idle_" + pair[2]), pair[1] + " native scene direction")
		check(actor.visual._sprite.material == null and ResourceLoader.exists(pair[3]), pair[1] + " no borrowed tint and portrait exists")
	check(s._charcoal_damp_fill != null and s._charcoal_damp_fill.visible and not s._charcoal_dry_fill.visible, "initial basket has only damp sample layer")
	check(s._reprimand_slip != null and not s._reprimand_slip.visible, "reprimand asset hidden initially")
	# Conditions here are narrowly injected for a visual unit test, not a claim of
	# quest-path/player acceptance. Actual scene handlers decide animation.
	s._trigger_interact("xuchang_gate_guard")
	await expect_event(s._npc_gate_guard, "passcheck_SE", s._npc_gate_guard.position)
	s.dialogue._close()
	s._trigger_interact("xuchang_farmer_aman")
	check(not s._npc_aman.visual.is_stationary_event_playing(), "Aman waiting does not pretend plowshare delivered")
	s.dialogue._close()
	s._on_dialogue_choice("xfq_check_good")
	await expect_event(s._npc_hauler, "inspect_SW", s._npc_hauler.position)
	check(Forge.charcoal_checked(), "existing charcoal check state preserved")
	check(s._charcoal_dry_fill.visible and not s._charcoal_damp_fill.visible, "verified sample swaps to dry fill")
	s.dialogue._close()
	s._on_dialogue_choice("xfq_check_good")
	check(not s._npc_hauler.visual.is_stationary_event_playing(), "repeat check does not replay event")
	s.dialogue._close()
	s._on_dialogue_choice("xfq_submit_tally")
	check(not s._npc_cheng.visual.is_stationary_event_playing(), "missing tally does not pretend approval")
	Forge._state_mut()["xing_tally"] = true
	s._on_dialogue_choice("xfq_submit_tally")
	await expect_event(s._npc_cheng, "ledger_SE", s._npc_cheng.position)
	check(Forge.voucher_stamped(), "existing voucher state preserved")
	s.dialogue._close()
	Forge._state_mut()["outcome"] = "army_first"
	s._trigger_interact("xuchang_farmer_aman")
	check(not s._npc_aman.visual.is_stationary_event_playing(), "army priority branch does not show delivered plowshare")
	s.dialogue._close()
	Forge._state_mut()["outcome"] = "tools_first"
	s._refresh_xuchang_visuals()
	check(s._reprimand_slip.visible and s._reprimand_slip.modulate == Color.WHITE, "tools-first shows actual red reprimand art")
	Forge._state_mut()["fine_settled"] = true
	s._refresh_xuchang_visuals()
	check(s._reprimand_slip.visible and s._reprimand_slip.modulate != Color.WHITE, "settled fine ages reprimand while retaining notice")
	s._trigger_interact("xuchang_farmer_aman")
	await expect_event(s._npc_aman, "plowcheck_NE", s._npc_aman.position)
	s.dialogue._close()
	Forge._state_mut()["outcome"] = "charcoal_paid"
	s._refresh_xuchang_visuals()
	check(s._charcoal_empty_art.visible and not s._charcoal_sacks_art.visible and not s._charcoal_dry_fill.visible and not s._charcoal_damp_fill.visible, "delivery leaves basket visibly empty")
	check(not s._reprimand_slip.visible, "non-reprimand outcome hides notice overlay")
	Forge._state_mut()["outcome"] = ""
	SceneRouter.go_to("xuchang_forge_interior")
	await settle()
	s = tree.current_scene
	s._on_dialogue_choice("xfq_reorder_plan")
	await expect_event(s._npc_xing, "forge_SW", s._npc_xing.position)
	check(Forge.plan_reordered(), "existing workbench plan state preserved")
	print("R68 Xuchang art targeted headless failures=", failures)
	# Release the active dialogue/scene audio before headless test teardown.
	s.dialogue._close()
	await AudioManager.stop_playback()
	await tree.create_timer(0.15).timeout
	tree.quit(failures)
