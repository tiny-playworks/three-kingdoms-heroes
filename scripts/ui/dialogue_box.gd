class_name DialogueBox
extends CanvasLayer

signal dialogue_opened
signal line_shown(entry: Dictionary)
signal dialogue_finished
signal choice_selected(choice_id: String)

var _root: Control
var _panel: PanelContainer
var _portrait: TextureRect
var _name_label: Label
var _title_label: Label
var _text_label: RichTextLabel
const PAGE_SIZE := 5
const HuaiyinResidentArt := preload("res://scripts/world/huaiyin_resident_art.gd")
var _choices_box: VBoxContainer
var _choices_scroll: ScrollContainer
var _pager: HBoxContainer
var _prev: Button
var _next: Button
var _page_label: Label
var _page := 0
var _cancel_id := ""
var _continue_hint: Label
var speaker_position: Callable
var _bubble := false
var _dimmer: ColorRect
var _tail: Polygon2D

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
	_dimmer = dimmer
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.06, 0.04, 0.02, 0.28)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	dimmer.gui_input.connect(_on_backdrop_input)
	_root.add_child(dimmer)
	_tail = Polygon2D.new()
	_tail.color = Color("253640")
	_tail.hide()
	_root.add_child(_tail)

	# Bottom classical scroll dialogue frame
	_panel = PanelContainer.new()
	_panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_panel.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.96, 0.91, 0.80, 0.98), Color(0.42, 0.25, 0.12), 4, 8))
	_root.add_child(_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)
	_panel.add_child(hbox)

	var port_frame := PanelContainer.new()
	port_frame.custom_minimum_size = Vector2(124, 124)
	port_frame.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.24, 0.16, 0.10), Color(0.84, 0.67, 0.35), 3, 8))
	hbox.add_child(port_frame)

	_portrait = TextureRect.new()
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.custom_minimum_size = Vector2(108, 108)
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
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.clip_text = true
	_title_label.add_theme_font_size_override("font_size", 16)
	_title_label.add_theme_color_override("font_color", Color(0.48, 0.32, 0.18))
	header.add_child(_title_label)

	_text_label = RichTextLabel.new()
	_text_label.bbcode_enabled = true
	_text_label.fit_content = false
	_text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text_label.add_theme_font_override("normal_font", UITheme.get_body_font())
	_text_label.add_theme_font_size_override("normal_font_size", 18)
	_text_label.add_theme_color_override("default_color", Color(0.20, 0.13, 0.08))
	_text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_text_label)

	_continue_hint = Label.new()
	_continue_hint.text = "点击或按【空格/回车】继续 ▸"
	_continue_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_continue_hint.add_theme_font_size_override("font_size", 14)
	_continue_hint.add_theme_color_override("font_color", Color(0.55, 0.32, 0.16))
	vbox.add_child(_continue_hint)

	# Leave the speaker, body and prompt unobscured at the 1280×720 design size.
	_choices_scroll = ScrollContainer.new()

	_choices_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_choices_scroll.follow_focus = true
	_choices_scroll.visible = false
	_root.add_child(_choices_scroll)
	_choices_box = VBoxContainer.new()
	_choices_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choices_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_choices_box.alignment = BoxContainer.ALIGNMENT_END
	_choices_box.add_theme_constant_override("separation", 3)
	_choices_scroll.add_child(_choices_box)

	_pager = HBoxContainer.new()

	_pager.alignment = BoxContainer.ALIGNMENT_CENTER
	_pager.visible = false
	_root.add_child(_pager)
	_prev = _page_button("◀ 上一页", -1)
	_page_label = Label.new()
	_page_label.custom_minimum_size.x = 116
	_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page_label.add_theme_color_override("font_color", Color(1, 0.93, 0.74))
	_page_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_page_label.add_theme_constant_override("outline_size", 5)
	_pager.add_child(_page_label)
	_next = _page_button("下一页 ▶", 1)

func _page_button(caption: String, delta: int) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.x = 132
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(func(): _show_page(_page + delta))
	_pager.add_child(button)
	return button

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

func _layout_entry() -> void:
	var body := _text_label.get_parsed_text()
	if speaker_position.is_valid():
		_set_bubble(body.length() <= 90 and body.count("\n") < 3 and not _pager.visible)
		if _bubble:
			var width := clampf(80 + body.length() * 14, 318, 438)
			var lines := ceili(body.length() / floorf((width - 32) / 18)) + body.count("\n")
			_panel.size = Vector2(width, 94 + maxi(1, lines) * 27)
			_choices_scroll.size = Vector2(width, minf(256, _choices_box.get_child_count() * 47))
			_place_bubble()
			return
	var width := clampf(550 + body.length() * 3, 660, 880)
	var height := clampf(112 + ceili(body.length() / floorf((width - 192) / 18)) * 26, 164, 274)
	_panel.size = Vector2(width, height)
	_panel.position = Vector2((1280 - width) / 2, 692 - _panel.size.y)
	_pager.size = Vector2(width, 36)
	_pager.position = _panel.position - Vector2(0, 44)
	var longest := 0
	for btn in _choices_box.get_children():
		longest = maxi(longest, btn.text.length())
	var w := clampf(80 + longest * 16, 264, 644)
	var edge := _pager.position.y if _pager.visible else _panel.position.y
	_choices_scroll.size = Vector2(w, minf(312, edge - 76))
	_choices_scroll.position = Vector2(_panel.position.x + width - w, edge - _choices_scroll.size.y - 8)

func _set_bubble(enabled: bool) -> void:
	_bubble = enabled
	_tail.visible = enabled
	_portrait.get_parent().visible = not enabled and _portrait.visible
	_dimmer.color.a = 0.05 if enabled else 0.28
	if not enabled:
		_panel.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.96, 0.91, 0.80, 0.98), Color(0.42, 0.25, 0.12), 4, 8))
		_text_label.add_theme_color_override("default_color", Color("332114"))
		_title_label.add_theme_color_override("font_color", Color("7a522e"))
		_continue_hint.add_theme_color_override("font_color", Color("8c5229"))
		return
	var paper := UITheme.make_wood_panel(Color("1d303bfa"), Color("c8b589"), 2)
	paper.set_corner_radius_all(10)
	_panel.add_theme_stylebox_override("panel", paper)
	_text_label.add_theme_color_override("default_color", Color("fff2d8"))
	_title_label.add_theme_color_override("font_color", Color("d4c5a6"))
	_continue_hint.add_theme_color_override("font_color", Color("a6ccc8"))
	_continue_hint.text = "空格 / 点击  ▸" if not _waiting_choice else "↑↓ 选择　回车确认" + ("　Esc 返回" if _cancel_id != "" else "")
	for btn in _choices_box.get_children():
		btn.add_theme_stylebox_override("normal", UITheme.make_wood_panel(Color("21333af7"), Color("988862"), 1))
		btn.add_theme_stylebox_override("hover", UITheme.make_wood_panel(Color("315350"), Color("ffda8a"), 2))
		btn.add_theme_color_override("font_color", Color("fff2d8"))
		btn.add_theme_color_override("font_hover_color", Color("ffeaab"))
		btn.add_theme_color_override("font_focus_color", Color("ffeaab"))

func _process(_delta: float) -> void:
	if _active and _bubble:
		_place_bubble()

func _place_bubble() -> void:
	var head: Vector2 = speaker_position.call(_name_label.text)
	var hero: Vector2 = speaker_position.call(GameState.get_protagonist_name())
	var extent := _panel.size
	if _waiting_choice:
		extent.y += _choices_scroll.size.y + 5
	var partner: Vector2 = speaker_position.call("") if head == hero else hero
	var right := head.x >= partner.x
	if head.x + extent.x + 78 > 1280:
		right = false
	elif head.x - extent.x - 78 < 0:
		right = true
	var x := head.x + 59 if right else head.x - 59 - extent.x
	# During a handover the speaker and recipient share the centre of the shot.
	# Keep the whole strip clear, including when the recipient is speaking.
	if _lines[_index].has("letter_beat"):
		_panel.position = Vector2(x, 696 - extent.y).clamp(Vector2(14,14), Vector2(1266,706)-extent)
		_tail.visible = false
		return
	_panel.position = Vector2(x, head.y - 32).clamp(Vector2(14, 14), Vector2(1266, 706) - extent)
	_choices_scroll.position = _panel.position + Vector2(0, _panel.size.y + 5)
	var base := _panel.position + Vector2(2 if right else _panel.size.x - 2, clampf(head.y + 15 - _panel.position.y, 19, _panel.size.y - 19))
	_tail.polygon = PackedVector2Array([base - Vector2(0, 10), base + Vector2(-22 if right else 22, 4), base + Vector2(0, 9)])

static func player_line(words: String) -> Dictionary:
	return {"speaker": "{player_name}", "portrait": "res://assets/art_han25d/portraits/lin_qingyun.webp", "text": words}

# Resolve only the exact raw speaker, not arbitrary text or the formatted
# protagonist name. Explicit authored portraits still take precedence.
static func portrait_for_entry(entry: Dictionary) -> String:
	var explicit := String(entry.get("portrait", ""))
	return explicit if not explicit.is_empty() else HuaiyinResidentArt.portrait_for_speaker(String(entry.get("speaker", "")))

func _show_current() -> void:
	for c in _choices_box.get_children():
		_choices_box.remove_child(c)
		c.queue_free()
	_choices_scroll.visible = false
	_pager.visible = false
	_cancel_id = ""
	_waiting_choice = false

	var entry: Dictionary = _lines[_index]
	line_shown.emit(entry)
	if entry.has("quote"):
		TradeSystem.remember_quote(GameState,entry.quote,TradeSystem.get_city_export_id(entry.quote),true)
	_name_label.text = GameState.format_text(String(entry.get("speaker", "旁白")))
	if not entry.get("memory_only",false) and entry.get("speaker","") != "{player_name}":
		for id in ["nanhua","yuji","zuoci","xu_chu","guojia","xunyu","guanyu","zhaoyun","ganning","lusu","lumeng"]:
			var speaker := String({"nanhua":"南华","yuji":"于吉","zuoci":"左慈"}.get(id,DataRegistry.get_party_template(id).get("name","")))
			if not speaker.is_empty() and speaker in _name_label.text:
				GameState.met(id)
	_title_label.text = GameState.format_text(String(entry.get("title", "")))
	_text_label.text = GameState.format_text(String(entry.get("text", "")))
	var port_path := portrait_for_entry(entry)
	if port_path != "" and ResourceLoader.exists(port_path):
		_portrait.texture = load(port_path)
		_portrait.visible = true
	else:
		_portrait.texture = null
		_portrait.visible = false

	_portrait.get_parent().visible = _portrait.visible
	var choices: Array = entry.get("choices", [])
	if not choices.is_empty():
		_waiting_choice = true
		_choices_scroll.visible = true
		for ch in choices:
			var btn := Button.new()
			btn.custom_minimum_size = Vector2(0, 34)
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			var focus_style := StyleBoxFlat.new()
			focus_style.draw_center = false
			focus_style.border_color = Color(1, 0.88, 0.48)
			focus_style.set_border_width_all(3)
			focus_style.set_corner_radius_all(5)
			btn.add_theme_stylebox_override("focus", focus_style)
			btn.text = GameState.format_text(String(ch.get("label", "选择")))
			btn.add_theme_font_size_override("font_size", 16)
			var style_tag := String(ch.get("style", ""))
			if style_tag == "crimson":
				UITheme.style_crimson_button(btn)
			elif style_tag == "jade":
				UITheme.style_jade_button(btn)
			var cid := String(ch.get("id", ""))
			# Only explicit leave actions can be cancelled. Never bypass a forced choice.
			if cid.ends_with("_leave") or cid.ends_with("_cancel") or cid in ["leave", "cv_close", "trade_close", "route_wait", "town_gudu_back"]:
				_cancel_id = cid
			btn.set_meta("choice_id", cid)
			btn.pressed.connect(_choose.bind(cid))
			_choices_box.add_child(btn)
		_continue_hint.text = "↑↓ 选择　回车确认"
		if choices.size() > PAGE_SIZE:
			_continue_hint.text += "　←→ / 滚轮翻页"
		if _cancel_id != "":
			_continue_hint.text += "　右键 / Esc 返回"
		_show_page(0)
	else:
		_continue_hint.text = "点击或按【空格/回车】继续 ▸"
	_layout_entry()
	if _bubble and not _text_label.text.contains("["):
		var marked := _text_label.text
		for word in ["古渡", "醉月酒肆", "百工药肆", "周伯", "许褚", "五只碗", "五个人", "铁爪熊", "陈年药酒", "盐铁密账", "紫苏子", "石龛", "罗婆婆", "陶青", "粮车"]:
			marked = marked.replace(word, "[color=#ffd17c]" + word + "[/color]")
		_text_label.text = marked
	_fit_text.call_deferred()

func _fit_text() -> void:
	# Keep long event lines readable even when a formatted name wraps.
	if _active and _text_label.get_content_height() > _text_label.size.y:
		var extra := minf((350 if _bubble else 298) - _panel.size.y, _text_label.get_content_height() - _text_label.size.y + 8)
		if extra > 0:
			_panel.position.y -= extra
			_panel.size.y += extra
			_pager.position.y -= extra
			_choices_scroll.position.y -= extra

func _choose(cid: String) -> void:
	if not _waiting_choice:
		return
	AudioManager.play_sfx("page")
	# Informational topics stay in this conversation. Only explicit game choices
	# reach the scene's trade, quest and reward handlers.
	var entry: Dictionary = _lines[_index]
	for topic in entry.get("choices", []):
		if topic.id != cid or not topic.has("reply"):
			continue
		var reply := entry.duplicate()
		reply.erase("choices")
		reply.text = topic.reply
		if topic.has("quote"):
			reply.quote = topic.quote
		var follow := entry.duplicate(true)
		follow.text = "还想问些什么？"
		follow.choices = topic.get("options", entry.choices).duplicate(true)
		for option in follow.choices:
			if option.id == cid and not String(option.label).begins_with("已问"):
				option.label = "已问 · " + option.label
		var next := [player_line(topic.ask), reply]
		if not follow.choices.is_empty():
			next.append(follow)
		next.append_array(_lines.slice(_index + 1))
		start_dialogue(next)
		return
	_close()
	choice_selected.emit(cid)

func _show_page(page: int, focus_last := false) -> void:
	var count := _choices_box.get_child_count()
	var pages := ceili(float(count) / PAGE_SIZE)
	_page = clampi(page, 0, pages - 1)
	var first := _page * PAGE_SIZE
	var last := mini(first + PAGE_SIZE, count) - 1
	for i in count:
		_choices_box.get_child(i).visible = i >= first and i <= last
	_pager.visible = pages > 1
	_prev.disabled = _page == 0
	_next.disabled = _page == pages - 1
	_page_label.text = "第 %d / %d 页" % [_page + 1, pages]
	_choices_scroll.scroll_vertical = 0
	_choices_box.get_child(last if focus_last else first).grab_focus()

func _input(event: InputEvent) -> void:
	if _active and not _waiting_choice and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		# Finish plain speech without skipping a pending decision or its consequences.
		get_viewport().set_input_as_handled()
		while _index + 1 < _lines.size() and not _waiting_choice:
			advance()
		if not _waiting_choice:
			advance()
		return
	if not _waiting_choice or not event.is_pressed():
		return
	var key := KEY_NONE
	if event is InputEventKey:
		key = Preferences.direction(event.keycode)
		if event.echo and key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			get_viewport().set_input_as_handled()
			return
	elif event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_RIGHT: key = KEY_ESCAPE
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if _choices_scroll.get_v_scroll_bar().visible:
					return
				key = KEY_LEFT if event.button_index == MOUSE_BUTTON_WHEEL_UP else KEY_RIGHT
	# Confirming an encounter can detach this dialogue in the signal callback.
	var viewport := get_viewport()
	var focus := viewport.gui_get_focus_owner()
	var index := focus.get_index() if focus != null and focus.get_parent() == _choices_box else _page * PAGE_SIZE
	match key:
		KEY_UP, KEY_DOWN, KEY_W, KEY_S, KEY_HOME, KEY_END:
			var count := _choices_box.get_child_count()
			index = posmod(index + (-1 if key in [KEY_UP, KEY_W] else 1), count)
			if key == KEY_HOME: index = 0
			if key == KEY_END: index = count - 1
			if index / PAGE_SIZE != _page:
				_show_page(index / PAGE_SIZE, index % PAGE_SIZE != 0)
			_choices_box.get_child(index).grab_focus()
		KEY_LEFT, KEY_PAGEUP: _show_page(_page - 1)
		KEY_RIGHT, KEY_PAGEDOWN: _show_page(_page + 1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: _choices_box.get_child(index).pressed.emit()
		KEY_ESCAPE:
			if _cancel_id != "":
				_choose(_cancel_id)
		_: return
	viewport.set_input_as_handled()

func advance() -> void:
	if not _active or _waiting_choice:
		return
	AudioManager.play_sfx("page")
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
			get_viewport().set_input_as_handled()
			advance()
