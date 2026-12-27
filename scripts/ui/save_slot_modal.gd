class_name SaveSlotModal
extends PanelContainer

# Reusable Classic Han-Parchment Multi-Slot Save & Load Modal (Round 11)
# - Displays 1 dedicated isolated Autosave slot (slot 0 — never overwritten by manual save, never overwrites manual slots!)
# - Displays 3 Manual Save Slots (slots 1..3) with full metadata:
#     Protagonist name & Lv, localized scene title, party roster, Wei/Shu/Wu faction progress, gold & saved_at timestamp!
# - Used identically by both in-game HudOverlay ("存盘"/"读档") and Title Screen MainMenu ("读取档位")!

signal closed
signal slot_saved(slot_idx: int)
signal slot_loaded(slot_idx: int)

var mode: String = "load" # "save" | "load"
var _title_lbl: Label
var _sub_lbl: Label
var _list_box: VBoxContainer

func _init() -> void:
	position = Vector2(210, 96)
	size = Vector2(860, 540)
	add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.95, 0.90, 0.79, 0.98), Color(0.42, 0.25, 0.12), 4, 10))
	visible = false

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)

	_title_lbl = Label.new()
	_title_lbl.text = "行囊纪要 · 多档位存读档"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_override("font", UITheme.get_title_font())
	_title_lbl.add_theme_font_size_override("font_size", 24)
	_title_lbl.add_theme_color_override("font_color", Color(0.50, 0.16, 0.10))
	top.add_child(_title_lbl)

	var btn_close := Button.new()
	btn_close.text = "关闭"
	btn_close.pressed.connect(func():
		AudioManager.play_sfx("click")
		close_modal()
	)
	top.add_child(btn_close)

	_sub_lbl = Label.new()
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_lbl.add_theme_font_size_override("font_size", 14)
	_sub_lbl.add_theme_color_override("font_color", Color(0.32, 0.22, 0.12))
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
	var bg_col := Color(0.90, 0.94, 0.87) if is_auto else (Color(0.96, 0.92, 0.82) if exists else Color(0.93, 0.89, 0.80))
	var bd_col := Color(0.24, 0.50, 0.34) if is_auto else Color(0.55, 0.38, 0.20)
	card.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(bg_col, bd_col, 2, 6))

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
	head.add_theme_font_size_override("font_size", 16)
	head.add_theme_color_override("font_color", Color(0.16, 0.36, 0.22) if is_auto else Color(0.45, 0.16, 0.10))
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
		body.text = "空档位 — 尚无自动节点记录（完成槐荫/许昌/南阳事件后将自动写入）。" if is_auto else "空档位 — 可随时将当前旅途保存至此手动档位。"
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 13)
	body.add_theme_color_override("font_color", Color(0.24, 0.18, 0.11))
	info_vb.add_child(body)

	var act_btn := Button.new()
	act_btn.custom_minimum_size = Vector2(156, 44)
	act_btn.add_theme_font_size_override("font_size", 15)
	if mode == "save":
		if is_auto:
			act_btn.text = "自动档隔离保护"
			act_btn.disabled = true
		else:
			act_btn.text = "覆盖此档" if exists else "存入此档"
			UITheme.style_crimson_button(act_btn)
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
			UITheme.style_crimson_button(act_btn)
		act_btn.disabled = not exists
		act_btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			if SceneRouter.load_saved_scene(slot_idx):
				slot_loaded.emit(slot_idx)
				close_modal()
		)
	hb.add_child(act_btn)
	return card
