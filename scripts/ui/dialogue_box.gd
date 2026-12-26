class_name DialogueBox
extends CanvasLayer

signal dialogue_opened
signal dialogue_finished
signal choice_selected(choice_id: String)

var _root: Control
var _panel: PanelContainer
var _portrait: TextureRect
var _name_label: Label
var _title_label: Label
var _text_label: RichTextLabel
var _choices_box: VBoxContainer
var _continue_hint: Label

var _lines: Array = []
var _index: int = 0
var _active: bool = false
var _waiting_choice: bool = false

func _ready() -> void:
	layer = 30
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.get_game_theme()
	_root.visible = false
	add_child(_root)

	var dimmer := ColorRect.new()
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.06, 0.04, 0.02, 0.28)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	dimmer.gui_input.connect(_on_backdrop_input)
	_root.add_child(dimmer)

	# Bottom classical scroll dialogue frame
	_panel = PanelContainer.new()
	_panel.position = Vector2(76, 466)
	_panel.size = Vector2(1128, 224)
	_panel.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.96, 0.91, 0.80, 0.98), Color(0.42, 0.25, 0.12), 4, 8))
	_root.add_child(_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)
	_panel.add_child(hbox)

	var port_frame := PanelContainer.new()
	port_frame.custom_minimum_size = Vector2(176, 176)
	port_frame.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.24, 0.16, 0.10), Color(0.84, 0.67, 0.35), 3, 8))
	hbox.add_child(port_frame)

	_portrait = TextureRect.new()
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.custom_minimum_size = Vector2(154, 154)
	port_frame.add_child(_portrait)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 8)
	hbox.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	vbox.add_child(header)

	var name_plate := PanelContainer.new()
	name_plate.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.54, 0.18, 0.13), Color(0.92, 0.76, 0.42), 2, 4))
	header.add_child(name_plate)

	_name_label = Label.new()
	_name_label.add_theme_font_override("font", UITheme.get_title_font())
	_name_label.add_theme_font_size_override("font_size", 22)
	_name_label.add_theme_color_override("font_color", Color(0.99, 0.93, 0.78))
	name_plate.add_child(_name_label)

	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 16)
	_title_label.add_theme_color_override("font_color", Color(0.48, 0.32, 0.18))
	header.add_child(_title_label)

	_text_label = RichTextLabel.new()
	_text_label.bbcode_enabled = true
	_text_label.fit_content = false
	_text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text_label.add_theme_font_override("normal_font", UITheme.get_body_font())
	_text_label.add_theme_font_size_override("normal_font_size", 20)
	_text_label.add_theme_color_override("default_color", Color(0.20, 0.13, 0.08))
	_text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_text_label)

	_continue_hint = Label.new()
	_continue_hint.text = "点击或按【空格/回车】继续 ▸"
	_continue_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_continue_hint.add_theme_font_size_override("font_size", 14)
	_continue_hint.add_theme_color_override("font_color", Color(0.55, 0.32, 0.16))
	vbox.add_child(_continue_hint)

	# Choices container floating nicely above the dialogue box
	_choices_box = VBoxContainer.new()
	_choices_box.position = Vector2(260, 210)
	_choices_box.size = Vector2(760, 230)
	_choices_box.alignment = BoxContainer.ALIGNMENT_END
	_choices_box.add_theme_constant_override("separation", 10)
	_choices_box.visible = false
	_root.add_child(_choices_box)

func is_open() -> bool:
	return _active

func start_dialogue(lines: Array) -> void:
	if lines.is_empty():
		return
	_lines = lines
	_index = 0
	_active = true
	_waiting_choice = false
	_root.visible = true
	dialogue_opened.emit()
	_show_current()

func _show_current() -> void:
	for c in _choices_box.get_children():
		c.queue_free()
	_choices_box.visible = false
	_waiting_choice = false

	var entry: Dictionary = _lines[_index]
	_name_label.text = GameState.format_text(String(entry.get("speaker", "旁白")))
	_title_label.text = GameState.format_text(String(entry.get("title", "")))
	_text_label.text = GameState.format_text(String(entry.get("text", "")))
	var port_path := String(entry.get("portrait", ""))
	if port_path != "" and ResourceLoader.exists(port_path):
		_portrait.texture = load(port_path)
		_portrait.visible = true
	else:
		_portrait.visible = false

	var choices: Array = entry.get("choices", [])
	if not choices.is_empty():
		_waiting_choice = true
		_continue_hint.text = "请择一而行"
		_choices_box.visible = true
		for ch in choices:
			var btn := Button.new()
			btn.custom_minimum_size = Vector2(0, 48)
			btn.text = GameState.format_text(String(ch.get("label", "选择")))
			btn.add_theme_font_size_override("font_size", 19)
			var style_tag := String(ch.get("style", ""))
			if style_tag == "crimson":
				UITheme.style_crimson_button(btn)
			elif style_tag == "jade":
				UITheme.style_jade_button(btn)
			var cid := String(ch.get("id", ""))
			btn.pressed.connect(func():
				AudioManager.play_sfx("click")
				_close()
				choice_selected.emit(cid)
			)
			_choices_box.add_child(btn)
	else:
		_continue_hint.text = "点击或按【空格/回车】继续 ▸"

func advance() -> void:
	if not _active or _waiting_choice:
		return
	AudioManager.play_sfx("click")
	_index += 1
	if _index >= _lines.size():
		_close()
		dialogue_finished.emit()
	else:
		_show_current()

func _close() -> void:
	_active = false
	_waiting_choice = false
	_root.visible = false

func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance()

func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and event.keycode == KEY_SPACE):
		if not _waiting_choice:
			advance()
			get_viewport().set_input_as_handled()
