extends Control

var _naming_modal: PanelContainer
var _name_input: LineEdit
var _name_err_lbl: Label
var _save_modal: SaveSlotModal
var _btn_cont: Button
var _btn_load_slots: Button
var _recent_lbl: Label

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.get_game_theme()

	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture = load("res://assets/art_han25d/scenes/title_bg_han25d.webp")
	add_child(bg)

	# Real @han_25d_town 8-direction idle sprites (SW)
	var lin_sp := TextureRect.new()
	lin_sp.texture = load("res://assets/art_han25d/chars/lin_qingyun/idle_SW.webp")
	lin_sp.position = Vector2(735, 318)
	lin_sp.size = Vector2(225, 275)
	lin_sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lin_sp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(lin_sp)

	var xu_sp := TextureRect.new()
	xu_sp.texture = load("res://assets/art_han25d/chars/xu_chu/idle_SW.webp")
	xu_sp.position = Vector2(930, 290)
	xu_sp.size = Vector2(265, 305)
	xu_sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	xu_sp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(xu_sp)

	# Left classical wooden/parchment title plaque
	var plaque := PanelContainer.new()
	plaque.position = Vector2(88, 96)
	plaque.size = Vector2(590, 260)
	plaque.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.96, 0.91, 0.80, 0.92), Color(0.45, 0.25, 0.12), 4, 10))
	add_child(plaque)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 10)
	plaque.add_child(pv)

	var main_title := Label.new()
	main_title.text = "三国群侠录"
	main_title.add_theme_font_override("font", UITheme.get_title_font())
	main_title.add_theme_font_size_override("font_size", 64)
	main_title.add_theme_color_override("font_color", Color(0.52, 0.14, 0.09))
	pv.add_child(main_title)

	var sub_title := Label.new()
	sub_title.text = "乱纪寻英  ·  汉末九州游历与时序战棋"
	sub_title.add_theme_font_override("font", UITheme.get_title_font())
	sub_title.add_theme_font_size_override("font_size", 24)
	sub_title.add_theme_color_override("font_color", Color(0.32, 0.21, 0.11))
	pv.add_child(sub_title)

	var desc := Label.new()
	desc.text = "九曜星枢散落汉末九州，随心漫游中原荆吴，以智仁勇结缘乱世英杰，在攻防进退间拨正错乱时序。"
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 16)
	desc.add_theme_color_override("font_color", Color(0.28, 0.20, 0.13))
	pv.add_child(desc)

	# Menu buttons
	var btn_box := VBoxContainer.new()
	btn_box.position = Vector2(96, 367)
	btn_box.size = Vector2(468, 272)
	btn_box.add_theme_constant_override("separation", 10)
	add_child(btn_box)

	var btn_new := Button.new()
	btn_new.text = "启程入世（新开旅途）"
	btn_new.custom_minimum_size = Vector2(0, 50)
	btn_new.add_theme_font_size_override("font_size", 20)
	UITheme.style_crimson_button(btn_new)
	btn_new.pressed.connect(func():
		AudioManager.play_sfx("click")
		open_naming_modal()
	)
	btn_box.add_child(btn_new)

	_btn_cont = Button.new()
	_btn_cont.custom_minimum_size = Vector2(0, 52)
	_btn_cont.add_theme_font_size_override("font_size", 19)
	UITheme.style_jade_button(_btn_cont)
	_btn_cont.pressed.connect(func():
		AudioManager.play_sfx("click")
		SceneRouter.load_saved_scene(-1)
	)
	btn_box.add_child(_btn_cont)

	_recent_lbl = Label.new()
	_recent_lbl.add_theme_font_size_override("font_size", 14)
	_recent_lbl.add_theme_color_override("font_color", Color(0.98, 0.93, 0.78))
	_recent_lbl.add_theme_color_override("font_outline_color", Color(0.14, 0.09, 0.05, 0.94))
	_recent_lbl.add_theme_constant_override("outline_size", 3)
	btn_box.add_child(_recent_lbl)

	_btn_load_slots = Button.new()
	_btn_load_slots.text = "读取档位（自动档 / 手动档 一·二·三）"
	_btn_load_slots.custom_minimum_size = Vector2(0, 46)
	_btn_load_slots.add_theme_font_size_override("font_size", 17)
	_btn_load_slots.pressed.connect(func():
		AudioManager.play_sfx("click")
		open_load_slots_modal()
	)
	btn_box.add_child(_btn_load_slots)

	var btn_quit := Button.new()
	btn_quit.text = "暂别江湖（退出游戏）"
	btn_quit.custom_minimum_size = Vector2(0, 44)
	btn_quit.add_theme_font_size_override("font_size", 17)
	btn_quit.pressed.connect(AudioManager.quit_game)
	btn_box.add_child(btn_quit)

	var more := HBoxContainer.new()
	btn_box.add_child(more)
	btn_box.move_child(more, btn_box.get_child_count()-2)
	for pair in [["系统设置","settings_panel"],["帮助 · 寻英志","codex_panel"]]:
		var button := Button.new()
		button.text = pair[0]
		button.custom_minimum_size.y = 42
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 18)
		button.pressed.connect(func(): Preferences.open_panel(pair[1]))
		more.add_child(button)

	_build_naming_modal()
	_save_modal = SaveSlotModal.new()
	add_child(_save_modal)
	refresh_save_buttons()
	AudioManager.set_soundscape("menu", "town_bgm")

func _input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return
	var modal: Control = _save_modal if _save_modal.visible else _naming_modal
	if not modal.visible:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT or (event.button_index == MOUSE_BUTTON_LEFT and not modal.get_global_rect().has_point(event.position)):
		get_viewport().set_input_as_handled()
		if modal == _save_modal:
			_save_modal.close_modal()
		else:
			_naming_modal.hide()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == Preferences.keys.book and not _naming_modal.visible and not _save_modal.visible:
		get_viewport().set_input_as_handled()
		Preferences.open_panel("codex_panel")

func refresh_save_buttons() -> void:
	var recent: Dictionary = GameState.get_most_recent_slot()
	var has_any := not recent.is_empty() or GameState.has_save_file()
	_btn_cont.disabled = not has_any
	_btn_load_slots.disabled = not has_any
	if not recent.is_empty():
		_btn_cont.text = "继续游历（%s · %s）" % [String(recent["player_name"]), String(recent["scene_title"])]
		_recent_lbl.text = "最近纪要：%s ｜ %s ｜ %s" % [
			String(recent["label"]),
			String(recent.get("faction_summary", "")),
			String(recent.get("saved_at", ""))
		]
	elif GameState.has_save_file():
		_btn_cont.text = "继续游历（读取已有纪要）"
		_recent_lbl.text = "检测到已有游历存档，点击继续。"
	else:
		_btn_cont.text = "继续游历（暂无存档）"
		_recent_lbl.text = "尚未保存旅途；完成关键事件后自动档亦将独立记录。"

func open_load_slots_modal() -> void:
	_naming_modal.visible = false
	if _save_modal:
		_save_modal.open_modal("load")

func _build_naming_modal() -> void:
	_naming_modal = PanelContainer.new()
	_naming_modal.position = Vector2(350, 175)
	_naming_modal.size = Vector2(580, 340)
	_naming_modal.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.96, 0.91, 0.80, 0.98), Color(0.45, 0.24, 0.12), 4, 10))
	_naming_modal.visible = false
	add_child(_naming_modal)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	_naming_modal.add_child(vb)

	var title := Label.new()
	title.text = "名帖登籍 · 请为主角赐名"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", UITheme.get_title_font())
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.50, 0.15, 0.10))
	vb.add_child(title)

	var hint := Label.new()
	hint.text = "请为游历汉末的主角赐下侠名（1–8 字，支持中文；留用或改写「林青云」皆可）："
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 16)
	vb.add_child(hint)

	_name_input = LineEdit.new()
	_name_input.text = GameState.DEFAULT_PLAYER_NAME
	_name_input.placeholder_text = "请输入 1–8 字中文或自定义姓名……"
	_name_input.max_length = 12
	_name_input.custom_minimum_size = Vector2(0, 48)
	_name_input.add_theme_font_override("font", UITheme.get_body_font())
	_name_input.add_theme_font_size_override("font_size", 22)
	_name_input.add_theme_color_override("font_color", Color(0.18, 0.11, 0.06))
	_name_input.add_theme_stylebox_override("normal", UITheme.make_scroll_panel(Color(0.99, 0.97, 0.91), Color(0.55, 0.36, 0.18), 2, 5))
	_name_input.text_changed.connect(func(_t): _name_err_lbl.text = "")
	_name_input.text_submitted.connect(func(_t): confirm_start_new_game())
	vb.add_child(_name_input)

	_name_err_lbl = Label.new()
	_name_err_lbl.text = ""
	_name_err_lbl.add_theme_font_size_override("font_size", 15)
	_name_err_lbl.add_theme_color_override("font_color", Color(0.76, 0.15, 0.12))
	vb.add_child(_name_err_lbl)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)

	var btn_def := Button.new()
	btn_def.text = "默认名「林青云」"
	btn_def.pressed.connect(func():
		AudioManager.play_sfx("click")
		set_name_text(GameState.DEFAULT_PLAYER_NAME)
	)
	row.add_child(btn_def)

	var btn_ok := Button.new()
	btn_ok.text = "确认入世"
	btn_ok.custom_minimum_size = Vector2(150, 46)
	UITheme.style_crimson_button(btn_ok)
	btn_ok.pressed.connect(func(): confirm_start_new_game())
	row.add_child(btn_ok)

	var btn_cancel := Button.new()
	btn_cancel.text = "返回"
	btn_cancel.pressed.connect(func():
		AudioManager.play_sfx("click")
		_name_err_lbl.text = ""
		_naming_modal.visible = false
	)
	row.add_child(btn_cancel)

func set_name_text(raw: String) -> void:
	_name_input.text = raw
	# Always clear stale validation error when text is set programmatically or via preset button
	_name_err_lbl.text = ""

func open_naming_modal() -> void:
	_name_err_lbl.text = ""
	_naming_modal.visible = true
	_name_input.grab_focus()
	_name_input.caret_column = _name_input.text.length()

func confirm_start_new_game(go_direct_to_town: bool = false) -> bool:
	var res := GameState.validate_player_name(_name_input.text)
	if not bool(res["ok"]):
		_name_err_lbl.text = String(res["error"])
		return false
	_name_err_lbl.text = ""
	AudioManager.play_sfx("click")
	if go_direct_to_town:
		GameState.reset_new_game(String(res["name"]), false)
		SceneRouter.go_to("huaiyin_town", Vector2(930, 650))
	else:
		GameState.reset_new_game(String(res["name"]), true)
		SceneRouter.go_to("opening_sequence")
	return true
