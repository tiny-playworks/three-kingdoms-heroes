extends "res://tools/process_han25d_art.gd"

# Import the three approved city facades. Gate locations are measured in the
# original 2720x1530 reference, not inferred from a generic building pivot.
func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		push_error("Expected one reviewed city sheet path")
		quit(1)
		return
	var src := Image.new()
	if src.load(args[0]) != OK:
		quit(1)
		return
	if src.get_width() != 2720 or src.get_height() != 1530:
		push_error("Unexpected source dimensions; review gate positions again")
		quit(2)
		return
	src.convert(Image.FORMAT_RGBA8)
	var specs := [
		{"id":"xuchang_exterior","gate":Vector2(460,1030),"max_dim":480},
		{"id":"nanyang_exterior","gate":Vector2(1360,1025),"max_dim":462},
		{"id":"chaisang_exterior","gate":Vector2(2010,953),"max_dim":425}
	]
	var manifest_path := OUT_DIR + "/manifest.json"
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	var pending: Array[Dictionary] = []
	var audit: Array[Dictionary] = []
	for i in range(specs.size()):
		var sp: Dictionary = specs[i]
		var x := int(floor(float(src.get_width()) * i / 3))
		var x2 := int(floor(float(src.get_width()) * (i+1) / 3))
		var cell := src.get_region(Rect2i(x, 0, x2-x, src.get_height()))
		_chroma_key_magenta_and_despill(cell)
		_despill_soft_pink_rim(cell, false)
		var bounds := cell.get_used_rect()
		if bounds.size.x < 100 or bounds.size.y < 100 or bounds.position.x < 2 or bounds.end.x >= cell.get_width()-1:
			push_error("Unsafe city crop: " + sp["id"] + " " + str(bounds))
			quit(2)
			return
		# Use the alpha bounds and explicit padding so the gate can be mapped exactly.
		var box := bounds.grow(6).intersection(Rect2i(Vector2i.ZERO, cell.get_size()))
		var cropped := cell.get_region(box)
		var scale_factor := minf(1.0, float(sp["max_dim"]) / maxf(cropped.get_width(), cropped.get_height()))
		var gate: Vector2 = (Vector2(sp["gate"]) - Vector2(x,0) - Vector2(box.position)) * scale_factor
		cropped.resize(roundi(cropped.get_width()*scale_factor),roundi(cropped.get_height()*scale_factor),Image.INTERPOLATE_LANCZOS)
		var id: String = sp["id"]
		var path := OUT_DIR + "/exteriors/" + id + ".webp"
		var meta := {"asset_tier":"real_han25d","path":path,"width":cropped.get_width(),"height":cropped.get_height(),"anchor_x":roundi(gate.x),"anchor_y":roundi(gate.y),"gate_x":roundi(gate.x),"gate_y":roundi(gate.y),"align_to_gate":true}
		pending.append({"id":id,"img":cropped,"meta":meta})
		audit.append({"img":cropped,"fx":roundi(gate.x),"fy":roundi(gate.y),"label":id})
	for p in pending:
		var img: Image = p["img"]
		if img.save_webp(p["meta"]["path"], false, 0.94) != OK:
			quit(3)
			return
		manifest["exteriors"][p["id"]] = p["meta"]
		print("EXTERIOR_IMPORT ", p["id"], " ", img.get_size(), " gate=", p["meta"]["gate_x"], ",", p["meta"]["gate_y"])
	var integer_re := RegEx.new()
	integer_re.compile("(?m)(:\\s*-?\\d+)\\.0(?=,?$)")
	var f := FileAccess.open(manifest_path, FileAccess.WRITE)
	f.store_string(integer_re.sub(JSON.stringify(manifest, "\t", true), "$1", true) + "\n")
	f.close()
	src.save_webp(REF_DIR + "/three_city_exteriors_sheet.webp", false, 0.96)
	_save_audit_sheet(audit, "res://docs/screenshots/art_three_city_exteriors_audit.webp", 3)
	quit(0)

