extends "res://tools/process_han25d_art.gd"

# Independent, manually reviewed building sheets with original proportions.
func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] not in ["nanyang","chaisang","xuchang"]:
		quit(1)
		return
	var city := args[0]
	var source_ids := ["tea_tavern","residence","apothecary","weapon_shop"]
	var new_ids := [city+"_tea",city+"_residence",city+"_apothecary",city+"_weapons"]
	var cols := 2
	var rows := 2
	if city == "chaisang":
		cols = 3
		rows = 1
		source_ids.resize(3)
		new_ids.resize(3)
	elif city == "xuchang":
		source_ids = ["residence","apothecary","tea_tavern","weapon_shop"]
		new_ids = ["xuchang_yamen","xuchang_bookshop","xuchang_tea","xuchang_weapons"]
	var src := Image.new()
	if src.load(args[1]) != OK:
		quit(1)
		return
	src.convert(Image.FORMAT_RGBA8)
	var original: Image = src.duplicate()
	_chroma_key_magenta_and_despill(src)
	var manifest_path := OUT_DIR + "/manifest.json"
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	var splits: Array[int] = []
	# Generated 2x2 cells can touch the nominal center seam; locate a real
	# transparent separating row for each column instead of slicing art.
	if rows == 2:
		for col in range(cols):
			var x1 := int(floor(float(src.get_width())*col/cols))
			var x2 := int(floor(float(src.get_width())*(col+1)/cols))
			var mid := src.get_height()/2
			var best := -1
			var lowest := 999999
			for y in range(mid-24,mid+25):
				var count := 0
				for x in range(x1,x2):
					if src.get_pixel(x,y).a > 0.35: count += 1
				if count < lowest:
					lowest = count
					best = y
			if lowest > 0:
				push_error("No clean row boundary: col "+str(col)+" opaque "+str(lowest))
				quit(2)
				return
			splits.append(best)
	var pending: Array[Dictionary] = []
	var audit: Array[Dictionary] = []
	for i in range(new_ids.size()):
		var col := i % cols
		var row := i / cols
		var x1 := int(floor(float(src.get_width())*col/cols))
		var x2 := int(floor(float(src.get_width())*(col+1)/cols))
		var y1 := splits[col] if row == 1 else 0
		var y2 := splits[col] if rows == 2 and row == 0 else src.get_height()
		var cell := src.get_region(Rect2i(x1,y1,x2-x1,y2-y1))
		var bounds := cell.get_used_rect()
		if bounds.size.x < 70 or bounds.size.y < 70 or bounds.position.x < 2 or bounds.end.x >= cell.get_width()-1:
			push_error("Unsafe building crop "+String(new_ids[i])+" "+str(bounds))
			quit(2)
			return
		var res := _crop_and_measure(cell,false,8)
		var img: Image = res["image"]
		var old: Dictionary = manifest["buildings"][source_ids[i]]
		# Keep the original maximum width/height; no non-uniform stretch.
		var sc := minf(float(old["width"])/img.get_width(),float(old["height"])/img.get_height())
		img.resize(roundi(img.get_width()*sc),roundi(img.get_height()*sc),Image.INTERPOLATE_LANCZOS)
		var anchor := Vector2i(roundi(float(res["foot_x"])*sc),roundi(float(res["foot_y"])*sc))
		var id: String = new_ids[i]
		pending.append({"id":id,"img":img,"anchor":anchor,"facing":old.get("facing","SE")})
		audit.append({"img":img,"fx":anchor.x,"fy":anchor.y,"label":id})
	for p in pending:
		var id: String = p["id"]
		var img: Image = p["img"]
		var anchor: Vector2i = p["anchor"]
		var path := OUT_DIR+"/buildings/"+id+".webp"
		img.save_webp(path,false,0.95)
		manifest["buildings"][id] = {"path":path,"width":img.get_width(),"height":img.get_height(),"anchor_x":anchor.x,"anchor_y":anchor.y,"facing":p["facing"]}
		print("BUILDING_ART ",id," ",img.get_size()," anchor=",anchor)
	var integer_re := RegEx.new()
	integer_re.compile("(?m)(:\\s*-?\\d+)\\.0(?=,?$)")
	var f := FileAccess.open(manifest_path,FileAccess.WRITE)
	f.store_string(integer_re.sub(JSON.stringify(manifest,"\t",true),"$1",true)+"\n")
	f.close()
	original.save_webp(REF_DIR+"/"+city+"_building_sheet.webp",false,0.96)
	_save_audit_sheet(audit,"res://docs/screenshots/art_"+city+"_building_audit.webp",cols)
	quit(0)

