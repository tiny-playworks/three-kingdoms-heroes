extends "res://tests/run_e2e_r58_dawn.gd"

const T := "res://.godot/r58-tales/"
const Journal := preload("res://scripts/systems/journey_log.gd")
const Library := preload("res://scripts/systems/encyclopedia.gd")
var peace := "--fight" not in args
var track := "peace" if peace else "fight"

func _ready() -> void:
	tree = get_tree()
	process_mode = Node.PROCESS_MODE_ALWAYS
	if "--r58-tales" not in args or not OS.get_environment("APPDATA").ends_with("r58-tales") or DisplayServer.get_name()=="headless":
		tree.quit(2)
		return
	if "--verify" in args:
		track = "verify"
	if "--favor" in args:
		track = "favor"
	if "--origins" in args:
		track = "origins"
	GameState.save_dir_override = T + track
	origin = Time.get_ticks_msec()
	_run.call_deferred()

func _snap(label: String) -> void:
	if captured.has(label):
		return
	captured[label] = true
	await _frames(4)
	await RenderingServer.frame_post_draw
	var err := get_viewport().get_texture().get_image().save_webp(T+track+"_"+label+".webp",false,0.95)
	print("TALES ",track," ",label," ",GameState.current_scene," stage=",GameState.quest_stage," silver=",GameState.gold," capture=",err)
	if err != OK:
		tree.quit(3)

func _process(_delta: float) -> void:
	pass

func _check_supplies(_s, _u: Dictionary, _used: Dictionary) -> bool:
	return false

func _run() -> void:
	reparent(tree.root)
	await _frames(16)
	if "--resume" in args:
		await _button(tree.current_scene._btn_cont)
		await _frames(42)
		print("TALES restored ",GameState.current_scene," stage=",GameState.quest_stage)
	else:
		await _press("启程入世")
		await _press("确认入世")
		await _scene("opening_sequence")
		await _key(KEY_ESCAPE)
		await _scene("cloud_valley_observatory")
		await _choose("cv_q_wisdom")
		await _close_lines()
	if track=="origins":
		await _origins()
	elif track=="favor":
		await _favor()
	else:
		await _stories()
	if "--pause" not in args:
		print("TALES PASS ",track)
	await AudioManager.quit_game()

func _show_pointers() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 124
	add_child(layer)
	var i := 0
	for k in GamePointer.SHAPES:
		var spec: Array = GamePointer.SHAPES[k]
		for legacy in [true,false]:
			var sp := Sprite2D.new()
			sp.position = Vector2(375+i*85,200 if legacy else 265)
			sp.texture = load("res://assets/art_han25d/cursors/"+(k+".png" if legacy else "jade_"+spec[0]+".svg"))
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			sp.scale = Vector2.ONE*(1.25 if legacy else 40.0/sp.texture.get_width())
			layer.add_child(sp)
			if not legacy:
				var tex := sp.texture.get_image()
				var tip := Vector2i(Vector2(spec[1])/sp.scale)
				await _check(tex.get_pixelv(tip).a>0.7,"transparent contact "+k)
		i+=1
	await _snap("pointers")
	layer.queue_free()

func _book() -> void:
	await _key(KEY_F1)
	await _frames(8)
	var book = Preferences.overlay
	var catalog := Library.load_catalog().entries as Dictionary
	await _check(catalog.size()==163,"catalog")
	for key in catalog:
		var article: Dictionary = catalog[key]
		if article.has("item"):
			var equip: bool = DataRegistry.get_item(article.item).slot in ["weapon","accessory","armor"]
			await _check(article.volume==(6 if equip else 7),"slot mismatch "+key)
		for link in article.links:
			await _check(catalog.has(link),"bad link "+link)
	await _check("person.guanyu" not in book.index and "person.xu_chu" not in book.index and "chibi" not in book.index,"early entries")
	for vol in 8:
		await _button(book.volumes[vol])
		await _frames(4)
		for key in book.results:
			await _check(book.index[key].volume==vol,"mixed directory")
		if vol in [3,6,7]:
			await _snap("book"+str(vol))
	await _text_search("关羽","")
	await _key(KEY_ESCAPE)
	print("TALES checked 163 catalog entries, eight visible directories and unknown search")

func _stories() -> void:
	var f := GameState.world_flags
	if GameState.current_scene=="cloud_valley_observatory":
		if peace:
			await _valley()
		else:
			await _step(Vector2(1090,604))
			await _visit("exit_to_overworld")
			await _scene("overworld_map")
	if GameState.current_scene=="overworld_map":
		await _gate("huaiyin_town")
		await _scene("huaiyin_town")
	if GameState.current_scene=="huaiyin_town" and GameState.quest_stage==0:
		await _visit("elder_zhou","zhou")
		await _choose("zhou_accept_benevolent")
		await _close_lines()
	if GameState.current_scene=="huaiyin_town" and GameState.quest_stage==1 and not f.has("bowl_tags"):
		await _visit("five_bowls")
		await _choose("tags_accept")
		await _close_lines()
	if GameState.quest_stage==1:
		if peace and GameState.current_scene=="huaiyin_town" and not f.has("potter_stamp"):
			await _show_pointers()
			await _book()
		if f.get("potter_stamp","") not in ["single","shared"] or GameState.current_scene=="huaiyin_potter_yard":
			await _potter()
		if GameState.current_scene=="huaiyin_town":
			await _visit("enter_tavern")
			await _scene("zuiyue_tavern")
		if peace and not f.has("xu_model"):
			await _visit("xu_chu")
			await _choose("model_try")
			await _close_lines()
			await _visit("wagon_table","table")
			await _choose("model_pull")
			await _close_lines()
			await _check(not f.has("xu_model"),"premature solution")
			await _visit("wagon_table")
			await _choose("model_hold")
			await _close_lines()
		if peace and not GameState.has_item("aged_herbal_wine"):
			await _visit("liu_erniang")
			await _choose("liu_talk")
			await _choose("take_herbal_wine")
			await _close_lines()
		await _visit("xu_chu")
		await _choose("route_diplomacy" if peace else "route_assault")
		await _close_lines()
		await _check(GameState.has_hero("xu_chu") and GameState.quest_stage==2,"invite")
		print("TALES invite ",GameState.route_choice)
	if GameState.current_scene=="zuiyue_tavern":
		await _visit("exit_to_town")
		await _scene("huaiyin_town")
	if GameState.current_scene=="huaiyin_town" and GameState.quest_stage==2:
		await _visit("go_gudu_battle")
		await _scene("gudu_ford")
	if GameState.current_scene=="gudu_ford":
		await _river()
		if "--pause" in args:
			return
	await _check(GameState.current_scene=="huaiyin_town","return")
	if GameState.quest_stage==3:
		var gold := GameState.gold
		await _visit("elder_zhou","return")
		await _close_lines()
		await _visit("elder_zhou")
		await _close_lines()
		await _check(GameState.gold==gold+220 and GameState.quest_stage==4,"once only")
	var tasks := Journal.entries()
	var state := "done" if peace else "failed"
	await _check(tasks.grain.state=="done" and tasks.stamp.state==state and tasks.snare.state==state and tasks.tags.state==state,"outcomes "+str(tasks))
	await _key(KEY_J)
	await _press("已完成" if peace else "已失败")
	await _snap("journal")
	await _key(KEY_ESCAPE)
	await _visit("enter_tavern")
	await _scene("zuiyue_tavern")
	await _visit("liu_erniang")
	await _choose("liu_talk")
	await _check(("空坛" in str(tree.current_scene.dialogue._lines))==peace,"inn memory")
	await _close_lines()
	print("TALES closed ",tasks.snare," ",tasks.stamp)

func _potter() -> void:
	var f := GameState.world_flags
	if GameState.current_scene=="huaiyin_town" and not f.has("potter_stamp"):
		await _visit("enter_potter")
		await _scene("huaiyin_potter_yard")
	if GameState.current_scene=="huaiyin_potter_yard" and f.get("potter_stamp","") not in ["single","shared"]:
		if not f.has("huaiyin_potter_moon"):
			await _visit("potter_bowls")
			await _choose("potter_turn")
			await _close_lines()
		if not f.has("potter_stamp"):
			await _visit("potter_daughter")
			await _choose("stamp_story")
			await _snap("daughter")
			await _close_lines()
		if peace and f.potter_stamp=="heard":
			await _visit("workbench")
			await _choose("stamp_deep")
			await _choose("stamp_light")
			await _close_lines()
		await _visit("exit_to_town")
		await _scene("huaiyin_town")
	if GameState.current_scene=="huaiyin_town":
		var money := GameState.gold
		await _visit("potter")
		await _advance(tree.current_scene.dialogue)
		await _snap("choice")
		await _choose("stamp_silver" if peace else "stamp_single")
		await _close_lines()
		await _check(GameState.gold==money-(12 if peace else 0),"deposit")
		await _visit("potter")
		await _close_lines()
		await _check(GameState.gold==money-(12 if peace else 0),"duplicate deposit")
		await _visit("enter_potter")
		await _scene("huaiyin_potter_yard")
	await _snap("changed")
	await _visit("workbench")
	if peace and GameState.get_item_count("cloud_valley_herbs")>=2:
		var count := GameState.get_item_count("jinchuang_balm")
		await _choose("stamp_balm")
		await _close_lines()
		await _visit("workbench")
		await _choose("stamp_balm")
		await _close_lines()
		await _check(GameState.get_item_count("jinchuang_balm")==count+1 and not GameState.has_item("cloud_valley_herbs"),"material debit")
	else:
		await _close_lines()
		if peace:
			await _key(KEY_ESCAPE)
		await _check(not tree.current_scene.dialogue.is_open(),"locked bench")
	print("TALES workshop ",f.potter_stamp)
	await _visit("exit_to_town")
	await _scene("huaiyin_town")

func _river() -> void:
	var f := GameState.world_flags
	if GameState.quest_stage==2:
		if peace and f.bowl_tags=="asked":
			await _visit("hut")
			await _choose("tags_pick")
		if not f.has("ford_bell"):
			await _visit("tracks","tracks")
			await _snap("snare")
			await _choose("snare_short" if peace else "snare_long")
			await _close_lines()
		if peace:
			await _visit("cartman_alu")
			await _close_lines()
			await _visit("pier")
			await _close_lines()
			await _check(f.has("ford_lock") and f.has("ford_whisper"),"evidence")
		await _visit("tiezhua_xiong")
		await _advance(tree.current_scene.dialogue)
		await _snap("propose")
		if peace:
			await _choose("snare_talk")
			await _advance(tree.current_scene.dialogue)
			await _snap("terms")
			if track == "verify":
				await _choose("snare_leave")
				await _close_lines()
				await _check(GameState.quest_stage==2 and GameState.has_item("aged_herbal_wine"),"retained wine")
				await _visit("tiezhua_xiong")
				await _choose("snare_talk")
				await _advance(tree.current_scene.dialogue)
			var gold := GameState.gold
			var jp: int = GameState.party.lin_qingyun.jp
			await _choose("snare_terms")
			await _frames(30)
			await _check(f.has("ford_peace") and not GameState.has_item("aged_herbal_wine") and not GameState.claimed_rewards.has("gudu_battle_victory") and GameState.gold==gold and GameState.party.lin_qingyun.jp==jp,"peace cost")
		else:
			await _check("snare_talk" not in str(tree.current_scene.dialogue._lines),"talk reopened")
			await _choose("rescue")
			await _scene("gudu_battle")
			await _fight()
			await _scene("gudu_ford")
			await _check(GameState.claimed_rewards.has("gudu_battle_victory"),"battle receipt")
	await _close_lines()
	await _check(GameState.quest_stage==3 and f.get("ford_peace",false)==peace,"resolution")
	if f.has("ford_rescue_pending"):
		if not f.has("ford_west"):
			await _visit("cartman_shisheng")
			await _choose("seat")
			await _close_lines()
		if "--pause" in args:
			await _snap("mid")
			print("TALES MIDPOINT")
			return
		if not f.has("ford_east"):
			await _visit("cartman_alu")
			await _choose("wedge")
			await _close_lines()
		await _snap("wedge")
		await _visit("heer")
		await _choose("send_home")
		await _close_lines()
		await _check(f.ford_counted and not f.has("ford_rescue_pending"),"roll call")
	await _visit("town")
	await _scene("huaiyin_town")

func _favor() -> void:
	if GameState.current_scene=="cloud_valley_observatory":
		await _step(Vector2(1090,604))
		await _visit("exit_to_overworld")
		await _scene("overworld_map")
	if GameState.current_scene=="overworld_map":
		await _gate("huaiyin_town")
		await _scene("huaiyin_town")
	var f := GameState.world_flags
	if GameState.current_scene=="huaiyin_town" and not f.has("potter_stamp"):
		await _visit("enter_potter")
		await _scene("huaiyin_potter_yard")
	if not f.has("huaiyin_potter_guest"):
		await _visit("enter_potter_house","steps")
		await _scene("huaiyin_potter_house")
		await _visit("cabinet")
		await _close_lines()
	if f.huaiyin_potter_guest=="noticed":
		if GameState.current_scene=="huaiyin_potter_house":
			await _visit("exit_to_yard")
			await _scene("huaiyin_potter_yard")
		await _visit("potter_daughter","girl")
		await _choose("potter_guest")
		await _close_lines()
	if f.huaiyin_potter_guest=="invited":
		if GameState.current_scene=="huaiyin_potter_yard":
			await _visit("enter_potter_house")
			await _scene("huaiyin_potter_house")
		await _visit("mat")
		await _choose("seat_mat")
		await _close_lines()
		await _snap("seat")
	if GameState.current_scene=="huaiyin_potter_house":
		await _visit("exit_to_yard")
		await _scene("huaiyin_potter_yard")
	if not f.has("huaiyin_potter_moon"):
		await _visit("potter_bowls")
		await _choose("potter_turn")
		await _close_lines()
	if not f.has("potter_stamp"):
		await _visit("potter_daughter","ask")
		await _choose("stamp_story")
		await _close_lines()
	if f.potter_stamp=="heard":
		await _visit("workbench")
		await _choose("stamp_light")
		await _close_lines()
	if GameState.current_scene=="huaiyin_potter_yard":
		await _visit("exit_to_town")
		await _scene("huaiyin_town")
	var cash := GameState.gold
	await _visit("potter")
	await _advance(tree.current_scene.dialogue)
	await _snap("promise")
	await _choose("stamp_favor")
	await _close_lines()
	await _check(f.potter_stamp=="shared" and cash==GameState.gold,"earned trust")
	await _visit("enter_potter")
	await _scene("huaiyin_potter_yard")
	await _snap("again")

func _origins() -> void:
	# Targeted scene entry only. No simulated travel or recruitment claims.
	for row in [["xuchang_main_street","cui_steward","xunyu"],["nanyang_west_post","hedong_pursuer_cap","guanyu"],["nanyang_west_post","bowang_refugee","zhaoyun"]]:
		if GameState.current_scene!=row[0]:
			SceneRouter.go_to(row[0])
			await _scene(row[0])
		var scene = tree.current_scene
		var actor = scene.interactables.filter(func(it):return it.id==row[2])[0].node
		await _check(not actor.visible and not GameState.has_met(row[2]),"too early")
		await _visit(row[1])
		await _key(KEY_SPACE)
		await _snap(row[2])
		await _close_lines()
		await _check(actor.visible and not GameState.has_met(row[2]),"reveal")
		await _visit(row[2])
		await _check(GameState.has_met(row[2]),"meeting")
		await _advance(scene.dialogue)
		if scene.dialogue.is_open():
			await _key(KEY_ESCAPE)
