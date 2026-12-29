extends Node2D

# Coordinates are distances along the two 2:1 street axes.
const ORIGIN := Vector2(4250, 575)
const EARTH := preload("res://assets/art_han25d/terrain/loess_dirt.webp")
const VERGE := preload("res://assets/art_han25d/terrain/grass_dirt.webp")
const STONE := preload("res://assets/art_han25d/terrain/gravel.webp")

static func point(u: float, v: float) -> Vector2:
	return ORIGIN + Vector2(u - v, (u + v) * 0.5)

# Both approaches to Gudu return to the open road inside the south gate.
static func gudu_return() -> Vector2:
	return point(2210, 800)

var courtyard := false
var surface_density := 1.0

func _ready() -> void:
	var ground := ShaderMaterial.new()
	ground.shader = preload("res://scripts/world/huaiyin_ground.gdshader")
	ground.set_shader_parameter("courtyard",courtyard)
	ground.set_shader_parameter("surface_density",surface_density)
	ground.set_shader_parameter("earth",EARTH)
	ground.set_shader_parameter("verge",VERGE)
	ground.set_shader_parameter("stone",STONE)
	material = ground

func _draw() -> void:
	draw_rect(Rect2(-560,-330,1120,820) if courtyard else Rect2(1100,-240,6900,3650),Color.WHITE)
