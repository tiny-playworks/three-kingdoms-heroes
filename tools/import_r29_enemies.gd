extends "res://tools/process_han25d_art.gd"

# R29 Independent Regional Enemy Importer (3 sheets x 3 cols x 2 rows = 9 enemies, 18 SW/NE poses)
# - Green-screen chroma-key + strict edge green-fringe removal (zero green halo!)
# - Body-height normalization (ignores tall polearm tips above head so halberdiers/spearmen keep true human scale!)
# - Foot-centered X anchor (boots centroid -> aligned dead-center on tactical tile & shadow)
# - Head-centered bust portrait medallions (never zoomed out by long polearms!)
# - Dual-background visual audit sheet (dark slate + warm earth) covering all 18 poses + 9 portraits.

func _deep_clean_green(img: Image) -> void:
	_chroma_key_and_despill(img, false)
	var w := img.get_width()
	var h := img.get_height()
	# Pass 3: Strip any residual green cast on semi-transparent anti-aliased fringe & outer edge
	for y in range(h):
		for x in range(w):
			var c := img.get_pixel(x, y)
			if c.a <= 0.01:
				continue
			var max_rb := maxf(c.r, c.b)
			var g_ex := c.g - max_rb
			if c.a < 0.88 and g_ex > 0.01:
				var ng := minf(c.g, max_rb * 0.90)
				img.set_pixel(x, y, Color(c.r, ng, c.b, c.a * 0.88))
			elif g_ex > 0.025:
				var ng := minf(c.g, max_rb + 0.01)
				img.set_pixel(x, y, Color(c.r, ng, c.b, c.a))
	# Pass 4: Remove tiny isolated dust (< 0.16 alpha with <= 1 opaque neighbor)
	var dust := PackedByteArray()
	dust.resize(w * h)
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var c := img.get_pixel(x, y)
			if c.a > 0.0 and c.a < 0.16:
				var solid_n := 0
				for dy in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						if dx == 0 and dy == 0:
							continue
						if img.get_pixel(x + dx, y + dy).a > 0.45:
							solid_n += 1
				if solid_n <= 1:
					dust[y * w + x] = 1
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			if dust[y * w + x] == 1:
				img.set_pixel(x, y, Color(0, 0, 0, 0))

func _count_green_fringe(img: Image) -> int:
	var w := img.get_width()
	var h := img.get_height()
	var cnt := 0
	for y in range(h):
		for x in range(w):
			var c := img.get_pixel(x, y)
			if c.a > 0.10:
				var max_rb := maxf(c.r, c.b)
				if c.g - max_rb > 0.07:
					cnt += 1
	return cnt

func _measure_body_span(cropped: Image, foot_x: int, foot_y: int) -> Dictionary:
	# Measure true head crown Y strictly inside a central vertical strip around foot_x
	# so tall halberds/spears held to the side never distort body height!
	var cw := cropped.get_width()
	var ch := cropped.get_height()
	var half_band := maxi(18, int(round(float(ch) * 0.11)))
	var x0 := clampi(foot_x - half_band, 0, cw - 1)
	var x1 := clampi(foot_x + half_band, 0, cw - 1)
	var head_y := 0
	for y in range(ch):
		var row_solid := 0
		for x in range(x0, x1 + 1):
			if cropped.get_pixel(x, y).a > 0.55:
				row_solid += 1
		if row_solid >= 10:
			head_y = y
			break
	# Recompute torso/boot centerline across lower 45% within central body strip (ignoring wide sabers/polearms)
	var torso_x_sum := 0.0
	var torso_cnt := 0.0
	var bx0 := clampi(foot_x - int(round(float(ch) * 0.24)), 0, cw - 1)
	var bx1 := clampi(foot_x + int(round(float(ch) * 0.24)), 0, cw - 1)
	var y_top := clampi(int(round(lerpf(float(head_y), float(foot_y), 0.18))), 0, ch - 1)
	var y_bot := clampi(int(round(lerpf(float(head_y), float(foot_y), 0.92))), 0, ch - 1)
	for y in range(y_top, y_bot + 1):
		for x in range(bx0, bx1 + 1):
			if cropped.get_pixel(x, y).a > 0.55:
				torso_x_sum += float(x)
				torso_cnt += 1.0
	var body_cx := foot_x
	if torso_cnt > 10.0:
		body_cx = int(round(torso_x_sum / torso_cnt))
	var body_h := maxi(40, foot_y - head_y)
	return {"head_y": head_y, "body_h": body_h, "body_cx": body_cx}

func _make_head_portrait(sw_img: Image, body_cx: int, head_y: int, body_h: int, bg_col: Color, out_path: String) -> void:
	var p := Image.create(200, 200, false, Image.FORMAT_RGBA8)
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
				var c := bg_col.lerp(Color(0.95, 0.90, 0.79), 0.50 - dy * 0.24)
				p.set_pixel(x, y, c)

	# Square bust crop centered on actual face/shoulders (height = 56% of body_h!)
	var crop_sz := int(round(float(body_h) * 0.58))
	var y0 := maxi(0, head_y - int(round(float(body_h) * 0.06)))
	var y1 := mini(sw_img.get_height(), y0 + crop_sz)
	var x0 := clampi(body_cx - crop_sz / 2, 0, maxi(0, sw_img.get_width() - 1))
	var x1 := mini(sw_img.get_width(), x0 + crop_sz)
	var bust := sw_img.get_region(Rect2i(x0, y0, maxi(1, x1 - x0), maxi(1, y1 - y0)))
	var sc := 178.0 / maxf(float(bust.get_width()), float(bust.get_height()))
	var bw := maxi(1, int(round(float(bust.get_width()) * sc)))
	var bh := maxi(1, int(round(float(bust.get_height()) * sc)))
	bust.resize(bw, bh, Image.INTERPOLATE_LANCZOS)
	var ox := (200 - bw) / 2
	var oy := 200 - bh - 9
	p.blend_rect(bust, Rect2i(0, 0, bw, bh), Vector2i(ox, oy))
	p.save_webp(out_path, true, 0.92)

func _save_r29_audit(rows_data: Array[Dictionary], out_path: String) -> void:
	# 9 columns (1 per enemy) x 3 rows:
	#   Row 0: SW on dark charcoal slate (exposes any green halo immediately)
	#   Row 1: NE on warm Han courtyard earth (verifies back pose & weapon-hand match)
	#   Row 2: Cropped 200x200 Portrait medallion
	var cw := 220
	var ch := 280
	var cols := rows_data.size()
	var canvas := Image.create(cols * cw, ch * 3, false, Image.FORMAT_RGBA8)
	for y in range(ch * 3):
		var bg := Color(0.11, 0.12, 0.14, 1.0)
		if y >= ch and y < ch * 2:
			bg = Color(0.56, 0.49, 0.37, 1.0)
		elif y >= ch * 2:
			bg = Color(0.17, 0.14, 0.11, 1.0)
		for x in range(cols * cw):
			canvas.set_pixel(x, y, bg)

	for i in range(cols):
		var d: Dictionary = rows_data[i]
		# Draw SW (row 0) & NE (row 1) aligned to shared baseline y = ch - 22
		for r in range(2):
			var img: Image = d["sw"] if r == 0 else d["ne"]
			var fx: int = int(d["sw_fx"]) if r == 0 else int(d["ne_fx"])
			var fy: int = int(d["sw_fy"]) if r == 0 else int(d["ne_fy"])
			var sc := minf(float(cw - 16) / float(img.get_width()), float(ch - 32) / float(img.get_height()))
			sc = minf(sc, 0.92)
			var scaled: Image = img.duplicate()
			var nw := maxi(1, int(round(float(img.get_width()) * sc)))
			var nh := maxi(1, int(round(float(img.get_height()) * sc)))
			scaled.resize(nw, nh, Image.INTERPOLATE_LANCZOS)
			var base_x := i * cw + cw / 2
			var base_y := r * ch + ch - 22
			var ox := base_x - int(round(float(fx) * sc))
			var oy := base_y - int(round(float(fy) * sc))
			canvas.blend_rect(scaled, Rect2i(0, 0, nw, nh), Vector2i(ox, oy))
			# Golden baseline & footpoint crosshair
			for k in range(-12, 13):
				if base_x + k >= 0 and base_x + k < canvas.get_width():
					canvas.set_pixel(base_x + k, base_y, Color(1.0, 0.88, 0.18, 1.0))
				if base_y + k >= 0 and base_y + k < canvas.get_height():
					canvas.set_pixel(base_x, base_y + k, Color(1.0, 0.88, 0.18, 1.0))
		# Draw Portrait (row 2)
		var port: Image = d["portrait"]
		var pox := i * cw + (cw - port.get_width()) / 2
		var poy := ch * 2 + (ch - port.get_height()) / 2
		canvas.blend_rect(port, Rect2i(0, 0, port.get_width(), port.get_height()), Vector2i(pox, poy))

	canvas.save_webp(out_path, true, 0.90)

func _run() -> void:
	var manifest_path := OUT_DIR + "/manifest.json"
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))

	var batches := [
		{
			"src": REF_DIR + "/r29_xuchang_masked_enemies_candidate.webp",
			"bg": Color(0.68, 0.63, 0.58),
			"units": [
				{"id": "granary_captain", "body_h": 236, "note": "R29 Xuchang masked granary captain (saber right hand, scabbard left, SW/NE, zero flip_h)."},
				{"id": "masked_halberdier", "body_h": 224, "note": "R29 Xuchang masked halberdier (halberd right hand, SW/NE, zero flip_h)."},
				{"id": "masked_crossbowman", "body_h": 216, "note": "R29 Xuchang masked repeating-crossbowman (crossbow right hand, SW/NE, zero flip_h)."}
			]
		},
		{
			"src": REF_DIR + "/r29_nanyang_constables_candidate.webp",
			"bg": Color(0.74, 0.67, 0.56),
			"units": [
				{"id": "hedong_pursuer_cap", "body_h": 236, "note": "R29 Nanyang Hedong pursuing captain (saber right hand, scabbard left, SW/NE, zero flip_h)."},
				{"id": "hedong_spearman", "body_h": 224, "note": "R29 Nanyang Hedong foot spearman (unmounted; display name aligned to 河东长矛步卒; spear right hand, SW/NE, zero flip_h)."},
				{"id": "hedong_scout", "body_h": 216, "note": "R29 Nanyang Hedong scout (dagger right hand, bamboo tube left, SW/NE, zero flip_h)."}
			]
		},
		{
			"src": REF_DIR + "/r29_chaisang_impostors_candidate.webp",
			"bg": Color(0.62, 0.70, 0.72),
			"units": [
				{"id": "smuggler_captain", "body_h": 236, "note": "R29 Chaisang disguised smuggler captain (saber right hand, scabbard left, SW/NE, zero flip_h)."},
				{"id": "hook_sailor", "body_h": 224, "note": "R29 Chaisang hook-sickle sailor (polearm right hand, SW/NE, zero flip_h)."},
				{"id": "oil_thrower", "body_h": 218, "note": "R29 Chaisang fire-oil thrower (ceramic oil jar right arm, SW/NE, zero flip_h)."}
			]
		}
	]

	var audit_rows: Array[Dictionary] = []
	var total_green := 0

	for b in batches:
		var src := _load_webp(String(b["src"]))
		_deep_clean_green(src)
		# Find exact transparent column & row splits so wide sabers/polearms never clip at nominal 1/3 edges!
		var col_splits: Array[int] = [0]
		for c_idx in [1, 2]:
			var mid := int(round(float(src.get_width()) * c_idx / 3.0))
			var best := mid
			var lowest := 999999
			for off in range(0, 220):
				for sgn in [1, -1]:
					var x := clampi(mid + off * sgn, 8, src.get_width() - 9)
					var cnt := 0
					for xx in range(x - 3, x + 4):
						for y in range(src.get_height()):
							if src.get_pixel(xx, y).a > 0.04:
								cnt += 1
					if cnt < lowest:
						lowest = cnt
						best = x
				if lowest == 0:
					break
			col_splits.append(best)
		col_splits.append(src.get_width())
		var row_mid := src.get_height() / 2
		var row_split := row_mid
		var row_low := 999999
		for off in range(0, 120):
			for sgn in [1, -1]:
				var y := clampi(row_mid + off * sgn, 8, src.get_height() - 9)
				var cnt := 0
				for yy in range(y - 2, y + 3):
					for x in range(src.get_width()):
						if src.get_pixel(x, yy).a > 0.04:
							cnt += 1
				if cnt < row_low:
					row_low = cnt
					row_split = y
			if row_low == 0:
				break
		print("[R29 SPLITS] ", String(b["src"]).get_file(), " cols=", col_splits, " row=", row_split)
		var units: Array = b["units"]
		for col in range(3):
			var u: Dictionary = units[col]
			var eid := String(u["id"])
			var target_body_h := int(u["body_h"])
			var idle_meta := {}
			var sw_img: Image = null
			var ne_img: Image = null
			var sw_fx := 0
			var sw_fy := 0
			var ne_fx := 0
			var ne_fy := 0
			var sw_body_cx := 0
			var sw_head_y := 0
			var sw_body_h := target_body_h

			DirAccess.make_dir_recursive_absolute(OUT_DIR + "/chars/" + eid)
			for row in [0, 1]:
				var d := "SW" if row == 0 else "NE"
				var x0 := col_splits[col]
				var cw_slice := col_splits[col + 1] - x0
				var y0 := 0 if row == 0 else row_split
				var ch_slice := row_split if row == 0 else (src.get_height() - row_split)
				var cell := src.get_region(Rect2i(x0, y0, cw_slice, ch_slice))
				var used := cell.get_used_rect()
				if used.size.x < 50 or used.size.y < 80 or used.position.x < 2 or used.end.x >= cw_slice - 1 or used.position.y < 2 or used.end.y >= ch_slice - 1:
					push_error("Unsafe R29 enemy crop: " + eid + " " + d + " " + str(used))
					quit(2)
					return
				var raw_res := _crop_and_measure(cell, true, 4)
				var raw_img: Image = raw_res["image"]
				var raw_fx: int = int(raw_res["foot_x"])
				var raw_fy: int = int(raw_res["foot_y"])
				var span := _measure_body_span(raw_img, raw_fx, raw_fy)
				var scale_f := float(target_body_h) / float(span["body_h"])
				var nw := maxi(1, int(round(float(raw_img.get_width()) * scale_f)))
				var nh := maxi(1, int(round(float(raw_img.get_height()) * scale_f)))
				raw_img.resize(nw, nh, Image.INTERPOLATE_LANCZOS)
				var fx := int(round(float(span["body_cx"]) * scale_f))
				var fy := clampi(int(round(float(raw_fy) * scale_f)), 1, nh - 2)
				var gcnt := _count_green_fringe(raw_img)
				total_green += gcnt

				var rel := "chars/%s/idle_%s.webp" % [eid, d]
				raw_img.save_webp(OUT_DIR + "/" + rel, true, 0.92)
				idle_meta[d] = {
					"path": "res://assets/art_han25d/" + rel,
					"width": nw,
					"height": nh,
					"foot_x": fx,
					"foot_y": fy
				}
				print("[R29 ENEMY] %-18s %s -> %dx%d body_h=%d foot=(%d,%d) green_px=%d" % [eid, d, nw, nh, target_body_h, fx, fy, gcnt])
				if row == 0:
					sw_img = raw_img
					sw_fx = fx
					sw_fy = fy
					sw_body_cx = fx
					sw_head_y = int(round(float(span["head_y"]) * scale_f))
					sw_body_h = target_body_h
				else:
					ne_img = raw_img
					ne_fx = fx
					ne_fy = fy

			var port_path := OUT_DIR + "/portraits/%s.webp" % eid
			_make_head_portrait(sw_img, sw_body_cx, sw_head_y, sw_body_h, Color(b["bg"]), port_path)
			var port_img := _load_webp(port_path)
			manifest["characters"][eid] = {
				"asset_tier": "real_han25d",
				"native_directions": ["SW", "NE"],
				"native_idle_directions": ["SW", "NE"],
				"missing_idle_directions": ["S", "W", "NW", "N", "E", "SE"],
				"native_walk_directions": [],
				"missing_walk_directions": ["all"],
				"missing_states": ["walk", "attack", "hit"],
				"known_art_notes": String(u["note"]),
				"idle": idle_meta,
				"walk": {}
			}
			audit_rows.append({
				"id": eid,
				"sw": sw_img, "sw_fx": sw_fx, "sw_fy": sw_fy,
				"ne": ne_img, "ne_fx": ne_fx, "ne_fy": ne_fy,
				"portrait": port_img
			})

	var integer_re := RegEx.new()
	integer_re.compile("(?m)(:\\s*-?\\d+)\\.0(?=,?$)")
	var f := FileAccess.open(manifest_path, FileAccess.WRITE)
	f.store_string(integer_re.sub(JSON.stringify(manifest, "\t", true), "$1", true) + "\n")
	f.close()

	_save_r29_audit(audit_rows, "res://docs/screenshots/131_r29_enemy_cutout_audit.webp")
	print("[R29 DONE] Imported 9 enemies (18 SW/NE poses + 9 portraits), total_green_fringe_px=", total_green)
	quit(0)
