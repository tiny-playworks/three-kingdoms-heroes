extends SceneTree
func _init() -> void:
	call_deferred("_verify")
func _verify() -> void:
	await process_frame
	var registry = root.get_node("DataRegistry")
	var ids := OS.get_cmdline_user_args()
	var errors := 0
	for id in ids:
		var tpl: Dictionary = registry.get_enemy_template(id)
		var expected := "res://assets/art_han25d/portraits/%s.webp" % id
		if tpl.get("portrait") != expected or not ResourceLoader.exists(expected):
			printerr("Portrait not wired: ", id)
			errors += 1
		var sprite := DirectionalSprite2D.new()
		root.add_child(sprite)
		sprite.setup_character(id)
		for dir in ["SW", "NE"]:
			sprite.set_direction(dir)
			var a := sprite.get_direction_audit()
			var exp_path := "res://assets/art_han25d/chars/%s/idle_%s.webp" % [id,dir]
			if a["native_idle_count"] != 2 or a["is_fallback_direction"] or a["flip_h"] or a["asset_tier"] != "real_han25d" or sprite._sprite.texture.resource_path != exp_path:
				printerr("Sprite failed: ", id, " ", dir, " ", a)
				errors += 1
		sprite.free()
	print("ENEMY_ART_ERRORS=", errors, " (", ids.size(), " enemies)")
	quit(int(errors > 0))

