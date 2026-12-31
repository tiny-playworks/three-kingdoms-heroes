extends Control

# Common frame for the title and in-game editions.
var page: VBoxContainer

func frame(title: String, bounds: Rect2) -> HBoxContainer:
	theme = UITheme.get_game_theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var veil := ColorRect.new()
	veil.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			veil.accept_event()
			Preferences.close_panel()
	)
	veil.color = Color("100e0ac9")
	add_child(veil)
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var cover := PanelContainer.new()
	cover.add_theme_stylebox_override("panel", UITheme.make_book_frame())
	cover.position = bounds.position
	cover.size = bounds.size
	add_child(cover)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation",9)
	cover.add_child(page)
	var head := row(page)
	var mark := label(head, title, 27, "f7dca1")
	mark.add_theme_font_override("font",UITheme.get_title_font())
	mark.size_flags_horizontal = SIZE_EXPAND_FILL
	button(head,"合卷",Preferences.close_panel,92)
	return head

func label(parent: Node, words: String, px := 18, color := "362617") -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",Color(color))
	l.text = words
	parent.add_child(l)
	return l

func row(parent: Node, gap := 9) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation",gap)
	parent.add_child(r)
	return r

func button(parent: Node, words: String, fn: Callable, w := 0, active := false) -> Button:
	var b := Button.new()
	b.text = words
	b.custom_minimum_size = Vector2(w,34)
	b.focus_mode = FOCUS_NONE
	b.add_theme_font_size_override("font_size",17)
	if active:
		UITheme.style_crimson_button(b)
	b.pressed.connect(fn)
	parent.add_child(b)
	return b

func paper(parent: Node, expand := true) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.make_parchment_folio(20,15))
	if expand:
		p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.size_flags_vertical = SIZE_EXPAND_FILL
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation",9)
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
