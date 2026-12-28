class_name GameMenuModal
extends Control

# Round 20 Unified Classical Han-Era In-Game Menu (Inspired by 2002 《三国群侠传》)
# - 7 Independent Dedicated Pages: 状态 / 技能 / 装备 / 物品 / 队伍 / 纪事 / 系统
# - Strict anti-overflow architecture: ZERO horizontal scrollbars across all resolutions (1280x720, 1920x1080, shrunk)
# - Fixed paginated grids + mouse-wheel page flip (no nested scroll chaos, no clipped long buttons)
# - Preserves selected_char_id & active_tab across open/close; right-click or Esc cleanly closes & returns to exploration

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

var active_tab: String = "status"
var selected_char_id: String = "lin_qingyun"

static var _persisted_tab: String = "status"
static var _persisted_char_id: String = "lin_qingyun"

# Per-tab persistent sub-state
var _status_show_bio: bool = false
var _char_page: int = 0

var _skill_mode: String = "learn" # "equip" | "learn"
var _skill_cat: String = "all"
const SKILLS_PER_PAGE := 6
var _skill_page: int = 0
var _selected_skill_id: String = ""

var _equip_slot: String = "weapon" # "weapon" | "armor" | "accessory"
var _equip_page: int = 0
var _selected_equip_item_id: String = ""

var _item_cat: String = "all" # "all" | "consumable" | "gear" | "accessory" | "trade" | "quest"
var _item_page: int = 0
var _selected_item_id: String = ""
var _item_use_target_id: String = "lin_qingyun"

var _party_bench_page: int = 0
var _party_selected_id: String = "lin_qingyun"

var _journal_subtab: String = "factions" # "factions" | "clues" | "trade"
var _system_mode: String = "save" # "save" | "load"

var _frame: PanelContainer
var _tab_buttons: Dictionary = {}
var _gold_badge: Label
var _body_host: VBoxContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UITheme.get_game_theme()

	var dimmer := ColorRect.new()
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.06, 0.04, 0.02, 1.0)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dimmer)

	# Centered classical lacquer-rimmed parchment frame (1168x644 inside 1280x720 canvas_items stretch, reserving top 50px band for toasts)
	_frame = PanelContainer.new()
	_frame.position = Vector2(56, 50)
	_frame.custom_minimum_size = Vector2(1168, 644)
	_frame.size = Vector2(1168, 644)
	_frame.clip_contents = true
	_frame.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.95, 0.90, 0.79, 1.0), Color(0.42, 0.24, 0.12), 4, 10))
	add_child(_frame)

	var root_vb := VBoxContainer.new()
	root_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vb.add_theme_constant_override("separation", 8)
	_frame.add_child(root_vb)

	# --- TOP NAVIGATION RAIL (7 Independent Tabs + Silver + Close) ---
	var header_panel := PanelContainer.new()
	header_panel.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.20, 0.13, 0.09, 0.98), Color(0.84, 0.67, 0.36), 2, 6))
	root_vb.add_child(header_panel)

	var hdr_hb := HBoxContainer.new()
	hdr_hb.add_theme_constant_override("separation", 8)
	header_panel.add_child(hdr_hb)

	var brand := Label.new()
	brand.text = "群侠录"
	brand.custom_minimum_size = Vector2(82, 0)
	brand.add_theme_font_override("font", UITheme.get_title_font())
	brand.add_theme_font_size_override("font_size", 22)
	brand.add_theme_color_override("font_color", Color(0.99, 0.88, 0.54))
	hdr_hb.add_child(brand)

	for t in TABS:
		var tid := String(t["id"])
		var btn := Button.new()
		btn.text = String(t["label"])
		btn.custom_minimum_size = Vector2(88, 36)
		btn.clip_text = true
		btn.add_theme_font_size_override("font_size", 16)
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
	_gold_badge.text = "银两：0 两"
	_gold_badge.add_theme_font_size_override("font_size", 15)
	_gold_badge.add_theme_color_override("font_color", Color(0.99, 0.84, 0.44))
	hdr_hb.add_child(_gold_badge)

	var close_btn := Button.new()
	close_btn.text = "关闭 [Esc]"
	close_btn.custom_minimum_size = Vector2(106, 36)
	close_btn.add_theme_font_size_override("font_size", 14)
	close_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		close_menu()
	)
	hdr_hb.add_child(close_btn)

	# --- DYNAMIC PAGE BODY HOST ---
	_body_host = VBoxContainer.new()
	_body_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_host.clip_contents = true
	_body_host.add_theme_constant_override("separation", 8)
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
	if not GameState.party.has(_item_use_target_id) and not GameState.party_order.is_empty():
		_item_use_target_id = GameState.party_order[0]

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
	_objects.clear()
	for c in _body_host.get_children():
		_body_host.remove_child(c)
		c.queue_free()
	_frame.reset_size()

func rebuild() -> void:
	if not visible:
		return
	_ensure_valid_char()
	_persisted_tab = active_tab
	_persisted_char_id = selected_char_id
	_gold_badge.text = "银两：%d 两" % GameState.gold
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
# SHARED COMPACT CHARACTER STRIP (No Horizontal Scrollbar, Supports 7+ Heroes!)
# =============================================================================
func select_character(cid: String) -> void:
	if not GameState.party.has(cid):
		return
	selected_char_id = cid
	var idx := GameState.party_order.find(cid)
	if idx >= 0:
		_char_page = idx / 7

func _add_character_strip() -> void:
	if GameState.party_order.size() == 1:
		var single := Label.new()
		var member: Dictionary = GameState.party[selected_char_id]
		single.text = "◆ %s　Lv.%d　　左键查看　右键操作" % [member.name, member.level]
		single.add_theme_font_size_override("font_size", 15)
		single.add_theme_color_override("font_color", Color(0.42, 0.16, 0.1))
		_body_host.add_child(single)
		return
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.91, 0.85, 0.72, 0.95), Color(0.56, 0.40, 0.22), 2, 6))
	_body_host.add_child(bar)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	bar.add_child(hb)

	var per_page := 7
	var total := GameState.party_order.size()
	var max_page := maxi(0, (total - 1) / per_page)
	_char_page = clampi(_char_page, 0, max_page)

	if max_page > 0:
		var prev_b := Button.new()
		prev_b.text = "◀"
		prev_b.custom_minimum_size = Vector2(34, 32)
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
		btn.text = "%s·%s" % [String(m["name"]), "出" if in_sq else "待"]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(118, 34)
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
			_skill_page = 0
			_selected_skill_id = ""
			_equip_page = 0
			_selected_equip_item_id = ""
			rebuild()
		)
		hb.add_child(btn)

	if max_page > 0:
		var next_b := Button.new()
		next_b.text = "▶"
		next_b.custom_minimum_size = Vector2(34, 32)
		next_b.disabled = _char_page >= max_page
		next_b.pressed.connect(func():
			AudioManager.play_sfx("click")
			_char_page = mini(max_page, _char_page + 1)
			rebuild()
		)
		hb.add_child(next_b)

func _make_bar_row(label_txt: String, cur_v: int, max_v: int, fill_col: Color) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	var lbl := Label.new()
	lbl.text = label_txt
	lbl.custom_minimum_size = Vector2(56, 0)
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", Color(0.32, 0.19, 0.10))
	hb.add_child(lbl)

	var bar := ProgressBar.new()
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size = Vector2(160, 22)
	bar.min_value = 0
	bar.max_value = maxi(1, max_v)
	bar.value = clampi(cur_v, 0, maxi(1, max_v))
	bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.20, 0.15, 0.11, 0.92)
	bg.set_corner_radius_all(4)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_col
	fg.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	hb.add_child(bar)

	var val := Label.new()
	val.text = "%d / %d" % [cur_v, max_v]
	val.custom_minimum_size = Vector2(96, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.add_theme_font_size_override("font_size", 15)
	val.add_theme_color_override("font_color", Color(0.22, 0.13, 0.08))
	hb.add_child(val)
	return hb

func _make_stat_tile(title: String, val_str: String, accent: Color = Color(0.45, 0.16, 0.10)) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.97, 0.93, 0.84), Color(0.66, 0.50, 0.30), 2, 6))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	p.add_child(vb)
	var t := Label.new()
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 13)
	t.add_theme_color_override("font_color", Color(0.42, 0.28, 0.16))
	vb.add_child(t)
	var v := Label.new()
	v.text = val_str
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_theme_font_override("font", UITheme.get_title_font())
	v.add_theme_font_size_override("font_size", 22)
	v.add_theme_color_override("font_color", accent)
	vb.add_child(v)
	return p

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
# PAGE 1: 状态 (Status — Pure Glance, Large Portrait, Icon Summaries, Bio Toggle!)
# =============================================================================
func _build_status_page() -> void:
	_add_character_strip()
	var m: Dictionary = GameState.party[selected_char_id]
	var eff := GameState.get_effective_stats(selected_char_id)
	var in_sq := GameState.is_in_battle_squad(selected_char_id)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	_body_host.add_child(cols)

	# LEFT COLUMN (384px): Large Portrait, Name/Title/Faction, Lv/EXP/JP, Bio Fold Toggle
	var left_card := PanelContainer.new()
	left_card.custom_minimum_size = Vector2(384, 0)
	left_card.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.22, 0.15, 0.10, 0.96), Color(0.84, 0.67, 0.36), 3, 8))
	cols.add_child(left_card)

	var lvb := VBoxContainer.new()
	lvb.add_theme_constant_override("separation", 10)
	left_card.add_child(lvb)

	var top_p := HBoxContainer.new()
	top_p.add_theme_constant_override("separation", 14)
	lvb.add_child(top_p)

	var port_frame := PanelContainer.new()
	port_frame.custom_minimum_size = Vector2(148, 148)
	port_frame.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.94, 0.89, 0.78), Color(0.86, 0.68, 0.36), 3, 6))
	top_p.add_child(port_frame)
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(124, 124)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(String(m.get("portrait", ""))):
		pic.texture = load(String(m["portrait"]))
	port_frame.add_child(pic)

	var id_vb := VBoxContainer.new()
	id_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	id_vb.add_theme_constant_override("separation", 5)
	top_p.add_child(id_vb)

	var nm_lbl := Label.new()
	nm_lbl.text = String(m["name"])
	nm_lbl.add_theme_font_override("font", UITheme.get_title_font())
	nm_lbl.add_theme_font_size_override("font_size", 28)
	nm_lbl.add_theme_color_override("font_color", Color(0.99, 0.90, 0.56))
	id_vb.add_child(nm_lbl)

	var title_lbl := Label.new()
	title_lbl.text = "%s\n阵营：%s" % [String(m.get("title", "")), String(m.get("faction", "游侠"))]
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.add_theme_font_size_override("font_size", 15)
	title_lbl.add_theme_color_override("font_color", Color(0.93, 0.87, 0.74))
	id_vb.add_child(title_lbl)

	var sq_lbl := Label.new()
	sq_lbl.text = "◆ 当前状态：%s" % ("四人出战阵容中" if in_sq else "休整待命（共享成长）")
	sq_lbl.add_theme_font_size_override("font_size", 13)
	sq_lbl.add_theme_color_override("font_color", Color(0.56, 0.94, 0.72) if in_sq else Color(0.86, 0.78, 0.62))
	id_vb.add_child(sq_lbl)

	# Level, EXP & Available JP Strip
	var lv := int(m.get("level", 1))
	var exp_v := int(m.get("exp", 0))
	var exp_max := lv * 100
	var jp_v := int(m.get("jp", 0))
	var jp_pct := SkillTree.get_jp_bonus_pct(m)

	var grow_box := PanelContainer.new()
	grow_box.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.16, 0.11, 0.08, 0.92), Color(0.68, 0.52, 0.28), 2, 6))
	lvb.add_child(grow_box)
	var gvb := VBoxContainer.new()
	gvb.add_theme_constant_override("separation", 6)
	grow_box.add_child(gvb)

	var lv_row := HBoxContainer.new()
	gvb.add_child(lv_row)
	var lv_l := Label.new()
	lv_l.text = "等级 Lv.%d" % lv
	lv_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv_l.add_theme_font_override("font", UITheme.get_title_font())
	lv_l.add_theme_font_size_override("font_size", 20)
	lv_l.add_theme_color_override("font_color", Color(0.98, 0.92, 0.76))
	lv_row.add_child(lv_l)

	var jp_l := Label.new()
	jp_l.text = "可用 JP：%d%s" % [jp_v, (" (+%d%%)" % jp_pct) if jp_pct > 0 else ""]
	jp_l.add_theme_font_override("font", UITheme.get_title_font())
	jp_l.add_theme_font_size_override("font_size", 19)
	jp_l.add_theme_color_override("font_color", Color(1.0, 0.84, 0.36))
	lv_row.add_child(jp_l)

	var exp_row := _make_bar_row("经验", exp_v, exp_max, Color(0.84, 0.64, 0.24))
	(exp_row.get_child(0) as Label).add_theme_color_override("font_color", Color(0.92, 0.86, 0.72))
	(exp_row.get_child(2) as Label).add_theme_color_override("font_color", Color(0.92, 0.86, 0.72))
	gvb.add_child(exp_row)

	# Collapsible Bio Drawer (keeps Status page clean & scannable — never dumps long bio by default!)
	var bio_btn := Button.new()
	bio_btn.text = "▾ 收起人物小传" if _status_show_bio else "▸ 查看人物小传"
	bio_btn.custom_minimum_size = Vector2(0, 34)
	bio_btn.add_theme_font_size_override("font_size", 14)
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
		bio_lbl.add_theme_font_size_override("font_size", 14)
		bio_lbl.add_theme_color_override("font_color", Color(0.92, 0.86, 0.74))
		lvb.add_child(bio_lbl)
	else:
		var virtue_card := PanelContainer.new()
		virtue_card.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.16, 0.11, 0.08, 0.88), Color(0.62, 0.46, 0.26), 1, 6))
		lvb.add_child(virtue_card)
		var v_lbl := Label.new()
		v_lbl.text = "主角德行印记\n智 %d   ｜   仁 %d   ｜   勇 %d" % [GameState.wisdom, GameState.benevolence, GameState.courage]
		v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v_lbl.add_theme_font_size_override("font_size", 15)
		v_lbl.add_theme_color_override("font_color", Color(0.95, 0.88, 0.70))
		virtue_card.add_child(v_lbl)

	# RIGHT COLUMN (720px): Vitals & Core Stats + Read-Only Gear Icon Summary + Read-Only Skill Icon Summary
	var rvb := VBoxContainer.new()
	rvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rvb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rvb.add_theme_constant_override("separation", 10)
	cols.add_child(rvb)

	# 1. Vitals & Stats Panel
	var stat_panel := PanelContainer.new()
	stat_panel.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.97, 0.93, 0.83), Color(0.58, 0.40, 0.22), 2, 8))
	rvb.add_child(stat_panel)
	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 8)
	stat_panel.add_child(svb)

	svb.add_child(_make_bar_row("气血", int(m["hp"]), int(eff["max_hp"]), Color(0.24, 0.68, 0.36)))
	svb.add_child(_make_bar_row("内力", int(m["mp"]), int(eff["max_mp"]), Color(0.24, 0.56, 0.84)))

	var stat_grid := HBoxContainer.new()
	stat_grid.add_theme_constant_override("separation", 10)
	svb.add_child(stat_grid)
	stat_grid.add_child(_make_stat_tile("攻击", str(eff["atk"]), Color(0.64, 0.18, 0.12)))
	stat_grid.add_child(_make_stat_tile("防御", str(eff["def"]), Color(0.18, 0.42, 0.54)))
	stat_grid.add_child(_make_stat_tile("速度", str(eff["spd"]), Color(0.56, 0.38, 0.12)))
	stat_grid.add_child(_make_stat_tile("移动", "%d 格" % int(eff["move"]), Color(0.18, 0.48, 0.34)))

	# 2. Read-Only Equipment Icon Summary
	var eq_panel := PanelContainer.new()
	eq_panel.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.96, 0.91, 0.80), Color(0.58, 0.40, 0.22), 2, 8))
	rvb.add_child(eq_panel)
	var eq_vb := VBoxContainer.new()
	eq_vb.add_theme_constant_override("separation", 6)
	eq_panel.add_child(eq_vb)

	var eq_hdr := HBoxContainer.new()
	eq_vb.add_child(eq_hdr)
	var eq_t := Label.new()
	eq_t.text = "当前穿戴摘要"
	eq_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eq_t.add_theme_font_override("font", UITheme.get_title_font())
	eq_t.add_theme_font_size_override("font_size", 17)
	eq_t.add_theme_color_override("font_color", Color(0.42, 0.18, 0.10))
	eq_hdr.add_child(eq_t)
	var eq_hint := Label.new()
	eq_hint.text = "换装请切换顶部【装备】页"
	eq_hint.add_theme_font_size_override("font_size", 12)
	eq_hint.add_theme_color_override("font_color", Color(0.46, 0.34, 0.22))
	eq_hdr.add_child(eq_hint)

	var eq_row := HBoxContainer.new()
	eq_row.add_theme_constant_override("separation", 8)
	eq_vb.add_child(eq_row)
	for slot_def in [{"key": "weapon", "label": "兵器"}, {"key": "armor", "label": "护甲"}, {"key": "accessory", "label": "饰品"}]:
		var skey := String(slot_def["key"])
		var iid := String(m.get(skey, ""))
		var item := DataRegistry.get_item(iid) if iid != "" else {}
		var chip := PanelContainer.new()
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.98, 0.95, 0.88), Color(0.66, 0.50, 0.30), 1, 6))
		eq_row.add_child(chip)
		var ch_hb := HBoxContainer.new()
		ch_hb.add_theme_constant_override("separation", 8)
		chip.add_child(ch_hb)
		ch_hb.add_child(HanIconBadge.for_item(item, 36.0) if not item.is_empty() else HanIconBadge.for_slot_name(skey, 36.0))
		var ch_vb := VBoxContainer.new()
		ch_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ch_hb.add_child(ch_vb)
		var cl1 := Label.new()
		cl1.text = "%s：%s" % [String(slot_def["label"]), String(item.get("name", "未穿戴"))]
		cl1.clip_text = true
		cl1.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cl1.add_theme_font_size_override("font_size", 13)
		ch_vb.add_child(cl1)
		var cl2 := Label.new()
		cl2.text = _format_item_bonuses_short(item) if not item.is_empty() else "空位"
		cl2.clip_text = true
		cl2.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cl2.add_theme_font_size_override("font_size", 12)
		cl2.add_theme_color_override("font_color", Color(0.24, 0.46, 0.30) if not item.is_empty() else Color(0.52, 0.44, 0.34))
		ch_vb.add_child(cl2)

	# 3. Read-Only Equipped Skills Icon Summary (5 Visual Slots!)
	var sk_panel := PanelContainer.new()
	sk_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sk_panel.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.96, 0.91, 0.80), Color(0.58, 0.40, 0.22), 2, 8))
	rvb.add_child(sk_panel)
	var sk_vb := VBoxContainer.new()
	sk_vb.add_theme_constant_override("separation", 6)
	sk_panel.add_child(sk_vb)

	var sk_hdr := HBoxContainer.new()
	sk_vb.add_child(sk_hdr)
	var sk_t := Label.new()
	sk_t.text = "已装配技能摘要（主动 %d/3 · 被动 %d/1 · 身法 %d/1）" % [
		Array(m.get("equipped_active", [])).size(),
		1 if String(m.get("equipped_passive", "")) != "" else 0,
		1 if String(m.get("equipped_movement", "")) != "" else 0
	]
	sk_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sk_t.add_theme_font_override("font", UITheme.get_title_font())
	sk_t.add_theme_font_size_override("font_size", 16)
	sk_t.add_theme_color_override("font_color", Color(0.42, 0.18, 0.10))
	sk_hdr.add_child(sk_t)
	var sk_hint := Label.new()
	sk_hint.text = "研习与装配请切换顶部【技能】页"
	sk_hint.add_theme_font_size_override("font_size", 12)
	sk_hint.add_theme_color_override("font_color", Color(0.46, 0.34, 0.22))
	sk_hdr.add_child(sk_hint)

	var sk_grid := GridContainer.new()
	sk_grid.columns = 3
	sk_grid.add_theme_constant_override("h_separation", 8)
	sk_grid.add_theme_constant_override("v_separation", 6)
	sk_vb.add_child(sk_grid)

	var eq_act: Array = Array(m.get("equipped_active", []))
	var slots_preview: Array = [
		{"tag": "主动一", "sid": String(eq_act[0]) if eq_act.size() > 0 else "", "kind": "active"},
		{"tag": "主动二", "sid": String(eq_act[1]) if eq_act.size() > 1 else "", "kind": "active"},
		{"tag": "主动三", "sid": String(eq_act[2]) if eq_act.size() > 2 else "", "kind": "active"},
		{"tag": "被动心法", "sid": String(m.get("equipped_passive", "")), "kind": "passive"},
		{"tag": "身法步技", "sid": String(m.get("equipped_movement", "")), "kind": "movement"}
	]
	for sp in slots_preview:
		var sid := String(sp["sid"])
		var sk := DataRegistry.get_skill(sid) if sid != "" else {}
		var tile := PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(
			Color(0.92, 0.96, 0.88) if not sk.is_empty() else Color(0.93, 0.89, 0.81),
			Color(0.28, 0.52, 0.36) if not sk.is_empty() else Color(0.64, 0.54, 0.42), 1, 6
		))
		sk_grid.add_child(tile)
		var thb := HBoxContainer.new()
		thb.add_theme_constant_override("separation", 6)
		tile.add_child(thb)
		thb.add_child(HanIconBadge.for_skill(sk, 30.0) if not sk.is_empty() else HanIconBadge.for_slot_name(String(sp["kind"]), 30.0))
		var tvb := VBoxContainer.new()
		tvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		thb.add_child(tvb)
		var l1 := Label.new()
		l1.text = String(sk.get("name", "（空槽）"))
		l1.clip_text = true
		l1.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l1.add_theme_font_size_override("font_size", 13)
		tvb.add_child(l1)
		var l2 := Label.new()
		if sk.is_empty():
			l2.text = String(sp["tag"])
		elif String(sk.get("kind", "active")) == "active":
			l2.text = "蓝%d · 耗%d" % [int(sk.get("mp_cost", 0)), int(sk.get("delay", 95))]
		else:
			l2.text = String(sp["tag"])
		l2.add_theme_font_size_override("font_size", 11)
		l2.add_theme_color_override("font_color", Color(0.36, 0.26, 0.16))
		tvb.add_child(l2)

# =============================================================================
# PAGE 2: 技能 (Dedicated Equip View + Learn/JP View, Paginated, Zero Clipping!)
# =============================================================================
func _get_filtered_skill_ids(m: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if _skill_mode == "equip":
		for sid_raw in m.get("learned_skills", []):
			var sid := String(sid_raw)
			var sk := DataRegistry.get_skill(sid)
			if sk.is_empty(): continue
			var k := String(sk.get("kind", "active"))
			if _skill_cat == "all" or _skill_cat == k:
				out.append(sid)
	else:
		for sid_raw in m.get("learnable_skills", []):
			var sid := String(sid_raw)
			var sk := DataRegistry.get_skill(sid)
			if sk.is_empty(): continue
			var owner := String(sk.get("owner", "any"))
			var has_qual := String(sk.get("requires_qualification", "")) != ""
			var ok_cat := _skill_cat == "all"
			if _skill_cat == "exclusive": ok_cat = (owner != "any" and not has_qual)
			elif _skill_cat == "secret": ok_cat = has_qual
			elif _skill_cat == "common": ok_cat = (owner == "any" and not has_qual)
			if ok_cat:
				out.append(sid)
	return out

func _show_skill_slot(m: Dictionary, sid: String) -> void:
	_skill_mode = "equip"
	_skill_cat = "all"
	_selected_skill_id = sid
	_skill_page = maxi(0, _get_filtered_skill_ids(m).find(sid)) / SKILLS_PER_PAGE
	rebuild()

func _build_skills_page() -> void:
	_add_character_strip()
	var m: Dictionary = GameState.party[selected_char_id]

	# Mode Switcher (技能装配 vs 技能研习) + Category Filters + Fixed JP Badge
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	_body_host.add_child(top_bar)

	for md in [{"id": "equip", "label": "技能装配"}, {"id": "learn", "label": "技能研习（JP）"}]:
		var mid := String(md["id"])
		var b := Button.new()
		b.text = String(md["label"])
		b.custom_minimum_size = Vector2(138, 34)
		b.add_theme_font_size_override("font_size", 15)
		if _skill_mode == mid:
			UITheme.style_crimson_button(b)
		b.pressed.connect(func():
			AudioManager.play_sfx("click")
			_skill_mode = mid
			_skill_cat = "all"
			_skill_page = 0
			_selected_skill_id = ""
			rebuild()
		)
		top_bar.add_child(b)

	var sep := VSeparator.new()
	top_bar.add_child(sep)

	var cats: Array = [
		{"id": "all", "label": "全部"},
		{"id": "active", "label": "主动招式"},
		{"id": "passive", "label": "被动心法"},
		{"id": "movement", "label": "身法步技"}
	] if _skill_mode == "equip" else [
		{"id": "all", "label": "全部可研"},
		{"id": "exclusive", "label": "专属·升阶"},
		{"id": "secret", "label": "师承·秘技"},
		{"id": "common", "label": "通用武学"}
	]
	for ct in cats:
		var cid := String(ct["id"])
		var cb := Button.new()
		cb.text = String(ct["label"])
		cb.custom_minimum_size = Vector2(88, 32)
		cb.add_theme_font_size_override("font_size", 13)
		if _skill_cat == cid:
			UITheme.style_jade_button(cb)
		cb.pressed.connect(func():
			AudioManager.play_sfx("click")
			_skill_cat = cid
			_skill_page = 0
			_selected_skill_id = ""
			rebuild()
		)
		top_bar.add_child(cb)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(sp)

	var jp_pill := PanelContainer.new()
	jp_pill.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.22, 0.14, 0.09), Color(0.92, 0.74, 0.36), 2, 6))
	top_bar.add_child(jp_pill)
	var jp_lbl := Label.new()
	var rub_suffix := ""
	if selected_char_id == GameState.PROTAGONIST_ID:
		var rc := (1 if GameState.has_item("star_rubbing_1") else 0) + (1 if GameState.has_item("star_rubbing_2") else 0) + (1 if GameState.has_item("star_rubbing_3") else 0)
		rub_suffix = "  ｜  星碑 %d/3" % rc
	jp_lbl.text = "可用 JP：%d%s" % [int(m.get("jp", 0)), rub_suffix]
	jp_lbl.add_theme_font_size_override("font_size", 14)
	jp_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.44))
	jp_pill.add_child(jp_lbl)

	# Master-Detail Split (Left Paginated List + Right Fixed Detail Panel)
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	_body_host.add_child(split)

	var left_vb := VBoxContainer.new()
	left_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vb.add_theme_constant_override("separation", 8)
	split.add_child(left_vb)

	# In Equip mode, show Fixed 5-Slot Equipped Skill Rail at top of Left Pane!
	if _skill_mode == "equip":
		var rail_p := PanelContainer.new()
		rail_p.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.92, 0.87, 0.75), Color(0.54, 0.38, 0.20), 2, 6))
		left_vb.add_child(rail_p)
		var rail_hb := HBoxContainer.new()
		rail_hb.add_theme_constant_override("separation", 6)
		rail_p.add_child(rail_hb)
		var eq_act: Array = Array(m.get("equipped_active", []))
		var rail_defs := [
			{"label": "主一", "sid": String(eq_act[0]) if eq_act.size() > 0 else ""},
			{"label": "主二", "sid": String(eq_act[1]) if eq_act.size() > 1 else ""},
			{"label": "主三", "sid": String(eq_act[2]) if eq_act.size() > 2 else ""},
			{"label": "被动", "sid": String(m.get("equipped_passive", ""))},
			{"label": "身法", "sid": String(m.get("equipped_movement", ""))}
		]
		for rd in rail_defs:
			var rsid := String(rd["sid"])
			var rb := Button.new()
			rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rb.custom_minimum_size = Vector2(96, 36)
			rb.clip_text = true
			rb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			rb.add_theme_font_size_override("font_size", 12)
			if rsid != "":
				var rsk := DataRegistry.get_skill(rsid)
				rb.text = "%s·%s" % [String(rd["label"]), String(rsk.get("name", rsid))]
				UITheme.style_jade_button(rb)
				rb.pressed.connect(func():
					AudioManager.play_sfx("click")
					_show_skill_slot(m, rsid)
				)
			else:
				rb.text = "%s·空" % String(rd["label"])
				var kind := "passive" if rd.label == "被动" else ("movement" if rd.label == "身法" else "active")
				rb.pressed.connect(func():
					_skill_cat = kind
					_skill_page = 0
					_selected_skill_id = ""
					rebuild()
				)
				_objects[rb] = {"查看同类技能": rb.pressed.emit}
			rail_hb.add_child(rb)
			if rsid != "":
				_objects[rb] = _skill_actions(m, rsid, _show_skill_slot.bind(m, rsid))

	var ids := _get_filtered_skill_ids(m)
	var per_page := SKILLS_PER_PAGE
	var total_pages := maxi(1, int(ceil(float(ids.size()) / float(per_page))))
	_skill_page = clampi(_skill_page, 0, total_pages - 1)
	var first := _skill_page * per_page
	var selected := ids.find(_selected_skill_id)
	if selected < first or selected >= first + per_page:
		_selected_skill_id = "" if ids.is_empty() else ids[first]

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	left_vb.add_child(grid)

	if ids.is_empty():
		var empty_l := Label.new()
		empty_l.text = "当前分类暂无技能条目。"
		grid.add_child(empty_l)
	else:
		var s_i := _skill_page * per_page
		var e_i := mini(ids.size(), s_i + per_page)
		for i in range(s_i, e_i):
			var sid := ids[i]
			var sk := DataRegistry.get_skill(sid)
			grid.add_child(_build_skill_card_button(m, sid, sk))

	# Pagination Footer (Mouse wheel also flips!)
	left_vb.add_child(_build_pager_bar(_skill_page, total_pages, func(new_p: int):
		_skill_page = new_p
		rebuild()
	))

	# Skill details and next skills
	split.add_child(_build_skill_detail_panel(m, _selected_skill_id))

func _is_skill_equipped(m: Dictionary, sid: String) -> bool:
	var sk := DataRegistry.get_skill(sid)
	var k := String(sk.get("kind", "active"))
	if k == "passive": return String(m.get("equipped_passive", "")) == sid
	if k == "movement": return String(m.get("equipped_movement", "")) == sid
	return Array(m.get("equipped_active", [])).has(sid)

func _build_skill_card_button(m: Dictionary, sid: String, sk: Dictionary) -> PanelContainer:
	var is_sel := sid == _selected_skill_id
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(280, 74)
	var bg := Color(0.99, 0.94, 0.80) if is_sel else Color(0.95, 0.90, 0.80)
	var bd := Color(0.68, 0.22, 0.14) if is_sel else Color(0.58, 0.44, 0.28)
	card.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(bg, bd, 3 if is_sel else 2, 6))

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	card.add_child(hb)
	hb.add_child(HanIconBadge.for_skill(sk, 38.0))

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 2)
	hb.add_child(vb)

	var nm := Label.new()
	nm.text = String(sk.get("name", sid))
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.add_theme_font_size_override("font_size", 15)
	nm.add_theme_color_override("font_color", Color(0.42, 0.16, 0.10) if is_sel else Color(0.22, 0.14, 0.08))
	vb.add_child(nm)

	var sub := Label.new()
	sub.clip_text = true
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sub.add_theme_font_size_override("font_size", 12)
	if _skill_mode == "equip":
		var eq := _is_skill_equipped(m, sid)
		var kstr := "被动" if String(sk.get("kind", "")) == "passive" else ("身法" if String(sk.get("kind", "")) == "movement" else "蓝%d · 耗%d" % [int(sk.get("mp_cost", 0)), int(sk.get("delay", 95))])
		sub.text = "%s  ｜  %s" % ["✓ 已装配" if eq else "未装配", kstr]
		sub.add_theme_color_override("font_color", Color(0.16, 0.48, 0.30) if eq else Color(0.46, 0.34, 0.22))
	else:
		var ev := SkillTree.evaluate_node(m, sid, GameState.world_flags, GameState.inventory)
		var st := String(ev.get("status", "locked"))
		if st == "learned":
			sub.text = "✓ 已习得"
			sub.add_theme_color_override("font_color", Color(0.16, 0.48, 0.30))
		elif st == "learnable":
			sub.text = "★ 可研习 · %d JP" % int(ev.get("jp_cost", 0))
			sub.add_theme_color_override("font_color", Color(0.68, 0.20, 0.12))
		else:
			sub.text = "未解锁 · %d JP" % int(ev.get("jp_cost", 0))
			sub.add_theme_color_override("font_color", Color(0.50, 0.42, 0.34))
	vb.add_child(sub)

	var sel_btn := Button.new()
	sel_btn.text = "选中" if not is_sel else "详情"
	sel_btn.custom_minimum_size = Vector2(58, 32)
	sel_btn.add_theme_font_size_override("font_size", 12)
	if is_sel:
		UITheme.style_crimson_button(sel_btn)
	sel_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_selected_skill_id = sid
		rebuild()
	)
	hb.add_child(sel_btn)
	_objects[card] = _skill_actions(m, sid, sel_btn.pressed.emit)
	return card

func _build_skill_detail_panel(m: Dictionary, sid: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(416, 0)
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	panel.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.21, 0.14, 0.09, 0.96), Color(0.84, 0.67, 0.36), 2, 8))
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	var sk := DataRegistry.get_skill(sid) if sid != "" else {}
	if sk.is_empty():
		var nl := Label.new()
		nl.text = "请点击左侧任意技能查看详细属性与前置条件。"
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nl.add_theme_color_override("font_color", Color(0.92, 0.86, 0.74))
		vb.add_child(nl)
		return panel

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vb.add_child(hdr)
	hdr.add_child(HanIconBadge.for_skill(sk, 48.0))
	var hvb := VBoxContainer.new()
	hvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(hvb)
	var t_lbl := Label.new()
	t_lbl.text = String(sk.get("name", sid))
	t_lbl.add_theme_font_override("font", UITheme.get_title_font())
	t_lbl.add_theme_font_size_override("font_size", 22)
	t_lbl.add_theme_color_override("font_color", Color(0.99, 0.90, 0.56))
	hvb.add_child(t_lbl)

	var k := String(sk.get("kind", "active"))
	var k_cn := "主动招式" if k == "active" else ("被动心法（装配生效）" if k == "passive" else "身法步技（移动槽）")
	var k_lbl := Label.new()
	k_lbl.text = "%s  ｜  品阶 %d" % [k_cn, int(sk.get("rank", 1))]
	k_lbl.add_theme_font_size_override("font_size", 13)
	k_lbl.add_theme_color_override("font_color", Color(0.86, 0.78, 0.64))
	hvb.add_child(k_lbl)

	# Tactical Numbers Box
	var num_box := PanelContainer.new()
	num_box.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.15, 0.10, 0.07, 0.92), Color(0.62, 0.46, 0.26), 1, 6))
	vb.add_child(num_box)
	var num_lbl := Label.new()
	if k == "active":
		var rng := int(sk.get("range", 1))
		var aoe := int(sk.get("aoe_radius", 0))
		var rtxt := "周身 %d 格" % aoe if aoe > 0 else "射程 %d 格" % rng
		var pmult := float(sk.get("power_mult", 0.0))
		var ptxt := "威力 %.0f%%" % (pmult * 100.0) if pmult > 0.0 else "辅助/策术"
		num_lbl.text = "内力消耗：%d   ｜   时序耗时：%d\n作用范围：%s   ｜   %s" % [int(sk.get("mp_cost", 0)), int(sk.get("delay", 95)), rtxt, ptxt]
	else:
		num_lbl.text = "装配加成：%s" % _format_item_bonuses_short(sk)
	num_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	num_lbl.add_theme_font_size_override("font_size", 14)
	num_lbl.add_theme_color_override("font_color", Color(0.96, 0.90, 0.76))
	num_box.add_child(num_lbl)

	# Description
	var desc := Label.new()
	desc.text = String(sk.get("description", ""))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 14)
	desc.add_theme_color_override("font_color", Color(0.93, 0.88, 0.76))
	vb.add_child(desc)

	var followups: Array[String] = []
	for next_id in m.get("learnable_skills", []):
		var next := DataRegistry.get_skill(next_id)
		if sid in next.get("prereqs", []) and next_id not in m.learned_skills:
			followups.append("%s · %d JP" % [next.name, int(next.get("jp_cost", 0))])
	if not followups.is_empty():
		var upcoming := Label.new()
		upcoming.text = "后续可研　" + "、".join(followups)
		upcoming.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		upcoming.add_theme_font_size_override("font_size", 14)
		upcoming.add_theme_color_override("font_color", Color(1, 0.86, 0.52))
		vb.add_child(upcoming)

	if m.get("learned_skills", []).has("guamu_xiangkan"):
		var growth := Label.new()
		var layers := GameState.guamu_stacks(m)
		growth.text = "刮目相看 · %d/6 层" % layers
		if m.get("equipped_passive") != "guamu_xiangkan":
			growth.text += "　未装配，层数保留"
		else:
			var stats := GameState.stats_for_member(m)
			var base := GameState.stats_for_member(m, false)
			growth.text += "　攻+%d 防+%d 速+%d 气血上限+%d" % [stats.atk - base.atk, stats.def - base.def, stats.spd - base.spd, stats.max_hp - base.max_hp]
		growth.add_theme_font_size_override("font_size", 14)
		growth.add_theme_color_override("font_color", Color(0.67, 0.91, 0.71))
		vb.add_child(growth)

	if _skill_mode == "learn" and not m.get("learned_skills", []).has(sid):
		var ev := SkillTree.evaluate_node(m, sid, GameState.world_flags, GameState.inventory)
		var req_box := PanelContainer.new()
		req_box.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.15, 0.10, 0.07, 0.92), Color(0.62, 0.46, 0.26), 1, 6))
		vb.add_child(req_box)
		var rlines: Array[String] = []
		var cost := int(ev.get("jp_cost", 0))
		var jp_ok := int(m.get("jp", 0)) >= cost
		rlines.append("%s 研习所需：%d JP（当前余额 %d JP）" % ["✓" if jp_ok else "○", cost, int(m.get("jp", 0))])
		var min_lv := int(sk.get("min_level", 1))
		if min_lv > 1:
			rlines.append("%s 角色等级：需 Lv.%d（当前 Lv.%d）" % ["✓" if int(m.get("level", 1)) >= min_lv else "○", min_lv, int(m.get("level", 1))])
		for pr_raw in ev.get("prereqs", []):
			var pr := String(pr_raw)
			var has_pr := Array(m.get("learned_skills", [])).has(pr)
			var pname := String(DataRegistry.get_skill(pr).get("name", pr))
			rlines.append("%s 前置技能：%s" % ["✓" if has_pr else "○", pname])
		var qid := String(sk.get("requires_qualification", ""))
		if qid != "":
			var qok := String(ev.get("missing_qualification", "")) == ""
			rlines.append("%s 参悟资格：%s" % ["✓" if qok else "○", String(sk.get("qualification_hint", qid))])
		var rl := Label.new()
		rl.text = "\n".join(rlines)
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rl.add_theme_font_size_override("font_size", 13)
		rl.add_theme_color_override("font_color", Color(0.95, 0.86, 0.64))
		req_box.add_child(rl)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sp)

	# Single Concise Action Button (Zero Clipped Long Error Text!)
	var act := Button.new()
	act.custom_minimum_size = Vector2(0, 44)
	act.clip_text = true
	act.add_theme_font_size_override("font_size", 16)
	if _skill_mode == "equip":
		var eq := _is_skill_equipped(m, sid)
		act.text = "从技能槽卸下" if eq else "装配至技能槽"
		if eq:
			UITheme.style_jade_button(act)
		else:
			UITheme.style_crimson_button(act)
		act.pressed.connect(_toggle_skill.bind(sid))
	else:
		var ev2 := SkillTree.evaluate_node(m, sid, GameState.world_flags, GameState.inventory)
		var st2 := String(ev2.get("status", "locked"))
		if st2 == "learned":
			act.text = "已装配 · 查看技能槽" if _is_skill_equipped(m, sid) else "已习得 · 前往装配"
			UITheme.style_jade_button(act)
			act.pressed.connect(func():
				AudioManager.play_sfx("click")
				_show_skill_slot(m, sid)
			)
		elif st2 == "learnable":
			act.text = "消耗 %d JP 习得此技" % int(ev2.get("jp_cost", 0))
			UITheme.style_crimson_button(act)
			act.pressed.connect(_learn.bind(sid))
		else:
			act.text = "条件未满（见上方清单）"
			act.disabled = true
	vb.add_child(act)
	return panel

# =============================================================================
# PAGE 3: 装备 (Slots + Compatible Bag Items + Before/After Stat Comparison!)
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

func _build_equip_page() -> void:
	_add_character_strip()
	var m: Dictionary = GameState.party[selected_char_id]

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 12)
	_body_host.add_child(cols)

	# COL 1 (308px): Character Mini Header + 3 Selectable Gear Slots
	var col1 := PanelContainer.new()
	col1.custom_minimum_size = Vector2(308, 0)
	col1.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.22, 0.15, 0.10, 0.96), Color(0.84, 0.67, 0.36), 2, 8))
	cols.add_child(col1)
	var c1v := VBoxContainer.new()
	c1v.add_theme_constant_override("separation", 10)
	col1.add_child(c1v)

	var mini_h := HBoxContainer.new()
	mini_h.add_theme_constant_override("separation", 10)
	c1v.add_child(mini_h)
	var mp := TextureRect.new()
	mp.custom_minimum_size = Vector2(56, 56)
	mp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(String(m.get("portrait", ""))):
		mp.texture = load(String(m["portrait"]))
	mini_h.add_child(mp)
	var ml := Label.new()
	ml.text = "%s\nLv.%d · %s" % [String(m["name"]), int(m.get("level", 1)), String(m.get("title", ""))]
	ml.add_theme_font_size_override("font_size", 15)
	ml.add_theme_color_override("font_color", Color(0.99, 0.90, 0.58))
	mini_h.add_child(ml)

	for sdef in [{"key": "weapon", "label": "兵器位"}, {"key": "armor", "label": "护甲位"}, {"key": "accessory", "label": "饰品位"}]:
		var skey := String(sdef["key"])
		var cur_id := String(m.get(skey, ""))
		var cur_item := DataRegistry.get_item(cur_id) if cur_id != "" else {}
		var active_s := (_equip_slot == skey)
		var scard := PanelContainer.new()
		scard.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(
			Color(0.99, 0.94, 0.80) if active_s else Color(0.93, 0.88, 0.77),
			Color(0.72, 0.24, 0.14) if active_s else Color(0.56, 0.42, 0.26), 3 if active_s else 2, 6
		))
		c1v.add_child(scard)
		var svb := VBoxContainer.new()
		svb.add_theme_constant_override("separation", 5)
		scard.add_child(svb)

		var shb := HBoxContainer.new()
		shb.add_theme_constant_override("separation", 8)
		svb.add_child(shb)
		shb.add_child(HanIconBadge.for_item(cur_item, 36.0) if not cur_item.is_empty() else HanIconBadge.for_slot_name(skey, 36.0))
		var stv := VBoxContainer.new()
		stv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		shb.add_child(stv)
		var sl1 := Label.new()
		sl1.text = "%s：%s" % [String(sdef["label"]), String(cur_item.get("name", "未穿戴"))]
		sl1.clip_text = true
		sl1.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sl1.add_theme_font_size_override("font_size", 14)
		stv.add_child(sl1)
		var sl2 := Label.new()
		sl2.text = _format_item_bonuses_short(cur_item) if not cur_item.is_empty() else "点击查看行囊可选装具"
		sl2.clip_text = true
		sl2.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sl2.add_theme_font_size_override("font_size", 12)
		sl2.add_theme_color_override("font_color", Color(0.24, 0.46, 0.30) if not cur_item.is_empty() else Color(0.48, 0.38, 0.28))
		stv.add_child(sl2)

		var brow := HBoxContainer.new()
		brow.add_theme_constant_override("separation", 6)
		svb.add_child(brow)
		var pick_b := Button.new()
		pick_b.text = "当前筛选" if active_s else "选择此槽"
		pick_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick_b.custom_minimum_size = Vector2(0, 30)
		pick_b.add_theme_font_size_override("font_size", 12)
		if active_s:
			UITheme.style_crimson_button(pick_b)
		pick_b.pressed.connect(func():
			AudioManager.play_sfx("click")
			_equip_slot = skey
			_equip_page = 0
			_selected_equip_item_id = ""
			rebuild()
		)
		brow.add_child(pick_b)
		_objects[scard] = {"选择此槽": pick_b.pressed.emit}

		if skey != "weapon" and cur_id != "":
			var un_b := Button.new()
			un_b.text = "卸下"
			un_b.custom_minimum_size = Vector2(64, 30)
			un_b.add_theme_font_size_override("font_size", 12)
			un_b.pressed.connect(func():
				AudioManager.play_sfx("click")
				if skey == "armor": GameState.equip_armor(selected_char_id, "")
				else: GameState.equip_accessory(selected_char_id, "")
				toast_requested.emit("已卸下【%s】并放回行囊。" % String(cur_item.get("name", cur_id)))
				rebuild()
			)
			brow.add_child(un_b)
			_objects[scard]["卸下"] = un_b.pressed.emit

	# COL 2 (418px): Paginated Compatible Inventory List for Active Slot
	var col2 := VBoxContainer.new()
	col2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col2.add_theme_constant_override("separation", 8)
	cols.add_child(col2)

	var slot_cn := "兵器" if _equip_slot == "weapon" else ("护甲" if _equip_slot == "armor" else "饰品")
	var list_hdr := Label.new()
	var compat := _get_compatible_bag_items(selected_char_id, _equip_slot)
	list_hdr.text = "行囊中可装备%s（共 %d 种）" % [slot_cn, compat.size()]
	list_hdr.add_theme_font_override("font", UITheme.get_title_font())
	list_hdr.add_theme_font_size_override("font_size", 17)
	list_hdr.add_theme_color_override("font_color", Color(0.42, 0.16, 0.10))
	col2.add_child(list_hdr)

	if (_selected_equip_item_id == "" or not compat.has(_selected_equip_item_id)) and not compat.is_empty():
		_selected_equip_item_id = compat[0]
	elif compat.is_empty():
		_selected_equip_item_id = ""

	var per_p := 5
	var tot_p := maxi(1, int(ceil(float(compat.size()) / float(per_p))))
	_equip_page = clampi(_equip_page, 0, tot_p - 1)

	var list_vb := VBoxContainer.new()
	list_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 6)
	col2.add_child(list_vb)

	if compat.is_empty():
		var el := Label.new()
		el.text = "行囊中暂无可替换的%s。\n可在槐荫兵器铺、许昌文渊书肆、南阳古驿或柴桑水坞购置或完成试炼获取。" % slot_cn
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		el.add_theme_font_size_override("font_size", 14)
		list_vb.add_child(el)
	else:
		var si := _equip_page * per_p
		var ei := mini(compat.size(), si + per_p)
		for i in range(si, ei):
			var iid := compat[i]
			var item := DataRegistry.get_item(iid)
			var is_sel := iid == _selected_equip_item_id
			var row := PanelContainer.new()
			row.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(
				Color(0.99, 0.94, 0.80) if is_sel else Color(0.95, 0.90, 0.80),
				Color(0.70, 0.24, 0.14) if is_sel else Color(0.58, 0.44, 0.28), 2, 6
			))
			list_vb.add_child(row)
			var rhb := HBoxContainer.new()
			rhb.add_theme_constant_override("separation", 8)
			row.add_child(rhb)
			rhb.add_child(HanIconBadge.for_item(item, 36.0))
			var rtv := VBoxContainer.new()
			rtv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rhb.add_child(rtv)
			var rl1 := Label.new()
			rl1.text = "%s  ×%d" % [String(item.get("name", iid)), GameState.get_item_count(iid)]
			rl1.clip_text = true
			rl1.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			rl1.add_theme_font_size_override("font_size", 15)
			rtv.add_child(rl1)
			var rl2 := Label.new()
			rl2.text = _format_item_bonuses_short(item)
			rl2.clip_text = true
			rl2.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			rl2.add_theme_font_size_override("font_size", 12)
			rl2.add_theme_color_override("font_color", Color(0.20, 0.46, 0.30))
			rtv.add_child(rl2)
			var sb := Button.new()
			sb.text = "对比" if not is_sel else "已选"
			sb.custom_minimum_size = Vector2(58, 32)
			sb.add_theme_font_size_override("font_size", 12)
			if is_sel: UITheme.style_crimson_button(sb)
			sb.pressed.connect(func():
				AudioManager.play_sfx("click")
				_selected_equip_item_id = iid
				rebuild()
			)
			rhb.add_child(sb)
			_objects[row] = {"对比属性": sb.pressed.emit, "换装": _wear.bind(iid)}

	col2.add_child(_build_pager_bar(_equip_page, tot_p, func(np: int):
		_equip_page = np
		rebuild()
	))

	# COL 3 (386px): Before / After Stat Comparison + Equip Button
	var col3 := PanelContainer.new()
	col3.custom_minimum_size = Vector2(386, 0)
	col3.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.21, 0.14, 0.09, 0.96), Color(0.84, 0.67, 0.36), 2, 8))
	cols.add_child(col3)
	var c3v := VBoxContainer.new()
	c3v.add_theme_constant_override("separation", 10)
	col3.add_child(c3v)

	var cmp_hdr := Label.new()
	cmp_hdr.text = "换装属性对比"
	cmp_hdr.add_theme_font_override("font", UITheme.get_title_font())
	cmp_hdr.add_theme_font_size_override("font_size", 20)
	cmp_hdr.add_theme_color_override("font_color", Color(0.99, 0.90, 0.56))
	c3v.add_child(cmp_hdr)

	if _selected_equip_item_id == "":
		var cur_id := String(m.get(_equip_slot, ""))
		var cur_item := DataRegistry.get_item(cur_id) if cur_id != "" else {}
		var info_l := Label.new()
		info_l.text = ("当前穿戴：%s\n%s" % [String(cur_item.get("name", "无")), String(cur_item.get("description", ""))]) if not cur_item.is_empty() else "当前槽位空置，行囊中暂无可穿戴装具。"
		info_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info_l.add_theme_font_size_override("font_size", 14)
		info_l.add_theme_color_override("font_color", Color(0.92, 0.86, 0.74))
		c3v.add_child(info_l)
	else:
		var cand := DataRegistry.get_item(_selected_equip_item_id)
		var ch := HBoxContainer.new()
		ch.add_theme_constant_override("separation", 10)
		c3v.add_child(ch)
		ch.add_child(HanIconBadge.for_item(cand, 44.0))
		var cl := Label.new()
		cl.text = String(cand.get("name", _selected_equip_item_id))
		cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cl.add_theme_font_override("font", UITheme.get_title_font())
		cl.add_theme_font_size_override("font_size", 19)
		cl.add_theme_color_override("font_color", Color(0.98, 0.92, 0.72))
		ch.add_child(cl)

		var cur_eff := GameState.get_effective_stats(selected_char_id)
		var new_eff := _preview_stats_with_item(selected_char_id, _equip_slot, _selected_equip_item_id)
		var cmp_box := PanelContainer.new()
		cmp_box.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.15, 0.10, 0.07, 0.92), Color(0.62, 0.46, 0.26), 1, 6))
		c3v.add_child(cmp_box)
		var cmp_g := GridContainer.new()
		cmp_g.columns = 2
		cmp_g.add_theme_constant_override("h_separation", 12)
		cmp_g.add_theme_constant_override("v_separation", 6)
		cmp_box.add_child(cmp_g)

		for st_def in [
			{"k": "max_hp", "n": "气血"}, {"k": "max_mp", "n": "内力"},
			{"k": "atk", "n": "攻击"}, {"k": "def", "n": "防御"},
			{"k": "spd", "n": "速度"}, {"k": "move", "n": "移动"}
		]:
			var sk := String(st_def["k"])
			var v0 := int(cur_eff[sk])
			var v1 := int(new_eff[sk])
			var diff := v1 - v0
			var sl := Label.new()
			sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sl.add_theme_font_size_override("font_size", 14)
			if diff > 0:
				sl.text = "%s：%d → %d (+%d)" % [String(st_def["n"]), v0, v1, diff]
				sl.add_theme_color_override("font_color", Color(0.48, 0.94, 0.62))
			elif diff < 0:
				sl.text = "%s：%d → %d (%d)" % [String(st_def["n"]), v0, v1, diff]
				sl.add_theme_color_override("font_color", Color(0.98, 0.48, 0.42))
			else:
				sl.text = "%s：%d" % [String(st_def["n"]), v0]
				sl.add_theme_color_override("font_color", Color(0.84, 0.78, 0.68))
			cmp_g.add_child(sl)

		var jp_line := Label.new()
		jp_line.text = "JP 获取加成  +%d%% → +%d%%（上限 %d%%）" % [SkillTree.get_jp_bonus_pct(m), new_eff.jp_bonus_pct, SkillTree.MAX_JP_BONUS_PCT]
		jp_line.add_theme_font_size_override("font_size", 14)
		jp_line.add_theme_color_override("font_color", Color(0.96, 0.85, 0.62))
		c3v.add_child(jp_line)

		var d_lbl := Label.new()
		d_lbl.text = String(cand.get("description", ""))
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_lbl.add_theme_font_size_override("font_size", 14)
		d_lbl.add_theme_color_override("font_color", Color(0.92, 0.86, 0.74))
		c3v.add_child(d_lbl)

		var sp3 := Control.new()
		sp3.size_flags_vertical = Control.SIZE_EXPAND_FILL
		c3v.add_child(sp3)

		var eq_btn := Button.new()
		eq_btn.text = "确认换装【%s】" % String(cand.get("name", _selected_equip_item_id))
		eq_btn.custom_minimum_size = Vector2(0, 44)
		eq_btn.clip_text = true
		eq_btn.add_theme_font_size_override("font_size", 16)
		UITheme.style_crimson_button(eq_btn)
		eq_btn.pressed.connect(_wear.bind(_selected_equip_item_id))
		c3v.add_child(eq_btn)

# =============================================================================
# PAGE 4: 物品 (Categorized Inventory, Paginated Grid, Out-of-Battle Use!)
# =============================================================================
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
	# Category Filter Row
	var cat_hb := HBoxContainer.new()
	cat_hb.add_theme_constant_override("separation", 8)
	_body_host.add_child(cat_hb)

	for ct in [
		{"id": "all", "label": "全部行囊"},
		{"id": "consumable", "label": "丹药消耗"},
		{"id": "gear", "label": "兵器护甲"},
		{"id": "accessory", "label": "佩饰珍宝"},
		{"id": "trade", "label": "南北商货"},
		{"id": "quest", "label": "书卷·任务"}
	]:
		var cid := String(ct["id"])
		var b := Button.new()
		b.text = String(ct["label"])
		b.custom_minimum_size = Vector2(104, 34)
		b.add_theme_font_size_override("font_size", 14)
		if _item_cat == cid:
			UITheme.style_jade_button(b)
		b.pressed.connect(func():
			AudioManager.play_sfx("click")
			_item_cat = cid
			_item_page = 0
			_selected_item_id = ""
			rebuild()
		)
		cat_hb.add_child(b)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	_body_host.add_child(split)

	var left_vb := VBoxContainer.new()
	left_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vb.add_theme_constant_override("separation", 8)
	split.add_child(left_vb)

	var items := _get_filtered_bag_items()
	if (_selected_item_id == "" or not items.has(_selected_item_id)) and not items.is_empty():
		_selected_item_id = items[0]
	elif items.is_empty():
		_selected_item_id = ""

	var per_p := 10
	var tot_p := maxi(1, int(ceil(float(items.size()) / float(per_p))))
	_item_page = clampi(_item_page, 0, tot_p - 1)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	left_vb.add_child(grid)

	if items.is_empty():
		var el := Label.new()
		el.text = "此分类下行囊空空如也。"
		grid.add_child(el)
	else:
		var si := _item_page * per_p
		var ei := mini(items.size(), si + per_p)
		for i in range(si, ei):
			var iid := items[i]
			var item := DataRegistry.get_item(iid)
			var is_sel := iid == _selected_item_id
			var tile := PanelContainer.new()
			tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tile.custom_minimum_size = Vector2(280, 56)
			tile.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(
				Color(0.99, 0.94, 0.80) if is_sel else Color(0.95, 0.90, 0.80),
				Color(0.70, 0.24, 0.14) if is_sel else Color(0.58, 0.44, 0.28), 2, 6
			))
			grid.add_child(tile)
			var thb := HBoxContainer.new()
			thb.add_theme_constant_override("separation", 8)
			tile.add_child(thb)
			thb.add_child(HanIconBadge.for_item(item, 32.0))
			var nl := Label.new()
			nl.text = String(item.get("name", iid))
			nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nl.clip_text = true
			nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			nl.add_theme_font_size_override("font_size", 14)
			thb.add_child(nl)
			var cnt_l := Label.new()
			cnt_l.text = "×%d" % GameState.get_item_count(iid)
			cnt_l.add_theme_font_size_override("font_size", 14)
			cnt_l.add_theme_color_override("font_color", Color(0.46, 0.20, 0.12))
			thb.add_child(cnt_l)
			var sb := Button.new()
			sb.text = "查看" if not is_sel else "已选"
			sb.custom_minimum_size = Vector2(54, 28)
			sb.add_theme_font_size_override("font_size", 12)
			if is_sel: UITheme.style_crimson_button(sb)
			sb.pressed.connect(func():
				AudioManager.play_sfx("click")
				_selected_item_id = iid
				rebuild()
			)
			thb.add_child(sb)
			_objects[tile] = _bag_actions(iid, sb.pressed.emit)

	left_vb.add_child(_build_pager_bar(_item_page, tot_p, func(np: int):
		_item_page = np
		rebuild()
	))

	# Right Item Detail & Real Out-of-Battle Use Panel (456px)
	var detail := PanelContainer.new()
	detail.custom_minimum_size = Vector2(456, 0)
	detail.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.21, 0.14, 0.09, 0.96), Color(0.84, 0.67, 0.36), 2, 8))
	split.add_child(detail)
	var dvb := VBoxContainer.new()
	dvb.add_theme_constant_override("separation", 10)
	detail.add_child(dvb)

	if _selected_item_id == "":
		var empty_d := Label.new()
		empty_d.text = "选择左侧物品查看详情或使用。"
		empty_d.add_theme_color_override("font_color", Color(0.90, 0.84, 0.72))
		dvb.add_child(empty_d)
		return

	var item := DataRegistry.get_item(_selected_item_id)
	var sl := String(item.get("slot", "quest"))
	var ih := HBoxContainer.new()
	ih.add_theme_constant_override("separation", 10)
	dvb.add_child(ih)
	ih.add_child(HanIconBadge.for_item(item, 48.0))
	var ivb := VBoxContainer.new()
	ivb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ih.add_child(ivb)
	var it_nm := Label.new()
	it_nm.text = "%s  （持 %d）" % [String(item.get("name", _selected_item_id)), GameState.get_item_count(_selected_item_id)]
	it_nm.add_theme_font_override("font", UITheme.get_title_font())
	it_nm.add_theme_font_size_override("font_size", 21)
	it_nm.add_theme_color_override("font_color", Color(0.99, 0.90, 0.56))
	ivb.add_child(it_nm)
	var slot_map := {"consumable": "丹药消耗", "weapon": "兵器", "armor": "护甲", "accessory": "佩饰珍宝", "trade_good": "南北商货", "collection": "秘技藏品", "scroll": "武学秘卷", "quest": "剧情凭证"}
	var it_cat := Label.new()
	it_cat.text = "分类：%s" % String(slot_map.get(sl, "物品"))
	it_cat.add_theme_font_size_override("font_size", 13)
	it_cat.add_theme_color_override("font_color", Color(0.84, 0.76, 0.62))
	ivb.add_child(it_cat)

	var desc_l := Label.new()
	desc_l.text = String(item.get("description", ""))
	desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_l.add_theme_font_size_override("font_size", 14)
	desc_l.add_theme_color_override("font_color", Color(0.94, 0.89, 0.78))
	dvb.add_child(desc_l)

	if sl == "weapon" or sl == "armor" or sl == "accessory":
		var b_lbl := Label.new()
		b_lbl.text = "属性加成：%s" % _format_item_bonuses_short(item)
		b_lbl.add_theme_font_size_override("font_size", 14)
		b_lbl.add_theme_color_override("font_color", Color(0.56, 0.94, 0.68))
		dvb.add_child(b_lbl)
		var sp_e := Control.new()
		sp_e.size_flags_vertical = Control.SIZE_EXPAND_FILL
		dvb.add_child(sp_e)
		var go_eq := Button.new()
		go_eq.text = "前往【装备】页穿戴此物 →"
		go_eq.custom_minimum_size = Vector2(0, 42)
		UITheme.style_jade_button(go_eq)
		go_eq.pressed.connect(func():
			AudioManager.play_sfx("click")
			_equip_slot = sl
			_selected_equip_item_id = _selected_item_id
			switch_tab("equip")
		)
		dvb.add_child(go_eq)
	elif sl == "consumable" and (int(item.get("heal_hp", 0)) > 0 or int(item.get("heal_mp", 0)) > 0):
		var tgt_hdr := Label.new()
		tgt_hdr.text = "选择服用同袍："
		tgt_hdr.add_theme_font_size_override("font_size", 14)
		tgt_hdr.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56))
		dvb.add_child(tgt_hdr)

		var tgrid := GridContainer.new()
		tgrid.columns = 2
		tgrid.add_theme_constant_override("h_separation", 6)
		tgrid.add_theme_constant_override("v_separation", 6)
		dvb.add_child(tgrid)
		for cid in GameState.party_order:
			var pm: Dictionary = GameState.party[cid]
			var peff := GameState.get_effective_stats(cid)
			var tb := Button.new()
			tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tb.clip_text = true
			tb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			tb.add_theme_font_size_override("font_size", 12)
			tb.text = "%s (%d/%d)" % [String(pm["name"]), int(pm["hp"]), int(peff["max_hp"])] if int(item.get("heal_hp", 0)) > 0 else "%s 蓝%d/%d" % [String(pm["name"]), int(pm["mp"]), int(peff["max_mp"])]
			if cid == _item_use_target_id:
				UITheme.style_jade_button(tb)
			tb.pressed.connect(func():
				AudioManager.play_sfx("click")
				_item_use_target_id = cid
				rebuild()
			)
			tgrid.add_child(tb)

		var sp_u := Control.new()
		sp_u.size_flags_vertical = Control.SIZE_EXPAND_FILL
		dvb.add_child(sp_u)
		var use_b := Button.new()
		use_b.text = "为【%s】服用此药" % String(GameState.party[_item_use_target_id]["name"])
		use_b.custom_minimum_size = Vector2(0, 42)
		UITheme.style_crimson_button(use_b)
		use_b.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.use_consumable_on_hero(_item_use_target_id, _selected_item_id)
			rebuild()
		)
		dvb.add_child(use_b)

# =============================================================================
# PAGE 5: 队伍 (4-Hero Active Squad + Paginated Bench + Mentorship + Banter!)
# =============================================================================
func _build_party_page() -> void:
	var sq := GameState.get_battle_squad()
	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 12)
	_body_host.add_child(top_hb)

	var hdr := Label.new()
	hdr.text = "出战编成：%d / %d 人   ｜   已结交 %d 人（休整待命同袍完整共享 EXP 与 JP 成长）" % [sq.size(), GameState.MAX_BATTLE_SQUAD, GameState.party_order.size()]
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_font_override("font", UITheme.get_title_font())
	hdr.add_theme_font_size_override("font_size", 17)
	hdr.add_theme_color_override("font_color", Color(0.42, 0.16, 0.10))
	top_hb.add_child(hdr)

	var banter_b := Button.new()
	var has_comp := GameState.party_order.size() > 1
	var unseen := has_comp and PartyBanter.has_unseen_banter(GameState, GameState.current_scene)
	banter_b.text = "开启同行闲谈 ● [T]" if unseen else "开启同行闲谈 [T]"
	banter_b.disabled = not has_comp
	banter_b.custom_minimum_size = Vector2(168, 34)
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
	split.add_theme_constant_override("separation", 12)
	_body_host.add_child(split)

	var left_vb := VBoxContainer.new()
	left_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vb.add_theme_constant_override("separation", 8)
	split.add_child(left_vb)

	# Section A: Active 4-Hero Squad (2x2 Grid)
	var act_lbl := Label.new()
	act_lbl.text = "◆ 当前出战阵容（最多 4 人，主角常驻领队）"
	act_lbl.add_theme_font_size_override("font_size", 14)
	act_lbl.add_theme_color_override("font_color", Color(0.18, 0.44, 0.28))
	left_vb.add_child(act_lbl)

	var act_grid := GridContainer.new()
	act_grid.columns = 2
	act_grid.add_theme_constant_override("h_separation", 8)
	act_grid.add_theme_constant_override("v_separation", 8)
	left_vb.add_child(act_grid)
	for cid in sq:
		act_grid.add_child(_build_party_member_card(cid, true))
	for i in range(sq.size(), GameState.MAX_BATTLE_SQUAD):
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(310, 82)
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.91, 0.85, 0.73), Color(0.68, 0.52, 0.34), 1, 6))
		var vacancy := Label.new()
		vacancy.text = "第 %d 席　·　空位" % (i + 1)
		vacancy.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vacancy.add_theme_color_override("font_color", Color(0.45, 0.33, 0.20))
		slot.add_child(vacancy)
		act_grid.add_child(slot)

	# Section B: Standby Bench (Paginated 4 per page, zero h-scroll!)
	var bench: Array[String] = []
	for cid in GameState.party_order:
		if not sq.has(cid):
			bench.append(cid)

	var bench_lbl := Label.new()
	bench_lbl.text = "◆ 休整待命同袍（%d 人 · 随时调入轮换）" % bench.size()
	bench_lbl.add_theme_font_size_override("font_size", 14)
	bench_lbl.add_theme_color_override("font_color", Color(0.46, 0.28, 0.14))
	left_vb.add_child(bench_lbl)

	var per_b := 4
	var tot_b := maxi(1, int(ceil(float(bench.size()) / float(per_b))))
	_party_bench_page = clampi(_party_bench_page, 0, tot_b - 1)

	var bench_grid := GridContainer.new()
	bench_grid.columns = 2
	bench_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bench_grid.add_theme_constant_override("h_separation", 8)
	bench_grid.add_theme_constant_override("v_separation", 8)
	left_vb.add_child(bench_grid)

	if bench.is_empty():
		var nb := Label.new()
		nb.text = "暂无待命同袍。结交英杰后，可在这里调整出战人选。"
		nb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nb.add_theme_font_size_override("font_size", 13)
		bench_grid.hide()
		left_vb.add_child(nb)
	else:
		var bi0 := _party_bench_page * per_b
		var bi1 := mini(bench.size(), bi0 + per_b)
		for i in range(bi0, bi1):
			bench_grid.add_child(_build_party_member_card(bench[i], false))

	if tot_b > 1:
		left_vb.add_child(_build_pager_bar(_party_bench_page, tot_b, func(np: int):
			_party_bench_page = np
			rebuild()
		))

	# Right Pane (420px): Selected Member Role & Famous General Mentorship Hub
	split.add_child(_build_party_mentor_panel(_party_selected_id))

func _build_party_member_card(cid: String, is_active: bool) -> PanelContainer:
	var m: Dictionary = GameState.party[cid]
	var eff := GameState.get_effective_stats(cid)
	var is_sel := cid == _party_selected_id
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(310, 82)
	var bg := Color(0.91, 0.96, 0.89) if is_active else Color(0.95, 0.90, 0.80)
	var bd := Color(0.72, 0.22, 0.14) if is_sel else (Color(0.24, 0.52, 0.34) if is_active else Color(0.58, 0.44, 0.28))
	card.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(bg, bd, 3 if is_sel else 2, 6))

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	card.add_child(hb)

	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(52, 52)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(String(m.get("portrait", ""))):
		pic.texture = load(String(m["portrait"]))
	hb.add_child(pic)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 2)
	hb.add_child(vb)

	var l1 := Label.new()
	l1.text = "%s · Lv.%d" % [String(m["name"]), int(m.get("level", 1))]
	l1.clip_text = true
	l1.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l1.add_theme_font_size_override("font_size", 15)
	vb.add_child(l1)

	var l2 := Label.new()
	l2.text = "%s ｜ 血%d 蓝%d JP%d" % [String(m.get("faction", "游侠")), int(m["hp"]), int(m["mp"]), int(m.get("jp", 0))]
	l2.clip_text = true
	l2.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l2.add_theme_font_size_override("font_size", 12)
	l2.add_theme_color_override("font_color", Color(0.32, 0.24, 0.16))
	vb.add_child(l2)

	var act_v := VBoxContainer.new()
	act_v.add_theme_constant_override("separation", 4)
	hb.add_child(act_v)

	var sel_b := Button.new()
	sel_b.text = "师承/详"
	sel_b.custom_minimum_size = Vector2(76, 26)
	sel_b.add_theme_font_size_override("font_size", 12)
	if is_sel: UITheme.style_crimson_button(sel_b)
	sel_b.pressed.connect(func():
		AudioManager.play_sfx("click")
		_party_selected_id = cid
		selected_char_id = cid
		rebuild()
	)
	act_v.add_child(sel_b)

	var rot_b := Button.new()
	rot_b.custom_minimum_size = Vector2(76, 26)
	rot_b.add_theme_font_size_override("font_size", 12)
	if cid == GameState.PROTAGONIST_ID:
		rot_b.text = "领队常驻"
		rot_b.disabled = true
	elif is_active:
		rot_b.text = "转为待命"
		rot_b.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.toggle_squad_member(cid)
			rebuild()
		)
	else:
		rot_b.text = "调入出战"
		UITheme.style_jade_button(rot_b)
		rot_b.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.toggle_squad_member(cid)
			rebuild()
		)
	act_v.add_child(rot_b)
	return card

func _build_party_mentor_panel(cid: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(420, 0)
	panel.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.21, 0.14, 0.09, 0.96), Color(0.84, 0.67, 0.36), 2, 8))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	var m: Dictionary = GameState.party[cid]
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	vb.add_child(h)
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(72, 72)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(String(m.get("portrait", ""))):
		pic.texture = load(String(m["portrait"]))
	h.add_child(pic)

	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(hv)
	var nm := Label.new()
	nm.text = "%s · %s" % [String(m["name"]), String(m.get("title", ""))]
	nm.add_theme_font_override("font", UITheme.get_title_font())
	nm.add_theme_font_size_override("font_size", 20)
	nm.add_theme_color_override("font_color", Color(0.99, 0.90, 0.56))
	hv.add_child(nm)
	var fac := Label.new()
	fac.text = "所属：%s  ｜  可用 JP：%d" % [String(m.get("faction", "游侠")), int(m.get("jp", 0))]
	fac.add_theme_font_size_override("font_size", 13)
	fac.add_theme_color_override("font_color", Color(0.88, 0.82, 0.68))
	hv.add_child(fac)

	var bio := Label.new()
	bio.text = String(m.get("bio", ""))
	bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bio.add_theme_font_size_override("font_size", 13)
	bio.add_theme_color_override("font_color", Color(0.92, 0.87, 0.75))
	vb.add_child(bio)

	# Mentorship Card
	var mbox := PanelContainer.new()
	mbox.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.15, 0.10, 0.07, 0.94), Color(0.72, 0.54, 0.28), 2, 6))
	vb.add_child(mbox)
	var mvb := VBoxContainer.new()
	mvb.add_theme_constant_override("separation", 8)
	mbox.add_child(mvb)

	var mt := Label.new()
	mt.text = "名将师承传技"
	mt.add_theme_font_override("font", UITheme.get_title_font())
	mt.add_theme_font_size_override("font_size", 17)
	mt.add_theme_color_override("font_color", Color(1.0, 0.86, 0.44))
	mvb.add_child(mt)

	if cid == GameState.PROTAGONIST_ID:
		var ml := Label.new()
		ml.text = "主角可向在队的历史名将（许褚、郭嘉、荀彧、关羽、赵云、甘宁、鲁肃、吕蒙）请教并通过师承考验，解锁专属传承技，随后在【技能 → 技能研习】中花费 JP 习得。"
		ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ml.add_theme_font_size_override("font_size", 13)
		ml.add_theme_color_override("font_color", Color(0.90, 0.84, 0.72))
		mvb.add_child(ml)
	elif MentorSystem.has_mentor_event(cid):
		var minfo := MentorSystem.get_mentor_info(cid)
		var done := MentorSystem.is_unlocked(GameState, cid)
		var ml2 := Label.new()
		ml2.text = "传承技：【%s】\n状态：%s" % [String(minfo["skill_name"]), "✓ 已通过考验（可在主角「技能研习」耗 JP 习得）" if done else "○ 尚未请教（通过考验后解锁主角学习资格）"]
		ml2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ml2.add_theme_font_size_override("font_size", 13)
		ml2.add_theme_color_override("font_color", Color(0.56, 0.94, 0.68) if done else Color(0.95, 0.88, 0.72))
		mvb.add_child(ml2)

		var mbtn := Button.new()
		mbtn.text = "重温师承对话" if done else "向%s请教师承" % String(m["name"])
		mbtn.custom_minimum_size = Vector2(0, 38)
		if not done: UITheme.style_crimson_button(mbtn)
		else: UITheme.style_jade_button(mbtn)
		mbtn.pressed.connect(func():
			AudioManager.play_sfx("click")
			close_menu()
			mentor_requested.emit(cid)
		)
		mvb.add_child(mbtn)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sp)

	var quick_hb := HBoxContainer.new()
	quick_hb.add_theme_constant_override("separation", 8)
	vb.add_child(quick_hb)
	var b_st := Button.new()
	b_st.text = "查看状态"
	b_st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_st.pressed.connect(func():
		AudioManager.play_sfx("click")
		select_character(cid)
		switch_tab("status")
	)
	quick_hb.add_child(b_st)
	var b_sk := Button.new()
	b_sk.text = "调整技能"
	b_sk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_jade_button(b_sk)
	b_sk.pressed.connect(func():
		AudioManager.play_sfx("click")
		select_character(cid)
		switch_tab("skills")
	)
	quick_hb.add_child(b_sk)
	return panel

# =============================================================================
# PAGE 6: 纪事 (Chronicle — 3 Clean Sub-Tabs: 三阵营归位 / 线索·秘技 / 行商货情)
# =============================================================================
func _build_journal_page() -> void:
	var sub_hb := HBoxContainer.new()
	sub_hb.add_theme_constant_override("separation", 8)
	_body_host.add_child(sub_hb)

	for st in [
		{"id": "factions", "label": "三阵营归位"},
		{"id": "clues", "label": "线索与秘技"},
		{"id": "trade", "label": "跨城行商志"}
	]:
		var sid := String(st["id"])
		var b := Button.new()
		b.text = String(st["label"])
		b.custom_minimum_size = Vector2(130, 34)
		b.add_theme_font_size_override("font_size", 14)
		if _journal_subtab == sid: UITheme.style_jade_button(b)
		b.pressed.connect(func():
			AudioManager.play_sfx("click")
			_journal_subtab = sid
			rebuild()
		)
		sub_hb.add_child(b)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body_host.add_child(sc)

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	sc.add_child(box)

	if _journal_subtab == "factions":
		var fp: Dictionary = GameState.get_faction_progress()
		for fkey in ["wei", "shu", "wu"]:
			var fd: Dictionary = fp[fkey]
			var card := PanelContainer.new()
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var unlocked := bool(fd["strategist_unlocked"])
			card.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(
				Color(0.92, 0.96, 0.88) if unlocked else Color(0.97, 0.93, 0.83),
				Color(0.24, 0.52, 0.34) if unlocked else Color(0.58, 0.42, 0.24), 2, 8
			))
			box.add_child(card)
			var cv := VBoxContainer.new()
			cv.add_theme_constant_override("separation", 4)
			card.add_child(cv)
			var hlist: Array = fd["heroes"]
			var hstr := "、".join(hlist) if not hlist.is_empty() else "暂无"
			var hl := Label.new()
			hl.text = "◆ %s — 已归位 %d/%d（%s）" % [String(fd["name"]), int(fd["count"]), int(fd["strategist_target"]), hstr]
			hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			hl.add_theme_font_override("font", UITheme.get_title_font())
			hl.add_theme_font_size_override("font_size", 17)
			hl.add_theme_color_override("font_color", Color(0.42, 0.16, 0.10))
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

		var ccard := PanelContainer.new()
		ccard.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.97, 0.93, 0.83), Color(0.58, 0.42, 0.24), 2, 8))
		box.add_child(ccard)
		var cl := Label.new()
		cl.text = "当前线索：%s\n\n" % GameState.get_quest_objective() + \
			"・主角三维德行：智 %d ｜ 仁 %d ｜ 勇 %d\n" % [GameState.wisdom, GameState.benevolence, GameState.courage] + \
			"・九曜星落斩拓片 %d/3 %s　试炼奖励：许昌%s · 南阳%s · 柴桑%s\n" % [rub_cnt, "【已解锁参悟！】" if bool(GameState.world_flags.get("qual_tri_star_rubbings", false)) else "", rub_1, rub_2, rub_3] + \
			"・许昌假军令案线索：%d/3（伪印朱砂/调粮底簿/暗脉密函）\n" % xc_clues + \
			"・许昌屯田黄册错籍案（荀彧）：%s\n" % xy_clue + \
			"・曹魏军师线索（司马懿）：%s\n" % sima_clue + \
			"・南阳解良义护线索（关羽）：%s\n" % ny_clue + \
			"・南阳博望护民密函线索（赵云）：%s\n" % zy_clue + \
			"・柴桑失米冤狱线索（甘宁）：%s\n" % cs_clue + \
			"・柴桑指囷平粜线索（鲁肃）：%s\n" % ls_clue + \
			"・柴桑沙洲脱险与三卷兵书（吕蒙）：%s\n" % lm_clue + \
			"・东吴军师线索（周瑜）：%s" % zhouyu_clue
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
		cl.add_theme_font_size_override("font_size", 15)
		ccard.add_child(cl)
	else:
		var tcard := PanelContainer.new()
		tcard.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.97, 0.93, 0.83), Color(0.58, 0.42, 0.24), 2, 8))
		box.add_child(tcard)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 8)
		tcard.add_child(tv)
		var tl1 := Label.new()
		var xtrade_note := "（许昌活账房生效：外地商货在许昌售卖每份 +6 两）" if preload("res://scripts/world/xuchang_lamp.gd").has_trade_bonus() else ""
		var ctrade_note := "（柴桑义修仓生效：外地商货在柴桑售卖每份 +6 两）" if preload("res://scripts/world/chaisang_ferry.gd").has_trade_bonus() else ""
		tl1.text = TradeSystem.get_journal_summary(GameState) + "\n・当前银两：%d 两%s%s%s" % [
			GameState.gold,
			"（鲁肃「敦厚长者」生效：外地商货售卖单价 +4 两，野外战银两 +25%）" if GameState.has_active_passive("lusu", "dunhou_zhangzhe") else "",
			xtrade_note,
			ctrade_note
		]
		tl1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tl1.add_theme_font_size_override("font_size", 15)
		tv.add_child(tl1)

		for cid in ["huaiyin", "xuchang", "nanyang", "chaisang"]:
			var gid := TradeSystem.get_city_export_id(cid)
			var g: Dictionary = TradeSystem.GOODS[gid]
			var row_l := Label.new()
			row_l.text = "・%s：%s（单价 %d两 · 当前库存 %d份 · 宜运往 %s）" % [
				String(TradeSystem.CITY_NAMES[cid]), String(g["name"]), TradeSystem.get_buy_price(cid),
				TradeSystem.get_city_stock(GameState, cid), String(g["best_dest"])
			]
			row_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			row_l.add_theme_font_size_override("font_size", 14)
			tv.add_child(row_l)

# =============================================================================
# PAGE 7: 系统 (Save / Load Multi-Slot Hub + Return to Title, Zero H-Scroll!)
# =============================================================================
func _build_system_page() -> void:
	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 10)
	_body_host.add_child(top_hb)

	var b_save := Button.new()
	b_save.text = "手动存盘（档位 一·二·三）"
	b_save.custom_minimum_size = Vector2(210, 36)
	if _system_mode == "save": UITheme.style_crimson_button(b_save)
	b_save.pressed.connect(func():
		AudioManager.play_sfx("click")
		_system_mode = "save"
		rebuild()
	)
	top_hb.add_child(b_save)

	var b_load := Button.new()
	b_load.text = "读取纪要（自动档 + 手动档）"
	b_load.custom_minimum_size = Vector2(220, 36)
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
	b_title.text = "返回标题主界面"
	b_title.custom_minimum_size = Vector2(154, 36)
	b_title.pressed.connect(func():
		AudioManager.play_sfx("click")
		close_menu()
		SceneRouter.go_to("main_menu")
	)
	top_hb.add_child(b_title)

	var sub_l := Label.new()
	sub_l.text = "自动档由关键节点独立维护，不会覆盖您的手动档位；战斗中禁用手动存盘。" if _system_mode == "save" else "可读取关键节点自动存档，或任选手动档位 一/二/三 恢复完整进度。"
	sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_l.add_theme_font_size_override("font_size", 13)
	sub_l.add_theme_color_override("font_color", Color(0.36, 0.24, 0.14))
	_body_host.add_child(sub_l)
	var guide := Label.new()
	guide.text = "WASD / 左键行走　E 交谈、调查或进门　右键 / Tab 菜单　J 纪事　T 闲谈　M 总图或战局小图　Esc 返回"
	guide.add_theme_font_size_override("font_size", 15)
	guide.add_theme_color_override("font_color", Color(0.20, 0.36, 0.24))
	_body_host.add_child(guide)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body_host.add_child(sc)

	var list_vb := VBoxContainer.new()
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 8)
	sc.add_child(list_vb)

	for meta in GameState.get_all_slots_metadata():
		list_vb.add_child(_build_system_slot_card(meta))

func _build_system_slot_card(meta: Dictionary) -> PanelContainer:
	var slot_idx := int(meta["slot"])
	var is_auto := bool(meta["is_autosave"])
	var exists := bool(meta["exists"])

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	head.text = "◆ %s   ｜   %s" % [String(meta["label"]), time_str]
	head.add_theme_font_size_override("font_size", 15)
	head.add_theme_color_override("font_color", Color(0.16, 0.36, 0.22) if is_auto else Color(0.45, 0.16, 0.10))
	info_vb.add_child(head)

	var body := Label.new()
	if exists:
		var pnames: Array = Array(meta.get("party_names", []))
		var party_str := "、".join(pnames) if not pnames.is_empty() else String(meta["player_name"])
		body.text = "侠名：%s（Lv.%d） ｜ 地点：%s\n同行：%s ｜ 阵营：%s ｜ 银两：%d 两" % [
			String(meta["player_name"]), int(meta.get("protagonist_level", 1)),
			String(meta.get("scene_title", "九州旅途")), party_str,
			String(meta.get("faction_summary", "魏 0 · 蜀 0 · 吴 0")), int(meta.get("gold", 0))
		]
	else:
		body.text = "空档位 — 完成关键事件后将自动记录。" if is_auto else "空档位 — 可随时保存旅途至此手动档位。"
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 13)
	info_vb.add_child(body)

	var act_btn := Button.new()
	act_btn.custom_minimum_size = Vector2(142, 40)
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
	return card

# =============================================================================
# SHARED PAGINATION BAR & MOUSE WHEEL PAGE FLIP (Classic 2002 Rhythm!)
# =============================================================================
func _build_pager_bar(cur_page: int, total_pages: int, on_change: Callable) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 12)

	var prev_b := Button.new()
	prev_b.text = "◀ 上一页"
	prev_b.custom_minimum_size = Vector2(104, 30)
	prev_b.add_theme_font_size_override("font_size", 13)
	prev_b.disabled = cur_page <= 0
	prev_b.pressed.connect(func():
		AudioManager.play_sfx("click")
		on_change.call(maxi(0, cur_page - 1))
	)
	hb.add_child(prev_b)

	var lbl := Label.new()
	lbl.text = "第 %d / %d 页（支持鼠标滚轮翻页）" % [cur_page + 1, total_pages]
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color(0.36, 0.24, 0.14))
	hb.add_child(lbl)

	var next_b := Button.new()
	next_b.text = "下一页 ▶"
	next_b.custom_minimum_size = Vector2(104, 30)
	next_b.add_theme_font_size_override("font_size", 13)
	next_b.disabled = cur_page >= total_pages - 1
	next_b.pressed.connect(func():
		AudioManager.play_sfx("click")
		on_change.call(mini(total_pages - 1, cur_page + 1))
	)
	hb.add_child(next_b)
	return hb

# Bind semantic cards to their existing actions. The first entry is left-click selection.
var _objects: Dictionary = {}
var _popup: PanelContainer

func _dismiss_popup() -> void:
	if _popup:
		_popup.hide()
		_popup.queue_free()
		_popup = null

func _show_popup(at: Vector2, actions: Dictionary) -> void:
	_dismiss_popup()
	_popup = PanelContainer.new()
	_popup.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.18, 0.11, 0.07), Color(0.88, 0.69, 0.38), 2, 6))
	add_child(_popup)
	var list := VBoxContainer.new()
	_popup.add_child(list)
	for caption in actions:
		var action: Callable = actions[caption]
		var b := Button.new()
		b.text = caption
		b.custom_minimum_size = Vector2(144, 32)
		b.add_theme_font_size_override("font_size", 14)
		b.disabled = not action.is_valid()
		b.pressed.connect(func():
			_dismiss_popup()
			action.call()
		)
		list.add_child(b)
	_popup.reset_size()
	_popup.position = (at + Vector2(6, 4)).clamp(Vector2(6, 6), get_viewport_rect().size - _popup.size - Vector2(6, 6))

func _skill_actions(m: Dictionary, sid: String, inspect: Callable) -> Dictionary:
	var actions := {"查看详情": inspect}
	var ev := SkillTree.evaluate_node(m, sid, GameState.world_flags, GameState.inventory)
	if sid in m.learned_skills:
		var eq := _is_skill_equipped(m, sid)
		var active: bool = DataRegistry.get_skill(sid).get("kind", "active") == "active"
		var full: bool = not eq and active and m.equipped_active.size() >= 3 and SkillTree.has_same_family_equipped(m.equipped_active, sid) == ""
		if full:
			actions["主动槽已满"] = Callable()
		else:
			actions["卸下" if eq else "装配"] = _toggle_skill.bind(sid)
	elif ev.status == "learnable":
		var verb := "研习" if ev.prereqs.is_empty() else "进修"
		actions["%s · %d JP" % [verb, ev.jp_cost]] = _learn.bind(sid)
	else:
		actions["条件未满"] = Callable()
	return actions

func _toggle_skill(sid: String) -> void:
	var m: Dictionary = GameState.party[selected_char_id]
	var eq := _is_skill_equipped(m, sid)
	var res := GameState.toggle_equip_skill(selected_char_id, sid)
	if res != "ok":
		toast_requested.emit(res)
	else:
		toast_requested.emit("%s %s「%s」" % [m.name, "已卸下" if eq else "已装配", DataRegistry.get_skill(sid).name])

func _learn(sid: String) -> void:
	var res := GameState.learn_skill_with_jp(selected_char_id, sid)
	if not res.get("ok", false):
		toast_requested.emit(String(res.get("reason", "无法习得")))
	else:
		AudioManager.play_sfx("fanfare")
		_show_skill_slot(GameState.party[selected_char_id], sid)

func _wear(iid: String) -> void:
	match _equip_slot:
		"weapon": GameState.equip_weapon(selected_char_id, iid)
		"armor": GameState.equip_armor(selected_char_id, iid)
		"accessory": GameState.equip_accessory(selected_char_id, iid)
	_selected_equip_item_id = ""
	rebuild()

func _bag_actions(iid: String, select: Callable) -> Dictionary:
	var actions := {"查看详情": select}
	var item := DataRegistry.get_item(iid)
	var slot := String(item.get("slot", ""))
	if slot in ["weapon", "armor", "accessory"]:
		actions["前往装备"] = func():
			_equip_slot = slot
			_equip_page = 0
			_selected_equip_item_id = iid
			switch_tab("equip")
	elif slot == "consumable" and (int(item.get("heal_hp", 0)) > 0 or int(item.get("heal_mp", 0)) > 0):
		var target := _item_use_target_id
		actions["给%s服用" % GameState.party[target].name] = func():
			GameState.use_consumable_on_hero(target, iid)
	return actions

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
		for card in _objects:
			if not card.get_global_rect().has_point(event.position):
				continue
			var actions: Dictionary = _objects[card]
			if event.button_index == MOUSE_BUTTON_RIGHT:
				_show_popup(event.position, actions)
			elif get_viewport().gui_get_hovered_control() is Button:
				return
			else:
				actions.values()[0].call()
			get_viewport().set_input_as_handled()
			return
	if esc or event.button_index == MOUSE_BUTTON_RIGHT:
		AudioManager.play_sfx("click")
		close_menu()
		get_viewport().set_input_as_handled()
	elif active_tab not in ["journal", "system"] and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
		_step_page(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
		get_viewport().set_input_as_handled()

func _step_page(delta: int) -> void:
	match active_tab:
		"skills":
			var m: Dictionary = GameState.party.get(selected_char_id, {})
			var tot := maxi(1, int(ceil(float(_get_filtered_skill_ids(m).size()) / SKILLS_PER_PAGE)))
			var nxt := clampi(_skill_page + delta, 0, tot - 1)
			if nxt != _skill_page:
				_skill_page = nxt
				rebuild()
		"equip":
			var tot := maxi(1, int(ceil(float(_get_compatible_bag_items(selected_char_id, _equip_slot).size()) / 5.0)))
			var nxt := clampi(_equip_page + delta, 0, tot - 1)
			if nxt != _equip_page:
				_equip_page = nxt
				rebuild()
		"items":
			var tot := maxi(1, int(ceil(float(_get_filtered_bag_items().size()) / 10.0)))
			var nxt := clampi(_item_page + delta, 0, tot - 1)
			if nxt != _item_page:
				_item_page = nxt
				rebuild()
		"party":
			var sq := GameState.get_battle_squad()
			var b_cnt := maxi(0, GameState.party_order.size() - sq.size())
			var tot := maxi(1, int(ceil(float(b_cnt) / 4.0)))
			var nxt := clampi(_party_bench_page + delta, 0, tot - 1)
			if nxt != _party_bench_page:
				_party_bench_page = nxt
				rebuild()
