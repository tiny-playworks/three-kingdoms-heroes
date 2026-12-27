extends SceneTree

const IDS := ["s02_armillary_rift", "s03_star_sky", "s04_three_hermits_ritual", "s05_nine_pivots_scatter"]
func _init() -> void:
	call_deferred("_run")
func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] not in IDS:
		quit(1)
		return
	var id := args[0]
	var img := Image.new()
	if img.load(args[1]) != OK:
		quit(1)
		return
	if absf(float(img.get_width()) / img.get_height() - 16.0 / 9.0) > 0.025:
		push_error("Expected 16:9 illustration")
		quit(2)
		return
	var source := "art_reference/opening_" + id + "_source.webp"
	var target := "res://assets/art_han25d/opening/" + id + ".webp"
	if img.save_webp("res://" + source, false, 0.95) != OK:
		quit(3)
		return
	img.resize(1600, 900, Image.INTERPOLATE_LANCZOS)
	if img.save_webp(target, false, 0.92) != OK:
		quit(3)
		return
	var manifest_path := "res://assets/art_han25d/manifest.json"
	var manifest = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	if not manifest is Dictionary:
		quit(4)
		return
	manifest["opening"][id] = {"asset_tier":"real_han25d", "path":target, "source":source, "width":1600, "height":900}
	var mf := FileAccess.open(manifest_path, FileAccess.WRITE)
	var encoded := JSON.stringify(manifest, "\t", false)
	# JSON.parse converts integer numbers to floats; preserve integer-formatted manifest fields.
	var int_pattern := RegEx.create_from_string("(?m)(^\\s*\"[^\"]+\": -?\\d+)\\.0(,?$)")
	mf.store_string(int_pattern.sub(encoded, "$1$2", true))
	mf.close()
	print("OPENING_IMPORT ",id," ",img.get_size())
	quit(0)
