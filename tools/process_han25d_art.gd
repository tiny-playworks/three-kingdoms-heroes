extends SceneTree

# Offline Godot 4.8 headless processor for @han_25d_town WebP sheets in art_reference/.
# Performs: grid slicing -> chroma green removal -> edge despill -> tight crop ->
# true boot-centroid foot anchor computation -> transparent WebP output + manifest.json
# + visual inspection contact sheet (docs/screenshots/00_art_keying_audit.webp).

const REF_DIR := "res://art_reference"
const OUT_DIR := "res://assets/art_han25d"
const AUDIT_PATH := "res://docs/screenshots/00_art_keying_audit.webp"
const EIGHT_DIR_AUDIT_PATH := "res://docs/screenshots/00_eight_dir_audit.webp"

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	for sub in ["", "buildings", "chars/lin_qingyun", "chars/xu_chu", "portraits"]:
		DirAccess.make_dir_recursive_absolute(OUT_DIR + ("/" + sub if sub != "" else ""))
	DirAccess.make_dir_recursive_absolute("res://docs/screenshots")

	var manifest := {
		"style": "@han_25d_town",
		"generated_at": Time.get_datetime_string_from_system(),
		"projection": "2:1 isometric oblique (SE/SW facing buildings, diagonal/8-dir characters)",
		"buildings": {},
		"characters": {
			"lin_qingyun": {
				"asset_tier": "real_han25d",
				"native_directions": ["S", "SW", "W", "NW", "N", "NE", "E", "SE"],
				"native_idle_directions": ["S", "SW", "W", "NW", "N", "NE", "E", "SE"],
				"missing_idle_directions": [],
				"native_walk_directions": ["SW", "SE", "NW", "NE"],
				"missing_walk_directions": ["S", "N", "W", "E"],
				"missing_directions": [],
				"missing_states": ["walk_cardinals(S/N/W/E)", "attack", "skill", "hit"],
				"known_art_notes": "8-dir idle sheet verified consistent left-waist sword placement across all 8 directions; runtime strictly forbids flip_h mirroring.",
				"rejected_source_frames": [
					"lin_qingyun_walk_four_directions:r3c4 (wrong NE facing inside NW row)",
					"lin_qingyun_walk_four_directions:r4c1 (inconsistent back-sword cross & pose)",
					"lin_qingyun_walk_four_directions:r2c4 (near-duplicate passing pose of r2c2)"
				],
				"idle": {},
				"walk": {}
			},
			"xu_chu": {
				"asset_tier": "real_han25d",
				"native_directions": ["S", "SW", "W", "NW", "N", "NE", "E", "SE"],
				"native_idle_directions": ["S", "SW", "W", "NW", "N", "NE", "E", "SE"],
				"missing_idle_directions": [],
				"native_walk_directions": [],
				"missing_walk_directions": ["S", "SW", "W", "NW", "N", "NE", "E", "SE"],
				"missing_directions": [],
				"missing_states": ["walk(all_8_dirs)", "attack", "skill", "hit"],
				"known_art_notes": "8-dir idle candidate integrated per producer D4; source sheet switches hammer shoulder between S/SW/NE (left shoulder) and N/NW/SE (right shoulder). Runtime strictly forbids flip_h mirroring; pending unified single-shoulder walk/combat replacement.",
				"idle": {},
				"walk": {}
			}
		}
	}

	var audit_items: Array[Dictionary] = []

	# 1. Process Town Buildings Sheet (2x2)
	var b_img := _load_webp(REF_DIR + "/town_buildings_sheet.webp")
	var b_specs := [
		{"id": "tea_tavern", "col": 0, "row": 0, "facing": "SE", "label": "茶肆/醉月酒肆 (SE)"},
		{"id": "apothecary", "col": 1, "row": 0, "facing": "SE", "label": "药铺/陈货郎 (SE)"},
		{"id": "residence", "col": 0, "row": 1, "facing": "SE", "label": "民居/里正宅 (SE)"},
		{"id": "weapon_shop", "col": 1, "row": 1, "facing": "SW", "label": "兵器铺 (SW)"}
	]
	var bw := b_img.get_width() / 2
	var bh := b_img.get_height() / 2
	for sp in b_specs:
		var cell := b_img.get_region(Rect2i(sp["col"] * bw, sp["row"] * bh, bw, bh))
		_chroma_key_and_despill(cell, true)
		var res := _crop_and_measure(cell, false, 6)
		var out_img: Image = res["image"]
		# Scale buildings down cleanly to crisp runtime resolution (max dim ~560px)
		var scale_f := 560.0 / maxf(float(out_img.get_width()), float(out_img.get_height()))
		if scale_f < 1.0:
			var nw := int(round(out_img.get_width() * scale_f))
			var nh := int(round(out_img.get_height() * scale_f))
			out_img.resize(nw, nh, Image.INTERPOLATE_LANCZOS)
			res["foot_x"] = int(round(res["foot_x"] * scale_f))
			res["foot_y"] = int(round(res["foot_y"] * scale_f))
		var rel: String = "buildings/" + String(sp["id"]) + ".webp"
		out_img.save_webp(OUT_DIR + "/" + rel, false, 0.92)
		manifest["buildings"][sp["id"]] = {
			"path": "res://assets/art_han25d/" + rel,
			"facing": sp["facing"],
			"width": out_img.get_width(),
			"height": out_img.get_height(),
			"anchor_x": res["foot_x"],
			"anchor_y": res["foot_y"]
		}
		audit_items.append({"img": out_img, "fx": res["foot_x"], "fy": res["foot_y"], "label": sp["label"]})
		print("[BUILDING] %s -> %dx%d anchor=(%d,%d)" % [sp["id"], out_img.get_width(), out_img.get_height(), res["foot_x"], res["foot_y"]])

	var eight_dir_audit_items: Array[Dictionary] = []
	var dirs_2x4 := [
		{"dir": "S", "col": 0, "row": 0},
		{"dir": "SW", "col": 1, "row": 0},
		{"dir": "W", "col": 2, "row": 0},
		{"dir": "NW", "col": 3, "row": 0},
		{"dir": "N", "col": 0, "row": 1},
		{"dir": "NE", "col": 1, "row": 1},
		{"dir": "E", "col": 2, "row": 1},
		{"dir": "SE", "col": 3, "row": 1}
	]

	# 2. Process Lin Qingyun 8-Direction Idle (2x4) -> target normalized height 224px
	var lin_idle_img := _load_webp(REF_DIR + "/lin_qingyun_idle_eight_directions.webp")
	var cw := lin_idle_img.get_width() / 4
	var ch := lin_idle_img.get_height() / 2
	for d in dirs_2x4:
		var cell := lin_idle_img.get_region(Rect2i(d["col"] * cw, d["row"] * ch, cw, ch))
		_chroma_key_and_despill(cell, false)
		var res := _crop_and_measure(cell, true, 4)
		var norm := _normalize_char_height(res, 224)
		var rel: String = "chars/lin_qingyun/idle_%s.webp" % String(d["dir"])
		norm["image"].save_webp(OUT_DIR + "/" + rel, false, 0.92)
		manifest["characters"]["lin_qingyun"]["idle"][d["dir"]] = {
			"path": "res://assets/art_han25d/" + rel,
			"width": norm["image"].get_width(),
			"height": norm["image"].get_height(),
			"foot_x": norm["foot_x"],
			"foot_y": norm["foot_y"]
		}
		eight_dir_audit_items.append({"img": norm["image"], "fx": norm["foot_x"], "fy": norm["foot_y"], "label": "Lin " + String(d["dir"])})
		if String(d["dir"]) in ["SW", "SE", "NW", "NE"]:
			audit_items.append({"img": norm["image"], "fx": norm["foot_x"], "fy": norm["foot_y"], "label": "Lin idle " + String(d["dir"])})
		if String(d["dir"]) == "SE":
			_make_portrait_medallion(norm["image"], Color(0.76, 0.84, 0.78), OUT_DIR + "/portraits/lin_qingyun.webp")
	print("[LIN IDLE] Processed all 8 native directions (S/SW/W/NW/N/NE/E/SE)")

	# 3. Process Lin Qingyun Walk (4x4) with strict frame audit!
	var lin_walk_img := _load_webp(REF_DIR + "/lin_qingyun_walk_four_directions.webp")
	var ww := lin_walk_img.get_width() / 4
	var wh := lin_walk_img.get_height() / 4
	# Explicitly curated valid frame indices per row:
	# Row 0 (SW): [0, 1, 2, 3]
	# Row 1 (SE): [0, 1, 2] (col 3 is near-duplicate of col 1 -> use [0,1,2,1] in playback)
	# Row 2 (NW): [0, 1, 2] (col 3 = R3C4 REJECTED: wrong NE facing!)
	# Row 3 (NE): [1, 2, 3] (col 0 = R4C1 REJECTED: inconsistent pose/sword!)
	var walk_plan := [
		{"dir": "SW", "row": 0, "cols": [0, 1, 2, 3]},
		{"dir": "SE", "row": 1, "cols": [0, 1, 2]},
		{"dir": "NW", "row": 2, "cols": [0, 1, 2]},
		{"dir": "NE", "row": 3, "cols": [1, 2, 3]}
	]
	for wp in walk_plan:
		var dir_str := String(wp["dir"])
		var frames_meta: Array = []
		var idx := 0
		for col in wp["cols"]:
			var cell := lin_walk_img.get_region(Rect2i(col * ww, wp["row"] * wh, ww, wh))
			_chroma_key_and_despill(cell, false)
			var res := _crop_and_measure(cell, true, 4)
			var norm := _normalize_char_height(res, 224)
			var rel: String = "chars/lin_qingyun/walk_%s_%d.webp" % [dir_str, idx]
			norm["image"].save_webp(OUT_DIR + "/" + rel, false, 0.92)
			frames_meta.append({
				"path": "res://assets/art_han25d/" + rel,
				"source_cell": "r%dc%d" % [wp["row"] + 1, col + 1],
				"width": norm["image"].get_width(),
				"height": norm["image"].get_height(),
				"foot_x": norm["foot_x"],
				"foot_y": norm["foot_y"]
			})
			if idx == 0 or idx == 2:
				audit_items.append({"img": norm["image"], "fx": norm["foot_x"], "fy": norm["foot_y"], "label": "Lin walk %s#%d" % [dir_str, idx]})
			idx += 1
		manifest["characters"]["lin_qingyun"]["walk"][dir_str] = frames_meta
		print("[LIN WALK] %s -> %d clean frames" % [dir_str, frames_meta.size()])

	# 4. Process Xu Chu 8-Direction Idle Candidate (2x4) -> normalized height 248px
	var xu_img := _load_webp(REF_DIR + "/xu_chu_idle_eight_directions.webp")
	var xw := xu_img.get_width() / 4
	var xh := xu_img.get_height() / 2
	for d in dirs_2x4:
		var cell := xu_img.get_region(Rect2i(d["col"] * xw, d["row"] * xh, xw, xh))
		_chroma_key_and_despill(cell, false)
		var res := _crop_and_measure(cell, true, 4)
		var norm := _normalize_char_height(res, 248)
		var rel: String = "chars/xu_chu/idle_%s.webp" % String(d["dir"])
		norm["image"].save_webp(OUT_DIR + "/" + rel, false, 0.92)
		manifest["characters"]["xu_chu"]["idle"][d["dir"]] = {
			"path": "res://assets/art_han25d/" + rel,
			"width": norm["image"].get_width(),
			"height": norm["image"].get_height(),
			"foot_x": norm["foot_x"],
			"foot_y": norm["foot_y"]
		}
		eight_dir_audit_items.append({"img": norm["image"], "fx": norm["foot_x"], "fy": norm["foot_y"], "label": "XuChu " + String(d["dir"])})
		if String(d["dir"]) in ["SW", "SE", "NW", "NE"]:
			audit_items.append({"img": norm["image"], "fx": norm["foot_x"], "fy": norm["foot_y"], "label": "XuChu idle " + String(d["dir"])})
		if String(d["dir"]) == "SE":
			_make_portrait_medallion(norm["image"], Color(0.84, 0.72, 0.60), OUT_DIR + "/portraits/xu_chu.webp")
	print("[XUCHU IDLE] Processed all 8 native directions (S/SW/W/NW/N/NE/E/SE)")

	# Write manifest.json
	var mf := FileAccess.open(OUT_DIR + "/manifest.json", FileAccess.WRITE)
	mf.store_string(JSON.stringify(manifest, "\t"))
	mf.close()

	# Render visual audit contact sheets
	_save_audit_sheet(audit_items, AUDIT_PATH, 5)
	_save_audit_sheet(eight_dir_audit_items, EIGHT_DIR_AUDIT_PATH, 4)
	print("[DONE] Processed all @han_25d_town assets & saved 8-dir audit sheet: ", EIGHT_DIR_AUDIT_PATH)
	quit(0)

func _load_webp(abs_path: String) -> Image:
	var img := Image.new()
	var err := img.load(abs_path)
	if err != OK:
		push_error("Failed to load image: " + abs_path)
	img.convert(Image.FORMAT_RGBA8)
	return img

func _chroma_key_and_despill(img: Image, preserve_muted_greens: bool) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var hi_thresh := 0.34 if preserve_muted_greens else 0.30
	var lo_thresh := 0.14 if preserve_muted_greens else 0.10

	# Pass 1: Key vivid chroma green (smooth alpha edge)
	for y in range(h):
		for x in range(w):
			var c := img.get_pixel(x, y)
			var max_rb := maxf(c.r, c.b)
			var g_ex := c.g - max_rb
			if c.g > 0.32 and max_rb < 0.58 and g_ex > lo_thresh:
				if g_ex >= hi_thresh:
					img.set_pixel(x, y, Color(0, 0, 0, 0))
				else:
					var a := clampf((hi_thresh - g_ex) / (hi_thresh - lo_thresh), 0.0, 1.0)
					# Despill semi-transparent fringe directly toward warm dark ink
					var ng := minf(c.g, max_rb * 0.90)
					var nr := lerpf(0.18, c.r, a)
					var nb := lerpf(0.13, c.b, a)
					ng = lerpf(0.15, ng, a)
					img.set_pixel(x, y, Color(nr, ng, nb, a))

	# Pass 2: Edge despill for pixels immediately adjacent to transparency
	var border_mask := PackedByteArray()
	border_mask.resize(w * h)
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			if img.get_pixel(x, y).a > 0.05:
				if img.get_pixel(x - 1, y).a < 0.25 or img.get_pixel(x + 1, y).a < 0.25 or img.get_pixel(x, y - 1).a < 0.25 or img.get_pixel(x, y + 1).a < 0.25:
					border_mask[y * w + x] = 1
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			if border_mask[y * w + x] == 1:
				var c := img.get_pixel(x, y)
				var max_rb := maxf(c.r, c.b)
				if c.g > max_rb + 0.02:
					var ng := max_rb * 0.94
					img.set_pixel(x, y, Color(c.r, ng, c.b, c.a))

func _crop_and_measure(img: Image, is_char: bool, pad: int) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	var min_x := w
	var min_y := h
	var max_x := 0
	var max_y := 0
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.35:
				if x < min_x: min_x = x
				if y < min_y: min_y = y
				if x > max_x: max_x = x
				if y > max_y: max_y = y

	min_x = maxi(0, min_x - pad)
	min_y = maxi(0, min_y - pad)
	max_x = mini(w - 1, max_x + pad)
	max_y = mini(h - 1, max_y + pad)

	var cropped := img.get_region(Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1))
	var cw := cropped.get_width()
	var ch := cropped.get_height()

	# True foot anchor calculation:
	# For characters, measure X centroid strictly on the bottom 14% (boots!), so swords/hammers never shift center!
	var foot_x := cw / 2
	var foot_y := ch - pad - 4
	if is_char:
		var band_top := maxi(0, int(ch * 0.84))
		var sum_x := 0.0
		var cnt := 0.0
		var lowest_y := 0
		for y in range(band_top, ch):
			for x in range(cw):
				if cropped.get_pixel(x, y).a > 0.5:
					sum_x += float(x)
					cnt += 1.0
					if y > lowest_y:
						lowest_y = y
		if cnt > 0.0:
			foot_x = int(round(sum_x / cnt))
			foot_y = maxi(0, lowest_y - 4)
	else:
		# For isometric buildings, find bottom-most foundation vertex!
		var sum_x := 0.0
		var cnt := 0.0
		var lowest_y := 0
		for y in range(maxi(0, ch - 36), ch):
			for x in range(cw):
				if cropped.get_pixel(x, y).a > 0.5:
					if y > lowest_y:
						lowest_y = y
		for y in range(maxi(0, lowest_y - 14), lowest_y + 1):
			for x in range(cw):
				if cropped.get_pixel(x, y).a > 0.5:
					sum_x += float(x)
					cnt += 1.0
		if cnt > 0.0:
			foot_x = int(round(sum_x / cnt))
			foot_y = lowest_y - 6

	return {"image": cropped, "foot_x": foot_x, "foot_y": foot_y}

func _normalize_char_height(res: Dictionary, target_h: int) -> Dictionary:
	var img: Image = res["image"]
	var scale_f := float(target_h) / maxf(1.0, float(img.get_height()))
	var nw := maxi(1, int(round(img.get_width() * scale_f)))
	var nh := target_h
	img.resize(nw, nh, Image.INTERPOLATE_LANCZOS)
	return {
		"image": img,
		"foot_x": int(round(float(res["foot_x"]) * scale_f)),
		"foot_y": int(round(float(res["foot_y"]) * scale_f))
	}

func _make_portrait_medallion(char_img: Image, bg_col: Color, out_path: String) -> void:
	var p := Image.create(200, 200, false, Image.FORMAT_RGBA8)
	# Warm tinted parchment background with wooden border
	for y in range(200):
		for x in range(200):
			var border := x < 6 or y < 6 or x >= 194 or y >= 194
			var inner_gold := (not border) and (x < 9 or y < 9 or x >= 191 or y >= 191)
			if border:
				p.set_pixel(x, y, Color(0.36, 0.24, 0.14, 1.0))
			elif inner_gold:
				p.set_pixel(x, y, Color(0.84, 0.69, 0.38, 1.0))
			else:
				var dy := float(y) / 200.0
				var c := bg_col.lerp(Color(0.95, 0.90, 0.79), 0.55 - dy * 0.25)
				p.set_pixel(x, y, c)
	# Crop upper 62% bust of character and blend cleanly
	var bust_h := int(char_img.get_height() * 0.62)
	var bust := char_img.get_region(Rect2i(0, 0, char_img.get_width(), bust_h))
	var sc := 180.0 / maxf(float(bust.get_width()), float(bust.get_height()))
	var bw := int(round(bust.get_width() * sc))
	var bh := int(round(bust.get_height() * sc))
	bust.resize(bw, bh, Image.INTERPOLATE_LANCZOS)
	var ox := (200 - bw) / 2
	var oy := 200 - bh - 9
	p.blend_rect(bust, Rect2i(0, 0, bw, bh), Vector2i(ox, oy))
	p.save_webp(out_path, false, 0.92)

func _save_audit_sheet(items: Array[Dictionary], out_path: String, cols: int = 5) -> void:
	var cell_w := 260
	var cell_h := 260
	var rows := int(ceil(float(items.size()) / float(cols)))
	var sheet := Image.create(cols * cell_w, rows * cell_h, false, Image.FORMAT_RGBA8)
	# Subtle warm checkerboard so any green spill or broken alpha pops out immediately!
	for y in range(sheet.get_height()):
		for x in range(sheet.get_width()):
			var chk := ((x / 16) + (y / 16)) % 2 == 0
			sheet.set_pixel(x, y, Color(0.88, 0.83, 0.74, 1.0) if chk else Color(0.80, 0.75, 0.66, 1.0))

	for i in range(items.size()):
		var it := items[i]
		var src: Image = it["img"].duplicate()
		var fx: int = it["fx"]
		var fy: int = it["fy"]
		var sc := minf(220.0 / float(src.get_width()), 220.0 / float(src.get_height()))
		if sc < 1.0:
			src.resize(int(src.get_width() * sc), int(src.get_height() * sc), Image.INTERPOLATE_LANCZOS)
			fx = int(round(fx * sc))
			fy = int(round(fy * sc))
		var gx := (i % cols) * cell_w + (cell_w - src.get_width()) / 2
		var gy := (i / cols) * cell_h + (cell_h - src.get_height()) / 2
		sheet.blend_rect(src, Rect2i(0, 0, src.get_width(), src.get_height()), Vector2i(gx, gy))
		# Draw crimson foot-anchor crosshair
		var ax := gx + fx
		var ay := gy + fy
		for d in range(-10, 11):
			if ax + d >= 0 and ax + d < sheet.get_width() and ay >= 0 and ay < sheet.get_height():
				sheet.set_pixel(ax + d, ay, Color(0.95, 0.15, 0.10, 1.0))
			if ay + d >= 0 and ay + d < sheet.get_height() and ax >= 0 and ax < sheet.get_width():
				sheet.set_pixel(ax, ay + d, Color(0.95, 0.15, 0.10, 1.0))
	sheet.save_webp(out_path, false, 0.90)
