extends SceneTree

# Generates painterly @han_25d_town-matched 2:1 isometric ground textures (WebP)
# so real sliced buildings and characters sit in unified oblique 2.5D space.
# NOTE: Purely procedural ground/terrain layers — NEVER uses town_visual_target.webp directly.

const OUT_DIR := "res://assets/art_han25d/scenes"

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	_gen_huaiyin_iso_ground()
	_gen_gudu_iso_battleground()
	_gen_tavern_interior()
	_gen_title_bg()
	print("[ISO GROUNDS] All @han_25d_town scene backdrops generated!")
	quit(0)

static func _hash2(x: int, y: int) -> float:
	var n := (x * 374761393 + y * 668265263) ^ 1274126177
	n = (n ^ (n >> 13)) * 1274126177
	return float((n ^ (n >> 16)) & 0xffff) / 65535.0

static func _value_noise(fx: float, fy: float) -> float:
	var ix := int(floor(fx))
	var iy := int(floor(fy))
	var tx := fx - float(ix)
	var ty := fy - float(iy)
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var a := _hash2(ix, iy)
	var b := _hash2(ix + 1, iy)
	var c := _hash2(ix, iy + 1)
	var d := _hash2(ix + 1, iy + 1)
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), ty)

static func _fbm(fx: float, fy: float) -> float:
	return _value_noise(fx, fy) * 0.62 + _value_noise(fx * 2.13, fy * 2.13) * 0.28 + _value_noise(fx * 4.4, fy * 4.4) * 0.10

# 2:1 isometric coordinates centered at (cx, cy):
# u runs SE (+2, +1), v runs SW (-2, +1)
# Inverse: u = ((x-cx)/2 + (y-cy)) / tile, v = (-(x-cx)/2 + (y-cy)) / tile
func _gen_huaiyin_iso_ground() -> void:
	var w := 1920
	var h := 1200
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var cx := 960.0
	var cy := 620.0

	# Palette sampled harmoniously from @han_25d_town (warm muted Han ink-watercolor)
	var grass_a := Color(0.55, 0.61, 0.41)
	var grass_b := Color(0.45, 0.53, 0.34)
	var dirt_a := Color(0.74, 0.67, 0.52)
	var dirt_b := Color(0.65, 0.57, 0.44)
	var stone_a := Color(0.79, 0.75, 0.64)
	var stone_b := Color(0.70, 0.66, 0.56)
	var mortar := Color(0.50, 0.46, 0.38)
	var curb := Color(0.60, 0.56, 0.47)
	var river_col := Color(0.37, 0.53, 0.52)

	for y in range(h):
		for x in range(w):
			var dx := float(x) - cx
			var dy := float(y) - cy
			# True 2:1 isometric axes (in pixels along diagonal):
			# u_axis increases SE (+x, +y/2); v_axis increases SW (-x, +y/2)
			var u := (dx * 0.5 + dy) # constant u = line running SW-NE!
			var v := (-dx * 0.5 + dy) # constant v = line running NW-SE!

			var n_big := _fbm(float(x) * 0.012, float(y) * 0.012)
			var n_fine := _value_noise(float(x) * 0.12, float(y) * 0.12)

			# Main Avenue runs SW-NE (|u| < 96), Cross Street runs NW-SE (|v| < 88)
			var on_main_road := absf(u) < 92.0
			var on_cross_road := absf(v) < 84.0
			var in_plaza := (u * u + v * v) < (145.0 * 145.0)
			var on_road := on_main_road or on_cross_road or in_plaza

			# Curb border just outside flagstone roads
			var near_road := (absf(u) < 104.0 or absf(v) < 96.0 or (u * u + v * v) < (158.0 * 158.0))
			# Courtyard packed-earth aprons around the 4 building zones
			var in_yard := (absf(u) < 255.0 and absf(v) < 255.0) or (absf(u + 150.0) < 130.0 and absf(v) < 420.0)

			var col: Color
			if on_road:
				# Isometric beveled flagstone grid aligned to (u, v)!
				var slab_u := u / 34.0
				var slab_v := v / 22.0
				var row_idx := int(floorf(slab_u))
				var shift := 0.5 if (row_idx & 1) == 1 else 0.0
				var col_idx := int(floorf(slab_v + shift))
				var fu: float = slab_u - floorf(slab_u)
				var fv: float = (slab_v + shift) - floorf(slab_v + shift)
				var is_joint: bool = fu < 0.08 or fu > 0.92 or fv < 0.08 or fv > 0.92
				var slab_tone := _hash2(row_idx + 200, col_idx + 200)
				if is_joint:
					col = mortar.lerp(stone_b, 0.25)
				else:
					col = stone_a.lerp(stone_b, slab_tone * 0.72)
					# Subtle top-left sunlit bevel on each stone
					if fu < 0.18 or fv < 0.18:
						col = col.lightened(0.06)
					elif fu > 0.84 or fv > 0.84:
						col = col.darkened(0.06)
			elif near_road:
				col = curb.lerp(dirt_b, n_big * 0.35)
			elif in_yard:
				col = dirt_a.lerp(dirt_b, n_big * 0.75)
				if n_big > 0.64:
					col = col.lerp(grass_a, (n_big - 0.64) * 2.1)
			else:
				col = grass_a.lerp(grass_b, n_big * 0.8)

			# Quiet jade brook curving across far SW edge (v > 395, u > 80)
			if v > 420.0 + sin(u * 0.012) * 28.0 and v < 525.0 + sin(u * 0.012) * 28.0:
				var bank_dist := minf(v - (420.0 + sin(u * 0.012) * 28.0), (525.0 + sin(u * 0.012) * 28.0) - v)
				if bank_dist < 10.0:
					col = dirt_b.darkened(0.12)
				else:
					var rip := sin(u * 0.08 + n_big * 6.0) * 0.06
					col = river_col.lightened(maxf(0.0, rip))

			# Subtle watercolor paper grain
			var grain := (n_fine - 0.5) * 0.045
			col = Color(clampf(col.r + grain, 0, 1), clampf(col.g + grain, 0, 1), clampf(col.b + grain, 0, 1), 1.0)
			img.set_pixel(x, y, col)

	img.save_webp(OUT_DIR + "/huaiyin_iso_ground.webp", false, 0.90)

func _gen_gudu_iso_battleground() -> void:
	var w := 1280
	var h := 720
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var sky_top := Color(0.83, 0.78, 0.66)
	var sky_bot := Color(0.90, 0.86, 0.76)
	var hill_far := Color(0.56, 0.63, 0.58)
	var hill_near := Color(0.44, 0.53, 0.46)
	var river_a := Color(0.36, 0.54, 0.54)
	var river_b := Color(0.28, 0.45, 0.46)
	var bank_sand := Color(0.78, 0.71, 0.56)
	var earth_a := Color(0.71, 0.64, 0.49)
	var earth_b := Color(0.61, 0.55, 0.41)
	var grass_m := Color(0.51, 0.58, 0.38)

	for y in range(h):
		for x in range(w):
			var fx := float(x)
			var fy := float(y)
			var n := _fbm(fx * 0.015, fy * 0.015)
			var grain := (_value_noise(fx * 0.14, fy * 0.14) - 0.5) * 0.04
			var col: Color

			var hill1_y := 115.0 + sin(fx * 0.0055) * 28.0 + sin(fx * 0.014) * 10.0
			var hill2_y := 138.0 + cos(fx * 0.007 + 1.1) * 20.0
			var river_top := 156.0 + sin(fx * 0.005) * 12.0
			var river_bot := 212.0 + sin(fx * 0.006 + 0.7) * 14.0
			var bank_bot := river_bot + 26.0 + n * 16.0

			if fy < hill1_y:
				col = sky_top.lerp(sky_bot, clampf(fy / 140.0, 0.0, 1.0))
			elif fy < hill2_y:
				col = hill_far.lerp(sky_bot, 0.22)
			elif fy < river_top:
				col = hill_near.lerp(hill_far, 0.2)
			elif fy < river_bot:
				var t := (fy - river_top) / maxf(1.0, river_bot - river_top)
				col = river_a.lerp(river_b, t)
				if absf(sin(fx * 0.04 + fy * 0.25 + n * 4.0)) > 0.94:
					col = col.lightened(0.14)
			elif fy < bank_bot:
				col = bank_sand.lerp(earth_a, (fy - river_bot) / maxf(1.0, bank_bot - river_bot))
			else:
				# Clearing earth with grassy fringes on left/right/bottom
				var edge_dist := minf(fx, float(w) - fx) / 220.0
				col = earth_a.lerp(earth_b, n * 0.75)
				if edge_dist < 0.85 or fy > 580.0:
					var g_mix := clampf((0.95 - edge_dist) * 0.7 + maxf(0.0, (fy - 540.0) / 180.0), 0.0, 0.85)
					col = col.lerp(grass_m, g_mix * (0.65 + n * 0.35))

			col = Color(clampf(col.r + grain, 0, 1), clampf(col.g + grain, 0, 1), clampf(col.b + grain, 0, 1), 1.0)
			img.set_pixel(x, y, col)

	img.save_webp(OUT_DIR + "/gudu_iso_battleground.webp", false, 0.90)

func _gen_tavern_interior() -> void:
	var w := 1280
	var h := 720
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var dark_bg := Color(0.16, 0.12, 0.09)
	var wall_plaster := Color(0.84, 0.78, 0.65)
	var wall_side := Color(0.68, 0.59, 0.46)
	var wood_a := Color(0.62, 0.47, 0.32)
	var wood_b := Color(0.54, 0.39, 0.26)
	var beam := Color(0.36, 0.24, 0.15)
	var ink := Color(0.20, 0.14, 0.09)

	for y in range(h):
		for x in range(w):
			var fx := float(x)
			var fy := float(y)
			var n := _fbm(fx * 0.02, fy * 0.02)
			var grain := (_value_noise(fx * 0.16, fy * 0.05) - 0.5) * 0.05
			var col := dark_bg

			# Trapezoid floor: y in [250..650], x spans [140 - (y-250)*0.2 .. 1140 + (y-250)*0.2]
			var floor_l := 140.0 - (fy - 250.0) * 0.20
			var floor_r := 1140.0 + (fy - 250.0) * 0.20

			if fy >= 76.0 and fy < 252.0 and fx >= 140.0 and fx <= 1140.0:
				# Back wall with timber columns
				col = wall_plaster.lerp(wall_side, n * 0.25)
				if absf(fx - 152.0) < 14.0 or absf(fx - 452.0) < 11.0 or absf(fx - 828.0) < 11.0 or absf(fx - 1128.0) < 14.0:
					col = beam
				elif fy < 94.0 or fy > 240.0:
					col = beam
				# Left lattice window with warm daylight
				elif fx >= 215.0 and fx <= 375.0 and fy >= 112.0 and fy <= 212.0:
					var on_bar := absf(fx - 295.0) < 3.5 or absf(fy - 162.0) < 3.5 or fx < 222.0 or fx > 368.0 or fy < 118.0 or fy > 206.0
					col = beam if on_bar else Color(0.92, 0.84, 0.62)
				# Center ink scroll painting
				elif fx >= 530.0 and fx <= 750.0 and fy >= 108.0 and fy <= 216.0:
					var on_frame := fx < 538.0 or fx > 742.0 or fy < 116.0 or fy > 208.0
					if on_frame:
						col = beam
					else:
						var m_y := 188.0 - sin((fx - 530.0) * 0.03) * 24.0 - cos((fx - 530.0) * 0.06) * 10.0
						col = Color(0.45, 0.52, 0.48) if fy > m_y else Color(0.92, 0.88, 0.78)
				# Right wine shelf frame
				elif fx >= 878.0 and fx <= 1082.0 and fy >= 108.0 and fy <= 232.0:
					var shelf_bar := absf(fy - 150.0) < 4.0 or absf(fy - 192.0) < 4.0 or fx < 886.0 or fx > 1074.0 or fy < 114.0
					col = beam if shelf_bar else Color(0.44, 0.31, 0.21)
			elif fy >= 250.0 and fy <= 650.0 and fx >= floor_l and fx <= floor_r:
				# Perspective floorboards
				var u_norm := (fx - floor_l) / maxf(1.0, floor_r - floor_l)
				var plank_idx := int(floorf(u_norm * 14.0))
				var plank_f: float = (u_norm * 14.0) - floorf(u_norm * 14.0)
				var row_f := fmod(fy, 68.0) / 68.0
				if plank_f < 0.04 or row_f < 0.03:
					col = ink
				else:
					col = wood_a.lerp(wood_b, _hash2(plank_idx, int(fy / 68.0)) * 0.75)
				# Diagonal sunlit shaft from window onto floor
				if fx > 220.0 + (fy - 250.0) * 0.22 and fx < 410.0 + (fy - 250.0) * 0.35 and fy < 510.0:
					col = col.lightened(0.11)
				# Bottom exit threshold mat
				if fx >= 540.0 and fx <= 740.0 and fy >= 608.0 and fy <= 650.0:
					var on_edge := fx < 546.0 or fx > 734.0 or fy < 614.0 or fy > 644.0
					col = Color(0.84, 0.68, 0.38) if on_edge else Color(0.42, 0.24, 0.14)
			elif fy >= 76.0 and fy <= 650.0 and fx >= 60.0 and fx <= 1220.0:
				# Side angled walls
				if fx < floor_l or fx > floor_r:
					var wall_top := 76.0 + (absf(fx - (140.0 if fx < 640.0 else 1140.0)) * 0.55)
					if fy >= wall_top:
						col = wall_side.lerp(beam, 0.22)

			col = Color(clampf(col.r + grain, 0, 1), clampf(col.g + grain, 0, 1), clampf(col.b + grain, 0, 1), 1.0)
			img.set_pixel(x, y, col)

	img.save_webp(OUT_DIR + "/tavern_interior_han25d.webp", false, 0.90)

func _gen_title_bg() -> void:
	var w := 1280
	var h := 720
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var sky_t := Color(0.89, 0.83, 0.70)
	var sky_b := Color(0.94, 0.90, 0.80)
	var m1 := Color(0.55, 0.62, 0.57)
	var m2 := Color(0.39, 0.47, 0.43)
	var m3 := Color(0.24, 0.30, 0.27)
	var gold := Color(0.79, 0.63, 0.32)

	for y in range(h):
		for x in range(w):
			var fx := float(x)
			var fy := float(y)
			var n := _fbm(fx * 0.01, fy * 0.01)
			var col := sky_t.lerp(sky_b, clampf(fy / 460.0, 0.0, 1.0))

			# Subtle misty bronze armillary rings at (910, 235)
			var d_sun := Vector2(fx - 910.0, fy - 235.0).length()
			if d_sun < 155.0:
				col = col.lerp(Color(0.97, 0.89, 0.66), (1.0 - d_sun / 155.0) * 0.35)
			if absf(d_sun - 122.0) < 2.2:
				col = col.lerp(gold, 0.65)
			var rx1 := (fx - 910.0) * 0.88 - (fy - 235.0) * 0.47
			var ry1 := (fx - 910.0) * 0.47 + (fy - 235.0) * 0.88
			if absf(Vector2(rx1 / 138.0, ry1 / 46.0).length() - 1.0) < 0.025:
				col = col.lerp(gold, 0.55)

			var y1 := 365.0 - sin(fx * 0.0055) * 68.0 - cos(fx * 0.012) * 24.0
			var y2 := 465.0 - sin(fx * 0.0068 + 1.4) * 54.0 - sin(fx * 0.016) * 18.0
			var y3 := 575.0 - sin(fx * 0.005 + 2.6) * 30.0
			if fy > y3:
				col = m3.lerp(m2, n * 0.18)
			elif fy > y2:
				col = m2.lerp(sky_b, clampf((y3 - fy) / 260.0, 0.0, 0.25))
			elif fy > y1:
				col = m1.lerp(sky_b, clampf((y2 - fy) / 220.0, 0.0, 0.38))

			var grain := (_value_noise(fx * 0.14, fy * 0.14) - 0.5) * 0.035
			col = Color(clampf(col.r + grain, 0, 1), clampf(col.g + grain, 0, 1), clampf(col.b + grain, 0, 1), 1.0)
			img.set_pixel(x, y, col)

	img.save_webp(OUT_DIR + "/title_bg_han25d.webp", false, 0.90)
