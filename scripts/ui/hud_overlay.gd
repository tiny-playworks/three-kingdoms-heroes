class_name HudOverlay
extends CanvasLayer

signal modal_state_changed(is_open: bool)
signal banter_requested
signal mentor_requested(hero_id: String)

var _root: Control
var _top_panel: PanelContainer
var _prompt_allowed := true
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

var _lead := Button.new()
var _folded := false
const Journal := preload("res://scripts/systems/journey_log.gd")
var _records := {}
var _refresh_delay := 0.0

func _ready() -> void:
	layer = 20
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UITheme.get_game_theme()
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_build_top_bar()
	_records = Journal.entries()
	_folded = false
	_lead.hide()
	_lead.focus_mode = Control.FOCUS_NONE
	_lead.add_theme_font_size_override("font_size", 15)
	_lead.add_theme_color_override("font_color", UITheme.COL_SILK_BRIGHT)
	_lead.add_theme_stylebox_override("normal", UITheme.make_ink_panel(Color("17201ee0"), Color(UITheme.COL_BRONZE, 0.72), 12, 7, 1))
	_lead.add_theme_stylebox_override("hover", UITheme.make_ink_panel(Color("24322ef0"), UITheme.COL_BRONZE_BRIGHT, 12, 7, 1))
	_lead.pressed.connect(func(): _folded = not _folded)
	_root.add_child(_lead)

	menu_modal = GameMenuModal.new()
	menu_modal.closed.connect(func():
		_sync_menu_chrome()
		modal_state_changed.emit(is_modal_open())
	)
	menu_modal.banter_requested.connect(func(): banter_requested.emit())
	menu_modal.mentor_requested.connect(func(hid: String): mentor_requested.emit(hid))
	menu_modal.toast_requested.connect(show_toast)
	menu_modal.tab_changed.connect(func():
		if menu_modal.active_tab == "skills":
			_toast_timer = 0
		_sync_menu_chrome()
	)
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
	_top_panel.custom_minimum_size = Vector2(520, 42)
	_top_panel.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("17201ee0"), Color(UITheme.COL_BRONZE, 0.78), 14, 7, 2))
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
	_scene_title_lbl.add_theme_color_override("font_color", UITheme.COL_BRONZE_BRIGHT)
	row1.add_child(_scene_title_lbl)

	_virtues_lbl = Label.new()
	_virtues_lbl.add_theme_font_size_override("font_size", 14)
	_virtues_lbl.add_theme_color_override("font_color", UITheme.COL_SILK)
	row1.add_child(_virtues_lbl)

	_gold_lbl = Label.new()
	_gold_lbl.add_theme_font_size_override("font_size", 14)
	_gold_lbl.add_theme_color_override("font_color", UITheme.COL_BRONZE_BRIGHT)
	row1.add_child(_gold_lbl)

	_objective_lbl = Label.new()
	_objective_lbl.add_theme_font_size_override("font_size", 13)
	_objective_lbl.add_theme_color_override("font_color", UITheme.COL_SILK_DIM)
	_objective_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vbox.add_child(_objective_lbl)

var quiet_street := false

func set_toolbar_visible(v: bool) -> void:
	_prompt_allowed = v
	_sync_menu_chrome()

func _sync_menu_chrome() -> void:
	var open := is_modal_open()
	var vp := _root.get_viewport_rect().size if _root else Vector2(1280, 720)
	if _top_panel:
		_top_panel.visible = not quiet_street and not open and _prompt_allowed
	if _toast_panel:
		_toast_panel.visible = _toast_timer > 0 and _prompt_allowed
		_toast_panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		var tw := _toast_panel.size.x
		var th := _toast_panel.size.y
		if open:
			_toast_panel.position = Vector2((vp.x - tw) * 0.5, vp.y - th - 54.0)
		else:
			_toast_panel.position = Vector2(vp.x - tw - 16.0, 14.0)

func _build_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.custom_minimum_size = Vector2(480, 40)
	_toast_panel.size = Vector2(480, 40)
	_toast_panel.z_index = 40
	_toast_panel.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("5d2319f4"), UITheme.COL_BRONZE_BRIGHT, 14, 7, 2))
	_toast_panel.visible = false
	_root.add_child(_toast_panel)

	_toast_lbl = Label.new()
	_toast_lbl.custom_minimum_size = Vector2(452, 26)
	_toast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_lbl.add_theme_font_size_override("font_size", 15)
	_toast_lbl.add_theme_color_override("font_color", UITheme.COL_SILK_BRIGHT)
	_toast_panel.add_child(_toast_lbl)

func show_toast(msg: String) -> void:
	_toast_lbl.text = msg
	_toast_panel.reset_size()
	_toast_timer = 3.2
	_sync_menu_chrome()

func _update_lead() -> void:
	if not _prompt_allowed or is_modal_open() or not _can_open_menu_now():
		_lead.hide()
		return
	var tasks := Journal.entries()
	var messages: Array[String] = []
	for id in tasks:
		var task: Dictionary = tasks[id]
		if _records.get(id) == task:
			continue
		var tag := String(task.get("category_label", "支线"))
		var is_new := not _records.has(id)
		var notice := "任务更新" if not is_new else "新接"
		if task.state == "done":
			notice = "已完成"
		elif task.state == "failed":
			notice = "任务失败"
		var msg := "%s[%s] · %s" % [notice, tag, String(task.title)]
		if is_new and task.state == "current":
			var rw := String(task.get("reward", ""))
			if not rw.is_empty():
				var brief := rw.split("。")[0].split("；")[0]
				if brief.length() > 26:
					brief = brief.substr(0, 26) + "…"
				msg += "（%s）" % brief
		messages.append(msg)
	if not messages.is_empty():
		show_toast("　".join(messages))
	_records = tasks
	var lead := Journal.lead()
	_lead.visible = Preferences.options.track and not lead.is_empty()
	if _lead.visible:
		var head := "[%s] %s" % [String(lead.get("category_label", "支线")), String(lead.title)]
		var caption: String = head + " ◂" if _folded else head + "　▸\n" + lead.target
		var vp := _root.get_viewport_rect().size
		if caption != _lead.text:
			_lead.text = caption
			_lead.reset_size()
		_lead.position = Vector2(vp.x - _lead.size.x - 16.0, 146.0 if "overview_mode" in get_parent() else 76.0)

func _process(delta: float) -> void:
	_refresh_delay -= delta
	if _refresh_delay <= 0 or (_lead.visible and (is_modal_open() or not _prompt_allowed)):
		_refresh_delay = 0.15
		_update_lead()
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
	_objective_lbl.visible = false
	if menu_modal and menu_modal.visible:
		menu_modal.rebuild()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == Preferences.keys.track and _prompt_allowed and not is_modal_open() and _can_open_menu_now():
			Preferences.options.track = not Preferences.options.track
			Preferences.persist()
			_update_lead()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
			if is_modal_open():
				close_modals()
				get_viewport().set_input_as_handled()
			elif not SceneRouter.is_in_battle and _can_open_menu_now():
				AudioManager.play_sfx("click")
				toggle_menu()
				get_viewport().set_input_as_handled()
		elif event.keycode == Preferences.keys.book and _can_open_menu_now():
			Preferences.open_panel("codex_panel", menu_modal.selected_char_id)
			get_viewport().set_input_as_handled()
		elif event.keycode == Preferences.keys.menu and _can_open_menu_now():
			AudioManager.play_sfx("click")
			toggle_menu()
			get_viewport().set_input_as_handled()
		elif event.keycode == Preferences.keys.journal and _can_open_menu_now():
			AudioManager.play_sfx("click")
			toggle_journal_modal()
			get_viewport().set_input_as_handled()
		elif event.keycode == Preferences.keys.talk and not is_modal_open() and _can_open_menu_now():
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
