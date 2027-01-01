extends "res://tests/run_e2e_r59_huaiyin.gd"

# Isolated fixture stages establish the story prerequisites; production mouse
# choices (not forced flags) then drive the actual one-shot events.
const Letter := preload("res://scripts/world/huaiyin_letter.gd")
const OccupationArt := preload("res://scripts/world/huaiyin_occupation_art.gd")
var folder := ""
var headless_fixture := false

func _ready() -> void:
	tree = get_tree()
	process_mode = Node.PROCESS_MODE_ALWAYS
	folder = OS.get_environment("APPDATA").simplify_path()
	headless_fixture = DisplayServer.get_name() == "headless"
	if "--r68-occupation" not in args or not folder.ends_with("/r68-occupation") or (headless_fixture and "--r68-headless" not in args) or not folder.begins_with(ProjectSettings.globalize_path("res://.godot/")):
		printerr("R68 occupation REFUSED: isolated APPDATA, --r68-occupation and real graphics or explicit --r68-headless fixture required")
		tree.quit(2)
		return
	GameState.save_dir_override = folder + "/saves"
	Preferences.path = folder + "/preferences.cfg"
	_run.call_deferred()

func _snap(label: String) -> void:
	if headless_fixture:
		return
	RenderingServer.force_draw(false)
	var img := get_viewport().get_texture().get_image()
	if img == null or img.save_webp(folder + "/" + label + ".webp", false, 0.92) != OK:
		printerr("R68 occupation screenshot failed: ", label)
		tree.quit(1)

# The headless variant verifies state/asset sequencing via production scene
# callbacks, but deliberately does not claim real mouse/keyboard evidence.
func _click_talk_or_use(id: String, expect_cursor := "") -> void:
	if headless_fixture:
		tree.current_scene._trigger_interact(id)
		await _frames(2)
		return
	await super._click_talk_or_use(id, expect_cursor)

func _choose(id: String) -> void:
	if headless_fixture:
		tree.current_scene.dialogue._choose(id)
		await _frames(2)
		return
	await super._choose(id)

func _close_lines() -> void:
	if headless_fixture:
		var d = tree.current_scene.dialogue
		for i in 16:
			if not d.is_open() or d._waiting_choice:
				break
			d.advance()
		return
	await super._close_lines()

func _actor(id: String) -> CharacterActor:
	for it in tree.current_scene.interactables:
		if it.id == id:
			return it.node
	return null

func _check_work(id: String, expected_skin: String, dir: String, foot: Vector2) -> void:
	var actor := _actor(id)
	await _check(is_instance_valid(actor), "R68 fixed work actor exists: " + id)
	var visual := actor.visual
	var meta := OccupationArt.work_metadata(actor)
	var authored: Array = meta.get("frames", [])
	var paths: Dictionary = {}
	var at := actor.position
	var collect := func(): paths[visual._sprite.texture.resource_path] = true
	tree.process_frame.connect(collect)
	await tree.create_timer(2.0).timeout
	tree.process_frame.disconnect(collect)
	await _check(authored.size() == 4 and paths.size() == 4 and authored.all(func(path): return paths.has(path)) and actor.actor_id == id and visual.character_id == expected_skin and visual.rendered_dir == dir and visual._sprite.offset == -foot and not visual._sprite.flip_h and visual._sprite.material == null and not visual.get_direction_audit().has_any_walk_frames and actor.position == at,
		"R68 four true workstation frames, identity/anchor/direction preserved without movement: " + id)
	await _snap(id + "_work")

func _go(id: String, pos := Vector2(-1, -1)) -> void:
	SceneRouter.go_to(id, pos)
	await _frames(3)
	await _scene(id)

func _pending_ford(at: Vector2) -> void:
	GameState.reset_new_game("沈清河", false)
	GameState.quest_stage = 3
	GameState.world_flags.ford_rescue_pending = true
	GameState.world_flags.ford_greeted = true
	GameState.player_dir = "NE"
	await _go("gudu_ford", at)

func _run() -> void:
	reparent(tree.root)
	await _frames(8)
	GameState.reset_new_game("沈清河", false)
	await _go("huaiyin_town", Paving.point(975, 1648))
	var town = tree.current_scene
	var loom := _actor("loom")
	town._on_dialogue_choice("letter_thread")
	await _check(not loom.visual.is_stationary_event_playing() and Letter.state().is_empty(), "R68 untriggered/early thread proposal cannot perform or award the event")
	await _check_work("ferryman", "huaiyin_ferryman", "SW", Vector2(78,226))
	GameState.quest_stage = 3
	await _go("huaiyin_town", Paving.point(975, 1648))
	town = tree.current_scene
	loom = _actor("loom")
	var loom_at := loom.position
	var loom_paths: Dictionary = {}
	var observe_loom := func():
		if loom.visual.is_stationary_event_playing():
			loom_paths[loom.visual._sprite.texture.resource_path] = true
	tree.process_frame.connect(observe_loom)
	await _click_talk_or_use("loom", "grab_hand")
	await _choose("letter_thread")
	await _check(Letter.state().has("thread") and loom.visual.is_stationary_event_playing(), "R68 real first red-thread choice starts fixed four-frame event")
	await _snap("loom_thread")
	await tree.create_timer(2.0).timeout
	tree.process_frame.disconnect(observe_loom)
	var loom_meta: Dictionary = DirectionalSprite2D.load_manifest().characters.huaiyin_loom.stationary_events.letter_thread_SW
	await _check(loom_paths.size() == 4 and Array(loom_meta.frames).all(func(path):return loom_paths.has(path)) and not loom.visual.is_stationary_event_playing() and loom.position == loom_at and loom.visual._sprite.texture.resource_path == DirectionalSprite2D.load_manifest().characters.huaiyin_loom.idle.SW.path, "R68 thread one-shot traverses all four authored frames and restores original idle without moving")
	await _close_lines()
	town._on_dialogue_choice("letter_thread")
	await _check(not loom.visual.is_stationary_event_playing() and Letter.state().has("thread"), "R68 repeated thread choice cannot replay completed event")

	await _go("zuiyue_tavern")
	await _check_work("tea_runner", "huaiyin_tea_runner", "SE", Vector2(66,226))
	await _go("huaiyin_forge_interior")
	await _check_work("forge_helper", "huaiyin_forge_helper", "SE", Vector2(73,226))
	await _go("huaiyin_shop_interior")
	await _check_work("herbalist", "huaiyin_herbalist", "SE", Vector2(76,226))

	# Premature exploration: no collectible or fake pose before rescue is pending.
	GameState.reset_new_game("沈清河", false)
	GameState.quest_stage = 2
	await _go("gudu_ford", Vector2(1656,540))
	var ford = tree.current_scene
	await _check(not is_instance_valid(ford._loose_oar) and not ford._pier_record.has("silhouette") and not ford._oar_event_active, "R68 old pier before rescue has no scripted loose-oar art")
	await _pending_ford(Vector2(1656,540))
	ford = tree.current_scene
	var feet: Vector2 = ford.player.position
	await _check(ford._loose_oar.visible and ford._pier_record.silhouette == ford._loose_oar and ford._pointer_entity(ford.OAR_AT).get("id", "") == "pier" and feet.distance_to(ford.OAR_APPROACH) <= 6.0 and SkillTree.weapon_family(GameState.party[GameState.PROTAGONIST_ID]) == "sword", "R68 loose oar visible and clickable at original pier, aligned sword-family player fixture")
	await _snap("ford_oar_loose")
	var oar_paths: Dictionary = {}
	var observe_oar := func():
		if ford.player.visual.is_stationary_event_playing():
			oar_paths[ford.player.visual._sprite.texture.resource_path] = true
	tree.process_frame.connect(observe_oar)
	await _click_talk_or_use("pier", "inspect")
	await _choose("take_oar")
	await _check(ford._oar_event_active and GameState.world_flags.get("ford_oar", false) and not ford._loose_oar.visible and not ford._pier_record.has("silhouette"), "R68 accepted take_oar consumes loose object once, begins presentation without advancing rescue")
	await _snap("ford_oar_grip")
	if not headless_fixture:
		await _hold_key(KEY_D, 6)
	await _check(ford.player.position == feet and not GameState.world_flags.has("ford_west"), "R68 stationary event keeps feet, no implied successful splint action")
	await tree.create_timer(1.2).timeout
	tree.process_frame.disconnect(observe_oar)
	var oar_meta: Dictionary = DirectionalSprite2D.load_manifest().characters.lin_qingyun.stationary_events.gudu_take_oar_NE
	await _check(oar_paths.size() == 3 and Array(oar_meta.frames).all(func(path):return oar_paths.has(path)) and not ford._oar_event_active and not ford.player.visual.is_stationary_event_playing() and ford.dialogue.is_open() and ford.player.position == feet, "R68 all three native pickup frames displayed, restored ordinary NE sprite and original item explanation")
	await _close_lines()
	ford._on_dialogue_choice("take_oar")
	await _check(not ford._oar_event_active and GameState.world_flags.get("ford_oar", false), "R68 duplicate pickup cannot replay")
	# Re-enter from the actual quest flags: no re-spawned loose oar.
	await _go("gudu_ford", Vector2(1656,540))
	ford = tree.current_scene
	await _check(not is_instance_valid(ford._loose_oar) and not ford._pier_record.has("silhouette") and GameState.world_flags.get("ford_oar", false), "R68 retained acquired-oar flag hides world prop on re-entry")
	# Keyboard from the original valid nearby approach must work even when too
	# far to synchronize the authored grip (do not require precise stance).
	await _pending_ford(Vector2(1644,540))
	ford = tree.current_scene
	await _check(ford.player.position.distance_to(ford.OAR_APPROACH) > 6.0 and ford._can_reach_interactable(ford.player.position, ford._pier_record), "R68 non-exact old pier approach remains reachable")
	if headless_fixture:
		ford._interact_nearest()
	else:
		await _key(Preferences.keys.interact)
	await _choose("take_oar")
	await _check(GameState.world_flags.get("ford_oar", false) and not ford._oar_event_active and not ford._loose_oar.visible and ford.dialogue.is_open(), "R68 keyboard pickup from non-aligned position keeps story and skips inappropriate pose")
	await _close_lines()
	GameState.world_flags.erase("ford_oar")
	GameState.world_flags.ford_west = "seat"
	await _go("gudu_ford", Vector2(1656,540))
	ford = tree.current_scene
	await _check(not is_instance_valid(ford._loose_oar) and not ford._pier_record.has("silhouette"), "R68 alternative seated rescue has no leftover oar")
	print("R68 OCCUPATION PASS fixture=", headless_fixture, " checks=", checks_passed)
	await AudioManager.quit_game()
