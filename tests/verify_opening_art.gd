extends SceneTree

func _init() -> void:
	call_deferred("_verify")
func _verify() -> void:
	await process_frame
	var gs = root.get_node("GameState")
	gs.active_save_path = "user://test_opening_art_only.json"
	gs.reset_new_game("云游客", false)
	var capture := OS.get_cmdline_user_args().has("capture")
	var scene = load("res://scenes/opening_sequence.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var manifest = JSON.parse_string(FileAccess.get_file_as_string("res://assets/art_han25d/manifest.json"))
	var errors := 0
	var verified := 0
	for i in range(5):
		var beat: Dictionary = scene.BEATS[i]
		var id: String = beat["still"].get_file().get_basename()
		if not manifest["opening"].has(id):
			print("OPENING_PENDING ",id)
			if not OS.get_cmdline_user_args().has("allow_pending") or i == 0:
				errors += 1
			continue
		scene.show_beat(i)
		await process_frame
		var tex: Texture2D = scene._still_rect.texture
		if tex == null or tex.resource_path != beat["still"] or tex.get_size() != Vector2(1600,900):
			printerr("Opening texture mismatch ",id)
			errors += 1
		if scene._body_lbl.text != gs.format_text(String(beat["text"])) or scene._speaker_lbl.text != gs.format_text(String(beat["speaker"])):
			printerr("Opening subtitle mismatch ",id)
			errors += 1
		if not FileAccess.file_exists(String(beat["video_slot"])) and not scene._still_rect.visible:
			printerr("Missing video fallback ",id)
			errors += 1
		if capture:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_webp("res://docs/screenshots/art_opening_%s_in_game.webp" % String(beat["id"]).to_lower(),false,0.92)
		verified += 1
		print("OPENING_FRAME ",id)
	scene.queue_free()
	await process_frame
	print("OPENING_ART_ERRORS=",errors," verified=",verified)
	quit(int(errors != 0))
