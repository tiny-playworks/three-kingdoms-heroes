extends "res://tools/import_r29_enemies.gd"

# R30: visually reviewed 3x2 combat sheets. Resource prep only.
# Top row = attack; bottom row = hit. NW Xu Chu hit was rejected;
# protagonist NW was rejected entirely. Do not invent missing directions.
const R30_SHEETS := [
	["lin_qingyun", "lin", "SW", 2],
	["lin_qingyun", "lin", "NE", 2],
	["lin_qingyun", "lin", "SE", 2],
	["xu_chu", "xuchu", "SW", 2],
	["xu_chu", "xuchu", "NE", 2],
	["xu_chu", "xuchu", "SE", 2],
	["xu_chu", "xuchu", "NW", 1],
]

# Find completely transparent gutters, separately per row: the swung
# sword or hammer must never be sliced at a nominal cell boundary.
func _gap(img: Image, horizontal: bool, nominal: int, radius: int) -> int:
	var lo := maxi(5, nominal - radius)
	var hi := mini((img.get_height() if horizontal else img.get_width()) - 6, nominal + radius)
	var counts := PackedInt32Array()
	counts.resize(hi - lo + 1)
	for p in range(lo, hi + 1):
		var count := 0
		for q in range(img.get_width() if horizontal else img.get_height()):
			var c := img.get_pixel(q, p) if horizontal else img.get_pixel(p, q)
			if c.a > 0.04:
				count += 1
		counts[p - lo] = count
	var best := -1
	var distance := 999999
	for p in range(lo + 3, hi - 2):
		var clear := true
		for k in range(p - 3, p + 4):
			if counts[k - lo] != 0:
				clear = false
				break
		if clear and absi(p - nominal) < distance:
			best = p
			distance = absi(p - nominal)
	return best

func _extract(src: Image, row_count: int) -> Array:
	var result: Array = []
	var row_split := _gap(src, true, src.get_height() / 2, 180)
	if row_split < 0:
		return []
	for row in range(row_count):
		var y0 := 0 if row == 0 else row_split
		var y1 := row_split if row == 0 else src.get_height()
		var strip := src.get_region(Rect2i(0, y0, src.get_width(), y1-y0))
		var splits := [0,
			_gap(strip, false, strip.get_width() / 3, 320),
			_gap(strip, false, strip.get_width() * 2 / 3, 320),
			strip.get_width()]
		if splits[1] < 0 or splits[2] <= splits[1]:
			return []
		for col in range(3):
			var cell := strip.get_region(Rect2i(splits[col], 0, splits[col+1]-splits[col], strip.get_height()))
			var used := cell.get_used_rect()
			if used.size.x < 70 or used.size.y < 90 or used.position.x < 2 or used.position.y < 2 or used.end.x >= cell.get_width()-1 or used.end.y >= cell.get_height()-1:
				print("Unsafe crop ", row, " ", col, " ", used, " cell ", cell.get_size())
				return []
			var cropped := _crop_and_measure(cell, true, 8)
			var raw: Image = cropped["image"]
			var fx: int = int(cropped["foot_x"])
			var fy: int = int(cropped["foot_y"])
			var body := _measure_body_span(raw, fx, fy)
			result.append({"image": raw, "foot_x": fx, "foot_y": fy, "body": body})
	return result

func _run() -> void:
	var manifest_path := OUT_DIR + "/manifest.json"
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	var total := 0
	var total_green := 0
	var preview := Image.create(7 * 420, 7 * 330, false, Image.FORMAT_RGBA8)
	preview.fill(Color("#303d43"))
	var line := 0
	for sheet in R30_SHEETS:
		var cid: String = sheet[0]
		var short_id: String = sheet[1]
		var d: String = sheet[2]
		var row_count: int = sheet[3]
		var source_name := "r30_%s_%s_combat_candidate.webp" % [short_id, d.to_lower()]
		var source := _load_webp(REF_DIR + "/" + source_name)
		_deep_clean_green(source)
		var raw_frames := _extract(source, row_count)
		if raw_frames.size() != row_count * 3:
			push_error("R30 unsafe split, inspect manually: " + source_name)
			quit(2)
			return
		var meta: Dictionary = manifest["characters"][cid]
		var idle: Dictionary = meta["idle"][d]
		var idle_img := _load_webp(String(idle["path"]))
		var idle_body := _measure_body_span(idle_img, int(idle["foot_x"]), int(idle["foot_y"]))
		# Same sheet scale for the entire sequence, rather than stretching each
		# pose independently. Ignore weapons above the crown for body matching.
		var reference: Dictionary = raw_frames[-1]
		var factor := float(idle_body["body_h"]) / float(reference["body"]["body_h"])
		print("[R30] ", source_name, " reference body=", reference["body"]["body_h"], " idle body=", idle_body["body_h"], " scale=", factor)
		if factor < 0.19 or factor > 0.65:
			push_error("Unreasonable scale: " + source_name)
			quit(3)
			return
		# 7 columns: old idle then the actual 3 attacks and 3 hits. Distinct
		# dark/warm background areas expose green fringe and size differences.
		preview.fill_rect(Rect2i(0, line*330, 420, 330), Color("#4a483f"))
		preview.blend_rect(idle_img, Rect2i(Vector2i.ZERO, idle_img.get_size()), Vector2i(210-int(idle["foot_x"]), line*330+300-int(idle["foot_y"])))
		for i in range(raw_frames.size()):
			var frame: Dictionary = raw_frames[i]
			var img: Image = frame["image"]
			var nw := maxi(1, int(round(img.get_width()*factor)))
			var nh := maxi(1, int(round(img.get_height()*factor)))
			img.resize(nw, nh, Image.INTERPOLATE_LANCZOS)
			var fx := clampi(int(round(float(frame["body"]["body_cx"])*factor)), 1, nw-2)
			var fy := clampi(int(round(float(frame["foot_y"])*factor)), 1, nh-2)
			var gcnt := _count_green_fringe(img)
			total_green += gcnt
			var action := "attack" if i < 3 else "hit"
			var index := i % 3
			var rel := "chars/%s/%s_%s_%d.webp" % [cid, action, d, index]
			if img.save_webp(OUT_DIR + "/" + rel, true, 0.94) != OK:
				push_error("Could not save " + rel)
				quit(4)
				return
			if not meta.has(action):
				meta[action] = {}
			if index == 0:
				meta[action][d] = []
			meta[action][d].append({
				"path": "res://assets/art_han25d/" + rel,
				"width": nw, "height": nh, "foot_x": fx, "foot_y": fy,
				"source_cell": source_name + ":r%d_c%d" % [i/3+1,index+1]
			})
			print("  ", rel, " ", nw, "x", nh, " foot=", Vector2i(fx,fy), " green=", gcnt)
			var cell_x := (i+1)*420
			var bg := Color("#303d43") if i < 3 else Color("#8b7860")
			preview.fill_rect(Rect2i(cell_x, line*330, 420, 330), bg)
			# Fit the audit cell without changing the generated resource.
			var show_scale := minf(1.0, minf(400.0/nw, 284.0/nh))
			var show: Image = img.duplicate()
			show.resize(maxi(1,int(round(nw*show_scale))),maxi(1,int(round(nh*show_scale))),Image.INTERPOLATE_LANCZOS)
			var ox := cell_x + 210 - int(round(fx*show_scale))
			var oy := line*330+300-int(round(fy*show_scale))
			preview.blend_rect(show,Rect2i(Vector2i.ZERO,show.get_size()),Vector2i(ox,oy))
			preview.fill_rect(Rect2i(cell_x+198,line*330+300,25,1),Color("#dfcb80"))
			total += 1
		var nw := " plus NW attack only" if cid == "xu_chu" else ""
		meta["combat_resource_status"] = "R30 exact attack and hit: SE, SW, NE%s. Other directions retain idle." % nw
		for state in ["attack", "hit"]:
			meta["missing_states"].erase(state)
		line += 1
	if total != 39 or total_green > 0:
		push_error("Resource batch incomplete or residual green: %d / %d" % [total,total_green])
		quit(5)
		return
	var integer_re := RegEx.new()
	integer_re.compile("(?m)(:\\s*-?\\d+)\\.0(?=,?$)")
	var f := FileAccess.open(manifest_path, FileAccess.WRITE)
	f.store_string(integer_re.sub(JSON.stringify(manifest, "\t", true), "$1", true) + "\n")
	f.close()
	preview.save_webp("res://docs/screenshots/135_r30_combat_cutout_audit.webp", true, 0.93)
	print("[R30 DONE] ", total, " transparent frames prepared; no battle logic touched.")
	quit(0)
