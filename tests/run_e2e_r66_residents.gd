extends "res://tests/run_e2e_r59_huaiyin.gd"

const ART := preload("res://scripts/world/huaiyin_resident_art.gd")
const OccupationArt := preload("res://scripts/world/huaiyin_occupation_art.gd")
const ROOT66 := "res://.godot/r66-verify/"

func _ready() -> void:
	tree = get_tree()
	process_mode = Node.PROCESS_MODE_ALWAYS
	if "--r66-verify" not in args or not OS.get_environment("APPDATA").ends_with("r66-verify") or DisplayServer.get_name() == "headless":
		printerr("R66 REFUSED: isolated APPDATA and real graphics required")
		tree.quit(2)
		return
	GameState.save_dir_override = ROOT66 + "saves"
	Preferences.path = ROOT66 + "preferences.cfg"
	_run.call_deferred()

func _snap(label: String) -> void:
	if captured.has(label):
		return
	captured[label] = true
	await _frames(5)
	RenderingServer.force_draw(false)
	var img := get_viewport().get_texture().get_image()
	var result := img.save_webp(ROOT66 + label + ".webp", false, 0.92)
	print("R66 SNAP ", label, " err=", result)
	if result != OK:
		tree.quit(1)

func _inspect_resident(id: String) -> void:
	var s = tree.current_scene
	var actor = null
	for record in s.interactables:
		if record.id == id:
			actor = record.node
			break
	await _check(is_instance_valid(actor), "R66 live actor " + id)
	var skin: String = ART.skin_id(id)
	var dir: String = ART.native_direction(id)
	var visual: DirectionalSprite2D = actor.visual
	var audit := visual.get_direction_audit()
	var meta: Dictionary = DirectionalSprite2D.load_manifest().characters[skin]
	var frame: Dictionary = meta.idle[dir]
	var rendered_matches: bool = visual._sprite.texture.resource_path == frame.path and visual._sprite.offset == -Vector2(frame.foot_x, frame.foot_y)
	if id in ["ferryman", "tea_runner", "forge_helper", "herbalist"]:
		# R68 adds native occupational work, not a new direction or a gait.
		var work := OccupationArt.work_metadata(actor)
		var frame_paths: Array = work.get("frames", [])
		rendered_matches = frame_paths.size() == 4 and work.get("direction", "") == dir and visual._stationary_work_frames.size() == 4 and visual._sprite.texture.resource_path in frame_paths and visual._sprite.offset == -Vector2(work.get("foot_x", 0), work.get("foot_y", 0))
	await _check(actor.actor_id == id and visual.character_id == skin and audit.native_idle_count == 1 and audit.rendered_dir == dir and not audit.flip_h and not audit.has_any_walk_frames and visual._sprite.material == null and rendered_matches, "R66 real sprite, no dye/mirror, grounded: " + id)
	await _bring_onscreen(id)
	await _snap(id + "_scene")
	await _click_talk_or_use(id, "grab_hand")
	var d = s.dialogue
	var seen := false
	for n in 40:
		if not d.is_open():
			break
		var entry: Dictionary = d._lines[d._index]
		if String(entry.get("speaker","")) == ART.RESIDENTS[id].speaker:
			seen = true
			await _check(d._portrait.texture != null and d._portrait.texture.resource_path == ART.portrait_for_actor(id), "R66 actual dialogue speaker portrait: " + id)
			await _snap(id + "_dialogue")
		if d._waiting_choice:
			var picked := false
			for b in d._choices_box.get_children():
				var choice := String(b.get_meta("choice_id", ""))
				if b.is_visible_in_tree() and ("leave" in choice or "later" in choice or "cancel" in choice):
					await _button(b)
					picked = true
					break
			if not picked:
				await _fail("R66 could not safely leave " + id + " choices=" + str(d._lines))
				return
		else:
			await _click(Vector2(70,160))
	await _check(seen and not d.is_open() and GameState.has_met(id) and Library.known(true).get("person."+id,{}).get("portrait","") == ART.portrait_for_actor(id), "R66 actual talk/discovery matched " + id)

func _run() -> void:
	reparent(tree.root)
	await _frames(30)
	await _start_from_title()
	await _click_portal("exit_to_overworld", "overworld_map")
	await _overworld_gate("huaiyin_town")
	await _scene("huaiyin_town")
	for id in ["basket","seeds","weigher","apprentice","smith","ferryman","wash"]:
		await _inspect_resident(id)
	await _click_portal("enter_shop", "huaiyin_shop_interior")
	await _inspect_resident("herbalist")
	await _click_portal("exit_shop","huaiyin_town")
	await _click_portal("enter_forge","huaiyin_forge_interior")
	await _inspect_resident("forge_helper")
	await _click_portal("exit_forge","huaiyin_town")
	await _click_portal("enter_tavern","zuiyue_tavern")
	await _inspect_resident("tea_runner")
	await _inspect_resident("brewer")
	print("R66 E2E PASS checks=", checks_passed)
	await AudioManager.quit_game()
