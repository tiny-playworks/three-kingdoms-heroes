extends SceneTree
func _init() -> void:
	call_deferred("_verify")
func _verify() -> void:
	await process_frame
	var gs = root.get_node("GameState")
	var router = root.get_node("SceneRouter")
	gs.active_save_path = "user://test_city_building_art.json"
	gs.reset_new_game("林青云",false)
	var capture := OS.get_cmdline_user_args().has("capture")
	var errors := 0
	var specs := {
		"nanyang": {"ids":["nanyang_tea","nanyang_residence","nanyang_apothecary","nanyang_weapons"],"pos":[Vector2(565,485),Vector2(1245,435),Vector2(465,735),Vector2(1375,730)],"offset":[16,14,14,14]},
		"chaisang": {"ids":["chaisang_tea","chaisang_residence","chaisang_apothecary"],"pos":[Vector2(545,505),Vector2(1295,445),Vector2(465,755)],"offset":[14,14,14]},
		"xuchang": {"ids":["xuchang_yamen","xuchang_bookshop","xuchang_tea","xuchang_weapons"],"pos":[Vector2(615,455),Vector2(1245,390),Vector2(455,735),Vector2(1385,735)],"offset":[16,14,16,14]}
	}
	for city in ["nanyang","chaisang","xuchang"]:
		if not OS.get_cmdline_user_args().has(city): continue
		router.pending_spawn = Vector2(930,660)
		var map = load("res://scenes/"+city+"_main_street.tscn").instantiate()
		root.add_child(map)
		await process_frame
		map.set_process(false)
		map.set_physics_process(false)
		var spec: Dictionary = specs[city]
		var buildings: Dictionary = DirectionalSprite2D.load_manifest()["buildings"]
		for i in range(spec["ids"].size()):
			var id: String = spec["ids"][i]
			var meta: Dictionary = buildings[id]
			var matches: Array[Sprite2D] = []
			for sp in map.ysort_world.get_children():
				if sp is Sprite2D and sp.texture != null and sp.texture.resource_path == meta["path"]:
					matches.append(sp)
			if matches.size() != 1:
				errors += 1
				printerr("Building not wired ",id)
			else:
				var sp := matches[0]
				var anchor := sp.to_global(sp.offset+Vector2(meta["anchor_x"],meta["anchor_y"]))
				var offset_x := -115.0 if id == "xuchang_bookshop" else 0.0
				var target: Vector2 = spec["pos"][i] + Vector2(offset_x*sp.scale.x,float(spec["offset"][i])*sp.scale.y)
				if sp.position.distance_to(spec["pos"][i]) > 0.1 or anchor.distance_to(target) > 0.1 or sp.flip_h:
					printerr("Building pivot mismatch ",id)
					errors += 1
		if city == "xuchang":
			for portal in map.portals:
				if portal["id"] == "enter_bookshop" and map._is_blocked(portal["rect"].get_center()):
					printerr("Bookshop entrance became blocked")
					errors += 1
		if capture:
			map.camera.position_smoothing_enabled = false
			map.camera.force_update_scroll()
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_webp("res://docs/screenshots/art_city_%s_street_in_game.webp" % city,false,0.92)
			map.player.position = Vector2(930,420)
			map.camera.force_update_scroll()
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_webp("res://docs/screenshots/art_city_%s_north_street.webp" % city,false,0.92)
		print("CITY_BUILDINGS ",city," n=",spec["ids"].size())
		map.queue_free()
		await process_frame
	print("CITY_BUILDING_ERRORS=",errors)
	quit(int(errors != 0))

