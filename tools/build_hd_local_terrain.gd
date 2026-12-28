extends SceneTree

# Offline 1:1 ground bake. These worn patches have no navigation or gameplay role.
const ORIGIN := WorldRegistry.HD_TERRAIN_ORIGIN
const SIZE := Vector2i(WorldRegistry.HD_TERRAIN_SIZE)
const OUT_PATH := "res://assets/art_han25d/scenes/songshan_runan_hd_terrain.webp"
const TRACKS := [
	[Vector2(6630, 2520), Vector2(6620, 2620), Vector2(6540, 2690), Vector2(6360, 2730), Vector2(6260, 2810), Vector2(6190, 2830)],
	[Vector2(6620, 2620), Vector2(6720, 2700), Vector2(6820, 2730), Vector2(6920, 2830)],
	[Vector2(5780, 2910), Vector2(5750, 2980), Vector2(5790, 3040), Vector2(5920, 3090), Vector2(5980, 3180), Vector2(6080, 3270), Vector2(6250, 3310)],
	[Vector2(5510, 3360), Vector2(5550, 3450), Vector2(5650, 3490), Vector2(5820, 3480), Vector2(5960, 3400), Vector2(6080, 3270)],
	[Vector2(5550, 3450), Vector2(5470, 3550), Vector2(5460, 3650), Vector2(5520, 3810)],
	[Vector2(6410, 3320), Vector2(6570, 3400), Vector2(6630, 3510), Vector2(6740, 3570), Vector2(6900, 3560), Vector2(7080, 3620), Vector2(7180, 3750), Vector2(7350, 3790)],
	[Vector2(6840, 3560), Vector2(6860, 3690), Vector2(6810, 3780), Vector2(6700, 3840), Vector2(6560, 4020)],
	[Vector2(7550, 3960), Vector2(7470, 4010), Vector2(7340, 3990), Vector2(7230, 4060), Vector2(7160, 4250)],
	[Vector2(7300, 4560), Vector2(7110, 4550), Vector2(7020, 4480), Vector2(6960, 4310)]
]

func _load_tile(id: String) -> Image:
	return Image.load_from_file(ProjectSettings.globalize_path("res://assets/art_han25d/terrain/%s.webp" % id))

# Rasterise only inside a narrow strip around each shore/path segment.
func _distances(lines: Array, closed: bool, radius: int) -> PackedFloat32Array:
	var field := PackedFloat32Array()
	field.resize(SIZE.x * SIZE.y)
	field.fill(radius)
	for line in lines:
		for i in range(0 if closed else 1, line.size()):
			var a: Vector2 = line[i - 1] - ORIGIN
			var b: Vector2 = line[i] - ORIGIN
			var rect := Rect2i(Vector2i(a), Vector2i(b - a)).abs().grow(radius).intersection(Rect2i(Vector2i.ZERO, SIZE))
			for y in range(rect.position.y, rect.end.y):
				for x in range(rect.position.x, rect.end.x):
					var pt := Vector2(x, y)
					var d := pt.distance_to(Geometry2D.get_closest_point_to_segment(pt, a, b))
					var k := y * SIZE.x + x
					field[k] = minf(field[k], d)
		if closed:
			# Scanline fill gives negative depth on the water side.
			for y in SIZE.y:
				var crossings: Array[float] = []
				for i in line.size():
					var a: Vector2 = line[i - 1] - ORIGIN
					var b: Vector2 = line[i] - ORIGIN
					if (a.y > y) != (b.y > y):
						crossings.append(a.x + (y - a.y) * (b.x - a.x) / (b.y - a.y))
				crossings.sort()
				for j in range(0, crossings.size(), 2):
					for x in range(maxi(0, ceili(crossings[j])), mini(SIZE.x, ceili(crossings[j+1]))):
						field[y * SIZE.x + x] *= -1.0
	return field

func _init() -> void:
	var grass := _load_tile("grass")
	var dirt := _load_tile("loess_dirt")
	var mix := _load_tile("grass_dirt")
	var gravel := _load_tile("gravel")
	var wood := _load_tile("woodland_litter")
	var mud := _load_tile("river_mud")
	var noise := FastNoiseLite.new()
	noise.seed = 2026
	noise.frequency = 0.0042
	noise.fractal_octaves = 3
	var detail := FastNoiseLite.new()
	detail.seed = 777
	detail.frequency = 0.018
	var shore := _distances(WorldRegistry.water_polygons(), true, 140)
	var tracks := _distances(TRACKS, false, 108)
	var out := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGB8)
	for y in SIZE.y:
		var ty := y & 511
		for x in SIZE.x:
			var tx := x & 511
			var p := ORIGIN + Vector2(x, y)
			var k := y * SIZE.x + x
			var n := noise.get_noise_2d(x, y)
			var f := detail.get_noise_2d(x, y)
			var turf := mix.get_pixel(tx, ty)
			var col := grass.get_pixel(tx, ty).lerp(turf, smoothstep(-0.3, 0.5, n + f * 0.25) * 0.72)
			var hill := p.distance_to(Vector2(5700, 2660)) + n * 160.0
			var forest := p.distance_to(Vector2(6460, 3960)) + n * 160.0
			if hill < 635:
				col = col.lerp(gravel.get_pixel(tx, ty), (1.0 - smoothstep(270, 635, hill)) * 0.8)
			if forest < 580:
				col = col.lerp(wood.get_pixel(tx, ty), (1.0 - smoothstep(205, 580, forest)) * 0.88)
			# Broken verges and worn earth, fading out into the meadow.
			var road := tracks[k] + f * 23.0 + n * 15.0
			if road < 84:
				col = col.lerp(turf, (1.0 - smoothstep(20, 84, road)) * 0.7)
				col = col.lerp(dirt.get_pixel(tx, ty), (1.0 - smoothstep(6, 48, road)) * (0.61 + n * 0.32))
			var bank := shore[k] + f * 10.0 + n * 6.0
			if bank < 95:
				col = col.lerp(mud.get_pixel(tx, ty), (1.0 - smoothstep(3, 88, bank)) * 0.86)
			if bank < 8:
				var ripple := detail.get_noise_2d(x * 0.5, y * 4.2)
				var water := Color("74a89a").lerp(Color("346878"), smoothstep(0, 72, -bank + n * 32))
				water = water.lightened(maxf(0, ripple - 0.24) * 0.55 + 0.16 * exp(-absf(bank + 5) * 0.22))
				col = col.lerp(water, (1.0 - smoothstep(-8, 6, bank)) * 0.97)
			out.set_pixel(x, y, col)
	var error := out.save_webp(OUT_PATH, true, 0.92)
	print("Terrain ", SIZE, " ", error_string(error))
	quit(error)
