extends CanvasLayer

# Draw inside the same logical viewport as the world. Control cursor shapes
# and the editor's embedded window cannot replace this with a system arrow.
var icon := Sprite2D.new()
var kind := ""
var point := Vector2.ZERO
# Hotspots in the SVG's 40-unit design space. Keep the contact point
# independent of resolution, scene camera zoom and the GUI stretch factor.
const SHAPES := {
	"default_hand": ["move", Vector2(2,2)],
	"grab_hand": ["talk", Vector2(4,4)],
	"treasure": ["secret", Vector2(9,9)],
	"pickup": ["grab", Vector2(9,9)],
	"forbidden": ["stop", Vector2(2,2)],
	"inspect": ["look", Vector2(15,15)],
	"door": ["door", Vector2(2,2)],
}
var textures := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 126
	icon.centered = false
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(icon)
	point = get_viewport().get_mouse_position()
	_set_icon("default_hand")
	get_window().mouse_entered.connect(_enter)
	get_window().mouse_exited.connect(_leave)
	get_window().focus_entered.connect(_enter)
	get_window().focus_exited.connect(_leave)
	_enter()

func _enter() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	point = get_viewport().get_mouse_position()
	icon.show()

func _leave() -> void:
	icon.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		if not icon.visible:
			_enter()
		point = event.position

func _process(_delta: float) -> void:
	if not icon.visible:
		return
	icon.position = point
	var control := get_viewport().gui_get_hovered_control()
	if is_instance_valid(Preferences.overlay):
		if control and control.has_method("pointer_kind"):
			_set_icon(control.call("pointer_kind"))
		elif control is BaseButton:
			_set_icon("forbidden" if control.disabled else "grab_hand")
		else:
			_set_icon("default_hand")
		return
	if control and control.mouse_filter == Control.MOUSE_FILTER_STOP:
		if control.has_method("pointer_kind"):
			_set_icon(control.call("pointer_kind"))
		elif control is BaseButton:
			_set_icon("forbidden" if control.disabled else "grab_hand")
		else:
			_set_icon("default_hand")
		return
	var scene := get_tree().current_scene
	if scene and scene.has_method("cursor_at"):
		_set_icon(scene.call("cursor_at",point))
	else:
		_set_icon("default_hand")

func _set_icon(next: String) -> void:
	if kind == next:
		return
	kind = next
	if not textures.has(kind):
		textures[kind] = load("res://assets/art_han25d/cursors/jade_%s.svg" % SHAPES[kind][0])
	icon.texture = textures[kind]
	icon.scale = Vector2.ONE * (40.0 / icon.texture.get_width())
	icon.offset = -Vector2(SHAPES[kind][1]) / icon.scale

# Painted bamboo bundle in the 250 x 196 scroll-table source, excluding the legs and stone.
static func over_scroll(p: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(p,PackedVector2Array([
		Vector2(63,55),Vector2(123,14),Vector2(144,16),Vector2(162,49),
		Vector2(186,59),Vector2(137,101),Vector2(68,73)]))
