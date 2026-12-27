extends SceneTree

func _init() -> void:
	call_deferred("_verify")

func _verify() -> void:
	await process_frame
	var map = load("res://scenes/overworld_map.tscn").instantiate()
	root.add_child(map)
	await process_frame
	var exts: Dictionary = DirectionalSprite2D.load_manifest()["exteriors"]
	var errors := 0
	var capture := OS.get_cmdline_user_args().has("capture")
	map.set_process(false)
	map.set_physics_process(false)
	for city in ["xuchang", "nanyang", "chaisang"]:
		var n: Dictionary = WorldRegistry.get_accessible_node(city+"_main_street")
		var id: String = n["exterior_id"]
		if id != city+"_exterior":
			printerr("Wrong exterior: ", city, " ", id)
			errors += 1
			continue
		var em: Dictionary = exts[id]
		var matches: Array[Sprite2D] = []
		for sp in map._ysort_world.get_children():
			if sp is Sprite2D and sp.texture != null and sp.texture.resource_path == em["path"]:
				matches.append(sp)
		if matches.size() != 1:
			printerr("Missing or repeated texture: ", city)
			errors += 1
			continue
		var sp: Sprite2D = matches[0]
		var actual_gate = sp.to_global(sp.offset + Vector2(em["gate_x"], em["gate_y"]))
		var error: float = actual_gate.distance_to(n["gate_pos"])
		var img := sp.texture.get_image()
		if error > 0.1 or not img.detect_alpha() or sp.modulate != Color.WHITE:
			printerr("Gate/alpha/tint mismatch: ", city, " ", error)
			errors += 1
		print("CITY_ART ", city, " ", img.get_size(), " gate_error=", error)
		if capture:
			map.player.position = Vector2(n["gate_pos"]) + Vector2(0, 44)
			map.camera.position = Vector2(n["pos"]) + Vector2(0, -100)
			map.camera.force_update_scroll()
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_webp("res://docs/screenshots/art_city_%s_in_game.webp" % city, false, 0.92)
	map.queue_free()
	await process_frame
	print("CITY_ART_ERRORS=", errors)
	quit(int(errors != 0))

