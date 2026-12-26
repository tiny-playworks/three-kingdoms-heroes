class_name CharacterActor
extends Node2D

@export var actor_id: String = ""
@export var display_name: String = ""
@export var sprite_path: String = ""
@export var interact_radius: float = 84.0
@export var sprite_scale: float = 0.56

var sprite: Sprite2D
var name_lbl: Label
var bubble_lbl: Label
var _bob_time: float = 0.0
var is_moving: bool = false

func _ready() -> void:
	sprite = Sprite2D.new()
	if sprite_path != "" and ResourceLoader.exists(sprite_path):
		sprite.texture = load(sprite_path)
	sprite.scale = Vector2(sprite_scale, sprite_scale)
	# Bottom-center pivot so Y-Sort matches character feet!
	sprite.offset = Vector2(0, -92)
	add_child(sprite)

	name_lbl = Label.new()
	name_lbl.text = display_name
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.position = Vector2(-64, -132)
	name_lbl.size = Vector2(128, 22)
	name_lbl.add_theme_font_override("font", UITheme.get_body_font())
	name_lbl.add_theme_font_size_override("font_size", 15)
	name_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84))
	name_lbl.add_theme_color_override("font_outline_color", Color(0.18, 0.10, 0.05, 0.95))
	name_lbl.add_theme_constant_override("outline_size", 4)
	add_child(name_lbl)

	bubble_lbl = Label.new()
	bubble_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bubble_lbl.position = Vector2(-70, -158)
	bubble_lbl.size = Vector2(140, 24)
	bubble_lbl.add_theme_font_override("font", UITheme.get_title_font())
	bubble_lbl.add_theme_font_size_override("font_size", 16)
	bubble_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.30))
	bubble_lbl.add_theme_color_override("font_outline_color", Color(0.32, 0.10, 0.06, 0.95))
	bubble_lbl.add_theme_constant_override("outline_size", 4)
	add_child(bubble_lbl)

func set_bubble(text: String) -> void:
	if bubble_lbl:
		bubble_lbl.text = text

func set_facing(dir_x: float) -> void:
	if sprite and absf(dir_x) > 0.1:
		sprite.flip_h = dir_x < 0.0

func _process(delta: float) -> void:
	_bob_time += delta * (9.0 if is_moving else 2.6)
	if sprite:
		var amp := 3.6 if is_moving else 1.2
		sprite.position.y = -absf(sin(_bob_time)) * amp
		sprite.rotation = sin(_bob_time) * (0.045 if is_moving else 0.0)
