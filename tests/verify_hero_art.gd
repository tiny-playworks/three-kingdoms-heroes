extends SceneTree

func _init() -> void:
	call_deferred("_verify")

func _verify() -> void:
	await process_frame
	var registry = root.get_node("DataRegistry")
	var ids := OS.get_cmdline_user_args()
	var errors := 0
	for id in ids:
		var tpl: Dictionary = registry.get_party_template(id)
		var expected := "res://assets/art_han25d/portraits/%s.webp" % id
		if tpl.get("portrait") != expected or not ResourceLoader.exists(expected):
			printerr("Portrait not wired: ", id)
			errors += 1
		var sprite := DirectionalSprite2D.new()
		root.add_child(sprite)
		sprite.setup_character(id)
		for dir in DirectionalSprite2D.DIRS_8:
			sprite.set_direction(dir)
			var a := sprite.get_direction_audit()
			if a["native_idle_count"] != 8 or a["is_fallback_direction"] or a["flip_h"] or a["asset_tier"] != "real_han25d":
				printerr("Sprite failed: ", id, " ", dir, " ", a)
				errors += 1
		sprite.free()
	print("HERO_ART_ERRORS=", errors, " (", ids.size(), " heroes)")
	quit(int(errors > 0))
