extends SceneTree

func _init() -> void:
	call_deferred("_verify")

func _verify() -> void:
	await process_frame
	var gs = root.get_node("GameState")
	gs.active_save_path = "user://test_regional_props_only.json"
	gs.reset_new_game("林青云",false)
	var errors := 0
	for spec in [{"scene":"xuchang_granary_yard","prop":"grain_sacks","pivot":Vector2(960,470)},{"scene":"chaisang_dock_pier","prop":"dock_cargo","pivot":Vector2(985,625)}]:
		var map = load("res://scenes/"+String(spec["scene"])+".tscn").instantiate()
		root.add_child(map)
		await process_frame
		var meta: Dictionary = DirectionalSprite2D.load_manifest()["props"][spec["prop"]]
		var matches: Array[Sprite2D] = []
		for sp in map.ysort_world.get_children():
			if sp is Sprite2D and sp.texture != null and sp.texture.resource_path == meta["path"]:
				matches.append(sp)
		if matches.size() != 1:
			printerr("Missing or repeated prop: ",spec["prop"])
			errors += 1
		else:
			var sp := matches[0]
			if sp.position.distance_to(spec["pivot"]) > 0.1 or sp.to_global(sp.offset+Vector2(meta["anchor_x"],meta["anchor_y"])).distance_to(spec["pivot"]) > 0.1:
				printerr("Prop contact anchor mismatch:",spec["prop"])
				errors += 1
		map.queue_free()
		await process_frame
	print("REGIONAL_PROP_ERRORS=",errors)
	quit(int(errors != 0))

