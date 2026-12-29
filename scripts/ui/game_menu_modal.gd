class_name GameMenuModal
extends Control

# Classical Han-Era Single-Player RPG Menu (Inspired by 2002 《三国群侠传》)
# - Compact lacquer-and-parchment ledger (1048x596 inside 1280x720), translucent veil, zero web-admin card clutter
# - 7 dedicated pages: 状态 / 技能 / 装备 / 物品 / 队伍 / 纪事 / 系统
# - Zero horizontal scrollbars, zero clipped text/buttons, mouse-wheel page flip
# - Skills right-click opens a compact local contextual panel (details + 装配 / 卸下 / 研习 / 升级)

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
	{"id": "journal", "label": "纪事"},
	{"id": "system", "label": "系统"}
]

const BENCH_PER_PAGE := 4

var active_tab: String = "status"
var selected_char_id: String = "lin_qingyun"

static var _persisted_tab: String = "status"
static var _persisted_char_id: String = "lin_qingyun"

var _status_show_bio: bool = false
var _char_page: int = 0

var _skill_cat: String = "all"
var _selected_skill_id: String = ""

var _selected_equip_item_id: String = ""

var _item_cat: String = "all" # "all" | "consumable" | "gear" | "accessory" | "trade" | "quest"

var _party_bench_page: int = 0
var _party_selected_id: String = "lin_qingyun"

var _journal_subtab: String = "factions" # "factions" | "clues" | "trade"
var _system_mode: String = "save" # "save" | "load"

var _frame: PanelContainer
var _tab_buttons: Dictionary = {}
var _gold_badge: Label
var _body_host: VBoxContainer

# Row hit-test map: Control -> {"left": Callable, "right": Callable}
var _row_bindings: Dictionary = {}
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
		btn.custom_minimum_size = Vector2(82, 32)
		btn.clip_text = true
		btn.add_theme_font_size_override("font_size", 15)
		btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			switch_tab(tid)
		)
		hdr_hb.add_child(btn)
		_tab_buttons[tid] = btn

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

func _bind_row(ctrl: Control, on_left: Callable, on_right: Callable = Callable()) -> void:
	_row_bindings[ctrl] = {"left": on_left, "right": on_right}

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

	var start_i := _char_page * per_page
	var end_i := mini(total, start_i + per_page)
	for i in range(start_i, end_i):
		var cid := GameState.party_order[i]
		var m: Dictionary = GameState.party[cid]
		var in_sq := GameState.is_in_battle_squad(cid)
		var btn := Button.new()
		btn.text = "%s%s" % [String(m["name"]), "·出" if in_sq else ""]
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
			_selected_skill_id = ""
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
	lvb.add_child(bio_btn)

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
		_bind_row(row_p, func():
			AudioManager.play_sfx("click")
			_selected_equip_item_id = ""
			switch_tab("equip"), func(at: Vector2):
			if iid != "":
				_goods_popup(at, iid, skey, true)
			else:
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
			ml.text = "蓝%d·耗%d" % [int(sk.get("mp_cost", 0)), int(sk.get("delay", 95))]
		elif not sk.is_empty():
			ml.text = _format_item_bonuses_short(sk)
		else:
			ml.text = "—"
		ml.add_theme_font_size_override("font_size", 11)
		ml.add_theme_color_override("font_color", Color(0.38, 0.26, 0.14))
		shb.add_child(ml)
		var slot_kind := String(sp["kind"])
		_bind_row(row_s, func():
			AudioManager.play_sfx("click")
			_skill_cat = "all" if sid != "" else slot_kind
			_selected_skill_id = sid
			switch_tab("skills")
		)

# =============================================================================
# PAGE 2: 技能 (Compact Ledger + Local Right-Click Details / Equip / Unequip / Upgrade!)
# =============================================================================
func _get_filtered_skill_ids(m: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var ids := SkillTree.study_order(m, GameState.world_flags, GameState.inventory)
	for sid in m.learned_skills:
		if sid not in ids:
			ids.append(sid)
	for sid in ids:
		var sk := DataRegistry.get_skill(sid)
		if not sk.is_empty() and (_skill_cat == "all" or _skill_cat == sk.kind):
			out.append(sid)
	return out

func _find_direct_upgrade_skill(m: Dictionary, sid: String) -> String:
	var learned: Array = Array(m.get("learned_skills", []))
	for next_raw in m.get("learnable_skills", []):
		var next_id := String(next_raw)
		if learned.has(next_id):
			continue
		var nsk := DataRegistry.get_skill(next_id)
		if String(nsk.get("replaces", "")) == sid:
			return next_id
	return ""

func _is_skill_equipped(m: Dictionary, sid: String) -> bool:
	var sk := DataRegistry.get_skill(sid)
	var k := String(sk.get("kind", "active"))
	if k == "passive": return String(m.get("equipped_passive", "")) == sid
	if k == "movement": return String(m.get("equipped_movement", "")) == sid
	return Array(m.get("equipped_active", [])).has(sid)

func _show_skill_slot(_m: Dictionary, sid: String) -> void:
	_skill_cat = "all"
	_selected_skill_id = sid
	rebuild()

func _build_skills_page() -> void:
	_add_character_strip()
	var m: Dictionary = GameState.party[selected_char_id]

	# Mode Switch + Category Filters + JP Seal
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 6)
	_body_host.add_child(top_bar)

	var cats := [{"id":"all","label":"全部武学"}, {"id":"active","label":"招式"},
		{"id":"passive","label":"心法"}, {"id":"movement","label":"身法"}]
	for ct in cats:
		var cid := String(ct["id"])
		var cb := Button.new()
		cb.text = String(ct["label"])
		cb.custom_minimum_size = Vector2(72, 28)
		cb.add_theme_font_size_override("font_size", 13)
		if _skill_cat == cid:
			UITheme.style_jade_button(cb)
		cb.pressed.connect(func():
			AudioManager.play_sfx("click")
			_skill_cat = cid
			_selected_skill_id = ""
			rebuild()
		)
		top_bar.add_child(cb)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(sp)

	var rub_suffix := ""
	if selected_char_id == GameState.PROTAGONIST_ID:
		var rc := (1 if GameState.has_item("star_rubbing_1") else 0) + (1 if GameState.has_item("star_rubbing_2") else 0) + (1 if GameState.has_item("star_rubbing_3") else 0)
		rub_suffix = "  ·  星碑 %d/3" % rc
	var jp_lbl := Label.new()
	jp_lbl.text = "可用 JP：%d%s" % [int(m.get("jp", 0)), rub_suffix]
	jp_lbl.add_theme_font_override("font", UITheme.get_title_font())
	jp_lbl.add_theme_font_size_override("font_size", 16)
	jp_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.42))
	top_bar.add_child(jp_lbl)

	# Compact 5-Slot Equipped Skill Rail (Always visible on Skills page; right-click any slot for local detail/unequip/upgrade!)
	var rail_hb := HBoxContainer.new()
	rail_hb.add_theme_constant_override("separation", 5)
	_body_host.add_child(rail_hb)
	var eq_act: Array = Array(m.get("equipped_active", []))
	var rail_defs := [
		{"label": "主一", "sid": String(eq_act[0]) if eq_act.size() > 0 else "", "kind": "active"},
		{"label": "主二", "sid": String(eq_act[1]) if eq_act.size() > 1 else "", "kind": "active"},
		{"label": "主三", "sid": String(eq_act[2]) if eq_act.size() > 2 else "", "kind": "active"},
		{"label": "心法", "sid": String(m.get("equipped_passive", "")), "kind": "passive"},
		{"label": "身法", "sid": String(m.get("equipped_movement", "")), "kind": "movement"}
	]
	for rd in rail_defs:
		var rsid := String(rd["sid"])
		var rkind := String(rd["kind"])
		var rb := Button.new()
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rb.custom_minimum_size = Vector2(90, 30)
		rb.clip_text = true
		rb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		rb.add_theme_font_size_override("font_size", 13)
		if rsid != "":
			var rsk := DataRegistry.get_skill(rsid)
			var upg := _find_direct_upgrade_skill(m, rsid)
			var upg_mark := " ↑" if (upg != "" and String(SkillTree.evaluate_node(m, upg, GameState.world_flags, GameState.inventory).get("status", "")) == "learnable") else ""
			rb.text = "%s·%s%s" % [String(rd["label"]), String(rsk.get("name", rsid)), upg_mark]
			UITheme.style_jade_button(rb)
			rb.pressed.connect(func():
				AudioManager.play_sfx("click")
				_show_skill_slot(m, rsid)
			)
			_bind_row(rb, Callable(), func(pos: Vector2):
				_selected_skill_id = rsid
				_show_skill_context_popup(pos, m, rsid)
			)
		else:
			rb.text = "%s·空" % String(rd["label"])
			rb.pressed.connect(func():
				AudioManager.play_sfx("click")
				_skill_cat = rkind
				_selected_skill_id = ""
				rebuild()
			)
		rail_hb.add_child(rb)

	var rows := _ledger()
	var ids := _get_filtered_skill_ids(m)
	if ids.is_empty():
		rows.add_child(_ink("此人尚无这类武学线索。"))
	for sid in ids:
		var row := _build_skill_ledger_row(m, sid, DataRegistry.get_skill(sid))
		rows.add_child(row)
		if sid == _selected_skill_id:
			rows.get_parent().call_deferred("ensure_control_visible", row)

func _shrine_note(m: Dictionary, sid: String) -> String:
	if m.id != GameState.PROTAGONIST_ID or sid not in GameState.SHRINE_SKILLS:
		return ""
	if sid not in m.learned_skills:
		return "另可寻古槐石龛秘卷直授"
	if sid in m.get("shrine_taught", []):
		return "石龛秘卷直授 · 不耗 JP"
	if not m.has("shrine_taught") and GameState.collected_spots.has("huaiyin_shrine_scroll"):
		return "已得石龛秘卷 · 可免前置"
	return ""

func _build_skill_ledger_row(m: Dictionary, sid: String, sk: Dictionary) -> PanelContainer:
	var is_sel := sid == _selected_skill_id
	var learned := Array(m.get("learned_skills", [])).has(sid)
	var eq := learned and _is_skill_equipped(m, sid)
	var row := PanelContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.custom_minimum_size = Vector2(0, 44)
	row.add_theme_stylebox_override("panel", UITheme.make_ledger_row(is_sel, eq))

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	row.add_child(hb)
	hb.add_child(HanIconBadge.for_skill(sk, 46.0))

	var name_l := Label.new()
	var upg_id := _find_direct_upgrade_skill(m, sid) if learned else ""
	var upg_ready := upg_id != "" and String(SkillTree.evaluate_node(m, upg_id, GameState.world_flags, GameState.inventory).get("status", "")) == "learnable"
	name_l.text = String(sk.get("name", sid)) + ("  ★可升阶" if upg_ready else "")
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.add_theme_font_size_override("font_size", 19)
	name_l.add_theme_color_override("font_color", Color(0.50, 0.14, 0.08) if is_sel else Color(0.20, 0.12, 0.07))
	hb.add_child(name_l)

	var ev := SkillTree.evaluate_node(m, sid, GameState.world_flags, GameState.inventory)
	var note := _shrine_note(m, sid)
	var status := "已装配" if eq else "已习得"
	if not learned:
		status = "可研习 · %d JP" % ev.jp_cost if ev.ok else "未解锁"
		if not ev.ok:
			note = ev.reason + ("　" + note if note != "" else "")
	if note.is_empty():
		note = {"movement":"身法", "active":"招式", "passive":"心法"}.get(sk.kind, "")
	var hint := _ink(note, 16)
	hint.custom_minimum_size.x = 382
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hb.add_child(hint)
	var tag := _ink(status, 17)
	tag.custom_minimum_size.x = 142
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tag.add_theme_color_override("font_color", Color("236347") if eq or ev.ok else Color("754825"))
	hb.add_child(tag)
	var open := func(pos: Vector2):
		_selected_skill_id = sid
		_show_skill_context_popup(pos, m, sid)
	_bind_row(row, func(): open.call(get_viewport().get_mouse_position()), open)
	return row

func _build_skill_req_lines(m: Dictionary, sk: Dictionary, ev: Dictionary) -> Array[String]:
	var rlines: Array[String] = []
	var cost := int(ev.get("jp_cost", 0))
	var jp_ok := int(m.get("jp", 0)) >= cost
	rlines.append("%s 需 %d JP（余 %d）" % ["✓" if jp_ok else "○", cost, int(m.get("jp", 0))])
	var min_lv := int(sk.get("min_level", 1))
	if min_lv > 1:
		rlines.append("%s 需 Lv.%d（当前 Lv.%d）" % ["✓" if int(m.get("level", 1)) >= min_lv else "○", min_lv, int(m.get("level", 1))])
	for pr_raw in ev.get("prereqs", []):
		var pr := String(pr_raw)
		var has_pr := Array(m.get("learned_skills", [])).has(pr)
		var pname := String(DataRegistry.get_skill(pr).get("name", pr))
		rlines.append("%s 前置：%s" % ["✓" if has_pr else "○", pname])
	var qid := String(sk.get("requires_qualification", ""))
	if qid != "":
		var qok := String(ev.get("missing_qualification", "")) == ""
		rlines.append("%s 资格：%s" % ["✓" if qok else "○", String(sk.get("qualification_hint", qid))])
	return rlines

# Local Right-Click Contextual Popover for Skills (Details + Equip / Unequip / Learn / Direct Upgrade!)
func _show_skill_context_popup(at: Vector2, m: Dictionary, sid: String) -> void:
	_dismiss_popup()
	var sk := DataRegistry.get_skill(sid)
	if sk.is_empty() or m.id != selected_char_id:
		return
	_popup = PanelContainer.new()
	_popup.custom_minimum_size = Vector2(365, 0)
	_popup.add_theme_stylebox_override("panel", UITheme.make_lacquer_folio(10, 8))
	add_child(_popup)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	_popup.add_child(vb)

	# Local Header: Icon + Name + Numbers
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	vb.add_child(hdr)
	hdr.add_child(HanIconBadge.for_skill(sk, 34.0))
	var hvb := VBoxContainer.new()
	hvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hvb.add_theme_constant_override("separation", 1)
	hdr.add_child(hvb)
	var nm := Label.new()
	nm.text = String(sk.get("name", sid))
	nm.add_theme_font_override("font", UITheme.get_title_font())
	nm.add_theme_font_size_override("font_size", 17)
	nm.add_theme_color_override("font_color", Color(0.99, 0.89, 0.54))
	hvb.add_child(nm)

	var k := String(sk.get("kind", "active"))
	var stat_l := Label.new()
	if k == "active":
		var rng := int(sk.get("range", 1))
		var aoe := int(sk.get("aoe_radius", 0))
		var rtxt := "周%d格" % aoe if aoe > 0 else "距%d" % rng
		var pmult := float(sk.get("power_mult", 0.0))
		var ptxt := "威力%.0f%%" % (pmult * 100.0) if pmult > 0.0 else "辅助"
		stat_l.text = "蓝%d · 耗%d · %s · %s" % [int(sk.get("mp_cost", 0)), int(sk.get("delay", 95)), rtxt, ptxt]
	else:
		stat_l.text = "%s · %s" % ["心法" if k == "passive" else "身法", _format_item_bonuses_short(sk)]
	stat_l.add_theme_font_size_override("font_size", 16)
	stat_l.add_theme_color_override("font_color", Color(0.94, 0.86, 0.68))
	hvb.add_child(stat_l)

	# Concise Local Description
	var desc := Label.new()
	desc.custom_minimum_size = Vector2(343, 0)
	desc.text = String(sk.get("description", ""))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 16)
	desc.add_theme_color_override("font_color", Color(0.89, 0.84, 0.72))
	vb.add_child(desc)

	var learned := Array(m.get("learned_skills", [])).has(sid)
	var ev := SkillTree.evaluate_node(m, sid, GameState.world_flags, GameState.inventory)
	var note := _shrine_note(m, sid)
	if ev.status == "locked":
		stat_l.hide()
		desc.visible = not note.is_empty()
		desc.text = note
	elif not note.is_empty():
		desc.text += "\n" + note
	if learned:
		var followups: Array[String] = []
		for next_id in m.get("learnable_skills", []):
			var next := DataRegistry.get_skill(next_id)
			if sid in next.get("prereqs", []) and next_id not in m.learned_skills:
				followups.append("%s (%d JP)" % [next.name, int(next.get("jp_cost", 0))])
		if not followups.is_empty():
			var upcoming := Label.new()
			upcoming.text = "后续可研：" + "、".join(followups)
			upcoming.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			upcoming.add_theme_font_size_override("font_size", 13)
			upcoming.add_theme_color_override("font_color", Color(1.0, 0.85, 0.48))
			vb.add_child(upcoming)

		if m.get("learned_skills", []).has("guamu_xiangkan"):
			var growth := Label.new()
			var layers := GameState.guamu_stacks(m)
			growth.text = "刮目相看 · %d/6 层" % layers
			if m.get("equipped_passive") != "guamu_xiangkan":
				growth.text += "（未装配，层数保留）"
			else:
				var stats := GameState.stats_for_member(m)
				var base := GameState.stats_for_member(m, false)
				growth.text += "  攻+%d 防+%d 速+%d 血+%d" % [stats.atk - base.atk, stats.def - base.def, stats.spd - base.spd, stats.max_hp - base.max_hp]
			growth.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			growth.add_theme_font_size_override("font_size", 13)
			growth.add_theme_color_override("font_color", Color(0.64, 0.90, 0.70))
			vb.add_child(growth)
	if not learned:
		var req_l := Label.new()
		req_l.custom_minimum_size = Vector2(343, 0)
		req_l.text = "\n".join(_build_skill_req_lines(m, sk, ev))
		req_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		req_l.add_theme_font_size_override("font_size", 16)
		req_l.add_theme_color_override("font_color", Color(0.95, 0.84, 0.56))
		vb.add_child(req_l)

	vb.add_child(_make_divider(true))

	# Direct Contextual Actions
	var act_hb := HBoxContainer.new()
	act_hb.add_theme_constant_override("separation", 6)
	vb.add_child(act_hb)

	if learned:
		var eq := _is_skill_equipped(m, sid)
		var full := _needs_active_swap(m, sid)
		var eq_btn := Button.new()
		eq_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		eq_btn.custom_minimum_size = Vector2(0, 32)
		eq_btn.add_theme_font_size_override("font_size", 14)
		eq_btn.text = "换下一招" if full else ("卸下" if eq else "装配")
		if eq: UITheme.style_jade_button(eq_btn)
		else: UITheme.style_crimson_button(eq_btn)
		eq_btn.pressed.connect(func():
			_dismiss_popup()
			_toggle_skill(sid)
		)
		act_hb.add_child(eq_btn)

		var upg_id := _find_direct_upgrade_skill(m, sid)
		if upg_id != "":
			var usk := DataRegistry.get_skill(upg_id)
			var uev := SkillTree.evaluate_node(m, upg_id, GameState.world_flags, GameState.inventory)
			var upg_btn := Button.new()
			upg_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			upg_btn.custom_minimum_size = Vector2(0, 32)
			upg_btn.add_theme_font_size_override("font_size", 13)
			if String(uev.get("status", "locked")) == "learnable":
				upg_btn.text = "升级 · %d JP" % int(uev.get("jp_cost", 0))
				UITheme.style_crimson_button(upg_btn)
				upg_btn.pressed.connect(func():
					_dismiss_popup()
					_learn(upg_id, m.id)
				)
			else:
				var min_lv := int(usk.get("min_level", 1))
				if int(m.get("level", 1)) < min_lv:
					upg_btn.text = "升级需 Lv.%d" % min_lv
				else:
					upg_btn.text = "升级需 %d JP" % int(uev.get("jp_cost", 0))
				upg_btn.disabled = true
			act_hb.add_child(upg_btn)
	else:
		var l_btn := Button.new()
		l_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l_btn.custom_minimum_size = Vector2(0, 32)
		l_btn.add_theme_font_size_override("font_size", 14)
		if String(ev.get("status", "locked")) == "learnable":
			var verb := "升级" if String(sk.get("replaces", "")) != "" else "研习"
			l_btn.text = "%s · %d JP" % [verb, int(ev.get("jp_cost", 0))]
			UITheme.style_crimson_button(l_btn)
			l_btn.pressed.connect(func():
				_dismiss_popup()
				_learn(sid, m.id)
			)
		else:
			l_btn.text = "条件未满"
			l_btn.disabled = true
		act_hb.add_child(l_btn)

	_place_popup(at)

# =============================================================================
# PAGE 3: 装备 (单列穿戴与换装对比)
# =============================================================================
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
	var open := _goods_popup.bind(iid, slot, worn)
	_bind_row(row, func(): open.call(get_viewport().get_mouse_position()), open)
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
			actions["给%s换上" % GameState.party[selected_char_id].name] = _wear.bind(iid, slot)
	elif slot == "consumable" and (item.get("heal_hp", 0) > 0 or item.get("heal_mp", 0) > 0):
		for cid in GameState.party_order:
			var m: Dictionary = GameState.party[cid]
			actions["给%s服用　血%d · 内%d" % [m.name, m.hp, m.mp]] = _take.bind(cid, iid)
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
	hdr.text = "出战四席 %d/%d   ·   同行 %d 人" % [sq.size(), GameState.MAX_BATTLE_SQUAD, GameState.party_order.size()]
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_font_override("font", UITheme.get_title_font())
	hdr.add_theme_font_size_override("font_size", 17)
	hdr.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56))
	top_hb.add_child(hdr)

	var banter_b := Button.new()
	var has_comp := GameState.party_order.size() > 1
	var unseen := has_comp and PartyBanter.has_unseen_banter(GameState, GameState.current_scene)
	banter_b.text = "同行闲谈 ● [T]" if unseen else "同行闲谈 [T]"
	banter_b.disabled = not has_comp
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
	_bind_row(row, sel_fn, func(pos: Vector2):
		_party_selected_id = cid
		_show_action_popup(pos, r_acts)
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
		{"id": "factions", "label": "三阵营归位"},
		{"id": "clues", "label": "线索与秘技"},
		{"id": "trade", "label": "跨城行商志"}
	]:
		var sid := String(st["id"])
		var b := Button.new()
		b.text = String(st["label"])
		b.custom_minimum_size = Vector2(118, 30)
		b.add_theme_font_size_override("font_size", 14)
		if _journal_subtab == sid: UITheme.style_jade_button(b)
		b.pressed.connect(func():
			AudioManager.play_sfx("click")
			_journal_subtab = sid
			rebuild()
		)
		sub_hb.add_child(b)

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

	if _journal_subtab == "factions":
		var fp: Dictionary = GameState.get_faction_progress()
		for fkey in ["wei", "shu", "wu"]:
			var fd: Dictionary = fp[fkey]
			var unlocked := bool(fd["strategist_unlocked"])
			var row_p := PanelContainer.new()
			row_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row_p.add_theme_stylebox_override("panel", UITheme.make_ledger_row(false, unlocked))
			box.add_child(row_p)
			var cv := VBoxContainer.new()
			cv.add_theme_constant_override("separation", 3)
			row_p.add_child(cv)
			var hlist: Array = fd["heroes"]
			var hstr := "、".join(hlist) if not hlist.is_empty() else "暂无"
			var hl := Label.new()
			hl.text = "◆ %s — 已归位 %d/%d（%s）" % [String(fd["name"]), int(fd["count"]), int(fd["strategist_target"]), hstr]
			hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			hl.add_theme_font_override("font", UITheme.get_title_font())
			hl.add_theme_font_size_override("font_size", 16)
			hl.add_theme_color_override("font_color", Color(0.45, 0.16, 0.10))
			cv.add_child(hl)
			var sl := Label.new()
			sl.text = "军师线索：%s" % String(fd["strategist_name"])
			sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sl.add_theme_font_size_override("font_size", 14)
			sl.add_theme_color_override("font_color", Color(0.16, 0.44, 0.28) if unlocked else Color(0.42, 0.30, 0.18))
			cv.add_child(sl)
			for ev_s in fd["events"]:
				var el := Label.new()
				el.text = "・" + String(ev_s)
				el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				el.add_theme_font_size_override("font_size", 13)
				cv.add_child(el)
	elif _journal_subtab == "clues":
		var rub_1 := "✓" if GameState.has_star_trial(1) else "○"
		var rub_2 := "✓" if GameState.has_star_trial(2) else "○"
		var rub_3 := "✓" if GameState.has_star_trial(3) else "○"
		var rub_cnt := (1 if GameState.has_item("star_rubbing_1") else 0) + (1 if GameState.has_item("star_rubbing_2") else 0) + (1 if GameState.has_item("star_rubbing_3") else 0)
		var xc_clues := (1 if GameState.has_item("xuchang_clue_seal") else 0) + (1 if GameState.has_item("xuchang_clue_ledger") else 0) + (1 if GameState.has_item("xuchang_clue_luheng_letter") else 0)
		var xy_clue := "已平定" if bool(GameState.world_flags.get("xunyu_tuntian_resolved", false)) else ("鱼鳞簿%s · 勘伪笺%s" % ["✓" if GameState.has_item("runan_land_counterfoil") else "○", "✓" if GameState.has_item("cui_forged_deed_note") else "○"])
		var sima_clue := "已持【河内司马氏封缄密札】（静候北道贯通）" if bool(GameState.world_flags.get("sima_yi_note_received", false)) else ("已触发，请赴许昌驿亭查收河内密札" if GameState.get_faction_hero_count("wei") >= GameState.STRATEGIST_THRESHOLD else "未开启（需曹魏归位 3/3，当前 %d/3）" % GameState.get_faction_hero_count("wei"))
		var ny_clue := "已平定（关羽归位）" if GameState.has_hero("guanyu") else "已持【解良苦主冤状】" if GameState.has_item("xieliang_petition") else ("已阅海捕文书" if bool(GameState.world_flags.get("nanyang_saw_bounty", false)) else "未查探")
		var zy_clue := "已平定（赵云归位 · 已获【博望急报密函】）" if bool(GameState.world_flags.get("nanyang_zhaoyun_resolved", false)) else ("已持【干艾烟束】（可往博望坡声东击西）" if GameState.has_item("bowang_smoke_bundle") else ("进行中（宛西博望坡口）" if bool(GameState.world_flags.get("nanyang_zhaoyun_started", false)) else "未查探（宛西古驿西北博望坡口）"))
		var cs_clue := GameState.ganning_clue()
		var ls_clue := "已化解（鲁肃归心 · 战后银两+25% / 行商单价+4两）" if bool(GameState.world_flags.get("chaisang_lusu_resolved", false)) else ("已持【柴桑水运平粜义约】" if GameState.has_item("chaisang_freight_pact") else ("进行中" if bool(GameState.world_flags.get("chaisang_lusu_started", false)) else "未查探"))
		var lm_clue := GameState.lumeng_clue()
		var zhouyu_clue := "已持【建业焦尾琴笺】（静候水路东通建业）" if bool(GameState.world_flags.get("zhou_yu_letter_received", false)) else ("已触发，请赴柴桑江口向「建业水师急使」查收琴笺" if GameState.get_faction_hero_count("wu") >= GameState.STRATEGIST_THRESHOLD else "未开启（需东吴归位 3/3，当前 %d/3）" % GameState.get_faction_hero_count("wu"))

		var cl := Label.new()
		cl.text = "当前线索：%s\n\n" % GameState.get_quest_objective() + \
			"・主角德行：智 %d ｜ 仁 %d ｜ 勇 %d\n" % [GameState.wisdom, GameState.benevolence, GameState.courage] + \
			"・九曜星落斩拓片 %d/3 %s　试炼奖励：许昌%s · 南阳%s · 柴桑%s\n" % [rub_cnt, "【已解锁参悟】" if bool(GameState.world_flags.get("qual_tri_star_rubbings", false)) else "", rub_1, rub_2, rub_3] + \
			"・许昌假军令案线索：%d/3（伪印朱砂/调粮底簿/暗脉密函）\n" % xc_clues + \
			"・许昌屯田黄册错籍案（荀彧）：%s\n" % xy_clue + \
			"・曹魏军师线索（司马懿）：%s\n" % sima_clue + \
			"・南阳解良义护线索（关羽）：%s\n" % ny_clue + \
			"・南阳博望护民密函线索（赵云）：%s\n" % zy_clue + \
			"・柴桑失米冤狱线索（甘宁）：%s\n" % cs_clue + \
			"・柴桑指囷平粜线索（鲁肃）：%s\n" % ls_clue + \
			"・柴桑沙洲脱险与三卷兵书（吕蒙）：%s\n" % lm_clue + \
			"・东吴军师线索（周瑜）：%s" % zhouyu_clue
		var letter := preload("res://scripts/world/huaiyin_letter.gd").journal()
		if letter != "":
			cl.text += "\n・槐荫家书 · " + letter
		var entry := preload("res://scripts/world/borrowed_bowl.gd").journal()
		if entry != "":
			cl.text += "\n・槐荫见闻 · " + entry
		var xentry := preload("res://scripts/world/xuchang_lamp.gd").journal()
		if xentry != "":
			cl.text += "\n・许昌见闻 · " + xentry
		var centry := preload("res://scripts/world/chaisang_ferry.gd").journal()
		if centry != "":
			cl.text += "\n・柴桑见闻 · " + centry
		var nentry := preload("res://scripts/world/nanyang_scroll.gd").journal()
		if nentry != "":
			cl.text += "\n・南阳见闻 · " + nentry
		cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cl.add_theme_font_size_override("font_size", 14)
		box.add_child(cl)
	else:
		var tl1 := Label.new()
		var xtrade_note := "（许昌活账房：外地商货在许昌售卖每份 +6 两）" if preload("res://scripts/world/xuchang_lamp.gd").has_trade_bonus() else ""
		var ctrade_note := "（柴桑义修仓：外地商货在柴桑售卖每份 +6 两）" if preload("res://scripts/world/chaisang_ferry.gd").has_trade_bonus() else ""
		tl1.text = TradeSystem.get_journal_summary(GameState) + "\n・当前银两：%d 两%s%s%s" % [
			GameState.gold,
			"（鲁肃「敦厚长者」：外地商货单价 +4 两，野外战银两 +25%）" if GameState.has_active_passive("lusu", "dunhou_zhangzhe") else "",
			xtrade_note,
			ctrade_note
		]
		tl1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tl1.add_theme_font_size_override("font_size", 14)
		box.add_child(tl1)

		box.add_child(_make_divider(false))
		for cid in ["huaiyin", "xuchang", "nanyang", "chaisang"]:
			var gid := TradeSystem.get_city_export_id(cid)
			var g: Dictionary = TradeSystem.GOODS[gid]
			var row_l := Label.new()
			row_l.text = "・%s：%s（单价 %d 两 · 库存 %d 份 · 宜往 %s）" % [
				String(TradeSystem.CITY_NAMES[cid]), String(g["name"]), TradeSystem.get_buy_price(cid),
				TradeSystem.get_city_stock(GameState, cid), String(g["best_dest"])
			]
			row_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			row_l.add_theme_font_size_override("font_size", 14)
			box.add_child(row_l)

# =============================================================================
# PAGE 7: 系统 (Multi-Slot Save / Load + Key Reference + Title Return)
# =============================================================================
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

	var guide := Label.new()
	guide.text = "按键：WASD/左键 行走 · E 交谈/进门 · 右键/Tab 菜单 · J 纪事 · T 闲谈 · M 地图 · Q 护粮追踪 · Esc 返回"
	guide.add_theme_font_size_override("font_size", 13)
	guide.add_theme_color_override("font_color", Color(0.86, 0.80, 0.66))
	_body_host.add_child(guide)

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
	if mouse and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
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
			var bind: Dictionary = _row_bindings[ctrl]
			if event.button_index == MOUSE_BUTTON_RIGHT:
				var rfn: Callable = bind.get("right", Callable())
				if rfn.is_valid():
					rfn.call(event.position)
					get_viewport().set_input_as_handled()
					return
			else:
				if get_viewport().gui_get_hovered_control() is Button and not (ctrl is Button):
					return
				var lfn: Callable = bind.get("left", Callable())
				if lfn.is_valid():
					lfn.call()
					get_viewport().set_input_as_handled()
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
