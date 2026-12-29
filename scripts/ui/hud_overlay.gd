class_name HudOverlay
extends CanvasLayer

signal modal_state_changed(is_open: bool)
signal banter_requested
signal mentor_requested(hero_id: String)

var _root: Control
var _top_panel: PanelContainer
var _prompt: Label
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
var _last_stage := 0

func _ready() -> void:
	layer = 20
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UITheme.get_game_theme()
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_build_top_bar()
	_last_stage = GameState.quest_stage
	_folded = GameState.current_scene != "huaiyin_town"
	_lead.hide()
	_lead.focus_mode = Control.FOCUS_NONE
	_lead.add_theme_font_size_override("font_size", 16)
	_lead.add_theme_color_override("font_color", Color("ffe9bb"))
	_lead.add_theme_stylebox_override("normal", UITheme.make_wood_panel(Color("192c35dd"), Color("a68b60"), 1))
	_lead.pressed.connect(func(): _folded = not _folded)
	_root.add_child(_lead)
	_prompt = Label.new()
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.add_theme_color_override("font_outline_color", Color(0.12, 0.075, 0.04, 0.96))
	_prompt.add_theme_constant_override("outline_size", 4)
	_prompt.add_theme_color_override("font_color", Color(1.0, 0.94, 0.70))
	_prompt.add_theme_font_size_override("font_size", 14)
	_prompt.hide()
	_root.add_child(_prompt)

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

var quiet_street := false

func show_interaction(label: String, anchor: Vector2) -> void:
	_prompt.visible = _prompt_allowed and not is_modal_open() and not label.is_empty() and get_viewport().get_visible_rect().has_point(anchor)
	if not _prompt.visible:
		return
	_prompt.text = "E  " + label
	_prompt.reset_size()
	_prompt.position = (anchor - Vector2(_prompt.size.x * 0.5, _prompt.size.y + 4)).clamp(Vector2(6, 6), Vector2(1274, 714) - _prompt.size)

# Existing scene transitions suppress all contextual interaction during dialogue.
func set_toolbar_visible(v: bool) -> void:
	_prompt_allowed = v
	if not v:
		_prompt.hide()
	_sync_menu_chrome()

func _sync_menu_chrome() -> void:
	var open := is_modal_open()
	if _top_panel:
		_top_panel.visible = not quiet_street and not open and _prompt_allowed
	if open:
		_prompt.hide()
	if _toast_panel:
		_toast_panel.visible = _toast_timer > 0 and _prompt_allowed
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

func _update_lead() -> void:
	var free := quiet_street and _prompt_allowed and not is_modal_open() and _can_open_menu_now()
	var stage := GameState.quest_stage
	_lead.visible = free and stage in [1,2,3] and not GameState.world_flags.get("hide_grain_lead", false)
	if not free:
		return
	var objective := GameState.grain_lead()
	if stage != _last_stage:
		if stage == 4:
			show_toast("已完成 · 古渡护粮　五人归来，粮车已到。")
		elif stage in [1,2,3]:
			show_toast(("接下委托" if _last_stage == 0 else "任务更新") + " · 古渡护粮　" + objective)
		_last_stage = stage
	if _lead.visible:
		var caption := "护粮  ◂" if _folded else "古渡护粮　▸　Q 隐藏\n" + objective
		if caption != _lead.text:
			_lead.text = caption
			_lead.reset_size()
			_lead.position = Vector2(1264 - _lead.size.x, 68)

func _process(delta: float) -> void:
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
	_objective_lbl.text = "当前线索：" + GameState.get_quest_objective()
	if menu_modal and menu_modal.visible:
		menu_modal.rebuild()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_Q and quiet_street and _prompt_allowed and GameState.quest_stage in [1,2,3] and not is_modal_open() and _can_open_menu_now():
			GameState.world_flags["hide_grain_lead"] = not GameState.world_flags.get("hide_grain_lead", false)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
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
