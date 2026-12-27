extends "res://tools/process_han25d_art.gd"

# Incrementally import the approved three-piece prop sheet.
func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(1)
		return
	var src := Image.new()
	if src.load(args[0]) != OK:
		quit(1)
		return
	src.convert(Image.FORMAT_RGBA8)
	var ids := ["oil_barrel", "grain_sacks", "dock_cargo"]
	var sizes := [150, 245, 230]
	var manifest_path := OUT_DIR + "/manifest.json"
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	var pending: Array[Dictionary] = []
	var audit: Array[Dictionary] = []
	for i in range(3):
		var x := int(floor(float(src.get_width()) * i / 3))
		var x2 := int(floor(float(src.get_width()) * (i+1) / 3))
		var cell := src.get_region(Rect2i(x,0,x2-x,src.get_height()))
		_chroma_key_magenta_and_despill(cell)
		var bounds := cell.get_used_rect()
		if bounds.size.x < 50 or bounds.size.y < 50 or bounds.position.x < 2 or bounds.end.x >= cell.get_width()-1:
			push_error("Unsafe prop crop " + ids[i] + " " + str(bounds))
			quit(2)
			return
		var res := _crop_and_measure(cell,false,6)
		var img: Image = res["image"]
		var scale_f := float(sizes[i]) / maxf(img.get_width(),img.get_height())
		img.resize(roundi(img.get_width()*scale_f),roundi(img.get_height()*scale_f),Image.INTERPOLATE_LANCZOS)
		var anchor := Vector2i(roundi(float(res["foot_x"])*scale_f),roundi(float(res["foot_y"])*scale_f))
		# Cargo has a separate rope mass to the right; use the full grounded stack center.
		if i == 2: anchor.x = img.get_width()/2
		var id: String = ids[i]
		pending.append({"id":id,"img":img,"anchor":anchor})
		audit.append({"img":img,"fx":anchor.x,"fy":anchor.y,"label":id})
	for p in pending:
		var id: String = p["id"]
		var img: Image = p["img"]
		var anchor: Vector2i = p["anchor"]
		var path := OUT_DIR + "/props/" + id + ".webp"
		img.save_webp(path,false,0.95)
		manifest["props"][id] = {"asset_tier":"real_han25d","path":path,"width":img.get_width(),"height":img.get_height(),"anchor_x":anchor.x,"anchor_y":anchor.y}
		print("PROP_ART ",id," ",img.get_size()," anchor=",anchor)
	var integer_re := RegEx.new()
	integer_re.compile("(?m)(:\\s*-?\\d+)\\.0(?=,?$)")
	var f := FileAccess.open(manifest_path,FileAccess.WRITE)
	f.store_string(integer_re.sub(JSON.stringify(manifest,"\t",true),"$1",true)+"\n")
	f.close()
	src.save_webp(REF_DIR+"/regional_props_sheet.webp",false,0.96)
	_save_audit_sheet(audit,"res://docs/screenshots/art_regional_props_audit.webp",3)
	quit(0)

