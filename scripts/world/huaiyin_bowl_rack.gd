extends Node2D

# Low slatted board. The bowls and the board sort as one piece of furniture.
const INVERTED := preload("res://assets/art_han25d/props/xuchu_bowl.webp")
const UPRIGHT := preload("res://assets/art_han25d/props/zhou_empty.webp")
const U := Vector2(1, 0.5)
const V := Vector2(-1, 0.5)
const TOP := Vector2(0, -23)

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
	for u in [-41, 41]:
		for v in [-11, 11]:
			var foot: Vector2 = U * u + V * v
			draw_line(foot, foot + TOP, Color("412c20"), 6)
			draw_line(foot + Vector2(1, 0), foot + TOP + Vector2(1, 0), Color("8e603b"), 2)
	var a := U * 49
	var b := V * 17
	var lip := Vector2(0, 5)
	draw_colored_polygon(PackedVector2Array([TOP-a+b, TOP+a+b, TOP+a+b+lip, TOP-a+b+lip]), Color("684329"))
	draw_colored_polygon(PackedVector2Array([TOP+a+b, TOP+a-b, TOP+a-b+lip, TOP+a+b+lip]), Color("442f20"))
	for i in 3:
		var p := TOP + V * (i - 1) * 11
		var w := V * 5.5
		draw_colored_polygon(PackedVector2Array([p-a-w,p+a-w,p+a+w,p-a+w]), Color("b88854"))
		draw_line(p-a+w, p+a+w, Color("63422d"), 1.1)
		draw_line(p-a-w, p+a-w, Color("dbb47e"), 0.7)
		for end in [-1, 1]:
			draw_circle(p + U * 42 * end, 1.25, Color("513628"))
