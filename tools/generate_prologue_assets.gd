extends SceneTree

# Generates modular, explicitly replaceable @han_25d_town candidate assets for:
# - Cloud Valley Observatory (empty walkable 2:1 terrace + independent Y-Sort props)
# - Opening Storyboard 2D layered stills (S01-S05 fallback when no .ogv video is present)
# - Local Hand-Painted Overworld Map (Cloud Valley -> Runan Huaiyin -> Gudu Ford + misty planned borders)
# Follows HAN_25D_TOWN_STYLE.md palette strictly; NEVER uses target concept art as flat walkable ground.

const OUT_ROOT := "f:/CodeWork/three-kingdoms-heroes/assets/art_han25d"

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	for sub in ["scenes", "props", "opening"]:
		DirAccess.make_dir_recursive_absolute(OUT_ROOT + "/" + sub)
	_gen_cloud_valley_ground()
	_gen_overworld_map()
	_gen_opening_stills()
	_gen_modular_observatory_props()
	print("[PROLOGUE ASSETS] Generated all replaceable modular Cloud Valley, Opening, and Overworld WebPs!")
	quit(0)

static func _hash2(x: int, y: int) -> float:
	var n := (x * 374761393 + y * 668265263) ^ 1274126177
	n = (n ^ (n >> 13)) * 1274126177
	return float((n ^ (n >> 16)) & 0xffff) / 65535.0

static func _vnoise(fx: float, fy: float) -> float:
	var ix := int(floorf(fx))
	var iy := int(floorf(fy))
	var tx := fx - float(ix)
	var ty := fy - float(iy)
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	return lerpf(lerpf(_hash2(ix, iy), _hash2(ix + 1, iy), tx), lerpf(_hash2(ix, iy + 1), _hash2(ix + 1, iy + 1), tx), ty)

static func _fbm(fx: float, fy: float) -> float:
	return _vnoise(fx, fy) * 0.62 + _vnoise(fx * 2.1, fy * 2.1) * 0.28 + _vnoise(fx * 4.3, fy * 4.3) * 0.10

# 1. Cloud Valley Observatory Empty Walkable 2:1 Terrace (1600x1000)
func _gen_cloud_valley_ground() -> void:
	var w := 1600
	var h := 1000
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var cx := 820.0
	var cy := 515.0

	var mist_sky := Color(0.84, 0.87, 0.84)
	var peak_far := Color(0.58, 0.66, 0.60)
	var peak_mid := Color(0.45, 0.54, 0.45)
	var cliff_rock := Color(0.42, 0.43, 0.39)
	var stone_a := Color(0.75, 0.74, 0.67)
	var stone_b := Color(0.65, 0.64, 0.58)
	var mortar := Color(0.45, 0.44, 0.39)
	var yard_dirt := Color(0.74, 0.67, 0.54)
	var moss_g := Color(0.42, 0.51, 0.34)
	var wall_top := Color(0.60, 0.60, 0.54)
	var wall_side := Color(0.46, 0.47, 0.42)

	for y in range(h):
		for x in range(w):
			var fx := float(x)
			var fy := float(y)
			var dx := fx - cx
			var dy := fy - cy
			# 2:1 isometric terrace coordinates centered on armillary plaza
			var u := dx * 0.5 + dy       # increases SE
			var v := -dx * 0.5 + dy      # increases SW
			var n := _fbm(fx * 0.014, fy * 0.014)
			var grain := (_vnoise(fx * 0.14, fy * 0.14) - 0.5) * 0.04

			# Background misty mountain vista
			var m1 := 240.0 + sin(fx * 0.006) * 65.0 + cos(fx * 0.014) * 28.0
			var m2 := 390.0 + cos(fx * 0.005 + 1.2) * 70.0 + sin(fx * 0.013) * 24.0
			var col := mist_sky.lerp(Color(0.90, 0.91, 0.87), clampf(fy / 520.0, 0.0, 1.0))
			if fy > m1:
				col = peak_far.lerp(mist_sky, clampf((m2 - fy) / 260.0, 0.0, 0.45))
			if fy > m2:
				col = peak_mid.lerp(cliff_rock, n * 0.45)

			# Main raised stone terrace diamond: u in [-275..275], v in [-300..285]
			var in_terrace := (u >= -265.0 and u <= 265.0 and v >= -285.0 and v <= 260.0)
			var on_parapet := (not in_terrace) and (u >= -285.0 and u <= 285.0 and v >= -305.0 and v <= 280.0)
			var on_cliff_wall := (not in_terrace and not on_parapet) and (u >= -285.0 and u <= 335.0 and v >= -305.0 and v <= 330.0 and (u > 285.0 or v > 280.0))

			# SE Exit Stone Stairs cutting through SE parapet (u in [245..350], v in [-80..45])
			var on_stairs := (u >= 245.0 and u <= 355.0 and v >= -78.0 and v <= 42.0)

			if on_stairs:
				var step_f: float = fmod(u - 245.0, 18.0) / 18.0
				col = mortar if step_f < 0.12 else stone_a.lerp(stone_b, step_f * 0.5)
			elif in_terrace:
				# Octagonal central bronze-instrument stone ring + West earthen training yard (u < -80, v > -40)
				var r_center := sqrt(u * u + v * v)
				var in_training_yard := (u < -85.0 and v > -95.0 and v < 215.0)
				if in_training_yard:
					col = yard_dirt.lerp(stone_b, n * 0.35)
					if n > 0.65:
						col = col.lerp(moss_g, (n - 0.65) * 1.4)
				else:
					var su := u / 36.0
					var sv := v / 28.0
					var ri := int(floorf(su))
					var sh := 0.5 if (ri & 1) == 1 else 0.0
					var ci := int(floorf(sv + sh))
					var fu: float = su - floorf(su)
					var fv: float = (sv + sh) - floorf(sv + sh)
					var joint: bool = fu < 0.07 or fu > 0.93 or fv < 0.07 or fv > 0.93
					col = mortar if joint else stone_a.lerp(stone_b, _hash2(ri + 50, ci + 50) * 0.65)
					# Carved octagonal border ring around central armillary sphere!
					if absf(r_center - 116.0) < 7.0 or absf(r_center - 74.0) < 5.0:
						col = col.darkened(0.14)
					elif r_center < 74.0:
						col = stone_a.lerp(Color(0.81, 0.80, 0.72), 0.45)
			elif on_parapet:
				col = wall_top.lerp(stone_b, n * 0.3)
			elif on_cliff_wall:
				var brick_row := int(floorf((u + v) / 16.0))
				col = wall_side.lerp(cliff_rock, _hash2(brick_row, int(fx / 24.0)) * 0.45)
				if n > 0.62:
					col = col.lerp(moss_g, 0.4)

			# Soft drifting cloud mist in bottom-right valley chasm
			if fx > 1060.0 and fy > 420.0 and not in_terrace and not on_stairs and not on_parapet:
				var mist_a := clampf(((fx - 1060.0) / 540.0) * 0.72 * (0.6 + n * 0.5), 0.0, 0.82)
				col = col.lerp(Color(0.90, 0.92, 0.89), mist_a)

			col = Color(clampf(col.r + grain, 0, 1), clampf(col.g + grain, 0, 1), clampf(col.b + grain, 0, 1), 1.0)
			img.set_pixel(x, y, col)

	img.save_webp(OUT_ROOT + "/scenes/cloud_valley_ground.webp", false, 0.90)

# 2. Local Hand-Painted Overworld Map (Cloud Valley -> Huaiyin Town -> Gudu Ford + misty borders)
func _gen_overworld_map() -> void:
	var w := 1280
	var h := 720
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)

	var parch := Color(0.85, 0.80, 0.68)
	var plain := Color(0.67, 0.72, 0.52)
	var forest := Color(0.47, 0.57, 0.38)
	var mount := Color(0.50, 0.55, 0.48)
	var river := Color(0.38, 0.57, 0.58)
	var road := Color(0.80, 0.72, 0.55)
	var mist := Color(0.88, 0.85, 0.77)

	# Key accessible map coordinates:
	# Cloud Valley: (410, 225) | Huaiyin Town: (640, 395) | Gudu Ford: (740, 540)
	for y in range(h):
		for x in range(w):
			var fx := float(x)
			var fy := float(y)
			var n := _fbm(fx * 0.012, fy * 0.012)
			var grain := (_vnoise(fx * 0.14, fy * 0.14) - 0.5) * 0.035

			var col := plain.lerp(parch, 0.38 + n * 0.25)
			if n > 0.58:
				col = col.lerp(forest, (n - 0.58) * 1.9)

			# Songshan Mountain ridge around NW Cloud Valley
			var d_mt := Vector2((fx - 330.0) * 0.8, (fy - 190.0) * 1.2).length()
			if d_mt < 190.0:
				var t := clampf(1.0 - d_mt / 190.0, 0.0, 1.0)
				col = col.lerp(mount, t * (0.65 + n * 0.35))

			# Ru/Huai River curving across South past Gudu Ford (y ~ 555 + sin)
			var riv_y := 560.0 + sin(fx * 0.008) * 34.0 - (fx - 640.0) * 0.08
			if absf(fy - riv_y) < 22.0 + n * 8.0:
				col = river.lerp(Color(0.54, 0.70, 0.69), 0.2 * absf(sin(fx * 0.05)))

			# Yellow River far north hint
			var yriv_y := 86.0 + sin(fx * 0.007) * 18.0
			if absf(fy - yriv_y) < 16.0:
				col = river.lerp(parch, 0.35)

			# Main sunlit roads connecting accessible locations (Cloud Valley -> Huaiyin -> Gudu)
			var d_r1 := _dist_to_segment(Vector2(fx, fy), Vector2(410, 225), Vector2(640, 395))
			var d_r2 := _dist_to_segment(Vector2(fx, fy), Vector2(640, 395), Vector2(740, 540))
			# Faint dashed-like roads toward planned future cities (North Xuchang, West Nanyang, East Jianye, South Changsha)
			var d_f1 := _dist_to_segment(Vector2(fx, fy), Vector2(640, 395), Vector2(680, 120))
			var d_f2 := _dist_to_segment(Vector2(fx, fy), Vector2(640, 395), Vector2(180, 395))
			var d_f3 := _dist_to_segment(Vector2(fx, fy), Vector2(640, 395), Vector2(1110, 420))
			var d_f4 := _dist_to_segment(Vector2(fx, fy), Vector2(740, 540), Vector2(540, 665))

			if d_r1 < 11.0 or d_r2 < 11.0:
				col = road.lerp(Color(0.62, 0.54, 0.40), 0.25 if minf(d_r1, d_r2) > 8.5 else 0.0)
			elif minf(minf(d_f1, d_f2), minf(d_f3, d_f4)) < 7.0:
				col = col.lerp(road, 0.45)

			# Outer misty clouds visually marking planned/not-yet-open frontier regions!
			var d_active := Vector2((fx - 610.0) / 360.0, (fy - 390.0) / 255.0).length()
			if d_active > 0.92:
				var fog_t := clampf((d_active - 0.92) * 1.15, 0.0, 0.72)
				col = col.lerp(mist, fog_t)

			col = Color(clampf(col.r + grain, 0, 1), clampf(col.g + grain, 0, 1), clampf(col.b + grain, 0, 1), 1.0)
			img.set_pixel(x, y, col)

	img.save_webp(OUT_ROOT + "/scenes/overworld_runan_map.webp", false, 0.90)

static func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)

# 3. Replaceable Opening Storyboard Layered Stills (S01-S05)
func _gen_opening_stills() -> void:
	# S01: Modern Museum Exhibition Hall with spotlighted bronze armillary sphere
	_save_still("s01_museum_hall.webp", func(fx: float, fy: float, n: float) -> Color:
		var base := Color(0.13, 0.14, 0.17).lerp(Color(0.22, 0.19, 0.16), clampf(fy / 720.0, 0.0, 1.0))
		# Warm cone spotlight from top center onto pedestal
		var cone := 1.0 - clampf(absf(fx - 640.0) / (110.0 + fy * 0.45), 0.0, 1.0)
		base = base.lerp(Color(0.82, 0.72, 0.48), cone * 0.34)
		# Glass showcase & bronze armillary rings silhouette
		if fx > 490.0 and fx < 790.0 and fy > 170.0 and fy < 540.0:
			if absf(fx - 490.0) < 3.0 or absf(fx - 790.0) < 3.0 or absf(fy - 170.0) < 3.0:
				base = base.lightened(0.22)
		var d_ring := Vector2(fx - 640.0, fy - 355.0).length()
		if absf(d_ring - 96.0) < 7.0 or absf(Vector2((fx - 640.0) * 0.7, (fy - 355.0) * 1.6).length() - 92.0) < 6.5:
			base = Color(0.45, 0.59, 0.52).lerp(Color(0.95, 0.82, 0.48), 0.45 + n * 0.2)
		elif d_ring < 22.0:
			base = Color(0.90, 0.76, 0.42)
		# Dark pedestal below
		if fx > 520.0 and fx < 760.0 and fy >= 500.0:
			base = Color(0.18, 0.15, 0.12)
		return base
	)
	# S02: Armillary Anomaly Close-up (fallback when no .ogv video exists!)
	_save_still("s02_armillary_rift.webp", func(fx: float, fy: float, n: float) -> Color:
		var rel := Vector2(fx - 640.0, fy - 360.0)
		var r := rel.length()
		var ang := atan2(rel.y, rel.x)
		var col := Color(0.10, 0.14, 0.15).lerp(Color(0.24, 0.34, 0.31), clampf(1.0 - r / 520.0, 0.0, 1.0))
		if absf(r - 175.0) < 11.0 or absf(r - 122.0) < 8.0:
			col = Color(0.39, 0.56, 0.49).lerp(Color(0.98, 0.86, 0.48), 0.55)
		if absf(Vector2(rel.x * 0.55 + rel.y * 0.83, -rel.x * 0.83 + rel.y * 0.55).y) < 10.0 and r < 180.0:
			col = Color(0.96, 0.84, 0.48)
		var swirl := sin(ang * 6.0 + r * 0.025 + n * 4.0)
		if r < 240.0 and swirl > 0.78:
			col = col.lerp(Color(0.98, 0.90, 0.60), 0.55)
		return col
	)
	# S03: Cloud Valley Night Peaks & Shifted Constellations
	_save_still("s03_star_sky.webp", func(fx: float, fy: float, n: float) -> Color:
		var col := Color(0.11, 0.15, 0.21).lerp(Color(0.22, 0.29, 0.34), clampf(fy / 460.0, 0.0, 1.0))
		var m1 := 430.0 - sin(fx * 0.006) * 85.0 - cos(fx * 0.015) * 32.0
		var m2 := 540.0 - cos(fx * 0.007 + 1.5) * 65.0
		if fy > m2:
			col = Color(0.16, 0.21, 0.19)
		elif fy > m1:
			col = Color(0.24, 0.31, 0.29).lerp(Color(0.66, 0.72, 0.70), clampf((m2 - fy) / 220.0, 0.0, 0.35))
		elif _hash2(int(fx / 4.0), int(fy / 4.0)) > 0.994:
			col = Color(0.98, 0.92, 0.68)
		if absf(Vector2(fx - 640.0, fy - 190.0).length() - 125.0) < 2.2:
			col = col.lerp(Color(0.96, 0.82, 0.42), 0.65 + n * 0.2)
		return col
	)
	# S04: Observatory Ritual Disrupted by Dark Bronze Beam from Luoyang
	_save_still("s04_three_hermits_ritual.webp", func(fx: float, fy: float, n: float) -> Color:
		var col := Color(0.14, 0.15, 0.19).lerp(Color(0.30, 0.22, 0.18), clampf(fy / 720.0, 0.0, 1.0))
		var d_beam := absf((fx - 640.0) * 0.82 - (fy - 360.0) * 0.56)
		if d_beam < 28.0:
			col = col.lerp(Color(0.95, 0.45, 0.25), (1.0 - d_beam / 28.0) * 0.85)
		var d_core := Vector2(fx - 640.0, fy - 360.0).length()
		if d_core < 150.0:
			col = col.lerp(Color(0.99, 0.89, 0.58), clampf(1.0 - d_core / 150.0, 0.0, 1.0) * (0.75 + n * 0.2))
		return col
	)
	# S05: Nine Pivots Scattering Across China
	_save_still("s05_nine_pivots_scatter.webp", func(fx: float, fy: float, n: float) -> Color:
		var col := Color(0.24, 0.26, 0.24).lerp(Color(0.56, 0.53, 0.44), clampf(fy / 720.0, 0.0, 1.0) * 0.65)
		var targets := [
			Vector2(260, 210), Vector2(440, 160), Vector2(680, 150),
			Vector2(920, 195), Vector2(310, 420), Vector2(620, 390),
			Vector2(960, 415), Vector2(460, 575), Vector2(840, 560)
		]
		for t in targets:
			var d := Vector2(fx, fy).distance_to(t)
			if d < 52.0:
				col = col.lerp(Color(0.99, 0.86, 0.46), pow(1.0 - d / 52.0, 2.0) * 0.92)
			var dr := _dist_to_segment(Vector2(fx, fy), Vector2(640, 280), t)
			if dr < 3.5:
				col = col.lerp(Color(0.96, 0.80, 0.42), 0.5 + n * 0.2)
		return col
	)

func _save_still(filename: String, pixel_fn: Callable) -> void:
	# Reviewed opening artwork takes precedence over procedural placeholders.
	var reviewed := "res://art_reference/opening_" + filename.get_basename() + "_source.webp"
	if filename == "s01_museum_hall.webp":
		reviewed = "res://art_reference/opening_s01_museum.webp"
	if FileAccess.file_exists(reviewed):
		var real := Image.new()
		if real.load(reviewed) == OK:
			real.resize(1600, 900, Image.INTERPOLATE_LANCZOS)
			real.save_webp(OUT_ROOT + "/opening/" + filename, false, 0.92)
			return
	var w := 1280
	var h := 720
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var n := _fbm(float(x) * 0.015, float(y) * 0.015)
			var c: Color = pixel_fn.call(float(x), float(y), n)
			var g := (_vnoise(float(x) * 0.14, float(y) * 0.14) - 0.5) * 0.03
			img.set_pixel(x, y, Color(clampf(c.r + g, 0, 1), clampf(c.g + g, 0, 1), clampf(c.b + g, 0, 1), 1.0))
	img.save_webp(OUT_ROOT + "/opening/" + filename, false, 0.90)

# 4. Modular Replaceable Observatory Props (Independent Y-Sort, NO baked characters!)
func _gen_modular_observatory_props() -> void:
	# Bronze Nine-Star Armillary Sphere on carved octagonal pedestal (260x300)
	var arm := Image.create(260, 300, false, Image.FORMAT_RGBA8)
	arm.fill(Color(0, 0, 0, 0))
	var bronze := Color(0.35, 0.47, 0.43)
	var bronze_hi := Color(0.61, 0.56, 0.44)
	var ink := Color(0.18, 0.16, 0.13)
	var ped := Color(0.66, 0.66, 0.60)
	var ped_dark := Color(0.49, 0.49, 0.44)

	for y in range(300):
		for x in range(260):
			var fx := float(x) - 130.0
			var fy := float(y) - 130.0
			var c := Color(0, 0, 0, 0)
			# Octagonal stone base (y: 215..286)
			if y >= 216 and y <= 284:
				var half_w := 76.0 - absf(float(y) - 252.0) * 0.45
				if absf(fx) <= half_w:
					c = ped if y < 248 else ped_dark
					if absf(fx) > half_w - 3.5 or y < 220 or y > 280 or absf(y - 248) < 2:
						c = ink
			# Curved bronze dragon-leg supports (y: 175..224)
			if y >= 176 and y <= 224:
				if absf(absf(fx) - (30.0 + (y - 176) * 0.42)) < 9.0:
					c = bronze_hi if fx < 0 else bronze
					if absf(absf(fx) - (30.0 + (y - 176) * 0.42)) > 6.5:
						c = ink
			# Three interlocking bronze armillary rings centered at (130, 122)
			var r1 := Vector2(fx, fy + 8.0).length()
			var r2 := Vector2(fx * 0.86, (fy + 8.0) * 1.9).length()
			var r3 := Vector2(fx * 1.75, (fy + 8.0) * 0.88).length()
			if absf(r1 - 74.0) < 9.5 or absf(r2 - 72.0) < 8.5 or absf(r3 - 70.0) < 8.5:
				var edge := absf(r1 - 74.0) > 6.8 and absf(r2 - 72.0) > 6.0 and absf(r3 - 70.0) > 6.0
				c = ink if edge else bronze.lerp(bronze_hi, 0.45 if fy < 0 else 0.15)
			# Central bronze star orb
			if r1 < 17.0:
				c = ink if r1 > 14.0 else bronze_hi.lightened(0.14)
			if c.a > 0.0:
				arm.set_pixel(x, y, c)
	arm.save_webp(OUT_ROOT + "/props/armillary_sphere.webp", false, 0.92)

	# Wooden Martial Training Dummy (140x190) for skippable tutorial
	var dum := Image.create(140, 190, false, Image.FORMAT_RGBA8)
	dum.fill(Color(0, 0, 0, 0))
	var wood := Color(0.56, 0.41, 0.27)
	var wood_hi := Color(0.68, 0.52, 0.35)
	for y in range(190):
		for x in range(140):
			var fx := float(x) - 70.0
			var c := Color(0, 0, 0, 0)
			# Crossed base tripod (y: 145..178)
			if y >= 146 and y <= 176 and absf(absf(fx) - (y - 146) * 1.1) < 7.0:
				c = wood
			# Center upright post (y: 34..166)
			if y >= 34 and y <= 166 and absf(fx) <= 13.0:
				c = ink if absf(fx) > 10.5 or y < 37 else (wood_hi if fx < 0 else wood)
			# Horizontal wooden sparring arms
			if (y >= 72 and y <= 84 and fx >= -44 and fx <= 42) or (y >= 102 and y <= 112 and fx >= 8 and fx <= 48):
				c = ink if (y == 72 or y == 84 or y == 102 or y == 112) else wood_hi
			if c.a > 0.0:
				dum.set_pixel(x, y, c)
	dum.save_webp(OUT_ROOT + "/props/training_dummy.webp", false, 0.92)
