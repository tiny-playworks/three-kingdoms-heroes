extends SceneTree

# Synthesizes two clean un-gridded @han_25d_town grounds from our real seamless world_terrain_tilesheet materials:
#   1) xuchang_urban_ground.webp (1920x1080): dry warm Han urban avenue & stone flagstones (fixes misplaced river canal!)
#   2) granary_battle_ground.webp (1280x720): clean packed-earth dusk courtyard/post-road with ZERO baked floor grid!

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

func _run() -> void:
	var t_grass := _load_tile("grass")
	var t_dirt := _load_tile("loess_dirt")
	var t_mix := _load_tile("grass_dirt")
	var t_gravel := _load_tile("gravel")
	var t_wood := _load_tile("woodland_litter")
	if t_dirt.get_width() == 0:
		push_error("Missing terrain tiles!")
		quit(1)
		return

	var noise := FastNoiseLite.new()
	noise.seed = 9010
	noise.frequency = 0.0055

	# 1. Xuchang Dry Urban Avenue Ground (1920x1080, ZERO river canal cutting across flagstones!)
	var xu := Image.create(1920, 1080, false, Image.FORMAT_RGBA8)
	for y in range(1080):
		var ty := y & 511
		for x in range(1920):
			var tx := x & 511
			var n := noise.get_noise_2d(float(x), float(y))
			var c_dirt := t_dirt.get_pixel(tx, ty)
			var c_gravel := t_gravel.get_pixel(tx, ty)
			var c_mix := t_mix.get_pixel(tx, ty)
			var c_grass := t_grass.get_pixel(tx, ty)

			# Isometric 2:1 urban stone avenue coordinates
			var u := (float(x - 960) * 0.5 + float(y - 560))
			var v := (float(y - 560) - float(x - 960) * 0.5)
			var on_main_cross := (absf(u) < 165.0) or (absf(v) < 150.0)
			var on_plaza := Vector2(float(x - 930), float(y - 590) * 1.65).length() < 285.0
			var col := c_mix.lerp(c_grass, _smoothstep(-0.15, 0.45, n) * 0.55)
			if on_main_cross or on_plaza:
				# Warm Han limestone/packed-earth urban plaza without any double-grid lines
				var stone_c := c_dirt.lerp(c_gravel, 0.32 + n * 0.14)
				stone_c = Color(minf(1.0, stone_c.r * 1.07), minf(1.0, stone_c.g * 1.04), minf(1.0, stone_c.b * 0.96), 1.0)
				# Subtle curb edge softening
				var edge_dist := minf(absf(absf(u) - 165.0), absf(absf(v) - 150.0))
				var blend := 0.92 if (on_plaza or edge_dist > 20.0) else _smoothstep(0.0, 20.0, edge_dist) * 0.90
				col = col.lerp(stone_c, blend)
			else:
				# Dry courtyard earth & outer green verges
				col = col.lerp(c_dirt, 0.35)
			xu.set_pixel(x, y, col)
	xu.save_webp("res://assets/art_han25d/scenes/xuchang_urban_ground.webp", false, 0.90)
	print("[R10 GROUND] Saved dry urban ground: xuchang_urban_ground.webp (1920x1080)")

	# 2. Clean Un-Gridded Dusk Courtyard / Post-Road Battleground (1280x720, ZERO baked floor grid!)
	var gb := Image.create(1280, 720, false, Image.FORMAT_RGBA8)
	for y in range(720):
		var ty := y & 511
		for x in range(1280):
			var tx := x & 511
			var n := noise.get_noise_2d(float(x) * 1.3, float(y) * 1.3)
			var c_dirt := t_dirt.get_pixel(tx, ty)
			var c_gravel := t_gravel.get_pixel(tx, ty)
			var c_wood := t_wood.get_pixel(tx, ty)
			var c_mix := t_mix.get_pixel(tx, ty)

			var dist_ctr := Vector2((float(x) - 635.0) / 480.0, (float(y) - 395.0) / 260.0).length()
			var col := c_dirt.lerp(c_gravel, 0.24 + n * 0.14)
			# Soft woodland/earth perimeter framing the open tactical arena
			var outer_w := _smoothstep(0.72, 1.24, dist_ctr + n * 0.14)
			col = col.lerp(c_mix.lerp(c_wood, 0.58), outer_w * 0.85)
			# Gentle dusk warmth & outer vignette
			var vig := _smoothstep(0.85, 1.55, dist_ctr)
			col = Color(col.r * (0.94 - vig * 0.18), col.g * (0.90 - vig * 0.18), col.b * (0.83 - vig * 0.16), 1.0)
			gb.set_pixel(x, y, col)
	gb.save_webp("res://assets/art_han25d/scenes/granary_battle_ground.webp", false, 0.90)
	print("[R10 GROUND] Saved un-gridded battleground: granary_battle_ground.webp (1280x720)")
	quit(0)
