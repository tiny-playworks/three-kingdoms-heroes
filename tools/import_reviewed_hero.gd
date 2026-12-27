extends "res://tools/process_han25d_art.gd"

# Import one visually reviewed 2 x 4 character sheet without rebuilding other art.
# godot --headless --path . -s tools/import_reviewed_hero.gd -- id source_jpeg
const DIRS := ["S", "SW", "W", "NW", "N", "NE", "E", "SE"]

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or not args[0].is_valid_identifier():
		push_error("Expected hero ID and local image path")
		quit(1)
		return
	var id := args[0]
	var src := Image.new()
	if src.load(args[1]) != OK:
		push_error("Could not read reviewed sheet")
		quit(1)
		return
	src.convert(Image.FORMAT_RGBA8)
	var manifest_path := OUT_DIR + "/manifest.json"
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	var meta: Dictionary = manifest["characters"].get(id, {})
	var idle: Dictionary = {}
	var audit: Array[Dictionary] = []
	for i in range(8):
		var w := src.get_width() / 4
		var h := src.get_height() / 2
		var cell := src.get_region(Rect2i((i % 4) * w, (i / 4) * h, w, h))
		_chroma_key_magenta_and_despill(cell)
		var bounds := cell.get_used_rect()
		if bounds.size.x < 30 or bounds.size.y < 60 or bounds.position.x < 2 or bounds.end.x >= w - 1 or bounds.position.y < 2 or bounds.end.y >= h - 1:
			push_error("Clipped/empty or poorly keyed cell: " + DIRS[i] + " " + str(bounds))
			quit(2)
			return
		var norm := _normalize_char_height(_crop_and_measure(cell, true, 4), 248 if id == "guanyu" else 232)
		var rel := "chars/%s/idle_%s.webp" % [id, DIRS[i]]
		var img: Image = norm["image"]
		idle[DIRS[i]] = {"path": OUT_DIR + "/" + rel, "width": img.get_width(), "height": img.get_height(), "foot_x": norm["foot_x"], "foot_y": norm["foot_y"]}
		audit.append({"img": img, "fx": norm["foot_x"], "fy": norm["foot_y"], "label": DIRS[i]})
	DirAccess.make_dir_recursive_absolute(OUT_DIR + "/chars/" + id)
	for i in range(8):
		var img: Image = audit[i]["img"]
		img.save_webp(idle[DIRS[i]]["path"], false, 0.95)
	_make_portrait_medallion(audit[0]["img"], Color(0.76, 0.78, 0.69), OUT_DIR + "/portraits/" + id + ".webp")
	src.save_webp(REF_DIR + "/" + id + "_idle_eight_directions.webp", false, 0.96)
	meta["asset_tier"] = "real_han25d"
	meta["native_directions"] = DIRS
	meta["native_idle_directions"] = DIRS
	meta["missing_idle_directions"] = []
	meta["missing_directions"] = []
	meta["idle"] = idle
	meta["walk"] = meta.get("walk", {})
	meta["native_walk_directions"] = meta["walk"].keys()
	meta["missing_walk_directions"] = DIRS.filter(func(d): return not meta["walk"].has(d))
	meta["missing_states"] = ["walk", "attack", "skill", "hit"]
	meta["known_art_notes"] = "Distinct reviewed eight-direction idle sheet, native frames and no mirroring. Walking/combat frames remain outstanding; portrait derived from matching front sprite."
	manifest["characters"][id] = meta
	var f := FileAccess.open(manifest_path, FileAccess.WRITE)
	var integer_re := RegEx.new()
	integer_re.compile("(?m)(:\\s*-?\\d+)\\.0(?=,?$)")
	f.store_string(integer_re.sub(JSON.stringify(manifest, "\t", true), "$1", true) + "\n")
	f.close()
	_save_audit_sheet(audit, "res://docs/screenshots/art_%s_idle_audit.webp" % id, 4)
	print("Imported ", id, " eight directions; audit saved.")
	quit(0)
