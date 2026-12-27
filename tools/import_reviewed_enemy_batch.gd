extends "res://tools/process_han25d_art.gd"

# Import a visually approved 3 columns x 2 rows enemy sheet.
# Row 1 SW, row 2 NE; each column is one independent enemy.
func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] not in ["sandbar", "bowang"]:
		quit(1)
		return
	var batch := args[0]
	var ids: Array = ["sandbar_leader", "sandbar_oarsman", "sandbar_bowman"] if batch == "sandbar" else ["bowang_rider_cap", "bowang_spear_rider", "bowang_archer_rider"]
	var heights := [238, 226, 220]
	if batch == "bowang":
		heights = [242, 235, 220]
	var src := Image.new()
	if src.load(args[1]) != OK:
		quit(1)
		return
	src.convert(Image.FORMAT_RGBA8)
	var manifest_path := OUT_DIR + "/manifest.json"
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	var pending: Array[Dictionary] = []
	var audit: Array[Dictionary] = []
	for col in range(3):
		var id: String = ids[col]
		var idle := {}
		var frames: Array[Image] = []
		for row in [0, 1]:
			var d := "SW" if row == 0 else "NE"
			var w := src.get_width() / 3
			var h := src.get_height() / 2
			var cell := src.get_region(Rect2i(col*w, row*h, w, h))
			_chroma_key_magenta_and_despill(cell)
			var bounds := cell.get_used_rect()
			if bounds.size.y < 60 or bounds.position.x < 2 or bounds.end.x >= w-1 or bounds.position.y < 2 or bounds.end.y >= h-1:
				push_error("Unsafe crop: " + id + " " + d + " " + str(bounds))
				quit(2)
				return
			var norm := _normalize_char_height(_crop_and_measure(cell, true, 4), heights[col])
			var img: Image = norm["image"]
			var path := OUT_DIR + "/chars/%s/idle_%s.webp" % [id, d]
			idle[d] = {"path":path,"foot_x":norm["foot_x"],"foot_y":norm["foot_y"],"width":img.get_width(),"height":img.get_height()}
			frames.append(img)
			audit.append({"img":img,"fx":norm["foot_x"],"fy":norm["foot_y"],"label":id+" "+d})
		pending.append({"id":id,"idle":idle,"frames":frames})
	for p in pending:
		var id: String = p["id"]
		DirAccess.make_dir_recursive_absolute(OUT_DIR + "/chars/" + id)
		for i in [0,1]:
			var img: Image = p["frames"][i]
			img.save_webp(p["idle"]["SW" if i == 0 else "NE"]["path"], false, 0.95)
		_make_portrait_medallion(p["frames"][0], Color(0.72,0.72,0.63), OUT_DIR + "/portraits/" + id + ".webp")
		manifest["characters"][id] = {"asset_tier":"real_han25d","native_directions":["SW","NE"],"native_idle_directions":["SW","NE"],"missing_idle_directions":["S","W","NW","N","E","SE"],"native_walk_directions":[],"missing_walk_directions":["all"],"missing_states":["walk","attack","hit"],"known_art_notes":"Independent reviewed SW/NE combat idle with matching portrait; action frames not provided.","idle":p["idle"],"walk":{}}
	var integer_re := RegEx.new()
	integer_re.compile("(?m)(:\\s*-?\\d+)\\.0(?=,?$)")
	var f := FileAccess.open(manifest_path, FileAccess.WRITE)
	f.store_string(integer_re.sub(JSON.stringify(manifest, "\t", true), "$1", true) + "\n")
	f.close()
	src.save_webp(REF_DIR + "/%s_enemy_idle_sheet.webp" % batch, false, 0.96)
	_save_audit_sheet(audit, "res://docs/screenshots/art_%s_enemy_audit.webp" % batch, 2)
	print("ENEMY_ART_IMPORT ", batch, " 3 identities and 6 directions")
	quit(0)

