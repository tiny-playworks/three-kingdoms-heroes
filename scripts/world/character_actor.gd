class_name CharacterActor
extends Node2D

@export var actor_id: String = ""
@export var display_name: String = ""
@export var sprite_path: String = ""
@export var interact_radius: float = 84.0
@export var sprite_scale: float = 0.50
@export var initial_dir: String = "SE"

var visual: DirectionalSprite2D
var name_lbl: Label
var bubble_lbl: Label
var is_moving: bool = false
var _weapon_id := ""

func _ready() -> void:
	visual = DirectionalSprite2D.new()
	add_child(visual)
	visual.setup_character(actor_id, sprite_path, sprite_scale)
	visual.set_direction(initial_dir)
	if actor_id == GameState.PROTAGONIST_ID:
		_weapon_id = GameState.party.get(actor_id,{}).get("weapon","")
		GameState.state_changed.connect(_refresh_weapon)

	var label_y := -128.0 if visual.asset_tier == "real_han25d" else -112.0
	name_lbl = Label.new()
	name_lbl.text = display_name
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.position = Vector2(-64, label_y)
	name_lbl.size = Vector2(128, 22)
	name_lbl.add_theme_font_override("font", UITheme.get_body_font())
	name_lbl.add_theme_font_size_override("font_size", 14)
	name_lbl.add_theme_color_override("font_color", Color(0.99, 0.96, 0.86))
	name_lbl.add_theme_color_override("font_outline_color", Color(0.18, 0.12, 0.07, 0.92))
	name_lbl.add_theme_constant_override("outline_size", 3)
	add_child(name_lbl)

	bubble_lbl = Label.new()
	bubble_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bubble_lbl.position = Vector2(-72, label_y - 24.0)
	bubble_lbl.size = Vector2(144, 24)
	bubble_lbl.add_theme_font_override("font", UITheme.get_title_font())
	bubble_lbl.add_theme_font_size_override("font_size", 15)
	bubble_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	bubble_lbl.add_theme_color_override("font_outline_color", Color(0.32, 0.12, 0.06, 0.94))
	bubble_lbl.add_theme_constant_override("outline_size", 3)
	add_child(bubble_lbl)

func _refresh_weapon() -> void:
	if not GameState.party.has(actor_id):
		return
	if _weapon_id != GameState.party[actor_id].weapon:
		_weapon_id = GameState.party[actor_id].weapon
		visual.setup_character(actor_id, sprite_path, visual.sprite_scale)

func set_bubble(text: String) -> void:
	if bubble_lbl:
		bubble_lbl.text = text

func set_facing_vec(vec: Vector2) -> void:
	if visual:
		visual.set_facing_vector(vec)

func set_facing_dir(dir8: String) -> void:
	if visual:
		visual.set_direction(dir8)

func set_moving(moving: bool) -> void:
	is_moving = moving
	if visual:
		visual.set_anim_state("walk" if moving else "idle")
