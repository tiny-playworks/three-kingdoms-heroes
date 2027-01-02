extends "res://scripts/world/huaiyin_map.gd"

const Layout := preload("res://scripts/world/valley_layout.gd")

func _point(world: Vector2) -> Vector2:
	if GameState.current_scene == Layout.OUTSIDE:
		return Vector2(225, 168) + (world - Layout.AWAKEN) * 0.111
	return super._point(world)

func _scene_landmarks() -> Array[Dictionary]:
	if GameState.current_scene == Layout.OUTSIDE:
		return [{"name": "观星台", "pos": Layout.SPHERE, "off": Vector2(-20, -14)}]
	var marks: Array[Dictionary] = []
	for it in scene.interactables:
		if it.node != null and is_instance_valid(it.node):
			marks.append({"name": it.node.display_name, "pos": it.pos, "off": Vector2(7, -6)})
		elif it.has("hint"):
			marks.append({"name": String(it.hint), "pos": it.pos, "off": Vector2(7, 8)})
	return marks
