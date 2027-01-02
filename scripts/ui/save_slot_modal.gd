class_name SaveSlotModal
extends Control

# Viewport-adaptive Ink-Jade & Bronze Multi-Slot Save & Load Modal (P0 #11 aligned)
# Preserves exact public interface (`mode`, `open_modal`, `close_modal`, `rebuild`, signals)
# used by Title Screen MainMenu and any standalone callers.

signal closed
signal slot_saved(slot_idx: int)
signal slot_loaded(slot_idx: int)

var mode: String = "load" # "save" | "load"
var _frame: PanelContainer
var _title_lbl: Label
var _sub_lbl: Label
var _list_box: VBoxContainer

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color("0a110fc4")
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	veil.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			veil.accept_event()
			close_modal()
	)
	add_child(veil)

	_frame = PanelContainer.new()
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.offset_left = 180
	_frame.offset_right = -180
	_frame.offset_top = 74
	_frame.offset_bottom = -74
	_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	_frame.add_theme_stylebox_override("panel", UITheme.make_ink_frame(0, 0))
	add_child(_frame)

	var ltex := UITheme.get_ui_texture(UITheme.TEX_LACQUER_PATH)
	if ltex != null:
		var bg := TextureRect.new()
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg.texture = ltex
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_SCALE
		bg.modulate = Color("d5e0dce8")
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_frame.add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	_frame.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	margin.add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)

	_title_lbl = Label.new()
	_title_lbl.text = "行囊纪要 · 多档位存读档"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_override("font", UITheme.get_title_font())
	_title_lbl.add_theme_font_size_override("font_size", 24)
	_title_lbl.add_theme_color_override("font_color", UITheme.COL_BRONZE_BRIGHT)
	top.add_child(_title_lbl)

	var btn_close := Button.new()
	btn_close.text = "返回 [Esc]"
	btn_close.custom_minimum_size = Vector2(104, 34)
	UITheme.style_dark_button(btn_close)
	btn_close.pressed.connect(func():
		AudioManager.play_sfx("click")
		close_modal()
	)
	top.add_child(btn_close)

	var sep := HSeparator.new()
	sep.add_theme_stylebox_override("separator", UITheme.make_ink_rule(true))
	vb.add_child(sep)

	_sub_lbl = Label.new()
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_lbl.add_theme_font_size_override("font_size", 14)
	_sub_lbl.add_theme_color_override("font_color", UITheme.COL_SILK_DIM)
	vb.add_child(_sub_lbl)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 10)
	sc.add_child(_list_box)

func open_modal(p_mode: String) -> void:
	mode = p_mode
	rebuild()
	visible = true

func close_modal() -> void:
	if not visible:
		return
	visible = false
	closed.emit()

func rebuild() -> void:
	if mode == "save":
		_title_lbl.text = "行囊存盘 · 选择手动档位"
		_sub_lbl.text = "自动档位由关键剧情节点独立维护，不会覆盖您的手动存档；手动存盘仅写入档位 一/二/三（战斗中禁用）。"
	else:
		_title_lbl.text = "读取纪要 · 自动档与手动档位"
		_sub_lbl.text = "可读取关键节点自动存档，或任选手动档位 一/二/三 恢复完整位置、朝向、队伍、技能与世界状态。"

	for c in _list_box.get_children():
		c.queue_free()

	for meta in GameState.get_all_slots_metadata():
		_list_box.add_child(_build_slot_card(meta))

func _build_slot_card(meta: Dictionary) -> PanelContainer:
	var slot_idx := int(meta["slot"])
	var is_auto := bool(meta["is_autosave"])
	var exists := bool(meta["exists"])

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.make_roster_row(false, is_auto))

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	card.add_child(hb)

	var info_vb := VBoxContainer.new()
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vb.add_theme_constant_override("separation", 3)
	hb.add_child(info_vb)

	var head := Label.new()
	var time_str := String(meta.get("saved_at", "")) if exists else "尚未记录"
	head.text = "◆ %s    ｜    %s" % [String(meta["label"]), time_str]
	head.add_theme_font_override("font", UITheme.get_title_font())
	head.add_theme_font_size_override("font_size", 17)
	head.add_theme_color_override("font_color", UITheme.COL_JADE_BRIGHT if is_auto else UITheme.COL_BRONZE_BRIGHT)
	info_vb.add_child(head)

	var body := Label.new()
	if exists:
		var pnames: Array = Array(meta.get("party_names", []))
		var party_str := "、".join(pnames) if not pnames.is_empty() else String(meta["player_name"])
		body.text = "侠名：%s（Lv.%d）  ｜  地点：%s\n同行：%s  ｜  阵营：%s  ｜  银两：%d 两" % [
			String(meta["player_name"]),
			int(meta.get("protagonist_level", 1)),
			String(meta.get("scene_title", "九州旅途")),
			party_str,
			String(meta.get("faction_summary", "魏 0 · 蜀 0 · 吴 0")),
			int(meta.get("gold", 0))
		]
	else:
		body.text = "空档位 — 尚无自动节点记录（完成各地关键事件后将自动写入）。" if is_auto else "空档位 — 可随时将当前旅途保存至此手动档位。"
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 14)
	body.add_theme_color_override("font_color", UITheme.COL_SILK if exists else UITheme.COL_SILK_DIM)
	info_vb.add_child(body)

	var act_btn := Button.new()
	act_btn.custom_minimum_size = Vector2(146, 40)
	act_btn.add_theme_font_size_override("font_size", 15)
	if mode == "save":
		if is_auto:
			act_btn.text = "自动档隔离"
			act_btn.disabled = true
			UITheme.style_dark_button(act_btn)
		else:
			act_btn.text = "覆盖此档" if exists else "存入此档"
			UITheme.style_bronze_primary(act_btn)
			act_btn.disabled = not GameState.can_manual_save()
			act_btn.pressed.connect(func():
				AudioManager.play_sfx("click")
				if GameState.save_to_slot(slot_idx):
					slot_saved.emit(slot_idx)
					rebuild()
			)
	else:
		act_btn.text = "读取自动档" if is_auto else "读取此档"
		if is_auto:
			UITheme.style_jade_button(act_btn)
		else:
			UITheme.style_bronze_primary(act_btn)
		act_btn.disabled = not exists
		act_btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			if SceneRouter.load_saved_scene(slot_idx):
				slot_loaded.emit(slot_idx)
				close_modal()
		)
	hb.add_child(act_btn)
	return card

func _input(event: InputEvent) -> void:
	if not visible:
		return
	var esc: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE
	var rclick: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT
	if esc or rclick:
		get_viewport().set_input_as_handled()
		close_modal()
