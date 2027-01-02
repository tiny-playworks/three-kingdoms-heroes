extends "res://tests/run_e2e_r60_growth.gd"

# Real viewport inputs only. Fork all dispatch routes from the same manual save.
const Letter := preload("res://scripts/world/huaiyin_letter.gd")
const FORD := "gudu_ford"
const RUN_GROUPS := {
	"--bench":"bench", "--resume":"bench", "--delegate-town":"bench", "--delegate-road":"bench",
	"--delegate-partial":"bench", "--delegate-reload":"bench", "--solo":"solo", "--lift":"lift", "--home":"lift"
}
var cues: Array[String] = []
var folder := ""

func _ready() -> void:
	tree = get_tree()
	process_mode = Node.PROCESS_MODE_ALWAYS
	folder = OS.get_environment("APPDATA").simplify_path()
	phase = args[-1] if not args.is_empty() else ""
	if not folder.begins_with(ProjectSettings.globalize_path("res://.godot/r62/")) or not folder.ends_with("/r62-verify") or "--r62-verify" not in args or DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() != "Dummy" or phase not in RUN_GROUPS:
		tree.quit(2)
		return
	for key in ["HOME","LOCALAPPDATA"]:
		if OS.get_environment(key).simplify_path() != folder:
			tree.quit(2)
			return
	get_window().unfocusable = true
	var group: String = RUN_GROUPS[phase]
	GameState.save_dir_override = folder + "/" + group
	Preferences.path = folder + "/" + group + ".cfg"
	AudioManager.effect_started.connect(_effect)
	_run.call_deferred()

func _effect(key: String, bus: String) -> void:
	cues.append(key)
	if key not in ["click","page"] and not key.begins_with("step"):
		print("CUE ",Engine.get_process_frames()," ",key," ",bus," ",GameState.current_scene)

func _fail(why: String) -> void:
	printerr("R62 FAIL ",phase," ",why," ",GameState.current_scene," ",GameState.player_pos)
	await _snap("failed")
	tree.quit(1)
	await tree.process_frame

func _snap(label: String) -> void:
	var initial := get_window().size
	var sizes := [initial]
	if label in ["map","journal","items","study","dialogue","target","result"]:
		sizes = [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1440)]
	for resolution: Vector2i in sizes:
		get_window().size = resolution
		await _frames(9)
		RenderingServer.force_draw(false)
		var img := get_viewport().get_texture().get_image()
		var path := folder + "/%s_%s_%d.webp" % [phase.trim_prefix("--"),label,resolution.y]
		if img.get_size() != resolution or img.save_webp(path,false,0.94) != OK:
			printerr("Bad capture ",path," ",img.get_size())
			tree.quit(1)
			await tree.process_frame
		print("R62 VIEW ",path)
	get_window().size = initial
	await _frames(9)

func _run() -> void:
	reparent(tree.root)
	await _frames(24)
	match phase:
		"--lift":
			technique = "river_cut"
			await _prepare()
			await _check(AudioManager.current_bgm_key == "battle_bgm","battle score")
			cues.clear()
			await _fight()
			await _check(cues.find("blade") >= 0 and cues.find("saber_impact") > cues.find("blade") and "heavy" in cues,"saber release and contact, hammer impact")
			await _close_lines()
			await _check(AudioManager.current_bgm_key == "town_bgm","returned to street score")
			await _assist()
			await _report()
			await _letter("own")
			await _save(1)
		"--bench","--solo":
			await _peace(phase == "--bench")
		"--delegate-town","--delegate-road","--delegate-partial":
			await _load(FORD)
			await _delegate("road" if phase == "--delegate-road" else "town", phase != "--delegate-partial")
		"--delegate-reload":
			await _load(TOWN, 0)
			await _check_dispatch(false, true)
			await _revisit_zhou()
		"--resume":
			await _load(FORD)
			await _check(not GameState.is_in_battle_squad("xu_chu") and GameState.world_flags.ford_chock_taken and not is_instance_valid(tree.current_scene._loose_chock),"bench and removed wood persisted")
			await _fit_wheel()
			await _report()
			await _letter("carry")
		"--home":
			await _load(TOWN)
			await _check_dispatch(true, true)
			await _check(Letter.state().delivered and Letter.state().route == "own","family on cold load")
			await _family_revisit("own")
	_account(phase)
	print("R62 PASS ",phase," checks=",checks_passed)
	await AudioManager.quit_game()

func _load(scene: String, slot := 1) -> void:
	await _press("读取档位")
	await _press("读取自动档" if slot == 0 else "读取此档")
	await _scene(scene)
	var sd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GameState.resolve_slot_path(slot)))
	await _check(tree.current_scene.player.position.distance_to(Vector2(sd.player_pos[0],sd.player_pos[1])) < 1 and sd.player_dir == GameState.player_dir and sd.scene_return_stack.size() == GameState.scene_return_stack.size(),"cold position, direction and stack")

func _ui() -> void:
	var s = tree.current_scene
	await _right()
	await _press("地图")
	await _snap("map")
	await _right()
	await _check(not s._map.visible and not s.hud.is_modal_open(),"right closes map")
	await _right()
	await _press("任务")
	await _snap("journal")
	await _press("物品")
	await _snap("items")
	await _press("技能")
	var menu = s.hud.menu_modal
	var chart = menu._chart
	var sid: String = chart.route.keys().back()
	await _click(chart.global_position + chart.position_of(sid), MOUSE_BUTTON_RIGHT)
	await _check(menu.visible and menu._selected_skill_id == sid,"right inspects chart node")
	await _press("系统")
	await _press("系统设置")
	for b in Preferences.overlay.find_children("*","Button",true,false):
		if b.text == "声音":
			await _button(b)
			break
	var sliders := Preferences.overlay.find_children("*","HSlider",true,false)
	await _check(sliders.size() == Preferences.BUSES.size(),"one slider per audio bus")
	for i in Preferences.BUSES.size():
		var rect: Rect2 = sliders[i].get_global_rect()
		var bus := AudioServer.get_bus_index(Preferences.BUSES.values()[i])
		await _click(Vector2(rect.position.x+1,rect.get_center().y))
		await _check(AudioServer.is_bus_mute(bus),"mute bus %d" % i)
	await _snap("muted")
	for i in Preferences.BUSES.size():
		var rect: Rect2 = sliders[i].get_global_rect()
		await _click(Vector2(rect.end.x-1,rect.get_center().y))
		await _check(not AudioServer.is_bus_mute(AudioServer.get_bus_index(Preferences.BUSES.values()[i])),"restore test bus %d" % i)
	await _right()
	await _check(menu.visible and not is_instance_valid(Preferences.overlay),"settings returns one level")
	await _right()

func _act(id: String, choice: String, cursor := "grab_hand") -> void:
	await _click_talk_or_use(id,cursor)
	await _choose(choice)
	if choice == "take_oar":
		# R68 authored pickup briefly delays its reply; keep the original quest
		# sequence after the actual stationary event completes.
		for i in 240:
			if not tree.current_scene._oar_event_active:
				break
			await _frames(1)
		await _check(not tree.current_scene._oar_event_active, "R68 oar gesture completes before rescue continues")
	await _close_lines()

func _peace(bench: bool) -> void:
	await _start_from_title()
	await _click_portal("exit_to_overworld","overworld_map")
	await _overworld_gate(TOWN)
	await _scene(TOWN)
	await _click_talk_or_use("elder_zhou","grab_hand")
	await _advance(tree.current_scene.dialogue)
	if bench:
		await _snap("dialogue")
	await _choose("zhou_accept_benevolent")
	await _close_lines()
	if bench:
		await _ui()
		for area in ["well","south","east"]:
			var key: String = "herb_spot_" + area
			await _click_talk_or_use(key,"inspect")
			await _right()
			await _snap(area+"_before")
			await _act(key,"herb_pick_clean_"+key,"inspect")
			await _snap(area+"_after")
			await _check(tree.current_scene._herbs[key].texture.resource_path.ends_with("_cut.svg"),"visible harvest "+area)
	await _click_portal("enter_tavern",TAVERN)
	await _check("door_open" in cues and AudioManager.current_bgm_key == "tavern_bgm","wood door and tavern music")
	await _click_talk_or_use("liu_erniang","grab_hand")
	await _choose("liu_talk")
	await _choose("take_herbal_wine")
	await _close_lines()
	if bench:
		await _act("wagon_table","model_hold","inspect")
		await _act("xu_chu","route_diplomacy")
		var score = AudioManager._bgm_player.get_stream_playback()
		await _act("liu_erniang","liu_room")
		await _scene(ROOM)
		var room_start := cues.size()
		await _click(_world_to_screen(Vector2(690,445)))
		await _frames(54)
		var steps := cues.slice(room_start).filter(func(key): return key.begins_with("step_"))
		await _check(not steps.is_empty() and steps.all(func(key): return key.begins_with("step_wood_")), "wood footsteps on guestroom boards")
		await _snap("guest")
		await _click_portal("exit_to_tavern",TAVERN)
		await _check(score == AudioManager._bgm_player.get_stream_playback(),"same playback across both stairs")
	await _click_portal("exit_to_town",TOWN)
	await _check("door_close" in cues and AudioManager.current_bgm_key == "town_bgm","door close and street music")
	await _click_portal("go_gudu_battle",FORD)
	if bench:
		await _check(tree.current_scene._xu.visible,"Xu present")
		await _right()
		await _press("队伍")
		await _press("待命")
		await _snap("bench")
		await _right()
		await _check(not GameState.is_in_battle_squad("xu_chu") and not tree.current_scene._xu.visible,"bench removes Xu immediately")
	else:
		await _check(not GameState.has_hero("xu_chu"),"no recruitment")
	await _act("tracks","snare_short","inspect")
	await _click_talk_or_use("pier","inspect")
	await _close_lines()
	var gold := GameState.gold
	await _click_talk_or_use("tiezhua_xiong","grab_hand")
	await _choose("snare_talk")
	await _choose("snare_terms")
	await _frames(32)
	await _close_lines()
	await _check(GameState.gold == gold and not GameState.world_flags.ford_xu_witness and not GameState.has_item("aged_herbal_wine"),"one wine, no reward or absent witness")
	await _snap("rescue")
	await _click_talk_or_use("cartman_alu","grab_hand")
	await _check("lift" not in str(tree.current_scene.dialogue._lines),"absent Xu cannot assist")
	await _right()
	await _check(not tree.current_scene.dialogue.is_open() and not GameState.world_flags.has("ford_east"),"defer")
	await _act("cartman_alu","rein")
	await _act("cartman_alu","wedge")
	await _act("cartman_mancang","splint")
	await _check(not GameState.world_flags.has("ford_east") and not GameState.world_flags.has("ford_west"),"no implied tools")
	await _act("pier","take_oar","inspect")
	await _act("cartman_mancang","splint")
	await _click_talk_or_use("loose_chock","inspect")
	await _close_lines()
	await _check(GameState.world_flags.ford_west == "splint" and GameState.world_flags.ford_chock_taken and "item" in cues,"splint and loose wood")
	if bench:
		await _save(1)
	else:
		await _fit_wheel()
		await _report()

func _fit_wheel() -> void:
	await _act("cart","chock_up","inspect")
	await _check(not GameState.world_flags.has("ford_east") and GameState.world_flags.ford_chock_taken,"retry failed wedge")
	await _act("cart","chock_down","inspect")
	await _check(GameState.world_flags.ford_east == "wedge","wheel caught")
	await _snap("wedge")

func _assist() -> void:
	await _act("cartman_shisheng","seat")
	await _act("cartman_alu","lift")
	await _act("xu_chu","brace_now")
	await _check(not GameState.world_flags.has("ford_east"),"failed timing leaves cart")
	await _act("xu_chu","brace_ready")
	await _check(GameState.world_flags.ford_east == "lift","raised with partner")
	await _snap("lift")

func _check_dispatch(personal: bool, east_done: bool) -> void:
	var f := GameState.world_flags
	await _check(not f.has("ford_rescue_pending") and f.ford_counted == personal
		and Ledger.has_event("huaiyin.ford_rescue.all_counted") == personal
		and Ledger.has_event("huaiyin.ford_rescue.delegated") != personal, "only the selected dispatch recorded")
	await _check(f.has("ford_west") and f.has("ford_east") == east_done
		and not f.has("ford_chock_taken") and not f.has("ford_brace"), "aid retained, temporary tools cleared")
	var memory: String = Library.known(true)["person.heer"].body
	if personal:
		await _check("五人齐整" in memory and "托付" not in memory, "He'er remembers personal roll call")
	else:
		var record := Ledger.get_event("huaiyin.ford_rescue.delegated")
		await _check(record.polarity == "negative" and "已照看满仓" in record.summary
			and ("已扣好车套" in record.summary) == east_done, "delegation preserves completed work")
		await _check("托付" in memory and "安顿好满仓" in memory and ("扣牢车套" in memory) == east_done, "He'er remembers remaining work")

func _delegate(exit_id: String, finish_east: bool) -> void:
	if finish_east:
		await _fit_wheel()
	var count := "4 / 5" if finish_east else "2 / 5"
	await _check(count in Journal.entries().grain.reason, "before departure " + count)
	await _click_portal(exit_id, TOWN if exit_id == "town" else "overworld_map")
	await _snap("departure")
	await _choose("delegate_" + exit_id)
	if exit_id == "road":
		await _scene("overworld_map")
		await _check(GameState.scene_return_stack.is_empty(), "road clears the town stack")
		await _overworld_gate(TOWN)
	await _scene(TOWN)
	await _check_dispatch(false, finish_east)
	await _report_in_town()
	await _revisit_zhou()

func _revisit_zhou() -> void:
	var gold := GameState.gold
	await _click_talk_or_use("elder_zhou","grab_hand")
	await _close_lines()
	await _check(GameState.quest_stage == 4 and GameState.gold == gold and GameState.get_item_count("qingshen_talisman") == 1,"one reward after revisit")

func _report() -> void:
	await _act("heer","send_home")
	await _check_dispatch(true, true)
	await _click_portal("town",TOWN)
	await _report_in_town()

func _report_in_town() -> void:
	await _click_talk_or_use("five_bowls","inspect")
	await _close_lines()
	await _check_bowls()
	await _snap("empty")
	var before := GameState.gold
	await _click_talk_or_use("elder_zhou","grab_hand")
	await _check("满仓没再下地" in str(tree.current_scene.dialogue._lines), "injured driver stayed on the cart")
	await _close_lines()
	await _check(GameState.gold == before+220 and GameState.quest_stage == 4 and GameState.get_item_count("qingshen_talisman") == 1,"one report")
	await _check_bowls()
	await _snap("filled")

func _check_bowls() -> void:
	var town = tree.current_scene
	var centre := Paving.point(360,1008)
	var aligned := false
	for shadow in town.shadow_layer.get_children():
		if shadow is Sprite2D and shadow.position.distance_to(centre) < 2 and shadow.texture != null:
			aligned = is_equal_approx(shadow.rotation, Vector2(2,-1).angle()) and shadow.scale.x > shadow.scale.y
			if aligned:
				break
	await _check(aligned, "board shadow follows the footprint and long axis")
	await _check(town._cart_bowls.size() == 5, "five bowls on one board")
	for bowl: Sprite2D in town._cart_bowls:
		var at: Vector2 = town.to_local(bowl.to_global(bowl.get_rect().get_center()))
		await _check(town._pointer_entity(at).get("id","") == "five_bowls", "bowl center picks supper board")

func _letter(route: String) -> void:
	var gold := GameState.gold
	await _act("heer","letter_ask")
	await _act("loom","letter_thread")
	await _act("writer","letter_paper")
	await _act("letters","letter_tie","inspect")
	await _snap("tied")
	await _act("heer","letter_"+route)
	await _check(not tree.current_scene._letter_prop.visible and not Letter.state().has("delivered"), "letter off desk, delivery pending")
	await _bowl_memory(route, false)
	await _click_talk_or_use("refugee_woman","grab_hand")
	await _choose("letter_deliver")
	for i in (6 if route=="own" else 5):
		var s = tree.current_scene
		var paper: Sprite2D = s._handovers.refugee_woman
		if route == "own":
			var son: Sprite2D = s._handovers.heer
			await _check(son.visible and paper.visible == (i >= 2) and son.texture.resource_path.ends_with("_%d.webp" % mini(2,i)), "letter handover %d" % i)
		if paper.visible:
			await _check(paper.texture.resource_path.ends_with("_%d.webp" % mini(2,i-(2 if route=="own" else 0))),"mother pose %d" % i)
		await _snap("letter%d"%i)
		await _click(Vector2(70,160))
	await _check(not tree.current_scene.dialogue.is_open() and Letter.state().delivered and GameState.gold == gold,"finished letter once")
	await _family_revisit(route)

func _bowl_memory(route: String, delivered: bool) -> void:
	await _click_talk_or_use("five_bowls","inspect")
	await _choose("bowl_detail_carters")
	await _click(Vector2(70,160))
	var words: String = tree.current_scene.dialogue._text_label.get_parsed_text()
	var expected := "亲手把「归」" if route == "own" else "代送的家书换来"
	if not delivered:
		expected = "已到石栏尽头" if route == "own" else "系红线的信在我身上"
	await _check(expected in words and "琢磨给娘" not in words, "bowl account matches " + route + " delivered=" + str(delivered))
	await _snap("memory" if delivered else "pending")
	await _close_lines()
	await _choose("bowls_leave")

func _family_revisit(route: String) -> void:
	var s = tree.current_scene
	var gold := GameState.gold
	await _check((s._heer.position.distance_to(s._mother.position)<100) == (route=="own"),"different workstations")
	await _click_talk_or_use("refugee_woman","grab_hand")
	await _check("letter_deliver" not in str(s.dialogue._lines),"no duplicate letter")
	await _right()
	await _bowl_memory(route, true)
	await _click_talk_or_use("elder_zhou","grab_hand")
	await _close_lines()
	await _check(GameState.gold == gold and GameState.get_item_count("qingshen_talisman") == 1,"no duplicate payout")
	await _click_portal("enter_tavern",TAVERN)
	if not GameState.world_flags.get("huaiyin_tavern_knock",false):
		await _click_talk_or_use("wagon_table","inspect")
		await _choose("tap_short")
		await _choose("tap_short")
		await _choose("tap_long")
		await _close_lines()
		await _check("bowl_tap" in cues and "bowl_ring" in cues and GameState.world_flags.huaiyin_tavern_knock,"night soup cues")
	await _click_portal("exit_to_town",TOWN)
