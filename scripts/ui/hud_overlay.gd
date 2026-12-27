class_name HudOverlay
extends CanvasLayer

signal modal_state_changed(is_open: bool)
signal banter_requested
signal mentor_requested(hero_id: String)

var _root: Control
var _top_panel: PanelContainer
var _toolbar: PanelContainer
var _toolbar_allowed: bool = true
var _btn_banter: Button
var _scene_title_lbl: Label
var _virtues_lbl: Label
var _gold_lbl: Label
var _objective_lbl: Label
var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_timer: float = 0.0

var menu_modal: GameMenuModal
var _selected_char_id: String = "lin_qingyun":
	get:
		return menu_modal.selected_char_id if menu_modal != null else _selected_char_id
	set(v):
		_selected_char_id = v
		if menu_modal != null:
			menu_modal.selected_char_id = v

func _ready() -> void:
	layer = 20
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UITheme.get_game_theme()
	add_child(_root)

	_build_top_bar()
	_build_bottom_toolbar()

	menu_modal = GameMenuModal.new()
	menu_modal.closed.connect(func():
		_sync_menu_chrome()
		modal_state_changed.emit(is_modal_open())
	)
	menu_modal.banter_requested.connect(func(): banter_requested.emit())
	menu_modal.mentor_requested.connect(func(hid: String): mentor_requested.emit(hid))
	menu_modal.toast_requested.connect(show_toast)
	_root.add_child(menu_modal)

	_build_toast()

	GameState.state_changed.connect(refresh)
	GameState.toast_requested.connect(show_toast)
	refresh()

func set_scene_title(title: String) -> void:
	if _scene_title_lbl:
		_scene_title_lbl.text = title

func is_modal_open() -> bool:
	return menu_modal != null and menu_modal.visible

func _build_top_bar() -> void:
	_top_panel = PanelContainer.new()
	_top_panel.position = Vector2(16, 12)
	_top_panel.size = Vector2(692, 72)
	_top_panel.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.20, 0.14, 0.09, 0.90), Color(0.84, 0.68, 0.38), 2, 6))
	_root.add_child(_top_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	_top_panel.add_child(vbox)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 14)
	vbox.add_child(row1)

	_scene_title_lbl = Label.new()
	_scene_title_lbl.text = "汝南 · 槐荫镇"
	_scene_title_lbl.add_theme_font_override("font", UITheme.get_title_font())
	_scene_title_lbl.add_theme_font_size_override("font_size", 20)
	_scene_title_lbl.add_theme_color_override("font_color", Color(0.98, 0.88, 0.58))
	row1.add_child(_scene_title_lbl)

	_virtues_lbl = Label.new()
	_virtues_lbl.add_theme_font_size_override("font_size", 15)
	_virtues_lbl.add_theme_color_override("font_color", Color(0.95, 0.90, 0.78))
	row1.add_child(_virtues_lbl)

	_gold_lbl = Label.new()
	_gold_lbl.add_theme_font_size_override("font_size", 15)
	_gold_lbl.add_theme_color_override("font_color", Color(0.98, 0.82, 0.42))
	row1.add_child(_gold_lbl)

	_objective_lbl = Label.new()
	_objective_lbl.add_theme_font_size_override("font_size", 13)
	_objective_lbl.add_theme_color_override("font_color", Color(0.89, 0.84, 0.72))
	_objective_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vbox.add_child(_objective_lbl)

func _build_bottom_toolbar() -> void:
	_toolbar = PanelContainer.new()
	_toolbar.position = Vector2(616, 652)
	_toolbar.size = Vector2(648, 54)
	_toolbar.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.20, 0.14, 0.09, 0.90), Color(0.84, 0.68, 0.38), 2, 6))
	_root.add_child(_toolbar)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 8)
	_toolbar.add_child(hbox)

	_btn_banter = Button.new()
	_btn_banter.text = "同行闲谈"
	_btn_banter.pressed.connect(func():
		AudioManager.play_sfx("click")
		banter_requested.emit()
	)
	hbox.add_child(_btn_banter)

	var btn_menu_main := Button.new()
	btn_menu_main.text = "群侠菜单 [右键]"
	UITheme.style_jade_button(btn_menu_main)
	btn_menu_main.pressed.connect(func():
		AudioManager.play_sfx("click")
		toggle_menu()
	)
	hbox.add_child(btn_menu_main)

	var btn_journal := Button.new()
	btn_journal.text = "纪事 [J]"
	btn_journal.pressed.connect(func():
		AudioManager.play_sfx("click")
		toggle_journal_modal()
	)
	hbox.add_child(btn_journal)

	var btn_save := Button.new()
	btn_save.text = "存盘"
	UITheme.style_crimson_button(btn_save)
	btn_save.pressed.connect(func():
		AudioManager.play_sfx("click")
		open_save_modal("save")
	)
	hbox.add_child(btn_save)

	var btn_load := Button.new()
	btn_load.text = "读档"
	btn_load.pressed.connect(func():
		AudioManager.play_sfx("click")
		open_save_modal("load")
	)
	hbox.add_child(btn_load)

func set_toolbar_visible(v: bool) -> void:
	_toolbar_allowed = v
	_sync_menu_chrome()

func _sync_menu_chrome() -> void:
	var open := is_modal_open()
	if _top_panel:
		_top_panel.visible = not open
	if _toolbar:
		_toolbar.visible = _toolbar_allowed and not open
	if _toast_panel:
		_toast_panel.position = Vector2(373, 4) if open else Vector2(730, 14)

func _build_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.position = Vector2(730, 14)
	_toast_panel.custom_minimum_size = Vector2(534, 40)
	_toast_panel.size = Vector2(534, 40)
	_toast_panel.z_index = 40
	_toast_panel.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.54, 0.19, 0.13, 0.96), Color(0.95, 0.80, 0.45), 2, 6))
	_toast_panel.visible = false
	_root.add_child(_toast_panel)

	_toast_lbl = Label.new()
	_toast_lbl.custom_minimum_size = Vector2(506, 26)
	_toast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_lbl.add_theme_font_size_override("font_size", 15)
	_toast_lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.82))
	_toast_panel.add_child(_toast_lbl)

func show_toast(msg: String) -> void:
	_sync_menu_chrome()
	_toast_lbl.text = msg
	_toast_panel.visible = true
	_toast_timer = 3.2

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_panel.visible = false

func toggle_menu(tab_id: String = "") -> void:
	if menu_modal == null:
		return
	if menu_modal.visible and (tab_id == "" or menu_modal.active_tab == tab_id):
		menu_modal.close_menu()
	else:
		menu_modal.open_menu(tab_id)
		_sync_menu_chrome()
		modal_state_changed.emit(true)

func open_menu_tab(tab_id: String) -> void:
	if menu_modal == null:
		return
	menu_modal.open_menu(tab_id)
	_sync_menu_chrome()
	modal_state_changed.emit(true)

func toggle_party_modal() -> void:
	toggle_menu("status")

func toggle_journal_modal() -> void:
	toggle_menu("journal")

func open_save_modal(p_mode: String) -> void:
	if menu_modal == null:
		return
	menu_modal.set_system_mode(p_mode)
	_sync_menu_chrome()
	modal_state_changed.emit(true)

func close_modals() -> void:
	if menu_modal and menu_modal.visible:
		menu_modal.close_menu()

func refresh() -> void:
	if _virtues_lbl == null:
		return
	_virtues_lbl.text = "【智 %d · 仁 %d · 勇 %d】  同行：%d人" % [
		GameState.wisdom, GameState.benevolence, GameState.courage, GameState.party_order.size()
	]
	_gold_lbl.text = "银两：%d 两" % GameState.gold
	_objective_lbl.text = "当前线索：" + GameState.get_quest_objective()
	if _btn_banter:
		var has_comp := GameState.party_order.size() > 1
		var unseen := has_comp and PartyBanter.has_unseen_banter(GameState, GameState.current_scene)
		_btn_banter.text = "同行闲谈 ●" if unseen else "同行闲谈"
		_btn_banter.disabled = not has_comp
		_btn_banter.tooltip_text = "与同行同伴畅谈（快捷键 T）" if has_comp else "结交同伴后可开启同行闲谈"
	if menu_modal and menu_modal.visible:
		menu_modal.rebuild()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if is_modal_open():
				close_modals()
				get_viewport().set_input_as_handled()
			elif not SceneRouter.is_in_battle and _can_open_menu_now():
				AudioManager.play_sfx("click")
				toggle_menu()
				get_viewport().set_input_as_handled()
		elif event.keycode == KEY_TAB and _can_open_menu_now():
			AudioManager.play_sfx("click")
			toggle_menu()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_J and _can_open_menu_now():
			AudioManager.play_sfx("click")
			toggle_journal_modal()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_T and not is_modal_open() and _can_open_menu_now():
			if GameState.party_order.size() > 1:
				banter_requested.emit()
				get_viewport().set_input_as_handled()

func _can_open_menu_now() -> bool:
	var par := get_parent()
	if par != null:
		if "dialogue" in par and par.dialogue != null and par.dialogue.is_open():
			return false
		if "overview_mode" in par and bool(par.overview_mode):
			return false
	return true
