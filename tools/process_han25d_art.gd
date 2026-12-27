extends SceneTree

# Offline Godot 4.8 headless processor for @han_25d_town WebP sheets in art_reference/.
# Performs: grid slicing -> chroma green removal -> edge despill -> tight crop ->
# true boot-centroid foot anchor computation -> transparent WebP output + manifest.json
# + visual inspection contact sheet (docs/screenshots/00_art_keying_audit.webp).

const REF_DIR := "res://art_reference"
const OUT_DIR := "res://assets/art_han25d"
const AUDIT_PATH := "res://docs/screenshots/00_art_keying_audit.webp"
const EIGHT_DIR_AUDIT_PATH := "res://docs/screenshots/00_eight_dir_audit.webp"
const B1_AUDIT_PATH := "res://docs/screenshots/00_b1_cloud_valley_audit.webp"
const B2_AUDIT_PATH := "res://docs/screenshots/00_b2_npc_enemy_audit.webp"
const B3_AUDIT_PATH := "res://docs/screenshots/00_b3_exteriors_props_audit.webp"
const R8_AUDIT_PATH := "res://docs/screenshots/00_r8_assets_audit.webp"

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	for sub in [
		"", "buildings", "exteriors", "props", "opening", "portraits", "terrain", "scenes",
		"chars/lin_qingyun", "chars/xu_chu", "chars/nanhua", "chars/yuji", "chars/zuoci",
		"chars/elder_zhou", "chars/liu_erniang", "chars/merchant_chen", "chars/refugee_woman", "chars/courier_ashun",
		"chars/tiezhua_xiong", "chars/shield_bandit", "chars/blade_bandit", "chars/forest_archer"
	]:
		DirAccess.make_dir_recursive_absolute(OUT_DIR + ("/" + sub if sub != "" else ""))
	DirAccess.make_dir_recursive_absolute("res://docs/screenshots")

	var manifest := {
		"style": "@han_25d_town",
		"generated_at": Time.get_datetime_string_from_system(),
		"projection": "2:1 isometric oblique (SE/SW facing buildings, diagonal/8-dir characters)",
		"buildings": {},
		"exteriors": {},
		"props": {},
		"terrain": {},
		"opening": {},
		"characters": {
			"lin_qingyun": {
				"asset_tier": "real_han25d",
				"native_directions": ["S", "SW", "W", "NW", "N", "NE", "E", "SE"],
				"native_idle_directions": ["S", "SW", "W", "NW", "N", "NE", "E", "SE"],
				"missing_idle_directions": [],
				"native_walk_directions": ["S", "SW", "W", "NW", "N", "NE", "E", "SE"],
				"missing_walk_directions": [],
				"missing_directions": [],
				"missing_states": ["attack", "skill", "hit"],
				"known_art_notes": "8-dir idle + 4 diagonal walk + B4 cardinal walk (S/N native 4-frame; W/E curated stride interleaved with native idle passing frame due to similar side-view columns). Consistent left-waist sword; runtime strictly forbids flip_h.",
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

	var b1_audit_items: Array[Dictionary] = []

	# 5. Process B1 Cloud Valley Three Hermits (Left=nanhua, Center=yuji, Right=zuoci) on green screen
	# Use preserve_muted_greens=true so Yu Ji's sage-green sleeves remain 100% opaque!
	var elders_path := REF_DIR + "/cloud_valley_elders_sprite_sheet.webp"
	if FileAccess.file_exists(elders_path):
		var elders_img := _load_webp(elders_path)
		var ew := elders_img.get_width() / 3
		var eh := elders_img.get_height()
		var elder_specs := [
			{"id": "nanhua", "col": 0, "label": "南华", "bg": Color(0.76, 0.80, 0.84)},
			{"id": "yuji", "col": 1, "label": "于吉", "bg": Color(0.74, 0.82, 0.74)},
			{"id": "zuoci", "col": 2, "label": "左慈", "bg": Color(0.82, 0.76, 0.68)}
		]
		for es in elder_specs:
			var eid := String(es["id"])
			var cell := elders_img.get_region(Rect2i(int(es["col"]) * ew, 0, ew, eh))
			_chroma_key_and_despill(cell, true)
			var res := _crop_and_measure(cell, true, 4)
			var norm := _normalize_char_height(res, 232)
			var rel := "chars/%s/idle_SE.webp" % eid
			norm["image"].save_webp(OUT_DIR + "/" + rel, false, 0.92)
			_make_portrait_medallion(norm["image"], Color(es["bg"]), OUT_DIR + "/portraits/%s.webp" % eid)
			manifest["characters"][eid] = {
				"asset_tier": "real_han25d",
				"native_directions": ["SE"],
				"native_idle_directions": ["SE"],
				"missing_idle_directions": ["S", "SW", "W", "NW", "N", "NE", "E"],
				"native_walk_directions": [],
				"missing_walk_directions": ["S", "SW", "W", "NW", "N", "NE", "E", "SE"],
				"missing_directions": ["S", "SW", "W", "NW", "N", "NE", "E"],
				"missing_states": ["walk", "4dir_npc_variants"],
				"known_art_notes": "B1 real @han_25d_town Cloud Valley hermit sprite keyed with preserve_muted_greens=true (Yu Ji sage sleeves intact); no flip_h.",
				"idle": {
					"SE": {
						"path": "res://assets/art_han25d/" + rel,
						"width": norm["image"].get_width(),
						"height": norm["image"].get_height(),
						"foot_x": norm["foot_x"],
						"foot_y": norm["foot_y"]
					}
				},
				"walk": {}
			}
			b1_audit_items.append({"img": norm["image"], "fx": norm["foot_x"], "fy": norm["foot_y"], "label": String(es["label"])})
			print("[HERMIT] %s -> %dx%d foot=(%d,%d)" % [eid, norm["image"].get_width(), norm["image"].get_height(), norm["foot_x"], norm["foot_y"]])

	# 6. Process B1 Cloud Valley Modular Props Sheet (3x2 on MAGENTA background -> preserve bronze patina green!)
	var props_path := REF_DIR + "/cloud_valley_props_sheet.webp"
	if FileAccess.file_exists(props_path):
		var props_img := _load_webp(props_path)
		var pw := props_img.get_width() / 3
		var ph := props_img.get_height() / 2
		var prop_specs := [
			{"id": "armillary_sphere", "col": 0, "row": 0, "max_dim": 350, "label": "残浑仪"},
			{"id": "training_dummy", "col": 1, "row": 0, "max_dim": 240, "label": "演武木桩"},
			{"id": "scroll_table", "col": 2, "row": 0, "max_dim": 250, "label": "竹简石案"},
			{"id": "stone_lantern", "col": 0, "row": 1, "max_dim": 230, "label": "石灯笼"},
			{"id": "stone_stairs", "col": 1, "row": 1, "max_dim": 360, "label": "出谷石阶"},
			{"id": "stone_railing", "col": 2, "row": 1, "max_dim": 310, "label": "石栏杆"}
		]
		for ps in prop_specs:
			var pid := String(ps["id"])
			var cell := props_img.get_region(Rect2i(int(ps["col"]) * pw, int(ps["row"]) * ph, pw, ph))
			_chroma_key_magenta_and_despill(cell)
			var res := _crop_and_measure(cell, false, 6)
			var out_img: Image = res["image"]
			var max_d := float(ps["max_dim"])
			var sc := max_d / maxf(float(out_img.get_width()), float(out_img.get_height()))
			if sc < 1.0:
				var nw := maxi(1, int(round(out_img.get_width() * sc)))
				var nh := maxi(1, int(round(out_img.get_height() * sc)))
				out_img.resize(nw, nh, Image.INTERPOLATE_LANCZOS)
				res["foot_x"] = int(round(float(res["foot_x"]) * sc))
				res["foot_y"] = int(round(float(res["foot_y"]) * sc))
			var rel := "props/%s.webp" % pid
			out_img.save_webp(OUT_DIR + "/" + rel, false, 0.92)
			manifest["props"][pid] = {
				"asset_tier": "real_han25d",
				"path": "res://assets/art_han25d/" + rel,
				"width": out_img.get_width(),
				"height": out_img.get_height(),
				"anchor_x": res["foot_x"],
				"anchor_y": res["foot_y"]
			}
			b1_audit_items.append({"img": out_img, "fx": res["foot_x"], "fy": res["foot_y"], "label": String(ps["label"])})
			print("[PROP] %s -> %dx%d anchor=(%d,%d)" % [pid, out_img.get_width(), out_img.get_height(), res["foot_x"], res["foot_y"]])

	# 7. Process B1 Real Opening S01 Museum Still Frame (2688x1512 -> crisp 1600x900 WebP)
	var s01_path := REF_DIR + "/opening_s01_museum.webp"
	if FileAccess.file_exists(s01_path):
		var s01_img := _load_webp(s01_path)
		s01_img.resize(1600, 900, Image.INTERPOLATE_LANCZOS)
		s01_img.save_webp(OUT_DIR + "/opening/s01_museum_hall.webp", false, 0.92)
		manifest["opening"]["s01_museum_hall"] = {
			"asset_tier": "real_han25d",
			"path": "res://assets/art_han25d/opening/s01_museum_hall.webp",
			"source": "art_reference/opening_s01_museum.webp",
			"width": 1600,
			"height": 900
		}
		print("[OPENING] s01_museum_hall -> real B1 art resized to 1600x900")

	var b2_audit_items: Array[Dictionary] = []

	# 8. Process B2 Huaiyin Town NPC Sheet (5 cols x 2 rows, green screen)
	# Producer rule: courier_ashun (col 4) fixed to top row (SE) ONLY so basket stays consistent!
	var npc_path := REF_DIR + "/huaiyin_town_npc_sheet.webp"
	if FileAccess.file_exists(npc_path):
		var npc_img := _load_webp(npc_path)
		var nw_cell := npc_img.get_width() / 5
		var nh_cell := npc_img.get_height() / 2
		var npc_specs := [
			{"id": "elder_zhou", "col": 0, "rows": [{"row": 0, "dir": "SE"}, {"row": 1, "dir": "SW"}], "h": 222, "bg": Color(0.80, 0.77, 0.70), "note": "B2 2-dir front oblique (SE/SW); no flip_h."},
			{"id": "liu_erniang", "col": 1, "rows": [{"row": 0, "dir": "SE"}, {"row": 1, "dir": "SW"}], "h": 216, "bg": Color(0.86, 0.74, 0.66), "note": "B2 2-dir front oblique (SE/SW); no flip_h."},
			{"id": "merchant_chen", "col": 2, "rows": [{"row": 0, "dir": "SE"}, {"row": 1, "dir": "SW"}], "h": 218, "bg": Color(0.74, 0.80, 0.84), "note": "B2 2-dir front oblique (SE/SW); no flip_h."},
			{"id": "refugee_woman", "col": 3, "rows": [{"row": 0, "dir": "SE"}, {"row": 1, "dir": "SW"}], "h": 210, "bg": Color(0.76, 0.79, 0.80), "note": "B2 2-dir front oblique (SE/SW); no flip_h."},
			{"id": "courier_ashun", "col": 4, "rows": [{"row": 0, "dir": "SE"}], "h": 216, "bg": Color(0.82, 0.78, 0.68), "note": "B2 fixed to top row (SE) per producer rule to keep basket prop consistent; no flip_h."}
		]
		for sp in npc_specs:
			var cid := String(sp["id"])
			var idle_map := {}
			var native_dirs: Array = []
			for rinfo in sp["rows"]:
				var dstr := String(rinfo["dir"])
				var cell := npc_img.get_region(Rect2i(int(sp["col"]) * nw_cell, int(rinfo["row"]) * nh_cell, nw_cell, nh_cell))
				_chroma_key_and_despill(cell, true)
				var res := _crop_and_measure(cell, true, 4)
				var norm := _normalize_char_height(res, int(sp["h"]))
				var rel := "chars/%s/idle_%s.webp" % [cid, dstr]
				norm["image"].save_webp(OUT_DIR + "/" + rel, false, 0.92)
				idle_map[dstr] = {
					"path": "res://assets/art_han25d/" + rel,
					"width": norm["image"].get_width(),
					"height": norm["image"].get_height(),
					"foot_x": norm["foot_x"],
					"foot_y": norm["foot_y"]
				}
				native_dirs.append(dstr)
				b2_audit_items.append({"img": norm["image"], "fx": norm["foot_x"], "fy": norm["foot_y"], "label": "%s %s" % [cid, dstr]})
				if dstr == "SE":
					_make_portrait_medallion(norm["image"], Color(sp["bg"]), OUT_DIR + "/portraits/%s.webp" % cid)
			manifest["characters"][cid] = {
				"asset_tier": "real_han25d",
				"native_directions": native_dirs,
				"native_idle_directions": native_dirs,
				"missing_idle_directions": [],
				"native_walk_directions": [],
				"missing_walk_directions": ["all"],
				"missing_states": ["walk"],
				"known_art_notes": String(sp["note"]),
				"idle": idle_map,
				"walk": {}
			}
			print("[B2 NPC] %s -> dirs=%s" % [cid, str(native_dirs)])

	# 9. Process B2 Black Wind Enemy Sheet (4 cols x 2 rows: Row 0=SW front-oblique, Row 1=NE back-oblique)
	var enemy_path := REF_DIR + "/blackwind_enemy_idle_sheet.webp"
	if FileAccess.file_exists(enemy_path):
		var en_img := _load_webp(enemy_path)
		var ew_cell := en_img.get_width() / 4
		var eh_cell := en_img.get_height() / 2
		var enemy_specs := [
			{"id": "tiezhua_xiong", "col": 0, "h": 244, "bg": Color(0.84, 0.66, 0.56)},
			{"id": "shield_bandit", "col": 1, "h": 224, "bg": Color(0.80, 0.72, 0.62)},
			{"id": "blade_bandit", "col": 2, "h": 222, "bg": Color(0.78, 0.74, 0.66)},
			{"id": "forest_archer", "col": 3, "h": 220, "bg": Color(0.70, 0.78, 0.74)}
		]
		for es in enemy_specs:
			var eid := String(es["id"])
			var idle_map := {}
			for rinfo in [{"row": 0, "dir": "SW"}, {"row": 1, "dir": "NE"}]:
				var dstr := String(rinfo["dir"])
				var cell := en_img.get_region(Rect2i(int(es["col"]) * ew_cell, int(rinfo["row"]) * eh_cell, ew_cell, eh_cell))
				_chroma_key_and_despill(cell, true)
				var res := _crop_and_measure(cell, true, 4)
				var norm := _normalize_char_height(res, int(es["h"]))
				var rel := "chars/%s/idle_%s.webp" % [eid, dstr]
				norm["image"].save_webp(OUT_DIR + "/" + rel, false, 0.92)
				idle_map[dstr] = {
					"path": "res://assets/art_han25d/" + rel,
					"width": norm["image"].get_width(),
					"height": norm["image"].get_height(),
					"foot_x": norm["foot_x"],
					"foot_y": norm["foot_y"]
				}
				b2_audit_items.append({"img": norm["image"], "fx": norm["foot_x"], "fy": norm["foot_y"], "label": "%s %s" % [eid, dstr]})
				if dstr == "SW":
					_make_portrait_medallion(norm["image"], Color(es["bg"]), OUT_DIR + "/portraits/%s.webp" % eid)
			manifest["characters"][eid] = {
				"asset_tier": "real_han25d",
				"native_directions": ["SW", "NE"],
				"native_idle_directions": ["SW", "NE"],
				"missing_idle_directions": ["S", "W", "NW", "N", "E", "SE"],
				"native_walk_directions": [],
				"missing_walk_directions": ["all"],
				"missing_states": ["walk", "attack", "hit"],
				"known_art_notes": "B2 2-dir combat oblique (SW front + NE back); keyed with preserve_muted_greens=true (archer tunic intact); strictly no flip_h.",
				"idle": idle_map,
				"walk": {}
			}
			print("[B2 ENEMY] %s -> dirs=[SW, NE]" % eid)

	var b3_audit_items: Array[Dictionary] = []

	# 10. Process B3 World Location Exteriors Sheet (3 cols x 1 row, MAGENTA background)
	# Left=cloud_valley_exterior, Center=huaiyin_town_exterior, Right=gudu_ford_exterior
	var ext_path := REF_DIR + "/world_location_exteriors_sheet.webp"
	if FileAccess.file_exists(ext_path):
		var ext_img := _load_webp(ext_path)
		var ex_w := ext_img.get_width() / 3
		var ex_h := ext_img.get_height()
		var ext_specs := [
			{"id": "cloud_valley_exterior", "col": 0, "max_dim": 460, "label": "云谷外立面", "gate_rel": [0.30, 0.88]},
			{"id": "huaiyin_town_exterior", "col": 1, "max_dim": 480, "label": "槐荫镇外立面", "gate_rel": [0.38, 0.88]},
			{"id": "gudu_ford_exterior", "col": 2, "max_dim": 460, "label": "古渡枯林外立面", "gate_rel": [0.34, 0.86]}
		]
		for es in ext_specs:
			var eid := String(es["id"])
			var cell := ext_img.get_region(Rect2i(int(es["col"]) * ex_w, 0, ex_w, ex_h))
			_chroma_key_magenta_and_despill(cell)
			_despill_soft_pink_rim(cell, eid == "gudu_ford_exterior")
			var res := _crop_and_measure(cell, false, 6)
			var out_img: Image = res["image"]
			var sc := float(es["max_dim"]) / maxf(float(out_img.get_width()), float(out_img.get_height()))
			if sc < 1.0:
				var nw := maxi(1, int(round(out_img.get_width() * sc)))
				var nh := maxi(1, int(round(out_img.get_height() * sc)))
				out_img.resize(nw, nh, Image.INTERPOLATE_LANCZOS)
				res["foot_x"] = int(round(float(res["foot_x"]) * sc))
				res["foot_y"] = int(round(float(res["foot_y"]) * sc))
			var rel := "exteriors/%s.webp" % eid
			out_img.save_webp(OUT_DIR + "/" + rel, false, 0.92)
			var grel: Array = es["gate_rel"]
			manifest["exteriors"][eid] = {
				"asset_tier": "real_han25d",
				"path": "res://assets/art_han25d/" + rel,
				"width": out_img.get_width(),
				"height": out_img.get_height(),
				"anchor_x": res["foot_x"],
				"anchor_y": res["foot_y"],
				"gate_x": int(round(float(out_img.get_width()) * float(grel[0]))),
				"gate_y": int(round(float(out_img.get_height()) * float(grel[1])))
			}
			b3_audit_items.append({"img": out_img, "fx": res["foot_x"], "fy": res["foot_y"], "label": String(es["label"])})
			print("[B3 EXTERIOR] %s -> %dx%d anchor=(%d,%d)" % [eid, out_img.get_width(), out_img.get_height(), res["foot_x"], res["foot_y"]])

	# 11. Process B3 Huaiyin Town Props Sheet (3 cols x 2 rows, MAGENTA background)
	# Row 0: ancient_locust_tree / ancient_locust_canopy_ref / shrine_niche
	# Row 1: village_well / courier_signpost / grain_cart
	var hprops_path := REF_DIR + "/huaiyin_town_props_sheet.webp"
	if FileAccess.file_exists(hprops_path):
		var hp_img := _load_webp(hprops_path)
		var hpw := hp_img.get_width() / 3
		var hph := hp_img.get_height() / 2
		var hp_specs := [
			{"id": "ancient_locust_tree", "col": 0, "row": 0, "max_dim": 360, "label": "古槐树"},
			{"id": "ancient_locust_canopy_ref", "col": 1, "row": 0, "max_dim": 310, "label": "树冠参考"},
			{"id": "shrine_niche", "col": 2, "row": 0, "max_dim": 190, "label": "古槐石龛"},
			{"id": "village_well", "col": 0, "row": 1, "max_dim": 195, "label": "古井"},
			{"id": "courier_signpost", "col": 1, "row": 1, "max_dim": 185, "label": "官道木碑"},
			{"id": "grain_cart", "col": 2, "row": 1, "max_dim": 270, "label": "救荒粮车"}
		]
		for ps in hp_specs:
			var pid := String(ps["id"])
			var cell := hp_img.get_region(Rect2i(int(ps["col"]) * hpw, int(ps["row"]) * hph, hpw, hph))
			_chroma_key_magenta_and_despill(cell)
			var res := _crop_and_measure(cell, false, 6)
			var out_img: Image = res["image"]
			var sc := float(ps["max_dim"]) / maxf(float(out_img.get_width()), float(out_img.get_height()))
			if sc < 1.0:
				var nw := maxi(1, int(round(out_img.get_width() * sc)))
				var nh := maxi(1, int(round(out_img.get_height() * sc)))
				out_img.resize(nw, nh, Image.INTERPOLATE_LANCZOS)
				res["foot_x"] = int(round(float(res["foot_x"]) * sc))
				res["foot_y"] = int(round(float(res["foot_y"]) * sc))
			var rel := "props/%s.webp" % pid
			out_img.save_webp(OUT_DIR + "/" + rel, false, 0.92)
			manifest["props"][pid] = {
				"asset_tier": "real_han25d",
				"path": "res://assets/art_han25d/" + rel,
				"width": out_img.get_width(),
				"height": out_img.get_height(),
				"anchor_x": res["foot_x"],
				"anchor_y": res["foot_y"]
			}
			b3_audit_items.append({"img": out_img, "fx": res["foot_x"], "fy": res["foot_y"], "label": String(ps["label"])})
			print("[B3 PROP] %s -> %dx%d anchor=(%d,%d)" % [pid, out_img.get_width(), out_img.get_height(), res["foot_x"], res["foot_y"]])

			# Pixel-exact upper canopy split directly from ancient_locust_tree (zero overlay mismatch!)
			if pid == "ancient_locust_tree":
				var split_y := int(round(float(out_img.get_height()) * 0.57))
				var upper := Image.create(out_img.get_width(), out_img.get_height(), false, Image.FORMAT_RGBA8)
				upper.blit_rect(out_img, Rect2i(0, 0, out_img.get_width(), split_y), Vector2i(0, 0))
				var urel := "props/ancient_locust_tree_upper.webp"
				upper.save_webp(OUT_DIR + "/" + urel, false, 0.92)
				manifest["props"]["ancient_locust_tree_upper"] = {
					"asset_tier": "real_han25d",
					"path": "res://assets/art_han25d/" + urel,
					"width": upper.get_width(),
					"height": upper.get_height(),
					"anchor_x": res["foot_x"],
					"anchor_y": res["foot_y"]
				}
				print("[B3 PROP] ancient_locust_tree_upper -> pixel-exact split at y=%d" % split_y)

	var r8_audit_items: Array[Dictionary] = []

	# 12. Process B4 Lin Qingyun Cardinal Walk Candidate (4x4 green screen: Row0=S, Row1=W, Row2=N, Row3=E)
	# Audit findings: S & N have genuine 4-frame alternating gait; W & E columns are similar stride poses ->
	# interleave native idle_W/idle_E passing frame with curated stride cols [0, 2] for smooth natural gait without mirroring!
	var card_path := REF_DIR + "/lin_qingyun_walk_cardinal_retry.webp"
	if FileAccess.file_exists(card_path):
		var cimg := _load_webp(card_path)
		var cw4 := cimg.get_width() / 4
		var ch4 := cimg.get_height() / 4
		var card_plan := [
			{"dir": "S", "row": 0, "cols": [0, 1, 2, 3], "interleave_idle": false},
			{"dir": "W", "row": 1, "cols": [0, 2], "interleave_idle": true},
			{"dir": "N", "row": 2, "cols": [0, 1, 2, 3], "interleave_idle": false},
			{"dir": "E", "row": 3, "cols": [0, 2], "interleave_idle": true}
		]
		for cp in card_plan:
			var dstr := String(cp["dir"])
			var fmeta: Array = []
			var idx := 0
			var idle_entry: Dictionary = manifest["characters"]["lin_qingyun"]["idle"].get(dstr, {})
			for col in cp["cols"]:
				var cell := cimg.get_region(Rect2i(int(col) * cw4, int(cp["row"]) * ch4, cw4, ch4))
				_chroma_key_and_despill(cell, false)
				var res := _crop_and_measure(cell, true, 4)
				var norm := _normalize_char_height(res, 224)
				var rel := "chars/lin_qingyun/walk_%s_%d.webp" % [dstr, idx]
				norm["image"].save_webp(OUT_DIR + "/" + rel, false, 0.92)
				var stride_dict := {
					"path": "res://assets/art_han25d/" + rel,
					"source_cell": "cardinal_r%dc%d" % [int(cp["row"]) + 1, int(col) + 1],
					"width": norm["image"].get_width(),
					"height": norm["image"].get_height(),
					"foot_x": norm["foot_x"],
					"foot_y": norm["foot_y"]
				}
				if bool(cp["interleave_idle"]) and not idle_entry.is_empty():
					fmeta.append(idle_entry.duplicate())
				fmeta.append(stride_dict)
				if idx == 0 or idx == 1:
					r8_audit_items.append({"img": norm["image"], "fx": norm["foot_x"], "fy": norm["foot_y"], "label": "Lin %s#%d" % [dstr, idx]})
				idx += 1
			manifest["characters"]["lin_qingyun"]["walk"][dstr] = fmeta
			print("[B4 CARDINAL WALK] %s -> %d curated frames" % [dstr, fmeta.size()])

	# 13. Process HD World Terrain Tilesheet (3 cols x 2 rows -> 6 seamless 512x512 WebP terrain materials)
	var tiles_path := REF_DIR + "/world_terrain_tilesheet.webp"
	if FileAccess.file_exists(tiles_path):
		var timg := _load_webp(tiles_path)
		var tw3 := timg.get_width() / 3
		var th2 := timg.get_height() / 2
		var tile_specs := [
			{"id": "grass", "col": 0, "row": 0, "label": "草地"},
			{"id": "loess_dirt", "col": 1, "row": 0, "label": "黄土官道"},
			{"id": "grass_dirt", "col": 2, "row": 0, "label": "草土过渡"},
			{"id": "gravel", "col": 0, "row": 1, "label": "山麓碎石"},
			{"id": "woodland_litter", "col": 1, "row": 1, "label": "林地落叶"},
			{"id": "river_mud", "col": 2, "row": 1, "label": "河滩湿泥"}
		]
		for ts in tile_specs:
			var tid := String(ts["id"])
			# Inset 8px from tile border to exclude any grid seam artifact, then resize cleanly to 512x512
			var raw_cell := timg.get_region(Rect2i(int(ts["col"]) * tw3 + 8, int(ts["row"]) * th2 + 8, tw3 - 16, th2 - 16))
			raw_cell.resize(512, 512, Image.INTERPOLATE_LANCZOS)
			var seamless := _make_seamless_tile(raw_cell, 44)
			var rel := "terrain/%s.webp" % tid
			seamless.save_webp(OUT_DIR + "/" + rel, false, 0.90)
			manifest["terrain"][tid] = {
				"asset_tier": "real_han25d",
				"path": "res://assets/art_han25d/" + rel,
				"width": 512,
				"height": 512
			}
			r8_audit_items.append({"img": seamless, "fx": 256, "fy": 256, "label": String(ts["label"])})
			print("[TERRAIN TILE] %s -> 512x512 seamless WebP" % tid)

	# 14. Process Clean Gudu Battlefield Ground (art_reference/gudu_battlefield_clean.webp -> 1280x720)
	var gudu_path := REF_DIR + "/gudu_battlefield_clean.webp"
	if FileAccess.file_exists(gudu_path):
		var gimg := _load_webp(gudu_path)
		gimg.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
		gimg.save_webp(OUT_DIR + "/scenes/gudu_iso_battleground.webp", false, 0.92)
		print("[B3 BATTLEGROUND] gudu_iso_battleground.webp -> real 1280x720 Gudu clearing!")

	# 15. Process Huaiyin Interiors Diptych (Left=Zuiyue Tavern, Right=Apothecary/Shop; key outer white onto warm dark-timber framing)
	var int_path := REF_DIR + "/huaiyin_interiors_diptych.webp"
	if FileAccess.file_exists(int_path):
		var iimg := _load_webp(int_path)
		var half_w := iimg.get_width() / 2
		var ih := iimg.get_height()
		var left_raw := iimg.get_region(Rect2i(0, 0, half_w - 10, ih))
		var right_raw := iimg.get_region(Rect2i(half_w + 10, 0, half_w - 10, ih))
		_frame_cutaway_interior(left_raw, OUT_DIR + "/scenes/tavern_interior_han25d.webp")
		_frame_cutaway_interior(right_raw, OUT_DIR + "/scenes/shop_interior_han25d.webp")
		print("[B3 INTERIORS] Sliced & framed tavern_interior_han25d.webp & shop_interior_han25d.webp!")

	# Preserve independently imported heroes when regenerating the baseline art.
	if FileAccess.file_exists(OUT_DIR + "/manifest.json"):
		var prior = JSON.parse_string(FileAccess.get_file_as_string(OUT_DIR + "/manifest.json"))
		if prior is Dictionary:
			for id in prior.get("characters", {}):
				if not manifest["characters"].has(id):
					manifest["characters"][id] = prior["characters"][id]
			for id in prior.get("exteriors", {}):
				if not manifest["exteriors"].has(id):
					manifest["exteriors"][id] = prior["exteriors"][id]
			for id in prior.get("props", {}):
				if not manifest["props"].has(id):
					manifest["props"][id] = prior["props"][id]
			for id in prior.get("buildings", {}):
				if not manifest["buildings"].has(id):
					manifest["buildings"][id] = prior["buildings"][id]
			for id in prior.get("opening", {}):
				if not manifest["opening"].has(id):
					manifest["opening"][id] = prior["opening"][id]
	# Write manifest.json
	var mf := FileAccess.open(OUT_DIR + "/manifest.json", FileAccess.WRITE)
	mf.store_string(JSON.stringify(manifest, "\t"))
	mf.close()

	# Render visual audit contact sheets
	_save_audit_sheet(audit_items, AUDIT_PATH, 5)
	_save_audit_sheet(eight_dir_audit_items, EIGHT_DIR_AUDIT_PATH, 4)
	if not b1_audit_items.is_empty():
		_save_audit_sheet(b1_audit_items, B1_AUDIT_PATH, 3)
	if not b2_audit_items.is_empty():
		_save_audit_sheet(b2_audit_items, B2_AUDIT_PATH, 5)
	if not b3_audit_items.is_empty():
		_save_audit_sheet(b3_audit_items, B3_AUDIT_PATH, 3)
	if not r8_audit_items.is_empty():
		_save_audit_sheet(r8_audit_items, R8_AUDIT_PATH, 4)
	print("[DONE] Processed all @han_25d_town assets & saved R8 audit sheet: ", R8_AUDIT_PATH)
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

func _chroma_key_magenta_and_despill(img: Image) -> void:
	# Key vivid magenta (#FF00FF) while 100% preserving bronze patina greens, warm wood, and gray stone!
	var w := img.get_width()
	var h := img.get_height()
	var hi_thresh := 0.34
	var lo_thresh := 0.12

	for y in range(h):
		for x in range(w):
			var c := img.get_pixel(x, y)
			var min_rb := minf(c.r, c.b)
			var m_ex := min_rb - c.g
			if c.r > 0.38 and c.b > 0.38 and c.g < 0.56 and m_ex > lo_thresh:
				if m_ex >= hi_thresh:
					img.set_pixel(x, y, Color(0, 0, 0, 0))
				else:
					var a := clampf((hi_thresh - m_ex) / (hi_thresh - lo_thresh), 0.0, 1.0)
					# Despill magenta fringe directly toward warm dark ink/stone
					var neutral := clampf(c.g * 0.95 + 0.04, 0.0, 1.0)
					var nr := lerpf(0.20, minf(c.r, neutral + 0.08), a)
					var nb := lerpf(0.16, minf(c.b, neutral + 0.04), a)
					var ng := lerpf(0.18, c.g, a)
					img.set_pixel(x, y, Color(nr, ng, nb, a))

	# Pass 2: Edge despill for pixels adjacent to transparency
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
				var min_rb := minf(c.r, c.b)
				if min_rb > c.g + 0.04:
					var nr := minf(c.r, c.g + 0.06)
					var nb := minf(c.b, c.g + 0.03)
					img.set_pixel(x, y, Color(nr, c.g, nb, c.a))

func _despill_soft_pink_rim(img: Image, convert_water_tint: bool) -> void:
	# Clean soft feathered pinkish/lavender magenta bounce on dirt rims & dock water
	var w := img.get_width()
	var h := img.get_height()
	for y in range(h):
		for x in range(w):
			var c := img.get_pixel(x, y)
			if c.a < 0.03:
				continue
			var min_rb := minf(c.r, c.b)
			var pink_ex := min_rb - c.g
			if pink_ex > 0.03:
				if convert_water_tint and c.b > c.r * 0.92 and y > int(h * 0.52):
					# Turn magenta-bounced puddle water into calm river blue-slate
					var nr := clampf(c.g * 0.84, 0.0, 1.0)
					var ng := clampf(c.g * 0.98 + 0.04, 0.0, 1.0)
					var nb := clampf(c.g * 1.05 + 0.06, 0.0, 1.0)
					img.set_pixel(x, y, Color(nr, ng, nb, c.a))
				else:
					# Neutralize magenta bounce on feathered grass/dirt rims into warm earth
					var nb := minf(c.b, c.g * 0.90)
					var nr := minf(c.r, c.g * 1.08 + 0.03)
					img.set_pixel(x, y, Color(nr, c.g, nb, c.a))

func _make_seamless_tile(src: Image, band: int) -> Image:
	# Cross-fade opposite edges over a smooth band so tiling never exhibits visible seams!
	var w := src.get_width()
	var h := src.get_height()
	var pass1: Image = src.duplicate()
	# Horizontal seam blend
	for y in range(h):
		for i in range(band):
			var t := float(i) / float(band) # 0 at edge, 1 inward
			var w_blend := 0.5 * (1.0 - t)
			var c_l: Color = src.get_pixel(i, y)
			var c_r: Color = src.get_pixel(w - 1 - i, y)
			pass1.set_pixel(i, y, c_l.lerp(c_r, w_blend))
			pass1.set_pixel(w - 1 - i, y, c_r.lerp(c_l, w_blend))
	var out: Image = pass1.duplicate()
	# Vertical seam blend
	for x in range(w):
		for i in range(band):
			var t := float(i) / float(band)
			var w_blend := 0.5 * (1.0 - t)
			var c_t: Color = pass1.get_pixel(x, i)
			var c_b: Color = pass1.get_pixel(x, h - 1 - i)
			out.set_pixel(x, i, c_t.lerp(c_b, w_blend))
			out.set_pixel(x, h - 1 - i, c_b.lerp(c_t, w_blend))
	return out

func _frame_cutaway_interior(raw_img: Image, out_path: String) -> void:
	# Flood-fill outer pure-white cutaway backdrop from image borders -> transparent,
	# then center neatly on a rich dark-wood classical vignette 1280x720 canvas!
	var w := raw_img.get_width()
	var h := raw_img.get_height()
	var img: Image = raw_img.duplicate()
	var visited := PackedByteArray()
	visited.resize(w * h)
	var queue: Array[Vector2i] = []
	for x in range(w):
		queue.append(Vector2i(x, 0))
		queue.append(Vector2i(x, h - 1))
	for y in range(h):
		queue.append(Vector2i(0, y))
		queue.append(Vector2i(w - 1, y))
	var head := 0
	while head < queue.size():
		var p: Vector2i = queue[head]
		head += 1
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h:
			continue
		var idx := p.y * w + p.x
		if visited[idx] == 1:
			continue
		visited[idx] = 1
		var c := img.get_pixel(p.x, p.y)
		var min_c := minf(c.r, minf(c.g, c.b))
		var max_c := maxf(c.r, maxf(c.g, c.b))
		if min_c > 0.90 and (max_c - min_c) < 0.08:
			img.set_pixel(p.x, p.y, Color(0, 0, 0, 0))
			queue.append(Vector2i(p.x + 1, p.y))
			queue.append(Vector2i(p.x - 1, p.y))
			queue.append(Vector2i(p.x, p.y + 1))
			queue.append(Vector2i(p.x, p.y - 1))

	# Softly feather 1px border around transparent pixels
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var c := img.get_pixel(x, y)
			if c.a > 0.5 and (img.get_pixel(x - 1, y).a < 0.1 or img.get_pixel(x + 1, y).a < 0.1 or img.get_pixel(x, y - 1).a < 0.1 or img.get_pixel(x, y + 1).a < 0.1):
				var min_c := minf(c.r, minf(c.g, c.b))
				if min_c > 0.80:
					img.set_pixel(x, y, Color(c.r * 0.65, c.g * 0.62, c.b * 0.58, 0.55))

	# Tight crop non-transparent cutaway
	var min_x := w
	var min_y := h
	var max_x := 0
	var max_y := 0
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.25:
				if x < min_x: min_x = x
				if y < min_y: min_y = y
				if x > max_x: max_x = x
				if y > max_y: max_y = y
	var cropped := img.get_region(Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1))

	# Compose onto rich dark-timber vignette 1280x720 backdrop
	var canvas := Image.create(1280, 720, false, Image.FORMAT_RGBA8)
	for y in range(720):
		var dy := absf(float(y) - 360.0) / 360.0
		for x in range(1280):
			var dx := absf(float(x) - 640.0) / 640.0
			var vig := clampf(sqrt(dx * dx + dy * dy) * 0.72, 0.0, 1.0)
			var base := Color(0.19, 0.15, 0.11, 1.0).lerp(Color(0.08, 0.06, 0.04, 1.0), vig)
			canvas.set_pixel(x, y, base)

	var sc := minf(1140.0 / float(cropped.get_width()), 624.0 / float(cropped.get_height()))
	var nw := int(round(float(cropped.get_width()) * sc))
	var nh := int(round(float(cropped.get_height()) * sc))
	cropped.resize(nw, nh, Image.INTERPOLATE_LANCZOS)
	var ox := (1280 - nw) / 2
	var oy := (720 - nh) / 2 + 12
	canvas.blend_rect(cropped, Rect2i(0, 0, nw, nh), Vector2i(ox, oy))
	canvas.save_webp(out_path, false, 0.92)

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
