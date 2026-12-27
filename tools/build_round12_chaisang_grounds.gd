extends SceneTree

# Builds Round 12 clean modular grounds for Chaisang (扬州 · 柴桑江口集市 & 柴桑水坞栈桥)
# strictly by tiling/blending our approved real HD terrain textures (grass, loess_dirt, river_mud, water, stone)
# — ZERO cartoon SVGs, ZERO pre-baked floor grids, ZERO AI image calls!

const TERRAIN_DIR := "res://assets/art_han25d/terrain"
const OUT_DIR := "res://assets/art_han25d/scenes"

func _init() -> void:
	call_deferred("_run")

func _load_img(name_id: String) -> Image:
	var p := TERRAIN_DIR + "/" + name_id + ".webp"
	var img := Image.new()
	var err := img.load(ProjectSettings.globalize_path(p))
	assert(err == OK, "Failed to load terrain tile: " + p)
	img.convert(Image.FORMAT_RGBA8)
	return img

func _sample_tiled(img: Image, x: int, y: int) -> Color:
	var w := img.get_width()
	var h := img.get_height()
	return img.get_pixel(posmod(x, w), posmod(y, h))

func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(0.0001, edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

func _water_color(wx: float, wy: float, deep: float) -> Color:
	var ripple := sin(wx * 0.042 + wy * 0.028) * 0.022 + cos(wx * 0.017 - wy * 0.031) * 0.014
	var shallow := Color(0.30 + ripple, 0.47 + ripple, 0.50 + ripple, 1.0)
	var deeper := Color(0.20 + ripple, 0.35 + ripple, 0.41 + ripple, 1.0)
	return shallow.lerp(deeper, clampf(deep, 0.0, 1.0))

func _build_chaisang_market(grass: Image, dirt: Image, mud: Image, gravel: Image) -> void:
	var W := 1920
	var H := 1080
	var out := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for y in range(H):
		var wy := float(y)
		for x in range(W):
			var wx := float(x)
			var wave := sin(wx * 0.0045) * 24.0 + cos(wx * 0.011) * 10.0
			var shore_y := 968.0 + wave

			var cx := (wx - 960.0) / 760.0
			var cy := (wy - 555.0) / 360.0
			var plaza_d := sqrt(cx * cx + cy * cy)
			var dirt_w := 1.0 - _smoothstep(0.55, 1.15, plaza_d)
			var grav_w := (1.0 - _smoothstep(0.18, 0.72, plaza_d)) * 0.42

			var east_road := exp(-pow((wy - 615.0) / 95.0, 2.0)) * _smoothstep(1150.0, 1480.0, wx)
			var north_road := exp(-pow((wx - 940.0) / 110.0, 2.0)) * (1.0 - _smoothstep(240.0, 480.0, wy))
			dirt_w = clampf(dirt_w + east_road * 0.7 + north_road * 0.75, 0.0, 1.0)

			var c_grass := _sample_tiled(grass, x, y)
			var c_dirt := _sample_tiled(dirt, x, y)
			var c_grav := _sample_tiled(gravel, x, y)
			var col := c_grass.lerp(c_dirt, dirt_w)
			col = col.lerp(c_grav, grav_w)

			var mud_w := _smoothstep(shore_y - 90.0, shore_y - 16.0, wy)
			var water_w := _smoothstep(shore_y - 16.0, shore_y + 24.0, wy)
			if mud_w > 0.001:
				col = col.lerp(_sample_tiled(mud, x, y), mud_w * 0.84)
			if water_w > 0.001:
				var deep := _smoothstep(shore_y + 10.0, 1080.0, wy)
				col = col.lerp(_water_color(wx, wy, deep * 0.75), water_w * 0.94)
			out.set_pixel(x, y, col)

	var p := OUT_DIR + "/chaisang_market_ground.webp"
	var err := out.save_webp(ProjectSettings.globalize_path(p), false, 0.88)
	print("[R12 GROUND] %s -> err=%d (%dx%d)" % [p, err, W, H])

func _build_chaisang_dock_battle(grass: Image, dirt: Image, mud: Image, gravel: Image) -> void:
	# Clean un-gridded 1280x720 riverside dockyard clearing (ZERO pre-baked chessboard grid!)
	var W := 1280
	var H := 720
	var out := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for y in range(H):
		var wy := float(y)
		for x in range(W):
			var wx := float(x)
			var dx := (wx - 640.0) / 485.0
			var dy := (wy - 390.0) / 235.0
			var d := sqrt(dx * dx + dy * dy)
			var c_dirt := _sample_tiled(dirt, x, y)
			var c_grav := _sample_tiled(gravel, x, y)
			var c_mud := _sample_tiled(mud, x, y)
			var c_grass := _sample_tiled(grass, x, y)

			var col := c_mud.lerp(c_dirt, 1.0 - _smoothstep(0.45, 1.08, d))
			col = col.lerp(c_grav, (1.0 - _smoothstep(0.10, 0.65, d)) * 0.32)
			var nw := 1.0 - _smoothstep(70.0, 210.0, wy)
			col = col.lerp(c_grass, nw * 0.52)

			# Serene Yangtze river water framing the outer bottom & far-right dock edges (outside 8x6 board!)
			var river_edge := 648.0 - (wx - 640.0) * 0.13 + sin(wx * 0.008) * 16.0
			var wat_bottom := _smoothstep(river_edge - 22.0, river_edge + 22.0, wy)
			var wat_right := _smoothstep(1098.0 + sin(wy * 0.012) * 20.0, 1185.0, wx)
			var water_w := clampf(maxf(wat_bottom, wat_right * 0.92), 0.0, 1.0)
			if water_w > 0.001:
				var deep := clampf(maxf((wy - river_edge) / 70.0, (wx - 1130.0) / 140.0), 0.0, 1.0)
				col = col.lerp(_water_color(wx, wy, deep * 0.8), water_w * 0.94)

			# Balanced dusk dockyard atmosphere tint
			col = Color(col.r * 0.90, col.g * 0.92, col.b * 0.95, 1.0)
			out.set_pixel(x, y, col)

	var p := OUT_DIR + "/chaisang_dock_battle_ground.webp"
	var err := out.save_webp(ProjectSettings.globalize_path(p), false, 0.88)
	print("[R12 GROUND] %s -> err=%d (%dx%d)" % [p, err, W, H])

func _run() -> void:
	var grass := _load_img("grass")
	var dirt := _load_img("loess_dirt")
	var mud := _load_img("river_mud")
	var gravel := _load_img("gravel")
	_build_chaisang_market(grass, dirt, mud, gravel)
	_build_chaisang_dock_battle(grass, dirt, mud, gravel)
	quit(0)
