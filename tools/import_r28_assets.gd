extends "res://tools/process_han25d_art.gd"

# R28 Regional Scene Grounds & Magenta-Keyed Prop/Building Importer
# Processes the 4 reviewed Gemini candidates in art_reference/r28_*_candidate.webp:
#   1. r28_cloud_valley_ground_candidate.webp  -> scenes/cloud_valley_ground.webp (1600x900, 16:9 uniform, lossy WebP 0.90)
#   2. r28_xuchang_granary_ground_candidate.webp -> scenes/xuchang_granary_battle_ground.webp (1280x720)
#                                                 + scenes/xuchang_granary_yard_ground.webp (1600x900)
#   3. r28_chaisang_grain_trade_candidate.webp -> props/{chaisang_rice_boat, chaisang_grain_shed, chaisang_trade_sign}.webp
#   4. r28_nanyang_post_candidate.webp         -> buildings/nanyang_west_post_station.webp
# Produces a dual-background visual audit sheet (dark + warm earth) to verify zero pink fringe & anchors.

func _deep_clean_magenta(img: Image) -> void:
	_chroma_key_magenta_and_despill(img)
	_despill_soft_pink_rim(img, false)
	# Pass 3: Clean any residual translucent pink anti-aliased fringe pixels along interior/exterior cutouts
	var w := img.get_width()
	var h := img.get_height()
	for y in range(h):
		for x in range(w):
			var c := img.get_pixel(x, y)
			if c.a <= 0.01:
				continue
			var min_rb := minf(c.r, c.b)
			var pink_ex := min_rb - c.g
			if c.a < 0.85 and pink_ex > 0.015:
				var nb := minf(c.b, c.g * 0.88)
				var nr := minf(c.r, c.g * 1.04 + 0.02)
				img.set_pixel(x, y, Color(nr, c.g, nb, c.a * 0.85))
			elif pink_ex > 0.015:
				var nb := minf(c.b, c.g * 0.92)
				var nr := minf(c.r, c.g * 1.06 + 0.02)
				img.set_pixel(x, y, Color(nr, c.g, nb, c.a))
	# Pass 4: Remove tiny stray isolated translucent dust (< 0.14 alpha with mostly transparent neighbors)
	var clean_mask := PackedByteArray()
	clean_mask.resize(w * h)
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
					clean_mask[y * w + x] = 1
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			if clean_mask[y * w + x] == 1:
				img.set_pixel(x, y, Color(0, 0, 0, 0))

func _count_pink_fringe(img: Image) -> int:
	var w := img.get_width()
	var h := img.get_height()
	var cnt := 0
	for y in range(h):
		for x in range(w):
			var c := img.get_pixel(x, y)
			if c.a > 0.10:
				var min_rb := minf(c.r, c.b)
				if min_rb - c.g > 0.07:
					cnt += 1
	return cnt

func _find_clean_col_splits(img: Image, cols: int) -> Array[int]:
	var boundaries: Array[int] = [0]
	var w := img.get_width()
	var h := img.get_height()
	for col in range(1, cols):
		var mid := int(round(float(w) * col / cols))
		var best := mid
		var lowest := 999999
		for offset in range(0, 260):
			for sign in [1, -1]:
				var x: int = clampi(mid + offset * sign, 4, w - 5)
				var count := 0
				for xx in range(x - 3, x + 4):
					for y in range(h):
						if img.get_pixel(xx, y).a > 0.04:
							count += 1
				if count < lowest:
					lowest = count
					best = x
			if lowest == 0:
				break
		boundaries.append(best)
	boundaries.append(w)
	return boundaries

func _save_dual_bg_audit(items: Array[Dictionary], out_path: String) -> void:
	var cell_w := 440
	var cell_h := 360
	var cols := items.size()
	var canvas := Image.create(cols * cell_w, cell_h * 2, false, Image.FORMAT_RGBA8)
	# Top row: dark charcoal-slate backdrop (reveals white/pink halos instantly!)
	# Bottom row: warm Han courtyard earth backdrop (reveals in-game blending!)
	for y in range(cell_h * 2):
		var bg := Color(0.11, 0.12, 0.14, 1.0) if y < cell_h else Color(0.56, 0.49, 0.37, 1.0)
		for x in range(cols * cell_w):
			canvas.set_pixel(x, y, bg)
	for i in range(cols):
		var it: Dictionary = items[i]
		var src: Image = it["img"]
		var fx: float = float(it["fx"])
		var fy: float = float(it["fy"])
		var sc := minf(float(cell_w - 36) / float(src.get_width()), float(cell_h - 44) / float(src.get_height()))
		sc = minf(sc, 1.0)
		var scaled: Image = src.duplicate()
		var nw := maxi(1, int(round(src.get_width() * sc)))
		var nh := maxi(1, int(round(src.get_height() * sc)))
		scaled.resize(nw, nh, Image.INTERPOLATE_LANCZOS)
		for row in range(2):
			var ox := i * cell_w + (cell_w - nw) / 2
			var oy := row * cell_h + (cell_h - nh) / 2
			canvas.blend_rect(scaled, Rect2i(0, 0, nw, nh), Vector2i(ox, oy))
			# Draw crisp anchor crosshair (gold)
			var ax := ox + int(round(fx * sc))
			var ay := oy + int(round(fy * sc))
			for d in range(-10, 11):
				if ax + d >= 0 and ax + d < canvas.get_width() and ay >= 0 and ay < canvas.get_height():
					canvas.set_pixel(ax + d, ay, Color(1.0, 0.88, 0.15, 1.0))
				if ax >= 0 and ax < canvas.get_width() and ay + d >= 0 and ay + d < canvas.get_height():
					canvas.set_pixel(ax, ay + d, Color(1.0, 0.88, 0.15, 1.0))
	canvas.save_webp(out_path, true, 0.90)

func _run() -> void:
	var manifest_path := OUT_DIR + "/manifest.json"
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))

	# 1. Cloud Valley Empty Stone Terrace (2720x1530 -> uniform 1600x900, NO stretch, lossy WebP 0.90)
	var cv_src := _load_webp(REF_DIR + "/r28_cloud_valley_ground_candidate.webp")
	if absf(float(cv_src.get_width()) / float(cv_src.get_height()) - 16.0 / 9.0) > 0.025:
		push_error("Cloud Valley candidate is not 16:9!")
		quit(2)
		return
	var cv_out: Image = cv_src.duplicate()
	cv_out.resize(1600, 900, Image.INTERPOLATE_LANCZOS)
	var cv_path := OUT_DIR + "/scenes/cloud_valley_ground.webp"
	cv_out.save_webp(cv_path, true, 0.90)
	print("[R28 GROUND] cloud_valley_ground.webp -> 1600x900 (uniform 16:9, lossy 0.90)")

	# 2. Xuchang West Granary Dusk Stone Courtyard (2720x1530 -> 1280x720 battle + 1600x900 yard, uniform 16:9)
	var xc_src := _load_webp(REF_DIR + "/r28_xuchang_granary_ground_candidate.webp")
	if absf(float(xc_src.get_width()) / float(xc_src.get_height()) - 16.0 / 9.0) > 0.025:
		push_error("Xuchang Granary candidate is not 16:9!")
		quit(2)
		return
	var xc_battle: Image = xc_src.duplicate()
	xc_battle.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
	xc_battle.save_webp(OUT_DIR + "/scenes/xuchang_granary_battle_ground.webp", true, 0.90)
	var xc_yard: Image = xc_src.duplicate()
	xc_yard.resize(1600, 900, Image.INTERPOLATE_LANCZOS)
	xc_yard.save_webp(OUT_DIR + "/scenes/xuchang_granary_yard_ground.webp", true, 0.90)
	print("[R28 GROUND] xuchang_granary_battle_ground.webp (1280x720) + xuchang_granary_yard_ground.webp (1600x900)")

	var audit_items: Array[Dictionary] = []

	# 3. Chaisang Grain Trade Sheet (3 modules on magenta: rice boat, grain shed, trade sign)
	var cs_src := _load_webp(REF_DIR + "/r28_chaisang_grain_trade_candidate.webp")
	_deep_clean_magenta(cs_src)
	var cs_splits := _find_clean_col_splits(cs_src, 3)
	print("[R28 CHAISANG SPLITS] ", cs_splits)
	var cs_specs := [
		{"id": "chaisang_rice_boat", "max_dim": 420, "anchor_x_ratio": 0.50, "anchor_y_pad": 12},
		{"id": "chaisang_grain_shed", "max_dim": 420, "anchor_x_ratio": 0.50, "anchor_y_pad": 10},
		{"id": "chaisang_trade_sign", "max_dim": 220, "anchor_x_ratio": 0.50, "anchor_y_pad": 8}
	]
	for i in range(3):
		var sp: Dictionary = cs_specs[i]
		var pid := String(sp["id"])
		var cell := cs_src.get_region(Rect2i(cs_splits[i], 0, cs_splits[i + 1] - cs_splits[i], cs_src.get_height()))
		var bounds := cell.get_used_rect()
		if bounds.size.x < 60 or bounds.size.y < 60:
			push_error("Invalid Chaisang prop bounds for " + pid + ": " + str(bounds))
			quit(2)
			return
		var res := _crop_and_measure(cell, false, 6)
		var out_img: Image = res["image"]
		var sc := float(sp["max_dim"]) / maxf(float(out_img.get_width()), float(out_img.get_height()))
		var nw := maxi(1, int(round(out_img.get_width() * sc)))
		var nh := maxi(1, int(round(out_img.get_height() * sc)))
		out_img.resize(nw, nh, Image.INTERPOLATE_LANCZOS)
		var ax := int(round(float(nw) * float(sp["anchor_x_ratio"])))
		var ay := clampi(int(round(float(res["foot_y"]) * sc)), 1, nh - 2)
		# Boat & shed: anchor centered on ground contact base for crisp Y-sort
		if pid == "chaisang_rice_boat":
			ax = int(round(float(nw) * 0.52))
			ay = int(round(float(nh) * 0.84))
		elif pid == "chaisang_grain_shed":
			ax = int(round(float(nw) * 0.50))
			ay = int(round(float(nh) * 0.92))
		elif pid == "chaisang_trade_sign":
			ax = int(round(float(nw) * 0.50))
			ay = int(round(float(nh) * 0.85))
		var pink_cnt := _count_pink_fringe(out_img)
		var rel := "props/%s.webp" % pid
		out_img.save_webp(OUT_DIR + "/" + rel, true, 0.92)
		manifest["props"][pid] = {
			"asset_tier": "real_han25d",
			"path": "res://assets/art_han25d/" + rel,
			"width": nw,
			"height": nh,
			"anchor_x": ax,
			"anchor_y": ay
		}
		audit_items.append({"img": out_img, "fx": ax, "fy": ay, "label": pid})
		print("[R28 PROP] %s -> %dx%d anchor=(%d,%d) pink_px=%d" % [pid, nw, nh, ax, ay, pink_cnt])

	# 4. Nanyang West Post Station (single wide building + attached left hitching shed on magenta)
	var ny_src := _load_webp(REF_DIR + "/r28_nanyang_post_candidate.webp")
	_deep_clean_magenta(ny_src)
	var ny_bounds := ny_src.get_used_rect()
	if ny_bounds.size.x < 200 or ny_bounds.size.y < 200:
		push_error("Invalid Nanyang post bounds: " + str(ny_bounds))
		quit(2)
		return
	var ny_res := _crop_and_measure(ny_src, false, 8)
	var ny_img: Image = ny_res["image"]
	var ny_sc := 700.0 / maxf(float(ny_img.get_width()), float(ny_img.get_height()))
	var ny_w := maxi(1, int(round(ny_img.get_width() * ny_sc)))
	var ny_h := maxi(1, int(round(ny_img.get_height() * ny_sc)))
	ny_img.resize(ny_w, ny_h, Image.INTERPOLATE_LANCZOS)
	# Ground contact baseline sits near the front stone steps / lower shed base (~0.88 height, ~0.52 width)
	var ny_ax := int(round(float(ny_w) * 0.52))
	var ny_ay := int(round(float(ny_h) * 0.89))
	var ny_pink := _count_pink_fringe(ny_img)
	var ny_rel := "buildings/nanyang_west_post_station.webp"
	ny_img.save_webp(OUT_DIR + "/" + ny_rel, true, 0.92)
	manifest["buildings"]["nanyang_west_post_station"] = {
		"path": "res://assets/art_han25d/" + ny_rel,
		"width": ny_w,
		"height": ny_h,
		"anchor_x": ny_ax,
		"anchor_y": ny_ay,
		"facing": "SE"
	}
	audit_items.append({"img": ny_img, "fx": ny_ax, "fy": ny_ay, "label": "nanyang_west_post_station"})
	print("[R28 BUILDING] nanyang_west_post_station -> %dx%d anchor=(%d,%d) pink_px=%d" % [ny_w, ny_h, ny_ax, ny_ay, ny_pink])

	# Save updated manifest cleanly (preserving integer formatting)
	var integer_re := RegEx.new()
	integer_re.compile("(?m)(:\\s*-?\\d+)\\.0(?=,?$)")
	var f := FileAccess.open(manifest_path, FileAccess.WRITE)
	f.store_string(integer_re.sub(JSON.stringify(manifest, "\t", true), "$1", true) + "\n")
	f.close()

	# Save dual-background audit contact sheet for all 4 keyed cutouts
	_save_dual_bg_audit(audit_items, "res://docs/screenshots/123_r28_cutout_audit.webp")
	print("[R28 AUDIT] Saved dual-background cutout audit: docs/screenshots/123_r28_cutout_audit.webp")
	quit(0)
