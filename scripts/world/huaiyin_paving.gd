extends Node2D

# Coordinates are distances along the two 2:1 street axes.
const ORIGIN := Vector2(4250, 575)
const EARTH := preload("res://assets/art_han25d/terrain/loess_dirt.webp")
const VERGE := preload("res://assets/art_han25d/terrain/grass_dirt.webp")
const STONE := preload("res://assets/art_han25d/terrain/gravel.webp")

static func point(u: float, v: float) -> Vector2:
	return ORIGIN + Vector2(u - v, (u + v) * 0.5)

func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4309
	draw_texture_rect(VERGE, Rect2(1100, -240, 6900, 3650), true, Color("e4daae"))
	# Worn aprons around houses and yards, leaving the edges grassy.
	for row in range(-3, 14):
		for col in range(-3, 17):
			var p := point(col * 168, row * 160)
			var fade := clampf(minf(minf(col + 3, 17 - col), minf(row + 3, 14 - row)) / 3, 0, 1)
			var r := Rect2(p - Vector2(234, 124), Vector2(468, 248))
			var uv := PackedVector2Array()
			var boundary := PackedVector2Array()
			for j in 16:
				var pt := p + Vector2.from_angle(j * TAU / 16.0) * r.size * rng.randf_range(0.43, 0.54)
				boundary.append(pt)
				uv.append(pt / 420.0)
			draw_colored_polygon(boundary, Color(1.0, 0.98, 0.89, fade * 0.47), uv, EARTH)
	# Bonded stone courses. The west lane bends past the inn, the east lane
	# joins the herb counter to the well. The main road runs through both.
	for j in range(-15, 91):
		var v := j * 22.0
		var edge := rng.randf_range(-427, -378)
		while edge < 2550:
			var span := rng.randf_range(36, 70)
			var u := edge + span * 0.5
			edge += span
			var main := absf(v - 800) <= 100
			var lane := absf(u - 450) <= 81 or absf(u - 1425) <= 81
			var yard := (absf(v - 1640) <= 49 and u > 375 and u < 1990) or (absf(v + 76) <= 40 and u > 180 and u < 1530)
			if not main and not lane and not yard:
				continue
			var side := main and absf(v - 800) > 78 and not lane
			var c := point(u, v)
			var wear := (sin(u * 0.014 + v * 0.024) + 1.0) * 0.5
			if (side or yard) and rng.randf() < 0.06 + wear * 0.21:
				continue
			var a := Vector2(1, 0.5) * (span * 0.5 - rng.randf_range(0.5, 1.6))
			var b := Vector2(-10.6, 5.3)
			var poly := PackedVector2Array([c-a-b, c+a-b, c+a+b, c-a+b])
			for corner in poly.size():
				poly[corner] += Vector2(rng.randf_range(-1.6,1.6), rng.randf_range(-0.9,0.9))
			var hue := rng.randf_range(0.93, 1.06)
			var stone := Color("bdab8b") if side or yard else Color("d1c3a7")
			stone = Color(stone.r * hue, stone.g * hue, stone.b * hue, 0.91 - wear * (0.5 if side or yard else 0.23))
			draw_colored_polygon(poly, stone)
			var uv := PackedVector2Array()
			for pt in poly:
				uv.append(pt / 290.0)
			draw_colored_polygon(poly, Color(1,1,1,0.17), uv, STONE)
			draw_line(poly[3], poly[0], Color(1,0.96,0.8,0.28), 0.85)
			draw_line(poly[2], poly[1], Color(0.28,0.20,0.14,0.31), 1.1)
			if rng.randf() < 0.13:
				draw_line(poly[0], c + Vector2(2, -4), Color(0.41,0.35,0.27,0.32), 0.9)
