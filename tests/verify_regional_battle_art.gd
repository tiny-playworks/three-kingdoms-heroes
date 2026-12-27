extends SceneTree

func _init() -> void:
	call_deferred("_verify")

func _verify() -> void:
	await process_frame
	var gs = root.get_node("GameState")
	var router = root.get_node("SceneRouter")
	gs.active_save_path = "user://test_regional_art_only.json"
	gs.reset_new_game("林青云",false)
	var errors := 0
	var capture := OS.get_cmdline_user_args().has("capture")
	var scenarios := [
		{"mode":"bowang_rescue","guest_allies":["zhaoyun"],"enemies":["bowang_rider_cap","bowang_spear_rider","bowang_archer_rider"],"is_story_battle":false,"title":"博望坡道 · 单骑破围夺函战","background":"bowang_battle_ground","barrel_count":0},
		{"mode":"chaisang_lumeng_rescue","guest_allies":["lumeng"],"enemies":["sandbar_leader","sandbar_oarsman","sandbar_bowman"],"is_story_battle":false,"title":"柴桑沙洲 · 吕蒙解围突围战","background":"chaisang_sandbar_battle_ground","barrel_count":2},
	]
	for cfg in scenarios:
		router.battle_config = cfg.duplicate(true)
		var battle = load("res://scenes/gudu_battle.tscn").instantiate()
		root.add_child(battle)
		await process_frame
		var bg: Sprite2D = battle.get_child(0)
		var wanted := "res://assets/art_han25d/scenes/"+String(cfg["background"])+".webp"
		if bg.texture == null or bg.texture.resource_path != wanted or bg.texture.get_size() != Vector2(1280,720):
			printerr("Wrong battle background: ", cfg["mode"])
			errors += 1
		if battle.fire_barrels.size() != cfg["barrel_count"]:
			printerr("Unexpected barrel count")
			errors += 1
		for cell in battle.fire_barrels.keys():
			var holder: Node2D = battle.fire_barrels[cell]
			var art: Sprite2D = holder.get_child(0)
			var m: Dictionary = DirectionalSprite2D.load_manifest()["props"]["oil_barrel"]
			var anchor := art.to_global(art.offset+Vector2(m["anchor_x"],m["anchor_y"]))
			if art.texture.resource_path != "res://assets/art_han25d/props/oil_barrel.webp" or art.modulate != Color.WHITE or anchor.distance_to(battle.cell_to_screen(cell)) > 0.1 or not battle.astar.is_point_solid(cell):
				printerr("Oil barrel art/foot/collision mismatch ",cell)
				errors += 1
		# Close only this ephemeral scene's dialogue before the screenshot.
		var guard := 0
		while battle._dialogue.is_open() and guard < 20:
			battle._dialogue.advance()
			guard += 1
		await process_frame
		if capture:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_webp("res://docs/screenshots/art_battle_%s_in_game.webp" % cfg["mode"],false,0.92)
		print("REGIONAL_ART ",cfg["mode"]," barrels=",battle.fire_barrels.size())
		battle.queue_free()
		await process_frame
	print("REGIONAL_ART_ERRORS=",errors)
	quit(int(errors != 0))

