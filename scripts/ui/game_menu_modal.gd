class_name GameMenuModal
extends Control

# Classical Han-Era Single-Player RPG Menu (Inspired by 2002 《三国群侠传》)
# - Compact lacquer-and-parchment ledger (1048x596 inside 1280x720), translucent veil, zero web-admin card clutter
# - 7 dedicated pages: 状态 / 技能 / 装备 / 物品 / 队伍 / 纪事 / 系统
# - Zero horizontal scrollbars, zero clipped text/buttons, mouse-wheel page flip
# - Left click selects or opens details. Right click backs out one layer.

signal tab_changed
signal closed
signal banter_requested
signal mentor_requested(hero_id: String)
signal toast_requested(msg: String)

const TABS := [
	{"id": "status", "label": "状态"},
	{"id": "skills", "label": "技能"},
	{"id": "equip", "label": "装备"},
	{"id": "items", "label": "物品"},
	{"id": "party", "label": "队伍"},
	{"id": "journal", "label": "任务"},
	{"id": "system", "label": "系统"}
]

const BENCH_PER_PAGE := 4

var active_tab: String = "status"
var selected_char_id: String = "lin_qingyun"

static var _persisted_tab: String = "status"
static var _persisted_char_id: String = "lin_qingyun"

var _status_show_bio: bool = false
var _char_page: int = 0

const Chart := preload("res://scripts/ui/martial_chart.gd")
var _chart: Chart
var _details: VBoxContainer
var _selected_skill_id: String = ""
var _chart_overview := false

var _selected_equip_item_id: String = ""

var _item_cat: String = "all" # "all" | "consumable" | "gear" | "accessory" | "trade" | "quest"

var _party_bench_page: int = 0
var _party_selected_id: String = "lin_qingyun"

var _journal_subtab := "current"
var _journal_kind := "all" # "all" | "main" | "side"
var _system_mode: String = "save" # "save" | "load"

var map_button := Button.new()
var _frame: PanelContainer
var _tab_buttons: Dictionary = {}
var _gold_badge: Label
var _body_host: VBoxContainer

# Visible ledger row -> primary action.
var _row_bindings: Dictionary[Control, Callable] = {}
var _popup: PanelContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UITheme.get_game_theme()

	# Translucent ink veil lets the hand-painted world breathe softly behind the book
	var dimmer := ColorRect.new()
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.05, 0.03, 0.02, 0.62)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dimmer)

	# Compact classical lacquer-and-bronze ledger frame (1048x596 centered inside 1280x720)
	_frame = PanelContainer.new()
	_frame.position = Vector2(116, 62)
	_frame.custom_minimum_size = Vector2(1048, 596)
	_frame.size = Vector2(1048, 596)
	_frame.clip_contents = true
	_frame.add_theme_stylebox_override("panel", UITheme.make_book_frame())
	add_child(_frame)

	var corner_art := _BrassCornerOverlay.new()
	corner_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	corner_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(corner_art)

	var root_vb := VBoxContainer.new()
	root_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vb.add_theme_constant_override("separation", 7)
	_frame.add_child(root_vb)

	# --- TOP NAVIGATION RAIL (Classical Seal Brand + 7 Tabs + Silver + Close) ---
	var hdr_hb := HBoxContainer.new()
	hdr_hb.add_theme_constant_override("separation", 6)
	root_vb.add_child(hdr_hb)

	var brand := Label.new()
	brand.text = "群侠录"
	brand.custom_minimum_size = Vector2(78, 0)
	brand.add_theme_font_override("font", UITheme.get_title_font())
	brand.add_theme_font_size_override("font_size", 22)
	brand.add_theme_color_override("font_color", Color(0.96, 0.84, 0.48))
	hdr_hb.add_child(brand)

	for t in TABS:
		var tid := String(t["id"])
		var btn := Button.new()
		btn.text = String(t["label"])
		btn.custom_minimum_size = Vector2(74, 32)
		btn.clip_text = true
		btn.add_theme_font_size_override("font_size", 15)
		btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			switch_tab(tid)
		)
		hdr_hb.add_child(btn)
		_tab_buttons[tid] = btn

	map_button.text = "地图"
	map_button.custom_minimum_size = Vector2(60, 32)
	map_button.hide()
	hdr_hb.add_child(map_button)

	var book := Button.new()
	book.text = "寻英志"
	book.custom_minimum_size = Vector2(80, 32)
	book.pressed.connect(func(): Preferences.open_panel("codex_panel", selected_char_id))
	hdr_hb.add_child(book)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_hb.add_child(spacer)

	_gold_badge = Label.new()
	_gold_badge.text = "银 0 两"
	_gold_badge.add_theme_font_size_override("font_size", 15)
	_gold_badge.add_theme_color_override("font_color", Color(0.98, 0.83, 0.44))
	hdr_hb.add_child(_gold_badge)

	var close_btn := Button.new()
	close_btn.text = "合卷 [Esc]"
	close_btn.custom_minimum_size = Vector2(96, 32)
	close_btn.add_theme_font_size_override("font_size", 13)
	close_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		close_menu()
	)
	hdr_hb.add_child(close_btn)

	root_vb.add_child(_make_divider(true))

	# --- DYNAMIC PAGE BODY HOST ---
	_body_host = VBoxContainer.new()
	_body_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_host.clip_contents = true
	_body_host.add_theme_constant_override("separation", 7)
	root_vb.add_child(_body_host)

func get_frame_rect() -> Rect2:
	return _frame.get_global_rect() if _frame else Rect2()

func open_menu(tab_id: String = "") -> void:
	if tab_id != "":
		active_tab = tab_id
	else:
		active_tab = _persisted_tab
	if GameState.party.has(_persisted_char_id) and selected_char_id == "lin_qingyun":
		selected_char_id = _persisted_char_id
	_ensure_valid_char()
	_persisted_tab = active_tab
	_persisted_char_id = selected_char_id
	visible = true
	rebuild()

func close_menu() -> void:
	if not visible:
		return
	_persisted_tab = active_tab
	_persisted_char_id = selected_char_id
	_dismiss_popup()
	visible = false
	closed.emit()

func switch_tab(tab_id: String) -> void:
	active_tab = tab_id
	tab_changed.emit()
	_persisted_tab = active_tab
	_ensure_valid_char()
	rebuild()

func set_system_mode(p_mode: String) -> void:
	_system_mode = p_mode
	open_menu("system")

func _ensure_valid_char() -> void:
	if not GameState.party.has(selected_char_id) and not GameState.party_order.is_empty():
		selected_char_id = GameState.party_order[0]
	if not GameState.party.has(_party_selected_id) and not GameState.party_order.is_empty():
		_party_selected_id = GameState.party_order[0]

func _style_nav_tabs() -> void:
	for tid in _tab_buttons.keys():
		var b: Button = _tab_buttons[tid]
		if tid == active_tab:
			UITheme.style_crimson_button(b)
		else:
			b.remove_theme_stylebox_override("normal")
			b.remove_theme_stylebox_override("hover")
			b.remove_theme_stylebox_override("pressed")

func _clear_body() -> void:
	_dismiss_popup()
	_row_bindings.clear()
	for c in _body_host.get_children():
		_body_host.remove_child(c)
		c.queue_free()

func rebuild() -> void:
	if not visible:
		return
	_ensure_valid_char()
	_persisted_tab = active_tab
	_persisted_char_id = selected_char_id
	var wide := active_tab == "skills"
	_frame.position = Vector2(26,20) if wide else Vector2(116,62)
	_frame.size = Vector2(1228,680) if wide else Vector2(1048,596)
	_gold_badge.text = "银 %d 两" % GameState.gold
	_style_nav_tabs()
	_clear_body()

	match active_tab:
		"status":
			_build_status_page()
		"skills":
			_build_skills_page()
		"equip":
			_build_equip_page()
		"items":
			_build_items_page()
		"party":
			_build_party_page()
		"journal":
			_build_journal_page()
		"system":
			_build_system_page()
		_:
			_build_status_page()

# =============================================================================
# SHARED CLASSICAL PRIMITIVES
# =============================================================================
func _make_divider(dark_bg: bool = false) -> HSeparator:
	var sep := HSeparator.new()
	sep.add_theme_stylebox_override("separator", UITheme.make_ink_rule(dark_bg))
	sep.add_theme_constant_override("separation", 4)
	return sep

func _make_vdivider(dark_bg: bool = false) -> VSeparator:
	var sep := VSeparator.new()
	sep.add_theme_stylebox_override("separator", UITheme.make_ink_rule(dark_bg))
	sep.add_theme_constant_override("separation", 4)
	return sep

func _bind_row(ctrl: Control, on_left: Callable) -> void:
	_row_bindings[ctrl] = on_left

func select_character(cid: String) -> void:
	if not GameState.party.has(cid):
		return
	selected_char_id = cid
	var idx := GameState.party_order.find(cid)
	if idx >= 0:
		_char_page = idx / 8

func _add_character_strip() -> void:
	if GameState.party_order.size() <= 1:
		return
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	_body_host.add_child(hb)

	var per_page := 8
	var total := GameState.party_order.size()
	var max_page := maxi(0, (total - 1) / per_page)
	_char_page = clampi(_char_page, 0, max_page)

	if max_page > 0:
		var prev_b := Button.new()
		prev_b.text = "◀"
		prev_b.custom_minimum_size = Vector2(30, 28)
		prev_b.disabled = _char_page <= 0
		prev_b.pressed.connect(func():
			AudioManager.play_sfx("click")
			_char_page = maxi(0, _char_page - 1)
			rebuild()
		)
		hb.add_child(prev_b)

	var dup_name := false
	if GameState.party.has(GameState.PROTAGONIST_ID):
		var leader_name := String(GameState.party[GameState.PROTAGONIST_ID].get("name", ""))
		for other_id in GameState.party_order:
			if other_id != GameState.PROTAGONIST_ID and String(GameState.party[other_id].get("name", "")) == leader_name:
				dup_name = true
				break

	var start_i := _char_page * per_page
	var end_i := mini(total, start_i + per_page)
	for i in range(start_i, end_i):
		var cid := GameState.party_order[i]
		var m: Dictionary = GameState.party[cid]
		var in_sq := GameState.is_in_battle_squad(cid)
		var btn := Button.new()
		var badge := "·领" if (cid == GameState.PROTAGONIST_ID and dup_name) else ("·出" if in_sq else "")
		btn.text = "%s%s" % [String(m["name"]), badge]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(98, 28)
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.add_theme_font_size_override("font_size", 14)
		if cid == selected_char_id:
			UITheme.style_crimson_button(btn)
		elif in_sq:
			UITheme.style_jade_button(btn)
		btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			selected_char_id = cid
			_selected_equip_item_id = ""
			rebuild()
		)
		hb.add_child(btn)

	if max_page > 0:
		var next_b := Button.new()
		next_b.text = "▶"
		next_b.custom_minimum_size = Vector2(30, 28)
		next_b.disabled = _char_page >= max_page
		next_b.pressed.connect(func():
			AudioManager.play_sfx("click")
			_char_page = mini(max_page, _char_page + 1)
			rebuild()
		)
		hb.add_child(next_b)

func _make_bar_row(label_txt: String, cur_v: int, max_v: int, fill_col: Color, dark_bg: bool = false) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	var lbl := Label.new()
	lbl.text = label_txt
	lbl.custom_minimum_size = Vector2(46, 0)
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color(0.90, 0.84, 0.70) if dark_bg else Color(0.30, 0.18, 0.10))
	hb.add_child(lbl)

	var bar := ProgressBar.new()
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size = Vector2(120, 18)
	bar.min_value = 0
	bar.max_value = maxi(1, max_v)
	bar.value = clampi(cur_v, 0, maxi(1, max_v))
	bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.14, 0.10, 0.07, 0.94)
	bg.border_color = Color(0.56, 0.43, 0.24, 0.70)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(1)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_col
	fg.set_corner_radius_all(1)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	hb.add_child(bar)

	var val := Label.new()
	val.text = "%d / %d" % [cur_v, max_v]
	val.custom_minimum_size = Vector2(88, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.add_theme_font_size_override("font_size", 14)
	val.add_theme_color_override("font_color", Color(0.92, 0.86, 0.72) if dark_bg else Color(0.22, 0.13, 0.07))
	hb.add_child(val)
	return hb

func _format_item_bonuses_short(item: Dictionary) -> String:
	var b: Dictionary = item.get("bonuses", {})
	var parts: Array[String] = []
	if int(b.get("atk", 0)) != 0: parts.append("攻%+d" % int(b["atk"]))
	if int(b.get("def", 0)) != 0: parts.append("防%+d" % int(b["def"]))
	if int(b.get("max_hp", 0)) != 0: parts.append("血%+d" % int(b["max_hp"]))
	if int(b.get("max_mp", 0)) != 0: parts.append("蓝%+d" % int(b["max_mp"]))
	if int(b.get("spd", 0)) != 0: parts.append("速%+d" % int(b["spd"]))
	if int(b.get("move", 0)) != 0: parts.append("移%+d" % int(b["move"]))
	if int(b.get("jp_bonus_pct", 0)) != 0: parts.append("JP+%d%%" % int(b["jp_bonus_pct"]))
	if int(b.get("encounter_reduce_pct", 0)) != 0: parts.append("暗雷-%d%%" % int(b["encounter_reduce_pct"]))
	return " ".join(parts) if not parts.is_empty() else "无加成"

# =============================================================================
# PAGE 1: 状态 (Classical Two-Folio Character Sheet — Zero SaaS Stat Cards!)
# =============================================================================
func _build_status_page() -> void:
	_add_character_strip()
	var m: Dictionary = GameState.party[selected_char_id]
	var eff := GameState.get_effective_stats(selected_char_id)
	var in_sq := GameState.is_in_battle_squad(selected_char_id)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 10)
	_body_host.add_child(cols)

	# LEFT FOLIO (316px, Deep Lacquer): Portrait, Identity, Lv/EXP/JP, Virtues, Bio Flip
	var left_folio := PanelContainer.new()
	left_folio.custom_minimum_size = Vector2(316, 0)
	left_folio.add_theme_stylebox_override("panel", UITheme.make_lacquer_folio(12, 10))
	cols.add_child(left_folio)

	var lvb := VBoxContainer.new()
	lvb.add_theme_constant_override("separation", 8)
	left_folio.add_child(lvb)

	var top_p := HBoxContainer.new()
	top_p.add_theme_constant_override("separation", 10)
	lvb.add_child(top_p)

	var port_frame := PanelContainer.new()
	port_frame.custom_minimum_size = Vector2(126, 126)
	port_frame.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.92, 0.87, 0.74), Color(0.84, 0.67, 0.34), 2, 2))
	top_p.add_child(port_frame)
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(104, 104)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(String(m.get("portrait", ""))):
		pic.texture = load(String(m["portrait"]))
	port_frame.add_child(pic)

	var id_vb := VBoxContainer.new()
	id_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	id_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	id_vb.add_theme_constant_override("separation", 4)
	top_p.add_child(id_vb)

	var nm_lbl := Label.new()
	nm_lbl.text = String(m["name"])
	nm_lbl.add_theme_font_override("font", UITheme.get_title_font())
	nm_lbl.add_theme_font_size_override("font_size", 26)
	nm_lbl.add_theme_color_override("font_color", Color(0.99, 0.89, 0.54))
	id_vb.add_child(nm_lbl)

	var title_lbl := Label.new()
	title_lbl.text = "%s\n%s" % [String(m.get("title", "")), String(m.get("faction", "游侠"))]
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.add_theme_font_size_override("font_size", 14)
	title_lbl.add_theme_color_override("font_color", Color(0.91, 0.85, 0.72))
	id_vb.add_child(title_lbl)

	var sq_lbl := Label.new()
	sq_lbl.text = "● 出战阵容" if in_sq else "○ 休整待命"
	sq_lbl.add_theme_font_size_override("font_size", 13)
	sq_lbl.add_theme_color_override("font_color", Color(0.54, 0.92, 0.68) if in_sq else Color(0.82, 0.74, 0.58))
	id_vb.add_child(sq_lbl)

	lvb.add_child(_make_divider(true))

	var lv := int(m.get("level", 1))
	var exp_v := int(m.get("exp", 0))
	var exp_max := lv * 100
	var jp_v := int(m.get("jp", 0))
	var jp_pct := SkillTree.get_jp_bonus_pct(m)

	var lv_row := HBoxContainer.new()
	lvb.add_child(lv_row)
	var lv_l := Label.new()
	lv_l.text = "等级  Lv.%d" % lv
	lv_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv_l.add_theme_font_override("font", UITheme.get_title_font())
	lv_l.add_theme_font_size_override("font_size", 19)
	lv_l.add_theme_color_override("font_color", Color(0.97, 0.91, 0.76))
	lv_row.add_child(lv_l)

	var jp_l := Label.new()
	jp_l.text = "JP %d%s" % [jp_v, (" (+%d%%)" % jp_pct) if jp_pct > 0 else ""]
	jp_l.add_theme_font_override("font", UITheme.get_title_font())
	jp_l.add_theme_font_size_override("font_size", 19)
	jp_l.add_theme_color_override("font_color", Color(1.0, 0.84, 0.36))
	lv_row.add_child(jp_l)

	lvb.add_child(_make_bar_row("经验", exp_v, exp_max, Color(0.82, 0.62, 0.22), true))

	lvb.add_child(_make_divider(true))

	var v_lbl := Label.new()
	v_lbl.text = "德行   智 %d   ·   仁 %d   ·   勇 %d" % [GameState.wisdom, GameState.benevolence, GameState.courage]
	v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v_lbl.add_theme_font_size_override("font_size", 14)
	v_lbl.add_theme_color_override("font_color", Color(0.95, 0.87, 0.66))
	lvb.add_child(v_lbl)

	var bio_btn := Button.new()
	bio_btn.text = "▾ 收起小传" if _status_show_bio else "▸ 人物小传"
	bio_btn.custom_minimum_size = Vector2(0, 30)
	bio_btn.add_theme_font_size_override("font_size", 13)
	bio_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_status_show_bio = not _status_show_bio
		rebuild()
	)
	var biography := HBoxContainer.new()
	lvb.add_child(biography)
	biography.add_child(bio_btn)
	_skill_button(biography,"寻英志",func():
		Preferences.open_panel("codex_panel",selected_char_id,"person."+selected_char_id),14)

	if _status_show_bio:
		var bio_lbl := Label.new()
		bio_lbl.text = String(m.get("bio", ""))
		bio_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bio_lbl.add_theme_font_size_override("font_size", 13)
		bio_lbl.add_theme_color_override("font_color", Color(0.90, 0.84, 0.72))
		lvb.add_child(bio_lbl)

	# RIGHT FOLIO (Parchment Scroll Ledger): Vitals + Flat 4-Col Stat Ledger + Clickable Gear + Clickable Skills
	var right_folio := PanelContainer.new()
	right_folio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_folio.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_folio.add_theme_stylebox_override("panel", UITheme.make_parchment_folio(14, 10))
	cols.add_child(right_folio)

	var rvb := VBoxContainer.new()
	rvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rvb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rvb.add_theme_constant_override("separation", 8)
	var status_scroll := _scroll(right_folio)
	status_scroll.add_child(rvb)

	# Section 1: Vitals + Single Ink-Ruled Stat Ledger (NO 4 separate rounded stat cards!)
	var sec1_t := Label.new()
	sec1_t.text = "体魄与武艺"
	sec1_t.add_theme_font_override("font", UITheme.get_title_font())
	sec1_t.add_theme_font_size_override("font_size", 16)
	sec1_t.add_theme_color_override("font_color", Color(0.45, 0.16, 0.10))
	rvb.add_child(sec1_t)

	rvb.add_child(_make_bar_row("气血", int(m["hp"]), int(eff["max_hp"]), Color(0.22, 0.62, 0.34)))
	rvb.add_child(_make_bar_row("内力", int(m["mp"]), int(eff["max_mp"]), Color(0.20, 0.50, 0.78)))

	var stat_strip := PanelContainer.new()
	stat_strip.add_theme_stylebox_override("panel", UITheme.make_ledger_row(false))
	rvb.add_child(stat_strip)
	var stat_hb := HBoxContainer.new()
	stat_hb.add_theme_constant_override("separation", 8)
	stat_strip.add_child(stat_hb)
	var stat_defs := [
		{"k": "攻击", "v": str(eff["atk"]), "c": Color(0.58, 0.16, 0.10)},
		{"k": "防御", "v": str(eff["def"]), "c": Color(0.16, 0.38, 0.50)},
		{"k": "速度", "v": str(eff["spd"]), "c": Color(0.52, 0.34, 0.10)},
		{"k": "移动", "v": "%d格" % int(eff["move"]), "c": Color(0.16, 0.44, 0.30)}
	]
	for si in range(stat_defs.size()):
		if si > 0:
			stat_hb.add_child(_make_vdivider(false))
		var sd: Dictionary = stat_defs[si]
		var cell_hb := HBoxContainer.new()
		cell_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		cell_hb.add_theme_constant_override("separation", 6)
		stat_hb.add_child(cell_hb)
		var kl := Label.new()
		kl.text = String(sd["k"])
		kl.add_theme_font_size_override("font_size", 14)
		kl.add_theme_color_override("font_color", Color(0.40, 0.27, 0.15))
		cell_hb.add_child(kl)
		var vl := Label.new()
		vl.text = String(sd["v"])
		vl.add_theme_font_override("font", UITheme.get_title_font())
		vl.add_theme_font_size_override("font_size", 20)
		vl.add_theme_color_override("font_color", Color(sd["c"]))
		cell_hb.add_child(vl)

	rvb.add_child(_make_divider(false))

	# Section 2: Clickable Equipment Summary (3 inline ledger slots -> jumps directly to Equip tab)
	var eq_t := Label.new()
	eq_t.text = "随身穿戴"
	eq_t.add_theme_font_override("font", UITheme.get_title_font())
	eq_t.add_theme_font_size_override("font_size", 16)
	eq_t.add_theme_color_override("font_color", Color(0.45, 0.16, 0.10))
	rvb.add_child(eq_t)

	var eq_row := VBoxContainer.new()
	eq_row.add_theme_constant_override("separation", 8)
	rvb.add_child(eq_row)
	for slot_def in [{"key": "weapon", "label": "兵"}, {"key": "armor", "label": "甲"}, {"key": "accessory", "label": "佩"}]:
		var skey := String(slot_def["key"])
		var iid := String(m.get(skey, ""))
		var item := DataRegistry.get_item(iid) if iid != "" else {}
		var row_p := PanelContainer.new()
		row_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_p.add_theme_stylebox_override("panel", UITheme.make_ledger_row(false))
		eq_row.add_child(row_p)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		row_p.add_child(hb)
		hb.add_child(HanIconBadge.for_item(item, 42.0) if not item.is_empty() else HanIconBadge.for_slot_name(skey, 42.0))
		var tv := HBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 0)
		hb.add_child(tv)
		var l1 := Label.new()
		l1.text = "%s·%s" % [String(slot_def["label"]), String(item.get("name", "空"))]
		l1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l1.clip_text = true
		l1.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l1.add_theme_font_size_override("font_size", 18)
		tv.add_child(l1)
		var l2 := Label.new()
		l2.text = _format_item_bonuses_short(item) if not item.is_empty() else "未穿戴"
		l2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l2.clip_text = true
		l2.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l2.add_theme_font_size_override("font_size", 15)
		l2.add_theme_color_override("font_color", Color(0.22, 0.44, 0.28) if not item.is_empty() else Color(0.50, 0.42, 0.32))
		tv.add_child(l2)
		_bind_row(row_p, func(_at: Vector2):
			AudioManager.play_sfx("click")
			_selected_equip_item_id = ""
			switch_tab("equip")
		)

	rvb.add_child(_make_divider(false))

	# Section 3: Clickable Equipped Skills Summary (5 tight ledger slots -> jumps to Skills tab)
	var eq_act: Array = Array(m.get("equipped_active", []))
	var sk_t := Label.new()
	sk_t.text = "已装武学（主动 %d/3 · 心法 %d/1 · 身法 %d/1）" % [
		eq_act.size(),
		1 if String(m.get("equipped_passive", "")) != "" else 0,
		1 if String(m.get("equipped_movement", "")) != "" else 0
	]
	sk_t.add_theme_font_override("font", UITheme.get_title_font())
	sk_t.add_theme_font_size_override("font_size", 16)
	sk_t.add_theme_color_override("font_color", Color(0.45, 0.16, 0.10))
	rvb.add_child(sk_t)

	var sk_grid := GridContainer.new()
	sk_grid.columns = 1
	sk_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sk_grid.add_theme_constant_override("h_separation", 8)
	sk_grid.add_theme_constant_override("v_separation", 5)
	rvb.add_child(sk_grid)

	var slots_preview: Array = [
		{"tag": "主一", "sid": String(eq_act[0]) if eq_act.size() > 0 else "", "kind": "active"},
		{"tag": "主二", "sid": String(eq_act[1]) if eq_act.size() > 1 else "", "kind": "active"},
		{"tag": "主三", "sid": String(eq_act[2]) if eq_act.size() > 2 else "", "kind": "active"},
		{"tag": "心法", "sid": String(m.get("equipped_passive", "")), "kind": "passive"},
		{"tag": "身法", "sid": String(m.get("equipped_movement", "")), "kind": "movement"}
	]
	for sp in slots_preview:
		var sid := String(sp["sid"])
		var sk := DataRegistry.get_skill(sid) if sid != "" else {}
		var row_s := PanelContainer.new()
		row_s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_s.add_theme_stylebox_override("panel", UITheme.make_ledger_row(false, not sk.is_empty()))
		sk_grid.add_child(row_s)
		var shb := HBoxContainer.new()
		shb.add_theme_constant_override("separation", 6)
		row_s.add_child(shb)
		shb.add_child(HanIconBadge.for_skill(sk, 26.0) if not sk.is_empty() else HanIconBadge.for_slot_name(String(sp["kind"]), 26.0))
		var nl := Label.new()
		nl.text = "%s·%s" % [String(sp["tag"]), String(sk.get("name", "空槽"))]
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.clip_text = true
		nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nl.add_theme_font_size_override("font_size", 14)
		shb.add_child(nl)
		var ml := Label.new()
		if not sk.is_empty() and String(sk.get("kind", "active")) == "active":
			ml.text = "蓝%d·耗%d" % [int(sk.get("mp_cost", 0)), TimelineEngine.skill_delay(sk)]
		elif not sk.is_empty():
			ml.text = _format_item_bonuses_short(sk)
		else:
			ml.text = "—"
		ml.add_theme_font_size_override("font_size", 11)
		ml.add_theme_color_override("font_color", Color(0.38, 0.26, 0.14))
		shb.add_child(ml)
		_bind_row(row_s, func(_at: Vector2):
			AudioManager.play_sfx("click")
			_selected_skill_id = sid
			switch_tab("skills")
		)

# =============================================================================
# PAGE 2: Shared martial chart, personal prerequisites and loadout
# =============================================================================
func _is_skill_equipped(m: Dictionary, sid: String) -> bool:
	var sk := DataRegistry.get_skill(sid)
	var k := String(sk.get("kind", "active"))
	if k == "passive": return String(m.get("equipped_passive", "")) == sid
	if k == "movement": return String(m.get("equipped_movement", "")) == sid
	return Array(m.get("equipped_active", [])).has(sid)

func _show_skill_slot(_m: Dictionary, sid: String) -> void:
	_selected_skill_id = sid
	rebuild()

func _skill_button(row: Control, title: String, action: Callable, px := 16) -> Button:
	var btn := Button.new()
	btn.text = title
	btn.focus_mode = FOCUS_NONE
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size",px)
	btn.pressed.connect(action)
	row.add_child(btn)
	return btn

func _build_skills_page() -> void:
	_add_character_strip()
	var m: Dictionary = GameState.party[selected_char_id]
	if _selected_skill_id == "":
		_selected_skill_id = m.learned_skills[0]
	var bar := HBoxContainer.new()
	_body_host.add_child(bar)
	for branch in SkillTree.BRANCHES:
		var first: String = SkillTree.BRANCHES[branch][0][0]
		_skill_button(bar,branch,_choose_node.bind(first),18)
	_skill_button(bar,"全图",_show_full_chart,18)
	_skill_button(bar,"研习须知",func(): Preferences.open_panel("codex_panel",selected_char_id,"study"))
	UITheme.style_jade_button(_skill_button(bar,"战斗快捷",func():
		Preferences.open_panel("settings_panel",selected_char_id,"battle")))
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation",10)
	_body_host.add_child(row)
	var field := VBoxContainer.new()
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(field)
	_chart = Chart.new()
	_chart.setup(m,_selected_skill_id,_chart_overview)
	_chart.selected.connect(_choose_node)
	field.add_child(_chart)
	var key := HBoxContainer.new()
	field.add_child(key)
	for state in Chart.COLORS:
		var l := _ink(" ● " + Chart.STATES[state],16)
		l.add_theme_color_override("font_color",Color(Chart.COLORS[state]))
		key.add_child(l)
	var hint := _ink("箭头指向后招　滚轮缩放 · 拖动移图",16)
	hint.add_theme_color_override("font_color",Color("dbc79e"))
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	key.add_child(hint)
	var sheet := PanelContainer.new()
	sheet.custom_minimum_size.x = 395
	sheet.add_theme_stylebox_override("panel",UITheme.make_parchment_folio(14,12))
	row.add_child(sheet)
	var view := _scroll(sheet)
	view.custom_minimum_size.x = 367
	_details = VBoxContainer.new()
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details.add_theme_constant_override("separation",8)
	view.add_child(_details)
	_describe_node()
	var gear := HBoxContainer.new()
	_body_host.add_child(gear)
	var slots: Array = m.equipped_active.duplicate()
	slots.resize(GameState.MAX_ACTIVE_SKILL_SLOTS)
	slots.append_array([m.equipped_passive,m.equipped_movement])
	for i in slots.size():
		var sid := String(slots[i]) if slots[i] != null else ""
		var kind: String = ["招一","招二","招三","心法","身法"][i]
		var title: String = DataRegistry.get_skill(sid).get("name","空")
		var btn := _skill_button(gear,kind + "  " + title,_choose_node.bind(sid))
		btn.disabled = sid.is_empty()

func _show_full_chart() -> void:
	_chart_overview = true
	_chart.overview()

func _choose_node(sid: String) -> void:
	_selected_skill_id = sid
	_chart_overview = false
	_chart.focus_node(sid)
	_describe_node()
	AudioManager.play_sfx("page")

func _explain(words: String, px := 17, ink := "493321") -> void:
	var label := _ink(words,px)
	label.add_theme_color_override("font_color",Color(ink))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.add_child(label)

# Compare the actual slots, including the passive being displaced and stat caps.
func _loadout_change(member: Dictionary, sk: Dictionary) -> String:
	if sk.kind == "active":
		var family := SkillTree.has_same_family_equipped(member.equipped_active, sk.id)
		if family != "":
			var verb := "学成替换" if sk.get("replaces") == family and sk.id not in member.learned_skills else "装配替换"
			return verb + "「" + DataRegistry.get_skill(family).name + "」"
		return "三招已满，装配时须换下一招" if member.equipped_active.size() >= GameState.MAX_ACTIVE_SKILL_SLOTS else "装入主动栏后可用"
	var slot := "equipped_passive" if sk.kind == "passive" else "equipped_movement"
	var copy := member.duplicate()
	copy[slot] = sk.id
	var before := GameState.stats_for_member(member)
	var after := GameState.stats_for_member(copy)
	before.jp = SkillTree.get_jp_bonus_pct(member)
	after.jp = SkillTree.get_jp_bonus_pct(copy)
	var terms := {"atk":"攻","def":"防","spd":"速","move":"移","max_hp":"血上限","max_mp":"内上限","jp":"JP加成%"}
	var diff: Array[String] = []
	for k in terms:
		if before[k] != after[k]:
			diff.append("%s%d→%d" % [terms[k], before[k], after[k]])
	var old := String(member.get(slot, ""))
	var label := "装配" if old == "" else "换下" + String(DataRegistry.get_skill(old).name)
	return label + "　" + ("面板不变" if diff.is_empty() else "　".join(diff))

func _describe_node() -> void:
	for child in _details.get_children():
		_details.remove_child(child)
		child.queue_free()
	_details.get_parent().scroll_vertical = 0
	var sid := _selected_skill_id
	var m: Dictionary = GameState.party[selected_char_id]
	var ev := SkillTree.evaluate_node(m,sid,GameState.world_flags,GameState.inventory)
	var sk := DataRegistry.get_skill(sid)
	var known: bool = ev.status == "learned"
	var branch := ""
	for name_key in SkillTree.BRANCHES:
		for ring in SkillTree.BRANCHES[name_key]:
			if sid in ring:
				branch = name_key
	_explain("%s　Lv.%d　余 %d JP" % [m.name,m.level,m.jp],20,"6a3a25")
	_explain("手持　"+String(DataRegistry.get_item(m.weapon).get("name","无")),16,"246053")
	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation",12)
	_details.add_child(title)
	title.add_child(HanIconBadge.for_skill(sk,46))
	title.add_child(_ink(sk.name,23))
	var kind: String = {"active":"招式","movement":"身法","passive":"心法"}[sk.kind]
	_explain("%s · %s　%s　Lv.%d　%d JP" % [branch,kind,Chart.STATES[ev.status],sk.get("min_level",1),ev.jp_cost],17,"86301c")
	if sk.has("weapon"):
		_explain("修习与施展须持"+SkillTree.ARMS[sk.weapon],17,"704126")
	_details.add_child(_make_divider())
	var equipped := known and _is_skill_equipped(m,sid)
	if known or ev.ok or SkillTree.is_only_jp_short(ev):
		if sk.kind == "active":
			var reach := "周围 %d 格" % sk.aoe_radius if sk.get("aoe_radius",0) > 0 else "射程 %d" % sk.range
			_explain("内力 %d　%s　耗时 %d" % [sk.mp_cost,reach,TimelineEngine.skill_delay(sk)])
		_explain(sk.description)
		if equipped:
			_explain("已装配",16,"226059")
		elif known or ev.ok:
			_explain(_loadout_change(m,sk),16,"226059")
	if ev.status == "restricted":
		_explain("本门超出此人的武器或传承范围。可转修调息、负重、流云身法与守御。")
	elif not known:
		if ev.get("discount",0) > 0:
			_explain("《疾行步要诀》已减 %d JP" % ev.discount,16,"226059")
		if not ev.ok:
			_explain(ev.reason,17,"892f1f")
		var learn := _skill_button(_details,("升级" if sk.has("replaces") else "研习")+" · %d JP" % ev.jp_cost + ("（余 %d）" % (m.jp-ev.jp_cost) if ev.ok else ""),_learn.bind(sid,m.id),18)
		learn.disabled = not ev.ok
		if ev.ok:
			UITheme.style_crimson_button(learn)
	else:
		var need := SkillTree.weapon_reason(m,sk)
		if need != "":
			_explain(need+"方可出招",16,"892f1f")
		UITheme.style_jade_button(_skill_button(_details,"卸下" if equipped else "装配",_toggle_skill.bind(sid),18))
	if not sk.get("prereqs",[]).is_empty():
		_explain("本人前置 · 须全部学会",16)
		var req := HBoxContainer.new()
		_details.add_child(req)
		for pre in sk.prereqs:
			var tag := "已 " if pre in m.learned_skills else "缺 "
			_skill_button(req,tag + DataRegistry.get_skill(pre).name,_choose_node.bind(pre),15)
	_details.add_child(_make_divider())
	_explain(branch+"一脉",17,"6a3a25")
	var list := GridContainer.new()
	list.columns = 2
	_details.add_child(list)
	for ring in SkillTree.BRANCHES[branch]:
		for id in ring:
			var btn := _skill_button(list,DataRegistry.get_skill(id).name,_choose_node.bind(id),15)
			btn.custom_minimum_size.x = 165
			if id == sid:
				UITheme.style_crimson_button(btn)

# Equipment
func _get_compatible_bag_items(char_id: String, slot_key: String) -> Array[String]:
	var out: Array[String] = []
	for iid_raw in GameState.inventory.keys():
		var iid := String(iid_raw)
		if GameState.get_item_count(iid) <= 0:
			continue
		var item := DataRegistry.get_item(iid)
		if String(item.get("slot", "")) == slot_key and GameState.can_equip_item(char_id, iid):
			out.append(iid)
	out.sort()
	return out

func _preview_stats_with_item(char_id: String, slot_key: String, candidate_item_id: String) -> Dictionary:
	var preview: Dictionary = GameState.party[char_id].duplicate()
	preview[slot_key] = candidate_item_id
	var out := GameState.stats_for_member(preview)
	out["jp_bonus_pct"] = SkillTree.get_jp_bonus_pct(preview)
	return out

func _scroll(parent: Control) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(sc)
	return sc

func _ledger() -> VBoxContainer:
	var paper := PanelContainer.new()
	paper.add_theme_stylebox_override("panel", UITheme.make_parchment_folio(10, 8))
	paper.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_host.add_child(paper)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll(paper).add_child(rows)
	return rows

func _ink(words: String, px := 19) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", Color("432a18"))
	return label

const SLOTS := {"weapon":"兵器", "armor":"护甲", "accessory":"佩饰"}

func _build_equip_page() -> void:
	_add_character_strip()
	var rows := _ledger()
	rows.add_child(_ink("随身穿戴　·　" + String(GameState.party[selected_char_id].name)))
	for key in SLOTS:
		var iid := String(GameState.party[selected_char_id].get(key, ""))
		_goods_row(rows, iid, key, true)
	rows.add_child(_make_divider(false))
	rows.add_child(_ink("行囊中可换装"))
	var count := 0
	for key in SLOTS:
		for iid in _get_compatible_bag_items(selected_char_id, key):
			_goods_row(rows, iid, key, false)
			count += 1
	if count == 0:
		rows.add_child(_ink("暂无可替换的兵甲或佩饰。", 17))

func _goods_row(rows: VBoxContainer, iid: String, slot: String, worn: bool) -> void:
	var item := DataRegistry.get_item(iid) if iid != "" else {}
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", UITheme.make_ledger_row(false, worn))
	rows.add_child(row)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	row.add_child(line)
	line.add_child(HanIconBadge.for_item(item, 48.0) if iid != "" else HanIconBadge.for_slot_name(slot, 48.0))
	var title := _ink(String(SLOTS.get(slot, "")) + ("　" if slot in SLOTS else "") + String(item.get("name", "未穿戴")), 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	line.add_child(title)
	if iid == "":
		return
	if slot in SLOTS:
		line.add_child(_ink(_format_item_bonuses_short(item), 16))
	line.add_child(_ink("穿戴中" if worn else "× %d" % GameState.get_item_count(iid), 17))
	_bind_row(row, _goods_popup.bind(iid, slot, worn))
	if active_tab == "equip" and not worn and iid == _selected_equip_item_id:
		rows.get_parent().call_deferred("ensure_control_visible", row)

func _goods_popup(at: Vector2, iid: String, slot: String, worn: bool) -> void:
	var item := DataRegistry.get_item(iid)
	var info := String(item.get("description", ""))
	var actions := {}
	if slot in SLOTS:
		if worn:
			if slot != "weapon":
				actions["卸下并放回行囊"] = _wear.bind("", slot)
		elif active_tab == "items":
			actions["查看换装对比"] = _open_bag_equipment.bind(iid)
		else:
			var before := _preview_stats_with_item(selected_char_id, slot, GameState.party[selected_char_id].get(slot, ""))
			var after := _preview_stats_with_item(selected_char_id, slot, iid)
			var names := {"atk":"攻","def":"防","max_hp":"气血","max_mp":"内力","spd":"速","move":"移动","jp_bonus_pct":"JP加成%"}
			var diff: Array[String] = []
			for k in names:
				if before[k] != after[k]:
					diff.append("%s %d→%d" % [names[k], before[k], after[k]])
			info += "\n" + ("基本属性不变" if diff.is_empty() else "　".join(diff))
			if slot == "weapon":
				var wearer: Dictionary = GameState.party[selected_char_id]
				var candidate := wearer.duplicate()
				candidate.weapon = iid
				var blocked: Array[String] = []
				for sid in wearer.equipped_active:
					var skill := DataRegistry.get_skill(sid)
					if SkillTree.weapon_reason(wearer,skill) == "" and SkillTree.weapon_reason(candidate,skill) != "":
						blocked.append(skill.name)
				if not blocked.is_empty():
					info += "\n换后无法施展　" + "、".join(blocked)
			actions["给%s换上" % GameState.party[selected_char_id].name] = _wear.bind(iid, slot)
	elif slot == "consumable" and (item.get("heal_hp", 0) > 0 or item.get("heal_mp", 0) > 0):
		for cid in GameState.party_order:
			var m: Dictionary = GameState.party[cid]
			var plan := GameState.consumable_preview(cid, iid)
			var role := "领队" if cid == GameState.PROTAGONIST_ID else ("出战" if GameState.is_in_battle_squad(cid) else "待命")
			var label := "%d %s·%s　" % [GameState.party_order.find(cid) + 1, role, m.name]
			if not plan.ok:
				actions[label + String(plan.get("full", "不可用")) + ("已满" if plan.has("full") else "")] = Callable()
				continue
			var gains: Array[String] = []
			if plan.gained_hp > 0:
				gains.append("血%d→%d" % [m.hp, int(m.hp) + int(plan.gained_hp)])
			if plan.gained_mp > 0:
				gains.append("内%d→%d" % [m.mp, int(m.mp) + int(plan.gained_mp)])
			actions[label + "服用 " + " ".join(gains)] = _take.bind(cid, iid)
	actions["查阅寻英志"] = func():
		_dismiss_popup()
		Preferences.open_panel("codex_panel",selected_char_id,"item."+iid)
	actions["收起"] = _dismiss_popup
	_show_action_popup(at, actions, String(item.name) + "\n" + info)

func _take(cid: String, iid: String) -> void:
	GameState.use_consumable_on_hero(cid, iid)
	rebuild()

func _get_filtered_bag_items() -> Array[String]:
	var out: Array[String] = []
	for iid_raw in GameState.inventory.keys():
		var iid := String(iid_raw)
		if GameState.get_item_count(iid) <= 0:
			continue
		var item := DataRegistry.get_item(iid)
		var sl := String(item.get("slot", "quest"))
		var ok := _item_cat == "all"
		if _item_cat == "consumable": ok = (sl == "consumable")
		elif _item_cat == "gear": ok = (sl == "weapon" or sl == "armor")
		elif _item_cat == "accessory": ok = (sl == "accessory")
		elif _item_cat == "trade": ok = (sl == "trade_good")
		elif _item_cat == "quest": ok = (sl == "quest" or sl == "collection" or sl == "scroll")
		if ok:
			out.append(iid)
	out.sort()
	return out

func _build_items_page() -> void:
	var cat_hb := HBoxContainer.new()
	cat_hb.add_theme_constant_override("separation", 6)
	_body_host.add_child(cat_hb)

	for ct in [
		{"id": "all", "label": "全部"},
		{"id": "consumable", "label": "丹药消耗"},
		{"id": "gear", "label": "兵器护甲"},
		{"id": "accessory", "label": "佩饰珍宝"},
		{"id": "trade", "label": "南北商货"},
		{"id": "quest", "label": "书卷·凭证"}
	]:
		var cid := String(ct["id"])
		var b := Button.new()
		b.text = String(ct["label"])
		b.custom_minimum_size = Vector2(94, 30)
		b.add_theme_font_size_override("font_size", 14)
		if _item_cat == cid:
			UITheme.style_jade_button(b)
		b.pressed.connect(func():
			AudioManager.play_sfx("click")
			_item_cat = cid
			rebuild()
		)
		cat_hb.add_child(b)

	var rows := _ledger()
	var items := _get_filtered_bag_items()
	if items.is_empty():
		rows.add_child(_ink("行囊中暂无此类物品。"))
	for iid in items:
		_goods_row(rows, iid, String(DataRegistry.get_item(iid).get("slot", "quest")), false)

func _build_party_page() -> void:
	var sq := GameState.get_battle_squad()
	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 10)
	_body_host.add_child(top_hb)

	var hdr := Label.new()
	hdr.text = "出战 %d/%d   ·   在册 %d 人" % [sq.size(), GameState.MAX_BATTLE_SQUAD, GameState.party_order.size()]
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_font_override("font", UITheme.get_title_font())
	hdr.add_theme_font_size_override("font_size", 17)
	hdr.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56))
	top_hb.add_child(hdr)

	var banter_b := Button.new()
	var available := not PartyBanter.get_available_banters(GameState, GameState.current_scene).is_empty()
	var unseen := available and PartyBanter.has_unseen_banter(GameState, GameState.current_scene)
	banter_b.text = "同行闲谈%s [%s]" % [" ●" if unseen else "", Preferences.key_name("talk")]
	banter_b.disabled = not available
	banter_b.tooltip_text = "此处暂无可谈之事，可在队伍页调整出战人选。" if not available else "行路见闻须本人在场，队内议事可与待命同袍商量。"
	banter_b.custom_minimum_size = Vector2(142, 30)
	banter_b.add_theme_font_size_override("font_size", 13)
	if unseen: UITheme.style_crimson_button(banter_b)
	else: UITheme.style_jade_button(banter_b)
	banter_b.pressed.connect(func():
		AudioManager.play_sfx("click")
		close_menu()
		banter_requested.emit()
	)
	top_hb.add_child(banter_b)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 10)
	_body_host.add_child(split)

	var left_folio := PanelContainer.new()
	left_folio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_folio.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_folio.add_theme_stylebox_override("panel", UITheme.make_parchment_folio(10, 8))
	split.add_child(left_folio)

	var left_vb := VBoxContainer.new()
	left_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vb.add_theme_constant_override("separation", 5)
	left_folio.add_child(left_vb)

	var act_lbl := Label.new()
	act_lbl.text = "出战阵容"
	act_lbl.add_theme_font_override("font", UITheme.get_title_font())
	act_lbl.add_theme_font_size_override("font_size", 15)
	act_lbl.add_theme_color_override("font_color", Color(0.16, 0.42, 0.26))
	left_vb.add_child(act_lbl)

	for cid in sq:
		left_vb.add_child(_build_party_ledger_row(cid, true))
	for i in range(sq.size(), GameState.MAX_BATTLE_SQUAD):
		var empty_r := PanelContainer.new()
		empty_r.custom_minimum_size = Vector2(0, 44)
		empty_r.add_theme_stylebox_override("panel", UITheme.make_ledger_row(false))
		var v_lbl := Label.new()
		v_lbl.text = "第 %d 席  ·  空位" % (i + 1)
		v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v_lbl.add_theme_font_size_override("font_size", 13)
		v_lbl.add_theme_color_override("font_color", Color(0.46, 0.36, 0.24))
		empty_r.add_child(v_lbl)
		left_vb.add_child(empty_r)

	left_vb.add_child(_make_divider(false))

	var bench: Array[String] = []
	for cid in GameState.party_order:
		if not sq.has(cid):
			bench.append(cid)

	var bench_lbl := Label.new()
	bench_lbl.text = "休整待命（%d）" % bench.size()
	bench_lbl.add_theme_font_override("font", UITheme.get_title_font())
	bench_lbl.add_theme_font_size_override("font_size", 15)
	bench_lbl.add_theme_color_override("font_color", Color(0.45, 0.24, 0.12))
	left_vb.add_child(bench_lbl)

	var tot_b := maxi(1, int(ceil(float(bench.size()) / float(BENCH_PER_PAGE))))
	_party_bench_page = clampi(_party_bench_page, 0, tot_b - 1)

	var bench_vb := VBoxContainer.new()
	bench_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bench_vb.add_theme_constant_override("separation", 4)
	left_vb.add_child(bench_vb)

	if bench.is_empty():
		var nb := Label.new()
		nb.text = "暂无待命同袍。"
		nb.add_theme_font_size_override("font_size", 13)
		nb.add_theme_color_override("font_color", Color(0.46, 0.36, 0.24))
		bench_vb.add_child(nb)
	else:
		var bi0 := _party_bench_page * BENCH_PER_PAGE
		var bi1 := mini(bench.size(), bi0 + BENCH_PER_PAGE)
		for i in range(bi0, bi1):
			bench_vb.add_child(_build_party_ledger_row(bench[i], false))

	if tot_b > 1:
		left_vb.add_child(_build_pager_bar(_party_bench_page, tot_b, func(np: int):
			_party_bench_page = np
			rebuild()
		))

	# Right Pane (384px, Lacquer): Selected Member Role & Mentorship Folio
	split.add_child(_build_party_mentor_panel(_party_selected_id))

func _build_party_ledger_row(cid: String, is_active: bool) -> PanelContainer:
	var m: Dictionary = GameState.party[cid]
	var is_sel := cid == _party_selected_id
	var row := PanelContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.custom_minimum_size = Vector2(0, 48)
	row.add_theme_stylebox_override("panel", UITheme.make_ledger_row(is_sel, is_active))

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	row.add_child(hb)

	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(36, 36)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(String(m.get("portrait", ""))):
		pic.texture = load(String(m["portrait"]))
	hb.add_child(pic)

	var info_vb := VBoxContainer.new()
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vb.add_theme_constant_override("separation", 0)
	hb.add_child(info_vb)

	var l1 := Label.new()
	l1.text = "%s  Lv.%d  ·  %s" % [String(m["name"]), int(m.get("level", 1)), String(m.get("faction", "游侠"))]
	l1.clip_text = true
	l1.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l1.add_theme_font_size_override("font_size", 14)
	l1.add_theme_color_override("font_color", Color(0.50, 0.14, 0.08) if is_sel else Color(0.20, 0.13, 0.07))
	info_vb.add_child(l1)

	var l2 := Label.new()
	l2.text = "血 %d  ·  蓝 %d  ·  JP %d" % [int(m["hp"]), int(m["mp"]), int(m.get("jp", 0))]
	l2.add_theme_font_size_override("font_size", 12)
	l2.add_theme_color_override("font_color", Color(0.36, 0.26, 0.16))
	info_vb.add_child(l2)

	var rot_b := Button.new()
	rot_b.custom_minimum_size = Vector2(68, 28)
	rot_b.add_theme_font_size_override("font_size", 12)
	if cid == GameState.PROTAGONIST_ID:
		rot_b.text = "领队"
		rot_b.disabled = true
	elif is_active:
		rot_b.text = "待命"
		rot_b.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.toggle_squad_member(cid)
			rebuild()
		)
	else:
		rot_b.text = "出战"
		UITheme.style_jade_button(rot_b)
		rot_b.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.toggle_squad_member(cid)
			rebuild()
		)
	hb.add_child(rot_b)

	var sel_fn := func():
		AudioManager.play_sfx("click")
		_party_selected_id = cid
		selected_char_id = cid
		rebuild()
	var r_acts: Dictionary = {}
	if cid != GameState.PROTAGONIST_ID:
		r_acts["转为待命" if is_active else "调入出战"] = func():
			AudioManager.play_sfx("click")
			GameState.toggle_squad_member(cid)
			rebuild()
	r_acts["查看状态"] = func():
		select_character(cid)
		switch_tab("status")
	r_acts["调整技能"] = func():
		select_character(cid)
		switch_tab("skills")
	if cid != GameState.PROTAGONIST_ID and MentorSystem.has_mentor_event(cid):
		r_acts["请教师承"] = func():
			close_menu()
			mentor_requested.emit(cid)
	_bind_row(row, func(at: Vector2):
		if is_sel:
			_show_action_popup(at, r_acts)
		else:
			sel_fn.call()
	)
	return row

func _build_party_mentor_panel(cid: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(384, 0)
	panel.add_theme_stylebox_override("panel", UITheme.make_lacquer_folio(12, 10))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)

	var m: Dictionary = GameState.party[cid]
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	vb.add_child(h)
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(64, 64)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(String(m.get("portrait", ""))):
		pic.texture = load(String(m["portrait"]))
	h.add_child(pic)

	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(hv)
	var nm := Label.new()
	nm.text = "%s · %s" % [String(m["name"]), String(m.get("title", ""))]
	nm.add_theme_font_override("font", UITheme.get_title_font())
	nm.add_theme_font_size_override("font_size", 19)
	nm.add_theme_color_override("font_color", Color(0.99, 0.89, 0.54))
	hv.add_child(nm)
	var fac := Label.new()
	fac.text = "%s  ·  JP %d" % [String(m.get("faction", "游侠")), int(m.get("jp", 0))]
	fac.add_theme_font_size_override("font_size", 13)
	fac.add_theme_color_override("font_color", Color(0.86, 0.80, 0.66))
	hv.add_child(fac)

	vb.add_child(_make_divider(true))

	var bio := Label.new()
	bio.text = String(m.get("bio", ""))
	bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bio.add_theme_font_size_override("font_size", 13)
	bio.add_theme_color_override("font_color", Color(0.90, 0.85, 0.73))
	vb.add_child(bio)

	vb.add_child(_make_divider(true))

	var mt := Label.new()
	mt.text = "名将师承传技"
	mt.add_theme_font_override("font", UITheme.get_title_font())
	mt.add_theme_font_size_override("font_size", 16)
	mt.add_theme_color_override("font_color", Color(1.0, 0.86, 0.44))
	vb.add_child(mt)

	if cid == GameState.PROTAGONIST_ID:
		var ml := Label.new()
		ml.text = "主角可向在队名将请教师承，通过考验后于【技能 → 研习进修】花费 JP 习得专属传承技。"
		ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ml.add_theme_font_size_override("font_size", 13)
		ml.add_theme_color_override("font_color", Color(0.88, 0.82, 0.70))
		vb.add_child(ml)
	elif MentorSystem.has_mentor_event(cid):
		var minfo := MentorSystem.get_mentor_info(cid)
		var done := MentorSystem.is_unlocked(GameState, cid)
		var ml2 := Label.new()
		ml2.text = "传承技：【%s】\n%s" % [String(minfo["skill_name"]), "✓ 已通过考验（主角可研习）" if done else "○ 尚未请教"]
		ml2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ml2.add_theme_font_size_override("font_size", 13)
		ml2.add_theme_color_override("font_color", Color(0.56, 0.94, 0.68) if done else Color(0.95, 0.88, 0.72))
		vb.add_child(ml2)

		var mbtn := Button.new()
		mbtn.text = "重温师承" if done else "向%s请教师承" % String(m["name"])
		mbtn.custom_minimum_size = Vector2(0, 34)
		if not done: UITheme.style_crimson_button(mbtn)
		else: UITheme.style_jade_button(mbtn)
		mbtn.pressed.connect(func():
			AudioManager.play_sfx("click")
			close_menu()
			mentor_requested.emit(cid)
		)
		vb.add_child(mbtn)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sp)

	var quick_hb := HBoxContainer.new()
	quick_hb.add_theme_constant_override("separation", 6)
	vb.add_child(quick_hb)
	for qd in [{"id": "status", "lbl": "状态"}, {"id": "skills", "lbl": "技能"}, {"id": "equip", "lbl": "装备"}]:
		var qid := String(qd["id"])
		var qb := Button.new()
		qb.text = String(qd["lbl"])
		qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qb.custom_minimum_size = Vector2(0, 32)
		if qid == "skills": UITheme.style_jade_button(qb)
		qb.pressed.connect(func():
			AudioManager.play_sfx("click")
			select_character(cid)
			switch_tab(qid)
		)
		quick_hb.add_child(qb)
	return panel

# =============================================================================
# PAGE 6: 纪事 (Chronicle — Preserves All Factions, Clues, R42/R43 City Logs & Trade!)
# =============================================================================
func _build_journal_page() -> void:
	var sub_hb := HBoxContainer.new()
	sub_hb.add_theme_constant_override("separation", 6)
	_body_host.add_child(sub_hb)

	for st in [
		{"id":"current","label":"进行中"},
		{"id":"done","label":"已完成"},
		{"id":"failed","label":"已失败"},
		{"id":"ledger","label":"行迹账"},
		{"id": "trade", "label": "跨城行商志"}
	]:
		var sid := String(st["id"])
		var b := Button.new()
		b.text = String(st["label"])
		b.custom_minimum_size = Vector2(104, 30)
		b.add_theme_font_size_override("font_size", 14)
		if _journal_subtab == sid: UITheme.style_jade_button(b)
		b.pressed.connect(func():
			AudioManager.play_sfx("click")
			_journal_subtab = sid
			rebuild()
		)
		sub_hb.add_child(b)

	if _journal_subtab in ["current", "done", "failed"]:
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sub_hb.add_child(sp)
		for kf in [{"id": "all", "label": "全部"}, {"id": "main", "label": "只看主线"}, {"id": "side", "label": "只看支线"}]:
			var kid := String(kf["id"])
			var kb := Button.new()
			kb.text = String(kf["label"])
			kb.custom_minimum_size = Vector2(78, 28)
			kb.add_theme_font_size_override("font_size", 13)
			if _journal_kind == kid: UITheme.style_crimson_button(kb)
			kb.pressed.connect(func():
				AudioManager.play_sfx("click")
				_journal_kind = kid
				rebuild()
			)
			sub_hb.add_child(kb)

	var folio := PanelContainer.new()
	folio.size_flags_vertical = Control.SIZE_EXPAND_FILL
	folio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	folio.add_theme_stylebox_override("panel", UITheme.make_parchment_folio(12, 10))
	_body_host.add_child(folio)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	folio.add_child(sc)

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	sc.add_child(box)

	if _journal_subtab == "trade":
		_journal_line(box,TradeSystem.get_journal_summary(GameState),18)
		_journal_line(box,"上次听到的报价　·　实际成交以柜上为准",19,"862e1a")
		var quotes: Dictionary = GameState.world_flags.get("quotes",{})
		if quotes.is_empty():
			_journal_line(box,"还没向商家问过行情。")
		for key in quotes:
			_journal_line(box,"%s　%d 两／份" % [key,quotes[key]])
		return

	var ledger_cls := preload("res://scripts/systems/behavior_ledger.gd")
	if _journal_subtab == "ledger":
		var all_acts: Array[Dictionary] = ledger_cls.all_entries()
		_journal_line(box, "行迹账只记你亲手做过的抉择、代价与在场见证，旧档不伪造，亦不透露未遇人物的去留。", 16, "6a4d32")
		box.add_child(_make_divider())
		if all_acts.is_empty():
			_journal_line(box, "尚未留下足以改变乡邻印象的抉择记述。", 19)
			return
		for rec in all_acts:
			var pol := String(rec.get("polarity", "neutral"))
			var tint := "8e271a" if pol == "negative" else ("1f5c4b" if pol == "positive" else "6c4516")
			_journal_line(box, ledger_cls.format_entry_line(rec), 17, tint)
			box.add_child(_make_divider())
		return

	var entries := preload("res://scripts/systems/journey_log.gd").entries()
	var current := preload("res://scripts/systems/journey_log.gd").lead()
	var ordered_ids: Array[String] = []
	for want_cat in ["main", "side"]:
		for id in entries:
			var task: Dictionary = entries[id]
			if task.state != _journal_subtab:
				continue
			var cat := String(task.get("category", "side"))
			if cat != want_cat:
				continue
			if _journal_kind != "all" and cat != _journal_kind:
				continue
			ordered_ids.append(id)

	for id in ordered_ids:
		var task: Dictionary = entries[id]
		var cat := String(task.get("category", "side"))
		var is_main := cat == "main"
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		box.add_child(line)

		var badge_panel := PanelContainer.new()
		badge_panel.add_theme_stylebox_override("panel", UITheme.make_wood_panel(
			Color("88261a") if is_main else Color("1f5648"),
			Color("f0cf7b") if is_main else Color("8fd9bf"), 1, 3
		))
		var badge_lbl := _ink("主线" if is_main else "支线", 14)
		badge_lbl.add_theme_color_override("font_color", Color("fff1c9") if is_main else Color("e4fff4"))
		badge_panel.add_child(badge_lbl)
		line.add_child(badge_panel)

		var title := _ink(task.title, 21)
		title.add_theme_color_override("font_color", Color("812d1b") if is_main else Color("2a4d41"))
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(title)
		if task.state == "current":
			var pinned: bool = Preferences.options.track and current == task
			var track := Button.new()
			track.text = "收起追踪" if pinned else "追踪此事"
			track.pressed.connect(func():
				GameState.world_flags.tracked_task = id
				Preferences.options.track = not pinned
				Preferences.persist()
				rebuild()
			)
			line.add_child(track)
		_journal_line(box, task.reason, 17, "433325")
		_journal_line(box, "去向：" + String(task.target), 18, "24564d")
		var reward_text := String(task.get("reward", ""))
		if not reward_text.is_empty():
			_journal_line(box, "回报：" + reward_text, 16, "7a4814")
		var q_acts: Array = task.get("ledger", [])
		for rec in q_acts:
			var pol := String(rec.get("polarity", "neutral"))
			var l_tint := "8e271a" if pol == "negative" else "52402b"
			_journal_line(box, "　• " + ledger_cls.format_entry_line(rec), 15, l_tint)
		box.add_child(_make_divider())
	if box.get_child_count() == 0:
		_journal_line(box,{"current":"如今无事挂心，且去走走。","done":"尚无了结的委托。","failed":"尚无失约之事。"}[_journal_subtab],20)

func _journal_line(box: Control, words: String, px := 18, tint := "433325") -> void:
	var entry := _ink(words,px)
	entry.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	entry.add_theme_color_override("font_color",Color(tint))
	box.add_child(entry)

func _build_system_page() -> void:
	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 8)
	_body_host.add_child(top_hb)

	var b_save := Button.new()
	b_save.text = "手动存盘"
	b_save.custom_minimum_size = Vector2(124, 32)
	if _system_mode == "save": UITheme.style_crimson_button(b_save)
	b_save.pressed.connect(func():
		AudioManager.play_sfx("click")
		_system_mode = "save"
		rebuild()
	)
	top_hb.add_child(b_save)

	var b_load := Button.new()
	b_load.text = "读取纪要"
	b_load.custom_minimum_size = Vector2(124, 32)
	if _system_mode == "load": UITheme.style_jade_button(b_load)
	b_load.pressed.connect(func():
		AudioManager.play_sfx("click")
		_system_mode = "load"
		rebuild()
	)
	top_hb.add_child(b_load)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hb.add_child(sp)

	var b_title := Button.new()
	b_title.text = "返回标题"
	b_title.custom_minimum_size = Vector2(116, 32)
	b_title.pressed.connect(func():
		AudioManager.play_sfx("click")
		close_menu()
		SceneRouter.go_to("main_menu")
	)
	top_hb.add_child(b_title)

	var settings := Button.new()
	settings.text = "系统设置"
	settings.custom_minimum_size = Vector2(134, 32)
	settings.pressed.connect(func(): Preferences.open_panel("settings_panel", selected_char_id))
	top_hb.add_child(settings)
	top_hb.move_child(settings, 0)

	var folio := PanelContainer.new()
	folio.size_flags_vertical = Control.SIZE_EXPAND_FILL
	folio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	folio.add_theme_stylebox_override("panel", UITheme.make_parchment_folio(10, 8))
	_body_host.add_child(folio)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	folio.add_child(sc)

	var list_vb := VBoxContainer.new()
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 6)
	sc.add_child(list_vb)

	for meta in GameState.get_all_slots_metadata():
		list_vb.add_child(_build_system_slot_row(meta))

func _build_system_slot_row(meta: Dictionary) -> PanelContainer:
	var slot_idx := int(meta["slot"])
	var is_auto := bool(meta["is_autosave"])
	var exists := bool(meta["exists"])

	var row := PanelContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_stylebox_override("panel", UITheme.make_ledger_row(false, is_auto))

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	row.add_child(hb)

	var info_vb := VBoxContainer.new()
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vb.add_theme_constant_override("separation", 2)
	hb.add_child(info_vb)

	var head := Label.new()
	var time_str := String(meta.get("saved_at", "")) if exists else "尚未记录"
	head.text = "◆ %s  ·  %s" % [String(meta["label"]), time_str]
	head.add_theme_font_size_override("font_size", 15)
	head.add_theme_color_override("font_color", Color(0.16, 0.38, 0.24) if is_auto else Color(0.46, 0.16, 0.10))
	info_vb.add_child(head)

	var body := Label.new()
	if exists:
		var pnames: Array = Array(meta.get("party_names", []))
		var party_str := "、".join(pnames) if not pnames.is_empty() else String(meta["player_name"])
		body.text = "%s（Lv.%d）｜ %s ｜ 同行：%s ｜ %s ｜ 银 %d 两" % [
			String(meta["player_name"]), int(meta.get("protagonist_level", 1)),
			String(meta.get("scene_title", "九州旅途")), party_str,
			String(meta.get("faction_summary", "魏 0 · 蜀 0 · 吴 0")), int(meta.get("gold", 0))
		]
	else:
		body.text = "关键节点自动记录，不覆盖手动档。" if is_auto else "空档位。"
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 13)
	info_vb.add_child(body)

	var act_btn := Button.new()
	act_btn.custom_minimum_size = Vector2(118, 34)
	act_btn.add_theme_font_size_override("font_size", 14)
	if _system_mode == "save":
		if is_auto:
			act_btn.text = "自动档隔离"
			act_btn.disabled = true
		else:
			act_btn.text = "覆盖此档" if exists else "存入此档"
			UITheme.style_crimson_button(act_btn)
			act_btn.disabled = not GameState.can_manual_save()
			act_btn.pressed.connect(func():
				AudioManager.play_sfx("click")
				if GameState.save_to_slot(slot_idx):
					rebuild()
			)
	else:
		act_btn.text = "读取自动档" if is_auto else "读取此档"
		if is_auto: UITheme.style_jade_button(act_btn)
		else: UITheme.style_crimson_button(act_btn)
		act_btn.disabled = not exists
		act_btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			if SceneRouter.load_saved_scene(slot_idx):
				close_menu()
		)
	hb.add_child(act_btn)
	return row

# =============================================================================
# SHARED COMPACT PAGINATION BAR & CONTEXTUAL POPUP ENGINE
# =============================================================================
func _build_pager_bar(cur_page: int, total_pages: int, on_change: Callable) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 10)

	var prev_b := Button.new()
	prev_b.text = "◀ 上页"
	prev_b.custom_minimum_size = Vector2(78, 26)
	prev_b.add_theme_font_size_override("font_size", 12)
	prev_b.disabled = cur_page <= 0
	prev_b.pressed.connect(func():
		AudioManager.play_sfx("click")
		on_change.call(maxi(0, cur_page - 1))
	)
	hb.add_child(prev_b)

	var lbl := Label.new()
	lbl.text = "第 %d / %d 页" % [cur_page + 1, total_pages]
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color(0.36, 0.24, 0.14))
	hb.add_child(lbl)

	var next_b := Button.new()
	next_b.text = "下页 ▶"
	next_b.custom_minimum_size = Vector2(78, 26)
	next_b.add_theme_font_size_override("font_size", 12)
	next_b.disabled = cur_page >= total_pages - 1
	next_b.pressed.connect(func():
		AudioManager.play_sfx("click")
		on_change.call(mini(total_pages - 1, cur_page + 1))
	)
	hb.add_child(next_b)
	return hb

func _dismiss_popup() -> void:
	if _popup:
		_popup.hide()
		_popup.queue_free()
		_popup = null

func _place_popup(at: Vector2) -> void:
	if _popup == null:
		return
	_popup.reset_size()
	if not _popup.resized.is_connected(_clamp_popup):
		_popup.resized.connect(_clamp_popup)
	var vp := get_viewport_rect().size
	var sz := _popup.size
	var pos := at + Vector2(8, 6)
	if pos.x + sz.x > vp.x - 8:
		pos.x = at.x - sz.x - 8
	if pos.y + sz.y > vp.y - 8:
		pos.y = vp.y - sz.y - 8
	_popup.position = pos.clamp(Vector2(8, 8), vp - sz - Vector2(8, 8))

func _clamp_popup() -> void:
	if _popup and _popup.is_inside_tree():
		_popup.position = _popup.position.clamp(Vector2(8,8), get_viewport_rect().size - _popup.size - Vector2(8,8))

func _show_action_popup(at: Vector2, actions: Dictionary, details := "") -> void:
	_dismiss_popup()
	if actions.is_empty():
		return
	_popup = PanelContainer.new()
	_popup.add_theme_stylebox_override("panel", UITheme.make_lacquer_folio(7, 6))
	add_child(_popup)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	_popup.add_child(list)
	if details != "":
		var desc := _ink(details, 17)
		desc.add_theme_color_override("font_color", Color("fae6bb"))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size.x = 356
		list.add_child(desc)
	for caption in actions:
		var action: Callable = actions[caption]
		var b := Button.new()
		b.text = String(caption)
		b.custom_minimum_size = Vector2(150, 35)
		b.add_theme_font_size_override("font_size", 16)
		b.disabled = not action.is_valid()
		b.pressed.connect(func():
			_dismiss_popup()
			action.call()
		)
		list.add_child(b)
	_place_popup(at)

func _needs_active_swap(m: Dictionary, sid: String) -> bool:
	var slots: Array = m.equipped_active
	return DataRegistry.get_skill(sid).get("kind", "active") == "active" and not slots.has(sid) \
		and slots.size() >= GameState.MAX_ACTIVE_SKILL_SLOTS and SkillTree.has_same_family_equipped(slots, sid).is_empty()

func _swap_skill(cid: String, sid: String, old: String) -> void:
	if selected_char_id != cid:
		return
	var result := GameState.toggle_equip_skill(cid, sid, old)
	if result != "ok":
		toast_requested.emit(result)
		return
	toast_requested.emit("已用%s换下%s" % [DataRegistry.get_skill(sid).name, DataRegistry.get_skill(old).name])
	_show_skill_slot(GameState.party[cid], sid)

func _toggle_skill(sid: String) -> void:
	var m: Dictionary = GameState.party[selected_char_id]
	var eq := _is_skill_equipped(m, sid)
	if _needs_active_swap(m, sid):
		var actions := {}
		for old in m.equipped_active:
			actions["换下「%s」" % DataRegistry.get_skill(old).name] = _swap_skill.bind(selected_char_id, sid, old)
		actions["暂不换招"] = _dismiss_popup
		_show_action_popup(get_viewport().get_mouse_position(), actions)
		return
	var res := GameState.toggle_equip_skill(selected_char_id, sid)
	if res != "ok":
		toast_requested.emit(res)
	else:
		toast_requested.emit("%s %s「%s」" % [m.name, "已卸下" if eq else "已装配", DataRegistry.get_skill(sid).name])
		rebuild()

func _learn(sid: String, cid: String) -> void:
	if cid != selected_char_id or active_tab != "skills":
		return
	var res := GameState.learn_skill_with_jp(selected_char_id, sid)
	if not res.get("ok", false):
		toast_requested.emit(String(res.get("reason", "无法习得")))
	else:
		AudioManager.play_sfx("fanfare")
		_show_skill_slot(GameState.party[selected_char_id], sid)

func _open_bag_equipment(iid: String) -> void:
	var item := DataRegistry.get_item(iid)
	var wearer := selected_char_id
	if not GameState.can_equip_item(wearer, iid):
		wearer = String(item.get("owner", ""))
	if not GameState.party.has(wearer):
		toast_requested.emit("队中暂无能穿戴此物的人。")
		return
	var slot := String(item.get("slot", ""))
	var index := _get_compatible_bag_items(wearer, slot).find(iid)
	if index < 0:
		toast_requested.emit("行囊中已无此物。")
		return
	selected_char_id = wearer
	_selected_equip_item_id = iid
	switch_tab("equip")

func _wear(iid: String, slot: String) -> void:
	match slot:
		"weapon": GameState.equip_weapon(selected_char_id, iid)
		"armor": GameState.equip_armor(selected_char_id, iid)
		"accessory": GameState.equip_accessory(selected_char_id, iid)
	_selected_equip_item_id = ""
	rebuild()

func _input(event: InputEvent) -> void:
	if not visible:
		return
	var esc: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE
	var mouse: bool = event is InputEventMouseButton and event.pressed
	if not esc and not mouse:
		return
	if _popup:
		if mouse and event.button_index == MOUSE_BUTTON_LEFT and _popup.get_global_rect().has_point(event.position):
			return
		_dismiss_popup()
		get_viewport().set_input_as_handled()
		return
	if mouse and event.button_index == MOUSE_BUTTON_LEFT and not get_frame_rect().has_point(event.position):
		get_viewport().set_input_as_handled()
		close_menu()
		return
	if mouse and event.button_index == MOUSE_BUTTON_LEFT:
		for ctrl in _row_bindings:
			if not is_instance_valid(ctrl) or not ctrl.is_visible_in_tree():
				continue
			if not ctrl.get_global_rect().has_point(event.position):
				continue
			var parent: Node = ctrl.get_parent()
			while parent and not parent is ScrollContainer:
				parent = parent.get_parent()
			if parent and not parent.get_global_rect().has_point(event.position):
				continue
			if get_viewport().gui_get_hovered_control() is Button and not (ctrl is Button):
				return
			get_viewport().set_input_as_handled()
			_row_bindings[ctrl].call(event.position)
			return
	if mouse and event.button_index == MOUSE_BUTTON_RIGHT and active_tab == "skills" and is_instance_valid(_chart) and _chart.get_global_rect().has_point(event.position):
		var sid := _chart._hit(event.position - _chart.global_position)
		if not sid.is_empty():
			get_viewport().set_input_as_handled()
			_choose_node(sid)
			return
	if esc or (mouse and event.button_index == MOUSE_BUTTON_RIGHT):
		AudioManager.play_sfx("click")
		close_menu()
		get_viewport().set_input_as_handled()
	elif mouse and active_tab == "party" and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
		_step_page(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
		get_viewport().set_input_as_handled()

func _step_page(delta: int) -> void:
	match active_tab:
		"party":
			var sq := GameState.get_battle_squad()
			var b_cnt := maxi(0, GameState.party_order.size() - sq.size())
			var tot := maxi(1, int(ceil(float(b_cnt) / float(BENCH_PER_PAGE))))
			var nxt := clampi(_party_bench_page + delta, 0, tot - 1)
			if nxt != _party_bench_page:
				_party_bench_page = nxt
				rebuild()


class _BrassCornerOverlay extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var c := Color(0.86, 0.70, 0.36, 0.80)
		var inner := Rect2(Vector2(5, 5), Vector2(w - 10, h - 10))
		draw_rect(inner, Color(0.76, 0.58, 0.30, 0.32), false, 1.0)
		var arm := 14.0
		for corner in [
			[Vector2(4, 4), Vector2(1, 0), Vector2(0, 1)],
			[Vector2(w - 4, 4), Vector2(-1, 0), Vector2(0, 1)],
			[Vector2(4, h - 4), Vector2(1, 0), Vector2(0, -1)],
			[Vector2(w - 4, h - 4), Vector2(-1, 0), Vector2(0, -1)]
		]:
			var p: Vector2 = corner[0]
			var dx: Vector2 = corner[1]
			var dy: Vector2 = corner[2]
			draw_line(p, p + dx * arm, c, 2.0)
			draw_line(p, p + dy * arm, c, 2.0)
