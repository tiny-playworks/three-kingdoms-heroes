extends SceneTree

# Builds crisp 1:1 local exploration HD terrain (2480 x 1780 covering WorldRegistry.ACTIVE_FRONTIER_RECT
# Rect2(5480, 2560, 2480, 1780)) from the 6 real seamless world_terrain_tilesheet.webp materials!
# Eliminates blurry 4x stretched overview map & blurry pre-drawn city blobs during local walking,
# while sharing the EXACT SAME unified 10880x6120 coordinate system as the M Overview Map!

const ORIGIN := Vector2(4420.0, 1740.0)
const OUT_W := 4308
const OUT_H := 3580
const OUT_PATH := "res://assets/art_han25d/scenes/songshan_runan_hd_terrain.webp"

func _init() -> void:
	call_deferred("_run")

func _load_tile(name: String) -> Image:
	var img := Image.new()
	img.load("res://assets/art_han25d/terrain/%s.webp" % name)
	img.convert(Image.FORMAT_RGBA8)
	return img

func _smoothstep(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / maxf(0.0001, e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

func _dist_to_seg(pt: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.001:
		return pt.distance_to(a)
	var t := clampf((pt - a).dot(ab) / l2, 0.0, 1.0)
	return pt.distance_to(a + ab * t)

func _run() -> void:
	var t_grass := _load_tile("grass")
	var t_dirt := _load_tile("loess_dirt")
	var t_mix := _load_tile("grass_dirt")
	var t_gravel := _load_tile("gravel")
	var t_wood := _load_tile("woodland_litter")
	var t_mud := _load_tile("river_mud")
	if t_grass.get_width() == 0 or t_dirt.get_width() == 0:
		push_error("Missing terrain tiles; run process_han25d_art.gd first!")
		quit(1)
		return

	var noise := FastNoiseLite.new()
	noise.seed = 2026
	noise.frequency = 0.0042
	noise.fractal_octaves = 3

	var noise_fine := FastNoiseLite.new()
	noise_fine.seed = 777
	noise_fine.frequency = 0.014

	# Natural organic curved footpaths matching WorldRegistry.NATURAL_TRAIL_POLYLINES (incl. Xuchang & Nanyang!)
	var trails := [
		[Vector2(5790, 2915), Vector2(5960, 3045), Vector2(6190, 3165), Vector2(6450, 3315), Vector2(6660, 3445), Vector2(6855, 3555)],
		[Vector2(6855, 3555), Vector2(6740, 3260), Vector2(6590, 2980), Vector2(6460, 2740), Vector2(6340, 2515)],
		[Vector2(5790, 2915), Vector2(6015, 2765), Vector2(6195, 2635), Vector2(6340, 2515)],
		[Vector2(5790, 2915), Vector2(5710, 3115), Vector2(5645, 3310), Vector2(5600, 3495)],
		[Vector2(6855, 3555), Vector2(6520, 3540), Vector2(6180, 3520), Vector2(5860, 3505), Vector2(5600, 3495)],
		[Vector2(6855, 3555), Vector2(7060, 3685), Vector2(7285, 3810), Vector2(7450, 3905), Vector2(7545, 3960)],
		[Vector2(6855, 3555), Vector2(6710, 3725), Vector2(6590, 3860), Vector2(6490, 3995)],
		[Vector2(6855, 3555), Vector2(6970, 3820), Vector2(7115, 4085), Vector2(7235, 4315), Vector2(7340, 4530)],
		[Vector2(7545, 3960), Vector2(7470, 4170), Vector2(7405, 4360), Vector2(7340, 4530)]
	]

	# Winding Han/Yangtze waterway curving cleanly under Gudu Ford dock and sweeping past Chaisang's southern riverfront!
	var river_pts := [
		Vector2(8680, 2720), Vector2(8320, 3080), Vector2(7980, 3420),
		Vector2(7860, 3620), Vector2(7735, 3825), Vector2(7695, 3955),
		Vector2(7710, 4240), Vector2(7685, 4510), Vector2(7560, 4715),
		Vector2(7280, 4790), Vector2(6860, 4860), Vector2(6320, 4950)
	]

	# Render at crisp 1:1 pixel density (step 2px interpolation? No — direct 1:1 is fast in ~6s!)
	var out := Image.create(OUT_W, OUT_H, false, Image.FORMAT_RGBA8)

	for ly in range(OUT_H):
		var wy := ORIGIN.y + float(ly)
		var ty := ly & 511
		for lx in range(OUT_W):
			var wx := ORIGIN.x + float(lx)
			var tx := lx & 511
			var wp := Vector2(wx, wy)

			var n1 := noise.get_noise_2d(wx, wy) # -1..1
			var n2 := noise_fine.get_noise_2d(wx, wy)

			var c_grass := t_grass.get_pixel(tx, ty)
			var c_mix := t_mix.get_pixel(tx, ty)
			var c_dirt := t_dirt.get_pixel(tx, ty)
			var c_gravel := t_gravel.get_pixel(tx, ty)
			var c_wood := t_wood.get_pixel(tx, ty)
			var c_mud := t_mud.get_pixel(tx, ty)

			# 1. Base biome: Central Plains grass <-> grass-dirt meadow variation
			var col := c_grass.lerp(c_mix, _smoothstep(-0.25, 0.45, n1 + n2 * 0.25) * 0.65)

			# 2. Songshan Northern Foothills rocky gravel around Cloud Valley (5880, 2860)
			var hill_d := wp.distance_to(Vector2(5860.0, 2820.0)) + n1 * 180.0
			var w_hill := 1.0 - _smoothstep(240.0, 620.0, hill_d)
			if w_hill > 0.01:
				col = col.lerp(c_gravel, w_hill * 0.80)

			# 3. Runan Southern Woodland leaf-litter around Star Stele (6490, 3965)
			var wood_d := wp.distance_to(Vector2(6460.0, 3960.0)) + n1 * 170.0
			var w_wood := 1.0 - _smoothstep(220.0, 560.0, wood_d)
			if w_wood > 0.01:
				col = col.lerp(c_wood, w_wood * 0.86)

			# 4. Natural organic dirt footpaths blended seamlessly into terrain!
			var min_td := 9999.0
			for poly in trails:
				for i in range(poly.size() - 1):
					min_td = minf(min_td, _dist_to_seg(wp, poly[i], poly[i + 1]))
			min_td += n2 * 16.0
			if min_td < 72.0:
				var w_edge := 1.0 - _smoothstep(24.0, 72.0, min_td)
				var w_core := 1.0 - _smoothstep(12.0, 38.0, min_td)
				col = col.lerp(c_mix, w_edge * 0.72)
				col = col.lerp(c_dirt, w_core * 0.82)

			# 5. Subtle warm earth aprons right beneath Cloud Valley, Huaiyin Town, Xuchang & Gudu Ford
			var hy_d := wp.distance_to(Vector2(6920.0, 3490.0)) + n2 * 24.0
			if hy_d < 220.0:
				col = col.lerp(c_mix, (1.0 - _smoothstep(120.0, 220.0, hy_d)) * 0.55)
			var xc_d := wp.distance_to(Vector2(6340.0, 2440.0)) + n2 * 28.0
			if xc_d < 260.0:
				col = col.lerp(c_mix, (1.0 - _smoothstep(140.0, 260.0, xc_d)) * 0.62)
			var ny_d := wp.distance_to(Vector2(5600.0, 3420.0)) + n2 * 28.0
			if ny_d < 250.0:
				col = col.lerp(c_mix, (1.0 - _smoothstep(130.0, 250.0, ny_d)) * 0.58)
			var cs_d := wp.distance_to(Vector2(7340.0, 4460.0)) + n2 * 28.0
			if cs_d < 250.0:
				col = col.lerp(c_mix, (1.0 - _smoothstep(130.0, 250.0, cs_d)) * 0.60)

			# 6. Riverbank wet mud & painterly blue-teal Han river curving right under Gudu Ford dock!
			var min_rd := 9999.0
			for i in range(river_pts.size() - 1):
				min_rd = minf(min_rd, _dist_to_seg(wp, river_pts[i], river_pts[i + 1]))
			min_rd += n1 * 34.0 + n2 * 10.0
			if min_rd < 168.0:
				var w_mud := 1.0 - _smoothstep(74.0, 168.0, min_rd)
				col = col.lerp(c_mud, w_mud * 0.86)
			if min_rd < 78.0:
				var w_water := 1.0 - _smoothstep(48.0, 78.0, min_rd)
				var deep := 1.0 - _smoothstep(0.0, 48.0, min_rd)
				var ripple := sin(wx * 0.045 + wy * 0.03 + n1 * 4.0) * 0.025
				var water_c := Color(0.32 + ripple, 0.48 + ripple, 0.51 + ripple, 1.0).lerp(
					Color(0.22 + ripple, 0.36 + ripple, 0.41 + ripple, 1.0), deep * 0.75
				)
				col = col.lerp(water_c, w_water * 0.94)

			out.set_pixel(lx, ly, col)

	out.save_webp(OUT_PATH, false, 0.90)
	print("[HD LOCAL TERRAIN] Saved 1:1 tiled Songshan-Runan ground: ", OUT_PATH, " (%dx%d)" % [OUT_W, OUT_H])
	quit(0)
