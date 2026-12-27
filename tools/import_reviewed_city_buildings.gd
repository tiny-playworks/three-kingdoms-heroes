extends "res://tools/process_han25d_art.gd"

# Independent, manually reviewed building sheets with original proportions.
# The approved Xuchang sheet has a separate notice board in the tea
# pavilion cell. The real interactive board already exists as a prop.
# Keep the connected pavilion and drop the disconnected duplicate.
func _keep_largest_silhouette(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var seen := PackedByteArray()
	seen.resize(w*h)
	var biggest := PackedInt32Array()
	for y in range(h):
		for x in range(w):
			var start := y*w+x
			if seen[start] or img.get_pixel(x,y).a <= 0.0: continue
			var q := PackedInt32Array([start])
			seen[start] = 1
			var head := 0
			while head < q.size():
				var cur := q[head]
				head += 1
				var cx := cur % w
				var cy := cur / w
				for dy in [-1,0,1]:
					for dx in [-1,0,1]:
						var nx: int = cx+dx
						var ny: int = cy+dy
						if nx < 0 or ny < 0 or nx >= w or ny >= h: continue
						var ni := ny*w+nx
						if seen[ni] or img.get_pixel(nx,ny).a <= 0.0: continue
						seen[ni] = 1
						q.append(ni)
			if q.size() > biggest.size(): biggest = q
	var keep := PackedByteArray()
	keep.resize(w*h)
	for p in biggest: keep[p] = 1
	for y in range(h):
		for x in range(w):
			if not keep[y*w+x]:
				img.set_pixel(x,y,Color(0,0,0,0))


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
	var boundaries: Array[int] = [0]
	for col in range(1,cols):
		var mid := int(round(float(src.get_width())*col/cols))
		var best := mid
		var lowest := 999999
		if rows == 1:
			for offset in range(0,100):
				for sign in [1,-1]:
					var x: int = mid + offset*sign
					var count := 0
					for xx in range(x-3,x+4):
						for y in range(src.get_height()):
							if src.get_pixel(xx,y).a > 0.0: count += 1
					if count < lowest:
						lowest = count
						best = x
				if lowest == 0: break
			if lowest > 0:
				push_error("No clear column boundary near "+str(mid))
				quit(2)
				return
		boundaries.append(best)
	boundaries.append(src.get_width())
	# Generated 2x2 cells can touch the nominal center seam; locate a real
	# transparent separating row for each column instead of slicing art.
	if rows == 2:
		for col in range(cols):
			var x1 := boundaries[col]
			var x2 := boundaries[col+1]
			var mid := src.get_height()/2
			var best := -1
			var lowest := 999999
			for y in range(mid-80,mid+81):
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
		var x1 := boundaries[col]
		var x2 := boundaries[col+1]
		var y1 := splits[col] if row == 1 else 0
		var y2 := splits[col] if rows == 2 and row == 0 else src.get_height()
		var cell := src.get_region(Rect2i(x1,y1,x2-x1,y2-y1))
		if city == "xuchang" and i == 2:
			_keep_largest_silhouette(cell)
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
	f.store_string(integer_re.sub(JSON.stringify(manifest,"	",true),"$1",true)+"
")
	f.close()
	original.save_webp(REF_DIR+"/"+city+"_building_sheet.webp",false,0.96)
	_save_audit_sheet(audit,"res://docs/screenshots/art_"+city+"_building_audit.webp",cols)
	quit(0)

