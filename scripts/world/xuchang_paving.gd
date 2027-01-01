extends Node2D

# Xuchang 2:1 isometric street coordinates.
# Disjoint from legacy 1920x1080 street coordinates (legacy x <= 1850; new x >= 2200)
# so older saves and return-stack entries migrate cleanly without guesswork.
const ORIGIN := Vector2(4600, 560)
const EARTH := preload("res://assets/art_han25d/terrain/loess_dirt.webp")
const VERGE := preload("res://assets/art_han25d/terrain/grass_dirt.webp")
const STONE := preload("res://assets/art_han25d/terrain/gravel.webp")

var surface_density := 1.0

static func point(u: float, v: float) -> Vector2:
	return ORIGIN + Vector2(u - v, (u + v) * 0.5)

static func south_gate_spawn() -> Vector2:
	return point(980, 1745)

static func bookshop_return() -> Vector2:
	return point(1630, 445)

static func granary_return() -> Vector2:
	return point(215, 650)

static func armory_return() -> Vector2:
	return point(1510, 1285)

static func yamen_return() -> Vector2:
	return point(870, 520)

# Map pre-R65 Xuchang 1920x1080 street positions onto matching R65 avenue anchors.
static func migrate_legacy_pos(pos: Vector2) -> Vector2:
	if pos.x < 0.0 or pos.x >= 2000.0:
		return pos
	var anchors := {
		Vector2(930, 835): south_gate_spawn(),
		Vector2(1240, 525): bookshop_return(),
		Vector2(360, 415): granary_return(),
		Vector2(960, 560): yamen_return(),
		Vector2(960, 620): yamen_return(),
		Vector2(1110, 695): point(1145, 585)
	}
	var nearest := INF
	var mapped := south_gate_spawn()
	for old_pt: Vector2 in anchors:
		var d := pos.distance_squared_to(old_pt)
		if d < nearest:
			nearest = d
			mapped = anchors[old_pt]
	return mapped

func _ready() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/world/xuchang_ground.gdshader")
	mat.set_shader_parameter("surface_density", surface_density)
	mat.set_shader_parameter("earth", EARTH)
	mat.set_shader_parameter("verge", VERGE)
	mat.set_shader_parameter("stone", STONE)
	material = mat

func _draw() -> void:
	draw_rect(Rect2(1600, -120, 6000, 3400), Color.WHITE)
