extends Node2D

# Low slatted board. The bowls and the board sort as one piece of furniture.
const INVERTED := preload("res://assets/art_han25d/props/xuchu_bowl.webp")
const UPRIGHT := preload("res://assets/art_han25d/props/zhou_empty.webp")
const U := Vector2(1, -0.30)
const TOP := Vector2(0, -18)

func _ready() -> void:
	for i in 3:
		var bowl := Sprite2D.new()
		bowl.position = TOP + U * (i - 1) * 31
		bowl.scale = Vector2.ONE * 0.29
		bowl.offset.y = -32
		bowl.texture = INVERTED
		add_child(bowl)

func turn_center(upside_down: bool) -> void:
	var bowl := get_child(1) as Sprite2D
	bowl.texture = INVERTED if upside_down else UPRIGHT
	bowl.region_enabled = not upside_down
	bowl.region_rect = Rect2(96, 0, 96, 80)

func _draw() -> void:
	# Preserve the original rack footprint and bowl anchors, replacing only art.
	draw_texture_rect(preload("res://assets/art_han25d/huaiyin_hd/pottery_drying_rack_muse.webp"),
		Rect2(-66, -60, 132, 88), false)
