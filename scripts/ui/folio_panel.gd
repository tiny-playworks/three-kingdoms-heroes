extends Control

# Common viewport-adaptive ink-jade frame for standalone overlays (Settings, Codex).
var page: VBoxContainer
var _cover: PanelContainer

func frame(title: String, bounds: Rect2 = Rect2()) -> HBoxContainer:
	theme = UITheme.get_game_theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var veil := ColorRect.new()
	veil.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			veil.accept_event()
			Preferences.close_panel()
	)
	veil.color = Color("0a110fc4")
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(veil)
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	_cover = PanelContainer.new()
	_cover.set_anchors_preset(PRESET_FULL_RECT)
	var pad_x := 44 if bounds.size.x > 1100.0 or bounds.size.x <= 0.0 else 96
	var pad_y := 28 if bounds.size.y > 620.0 or bounds.size.y <= 0.0 else 44
	_cover.offset_left = pad_x
	_cover.offset_right = -pad_x
	_cover.offset_top = pad_y
	_cover.offset_bottom = -pad_y
	_cover.clip_contents = true
	_cover.mouse_filter = Control.MOUSE_FILTER_STOP
	_cover.add_theme_stylebox_override("panel", UITheme.make_ink_frame(0, 0))
	add_child(_cover)

	var ltex := UITheme.get_ui_texture(UITheme.TEX_LACQUER_PATH)
	if ltex != null:
		var bg := TextureRect.new()
		bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		bg.texture = ltex
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_SCALE
		bg.modulate = Color("d5e0dce8")
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cover.add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	_cover.add_child(margin)

	page = VBoxContainer.new()
	page.size_flags_horizontal = SIZE_EXPAND_FILL
	page.size_flags_vertical = SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 10)
	margin.add_child(page)

	var head := row(page)
	var mark := label(head, title, 26, "d4ba7e")
	mark.add_theme_font_override("font", UITheme.get_title_font())
	mark.size_flags_horizontal = SIZE_EXPAND_FILL
	var close_b := button(head, "返回 [Esc]", Preferences.close_panel, 108)
	UITheme.style_dark_button(close_b)

	var sep := HSeparator.new()
	sep.add_theme_stylebox_override("separator", UITheme.make_ink_rule(true))
	sep.add_theme_constant_override("separation", 4)
	page.add_child(sep)
	return head

func label(parent: Node, words: String, px := 16, color := "e9dec4") -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", Color(color))
	l.text = words
	parent.add_child(l)
	return l

func row(parent: Node, gap := 9) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", gap)
	parent.add_child(r)
	return r

func button(parent: Node, words: String, fn: Callable, w := 0, active := false) -> Button:
	var b := Button.new()
	b.text = words
	b.custom_minimum_size = Vector2(w, 34)
	b.focus_mode = FOCUS_NONE
	b.add_theme_font_size_override("font_size", 15)
	if active:
		UITheme.style_bronze_primary(b)
	else:
		UITheme.style_dark_button(b)
	b.pressed.connect(fn)
	parent.add_child(b)
	return b

func paper(parent: Node, expand := true) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.make_textured_parchment(22, 16))
	if expand:
		p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.size_flags_vertical = SIZE_EXPAND_FILL
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 9)
	p.add_child(v)
	return v

func dark_panel(parent: Node, expand := true, pad_x := 16, pad_y := 12) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("182320ee"), Color(UITheme.COL_BRONZE, 0.50), pad_x, pad_y, 1))
	if expand:
		p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.size_flags_vertical = SIZE_EXPAND_FILL
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	return v

func clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _input(event: InputEvent) -> void:
	if (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT):
		get_viewport().set_input_as_handled()
		Preferences.close_panel()
