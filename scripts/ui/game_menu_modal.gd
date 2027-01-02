class_name GameMenuModal
extends Control

# P0 #11 Unified Classical Han-Era Modern Single-Player RPG Menu
# - 7 unified pages: 状态 / 武学 / 装备 / 行囊 / 队伍 / 任务 / 系统
# - Ink-jade (#17201E / #263330), warm silk-parchment (#E9DEC4), bronze (#A88E5A), cinnabar (#A54835)
# - Viewport-adaptive layout (1280x720, 1920x1080, 2560x1440, DPI scaling), zero horizontal scrollbars
# - 100% real GameState / DataRegistry / SkillTree / JourneyLog / Preferences / BehaviorLedger bindings
# - Strictly non-spoiler; right-click & Esc back out layer-by-layer without leaking clicks to world scenes

signal tab_changed
signal closed
signal banter_requested
signal mentor_requested(hero_id: String)
signal toast_requested(msg: String)

const TABS := [
	{"id": "status", "label": "状态"},
	{"id": "skills", "label": "武学"},
	{"id": "equip", "label": "装备"},
	{"id": "items", "label": "行囊"},
	{"id": "party", "label": "队伍"},
	{"id": "journal", "label": "任务"},
	{"id": "system", "label": "系统"}
]

const SLOTS := {"weapon": "兵器", "armor": "护甲", "accessory": "佩饰"}
const Chart := preload("res://scripts/ui/martial_chart.gd")
const Journal := preload("res://scripts/systems/journey_log.gd")
const Ledger := preload("res://scripts/systems/behavior_ledger.gd")

var active_tab: String = "status"
var selected_char_id: String = "lin_qingyun"

static var _persisted_tab: String = "status"
static var _persisted_char_id: String = "lin_qingyun"

# Per-tab persistent context
var _status_show_bio: bool = false
var _chart: Chart
var _details: VBoxContainer
var _zoom_slider: HSlider
var _selected_skill_id: String = ""
var _chart_overview: bool = true

var _equip_slot_filter: String = "all" # "all" | "weapon" | "armor" | "accessory"
var _selected_equip_item_id: String = ""
var _selected_equip_is_worn: bool = false
var _selected_equip_slot: String = ""

var _item_cat: String = "all" # "all" | "consumable" | "gear" | "trade" | "quest"
var _selected_bag_item_id: String = ""

var _party_selected_id: String = "lin_qingyun"

var _journal_subtab: String = "current" # "current" | "done" | "failed" | "ledger" | "trade"
var _journal_kind: String = "all"       # "all" | "main" | "side"
var _selected_quest_id: String = ""

var _system_cat: String = "save_load"   # "save_load" | "audio" | "display" | "controls" | "battle_quick"
var _system_mode: String = "save"       # "save" | "load"
var _sys_note: Label
var _recording_key: String = ""
var _quick_slot_idx: int = 0
var _quick_char_id: String = "lin_qingyun"

var map_button := Button.new()
var _frame: PanelContainer
var _lacquer_bg: TextureRect
var _tab_buttons: Dictionary = {}
var _gold_badge: Label
var _footer_hint: Label
var _body_host: VBoxContainer
var _popup: PanelContainer
var _last_vp_size: Vector2 = Vector2.ZERO

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UITheme.get_game_theme()

	# Translucent ink veil preserving atmospheric world backdrop while blocking world clicks
	var dimmer := ColorRect.new()
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color("0a110fb8")
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dimmer)

	# Viewport-adaptive scroll frame (anchor-based, never fixed overflow rect)
	_frame = PanelContainer.new()
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.offset_left = 20
	_frame.offset_top = 12
	_frame.offset_right = -20
	_frame.offset_bottom = -12
	_frame.clip_contents = true
	_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	_frame.add_theme_stylebox_override("panel", UITheme.make_ink_frame(0, 0))
	add_child(_frame)

	# Textured ink-jade lacquer backdrop (runtime p0/lacquer.webp)
	_lacquer_bg = TextureRect.new()
	_lacquer_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lacquer_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_lacquer_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_lacquer_bg.modulate = Color("d5e0dce8")
	_lacquer_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ltex := UITheme.get_ui_texture(UITheme.TEX_LACQUER_PATH)
	if ltex != null:
		_lacquer_bg.texture = ltex
	_frame.add_child(_lacquer_bg)

	var corner_art := _BronzeFrameOverlay.new()
	corner_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	corner_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(corner_art)

	var outer_margin := MarginContainer.new()
	outer_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer_margin.add_theme_constant_override("margin_left", 16)
	outer_margin.add_theme_constant_override("margin_right", 16)
	outer_margin.add_theme_constant_override("margin_top", 10)
	outer_margin.add_theme_constant_override("margin_bottom", 10)
	_frame.add_child(outer_margin)

	var root_vb := VBoxContainer.new()
	root_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vb.add_theme_constant_override("separation", 8)
	outer_margin.add_child(root_vb)

	# --- TOP FLAT NAVIGATION RAIL ---
	var hdr_hb := HBoxContainer.new()
	hdr_hb.custom_minimum_size.y = 40
	hdr_hb.add_theme_constant_override("separation", 6)
	root_vb.add_child(hdr_hb)

	var brand := Label.new()
	brand.text = "群侠录"
	brand.custom_minimum_size = Vector2(78, 0)
	brand.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	brand.add_theme_font_override("font", UITheme.get_title_font())
	brand.add_theme_font_size_override("font_size", 24)
	brand.add_theme_color_override("font_color", UITheme.COL_BRONZE_BRIGHT)
	hdr_hb.add_child(brand)

	map_button.text = "地图"
	map_button.custom_minimum_size = Vector2(62, 32)
	map_button.add_theme_font_size_override("font_size", 14)
	UITheme.style_dark_button(map_button)
	map_button.hide()
	hdr_hb.add_child(map_button)

	var book := Button.new()
	book.text = "寻英志"
	book.custom_minimum_size = Vector2(74, 32)
	book.add_theme_font_size_override("font_size", 14)
	UITheme.style_dark_button(book)
	book.pressed.connect(func():
		AudioManager.play_sfx("click")
		Preferences.open_panel("codex_panel", selected_char_id)
	)
	hdr_hb.add_child(book)

	var left_sp := Control.new()
	left_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_hb.add_child(left_sp)

	for i in range(TABS.size()):
		if i > 0:
			var dot := Label.new()
			dot.text = "·"
			dot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			dot.add_theme_font_size_override("font_size", 16)
			dot.add_theme_color_override("font_color", Color(UITheme.COL_BRONZE, 0.58))
			hdr_hb.add_child(dot)
		var t: Dictionary = TABS[i]
		var tid := String(t["id"])
		var btn := Button.new()
		btn.text = String(t["label"])
		btn.custom_minimum_size = Vector2(74, 34)
		btn.add_theme_font_override("font", UITheme.get_title_font())
		btn.add_theme_font_size_override("font_size", 19)
		btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			switch_tab(tid)
		)
		hdr_hb.add_child(btn)
		_tab_buttons[tid] = btn

	var right_sp := Control.new()
	right_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_hb.add_child(right_sp)

	var gold_box := PanelContainer.new()
	gold_box.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("151e1ce6"), Color(UITheme.COL_BRONZE, 0.60), 10, 4, 1))
	hdr_hb.add_child(gold_box)
	_gold_badge = Label.new()
	_gold_badge.text = "银 0 两"
	_gold_badge.add_theme_font_size_override("font_size", 15)
	_gold_badge.add_theme_color_override("font_color", UITheme.COL_BRONZE_BRIGHT)
	gold_box.add_child(_gold_badge)

	root_vb.add_child(_make_divider(true))

	# --- DYNAMIC PAGE BODY HOST ---
	_body_host = VBoxContainer.new()
	_body_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_host.clip_contents = true
	_body_host.add_theme_constant_override("separation", 8)
	root_vb.add_child(_body_host)

	root_vb.add_child(_make_divider(true))

	# --- UNIFIED FOOTER RAIL ---
	var foot_hb := HBoxContainer.new()
	foot_hb.custom_minimum_size.y = 32
	foot_hb.add_theme_constant_override("separation", 10)
	root_vb.add_child(foot_hb)

	_footer_hint = Label.new()
	_footer_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_footer_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_footer_hint.clip_text = true
	_footer_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_footer_hint.add_theme_font_size_override("font_size", 13)
	_footer_hint.add_theme_color_override("font_color", UITheme.COL_SILK_DIM)
	foot_hb.add_child(_footer_hint)

	var close_btn := Button.new()
	close_btn.text = "返回 [Esc]"
	close_btn.custom_minimum_size = Vector2(106, 32)
	close_btn.add_theme_font_size_override("font_size", 14)
	UITheme.style_dark_button(close_btn)
	close_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		close_menu()
	)
	foot_hb.add_child(close_btn)

	resized.connect(_on_viewport_resized)

func _on_viewport_resized() -> void:
	if not visible:
		return
	var sz := get_viewport_rect().size
	if sz != _last_vp_size:
		_last_vp_size = sz
		if active_tab == "items":
			call_deferred("rebuild")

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
	_recording_key = ""
	visible = true
	_last_vp_size = get_viewport_rect().size
	rebuild()

func close_menu() -> void:
	if not visible:
		return
	_recording_key = ""
	_persisted_tab = active_tab
	_persisted_char_id = selected_char_id
	_dismiss_popup()
	visible = false
	closed.emit()

func switch_tab(tab_id: String) -> void:
	_recording_key = ""
	active_tab = tab_id
	tab_changed.emit()
	_persisted_tab = active_tab
	_ensure_valid_char()
	rebuild()

func set_system_mode(p_mode: String) -> void:
	_system_mode = p_mode
	_system_cat = "save_load"
	open_menu("system")

func select_character(cid: String) -> void:
	if not GameState.party.has(cid):
		return
	selected_char_id = cid
	_party_selected_id = cid
	_quick_char_id = cid

func _ensure_valid_char() -> void:
	if not GameState.party.has(selected_char_id) and not GameState.party_order.is_empty():
		selected_char_id = GameState.party_order[0]
	if not GameState.party.has(_party_selected_id) and not GameState.party_order.is_empty():
		_party_selected_id = GameState.party_order[0]
	if not GameState.party.has(_quick_char_id) and not GameState.party_order.is_empty():
		_quick_char_id = selected_char_id

func _style_nav_tabs() -> void:
	for tid in _tab_buttons.keys():
		UITheme.style_nav_tab(_tab_buttons[tid], tid == active_tab)

func _clear_body() -> void:
	_dismiss_popup()
	_chart = null
	_details = null
	_zoom_slider = null
	_sys_note = null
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
			_footer_hint.text = "左键选择同行人物与装具武学条目 · 右键或 Esc 合卷返回"
			_build_status_page()
		"skills":
			_footer_hint.text = "拖动移图 · 滚轮缩放 · 点击星点或流派分支检视研习 · 右键点星直览，空处返回"
			_build_skills_page()
		"equip":
			_footer_hint.text = "点人物周身槽位筛选部位 · 点右侧行囊格对比属性并换装 · 兵器槽须以新兵替换"
			_build_equip_page()
		"items":
			_footer_hint.text = "左侧筛选类别 · 点击布袋格子查看详情与可用操作 · 任务凭证与秘笈防误用"
			_build_items_page()
		"party":
			_footer_hint.text = "点击名册切换检视 · 调整四人出战或休整待命 · 可向入队名将请教师承"
			_build_party_page()
		"journal":
			_footer_hint.text = "左侧切换状态、行迹账与行商志 · 仅记已亲历之事，不透未遇风声"
			_build_journal_page()
		"system":
			_footer_hint.text = "所有画面、声音、键位与快捷设置即时生效，独立于旅途存档"
			_build_system_page()
		_:
			_build_status_page()

# =============================================================================
# SHARED UI HELPERS
# =============================================================================
func _make_divider(dark_bg: bool = true) -> HSeparator:
	var sep := HSeparator.new()
	sep.add_theme_stylebox_override("separator", UITheme.make_ink_rule(dark_bg))
	sep.add_theme_constant_override("separation", 4)
	return sep

func _make_vdivider(dark_bg: bool = true) -> VSeparator:
	var sep := VSeparator.new()
	sep.add_theme_stylebox_override("separator", UITheme.make_ink_rule(dark_bg))
	sep.add_theme_constant_override("separation", 4)
	return sep

func _silk_label(words: String, px: int = 15, col: Color = UITheme.COL_SILK, title_font: bool = false) -> Label:
	var l := Label.new()
	l.text = words
	if title_font:
		l.add_theme_font_override("font", UITheme.get_title_font())
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	return l

func _ink_label(words: String, px: int = 16, col: Color = UITheme.COL_INK_DARK, title_font: bool = false) -> Label:
	var l := Label.new()
	l.text = words
	if title_font:
		l.add_theme_font_override("font", UITheme.get_title_font())
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	return l

func _section_header(parent: Control, title: String) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.make_section_banner())
	parent.add_child(p)
	var l := _silk_label(title, 17, UITheme.COL_BRONZE_BRIGHT, true)
	p.add_child(l)

func _scroll(parent: Control) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(sc)
	return sc

func _get_hero_figure_texture(cid: String) -> Texture2D:
	var m: Dictionary = GameState.party.get(cid, {})
	if cid == GameState.PROTAGONIST_ID:
		var wf := SkillTree.weapon_family(m)
		var weapon_map := {
			"saber": "res://assets/art_han25d/chars/lin_qingyun/saber.webp",
			"spear": "res://assets/art_han25d/chars/lin_qingyun/spear.webp",
			"bow": "res://assets/art_han25d/chars/lin_qingyun/bow.webp",
			"hammer": "res://assets/art_han25d/chars/lin_qingyun/hammer.webp"
		}
		if weapon_map.has(wf) and ResourceLoader.exists(weapon_map[wf]):
			return load(weapon_map[wf])
		var sw := "res://assets/art_han25d/chars/lin_qingyun/idle_SW.webp"
		if ResourceLoader.exists(sw):
			return load(sw)
	var sp := String(m.get("sprite", ""))
	if sp != "" and ResourceLoader.exists(sp):
		return load(sp)
	var port := String(m.get("portrait", ""))
	if port != "" and ResourceLoader.exists(port):
		return load(port)
	return null

func _build_hero_stage(cid: String, min_w: float = 250.0) -> Control:
	var stage := _HeroStageBackdrop.new()
	stage.custom_minimum_size = Vector2(min_w, 220)
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var pic := TextureRect.new()
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pic.offset_left = 10
	pic.offset_right = -10
	pic.offset_top = 8
	pic.offset_bottom = -18
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture = _get_hero_figure_texture(cid)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(pic)
	return stage

func _build_vertical_char_roster(width: float, on_pick: Callable, show_jp: bool = false) -> PanelContainer:
	var wrap := PanelContainer.new()
	wrap.custom_minimum_size.x = width
	wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wrap.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("16201de8"), Color(UITheme.COL_BRONZE, 0.45), 8, 8, 1))

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)
	wrap.add_child(vb)

	var hdr := _silk_label("同行名册 (%d)" % GameState.party_order.size(), 15, UITheme.COL_BRONZE_BRIGHT, true)
	vb.add_child(hdr)
	vb.add_child(_make_divider(true))

	var sc := _scroll(vb)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	sc.add_child(list)

	for cid in GameState.party_order:
		var m: Dictionary = GameState.party[cid]
		var is_sel := cid == selected_char_id
		var in_sq := GameState.is_in_battle_squad(cid)
		var btn := Button.new()
		btn.name = "Roster_" + cid
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(0, 56)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var normal_sb := UITheme.make_roster_row(is_sel, in_sq)
		var hover_sb := UITheme.make_roster_row(true, in_sq) if is_sel else UITheme.make_ink_panel(Color("283834f5"), Color(UITheme.COL_BRONZE, 0.78), 8, 6, 1)
		btn.add_theme_stylebox_override("normal", normal_sb)
		btn.add_theme_stylebox_override("hover", hover_sb)
		btn.add_theme_stylebox_override("pressed", hover_sb)
		btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			on_pick.call(cid)
		)
		list.add_child(btn)

		var hb := HBoxContainer.new()
		hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 8
		hb.offset_right = -8
		hb.offset_top = 5
		hb.offset_bottom = -5
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 8)
		btn.add_child(hb)

		var pf := PanelContainer.new()
		pf.custom_minimum_size = Vector2(42, 42)
		pf.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pf.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("121a18"), UITheme.COL_BRONZE_BRIGHT if is_sel else Color(UITheme.COL_BRONZE, 0.50), 2, 2, 1))
		hb.add_child(pf)
		var pic := TextureRect.new()
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ResourceLoader.exists(String(m.get("portrait", ""))):
			pic.texture = load(String(m["portrait"]))
		pf.add_child(pic)

		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_theme_constant_override("separation", 1)
		hb.add_child(tv)

		var nm := _silk_label(String(m["name"]), 15, UITheme.COL_SILK_BRIGHT if is_sel else UITheme.COL_SILK)
		nm.clip_text = true
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(nm)

		var sub_txt := "Lv.%d · JP %d" % [int(m.get("level", 1)), int(m.get("jp", 0))] if show_jp else ("Lv.%d · %s" % [int(m.get("level", 1)), "出战" if in_sq else "待命"])
		var sub := _silk_label(sub_txt, 12, UITheme.COL_BRONZE_BRIGHT if show_jp else (UITheme.COL_JADE_BRIGHT if in_sq else UITheme.COL_SILK_DIM))
		sub.clip_text = true
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(sub)

		if is_sel:
			var mark := _silk_label("▸", 15, UITheme.COL_BRONZE_BRIGHT)
			mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(mark)
	return wrap

func _make_bar_row(label_txt: String, cur_v: int, max_v: int, fill_col: Color, compact: bool = false) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	var lbl := _silk_label(label_txt, 13 if compact else 15, UITheme.COL_SILK_DIM if compact else UITheme.COL_SILK)
	lbl.custom_minimum_size.x = 34 if compact else 44
	hb.add_child(lbl)

	var bar := ProgressBar.new()
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.custom_minimum_size = Vector2(70, 10 if compact else 14)
	bar.min_value = 0
	bar.max_value = maxi(1, max_v)
	bar.value = clampi(cur_v, 0, maxi(1, max_v))
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", UITheme.make_bar_bg())
	bar.add_theme_stylebox_override("fill", UITheme.make_bar_fill(fill_col))
	hb.add_child(bar)

	var val := _silk_label("%d / %d" % [cur_v, max_v], 12 if compact else 14, UITheme.COL_SILK_BRIGHT)
	val.custom_minimum_size.x = 76 if compact else 92
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hb.add_child(val)
	return hb

func _format_item_bonuses_short(item: Dictionary) -> String:
	var b: Dictionary = item.get("bonuses", {})
	var parts: Array[String] = []
	if int(b.get("atk", 0)) != 0: parts.append("攻%+d" % int(b["atk"]))
	if int(b.get("def", 0)) != 0: parts.append("防%+d" % int(b["def"]))
	if int(b.get("max_hp", 0)) != 0: parts.append("血%+d" % int(b["max_hp"]))
	if int(b.get("max_mp", 0)) != 0: parts.append("内%+d" % int(b["max_mp"]))
	if int(b.get("spd", 0)) != 0: parts.append("速%+d" % int(b["spd"]))
	if int(b.get("move", 0)) != 0: parts.append("移%+d" % int(b["move"]))
	if int(b.get("jp_bonus_pct", 0)) != 0: parts.append("JP+%d%%" % int(b["jp_bonus_pct"]))
	if int(b.get("encounter_reduce_pct", 0)) != 0: parts.append("暗雷-%d%%" % int(b["encounter_reduce_pct"]))
	return " ".join(parts) if not parts.is_empty() else "无属性加成"

# =============================================================================
# PAGE 1: 状态 (Vertical Roster + Large Standing Figure + Clean Open-Air Ledger)
# =============================================================================
func _build_status_page() -> void:
	var m: Dictionary = GameState.party[selected_char_id]
	var eff := GameState.get_effective_stats(selected_char_id)
	var in_sq := GameState.is_in_battle_squad(selected_char_id)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 12)
	_body_host.add_child(cols)

	# 1. Left: Real vertical party portrait list
	cols.add_child(_build_vertical_char_roster(184.0, func(cid: String):
		selected_char_id = cid
		rebuild()
	))

	# 2. Center: Standing hero visual showcase
	var center_vb := VBoxContainer.new()
	center_vb.custom_minimum_size.x = 270
	center_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_vb.add_theme_constant_override("separation", 6)
	cols.add_child(center_vb)
	center_vb.add_child(_build_hero_stage(selected_char_id, 260.0))

	var stage_plate := PanelContainer.new()
	stage_plate.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("16201de8"), Color(UITheme.COL_BRONZE, 0.45), 10, 6, 1))
	center_vb.add_child(stage_plate)
	var sp_hb := HBoxContainer.new()
	sp_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	sp_hb.add_theme_constant_override("separation", 8)
	stage_plate.add_child(sp_hb)
	sp_hb.add_child(_silk_label(String(m.get("faction", "游侠")), 14, UITheme.COL_BRONZE_BRIGHT))
	sp_hb.add_child(_silk_label("·", 14, UITheme.COL_SILK_DIM))
	sp_hb.add_child(_silk_label("● 出战阵容" if in_sq else "○ 休整待命", 14, UITheme.COL_JADE_BRIGHT if in_sq else UITheme.COL_SILK_DIM))

	# 3. Right: Clean ink-jade scroll status sheet
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("192421e8"), Color(UITheme.COL_BRONZE, 0.48), 16, 12, 1))
	cols.add_child(right_panel)

	var r_sc := _scroll(right_panel)
	var rvb := VBoxContainer.new()
	rvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rvb.add_theme_constant_override("separation", 10)
	r_sc.add_child(rvb)

	# Name + Title + Level/EXP Header
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 14)
	rvb.add_child(top_row)

	var name_vb := VBoxContainer.new()
	name_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_vb.add_theme_constant_override("separation", 2)
	top_row.add_child(name_vb)

	var nm_line := HBoxContainer.new()
	nm_line.add_theme_constant_override("separation", 10)
	name_vb.add_child(nm_line)
	nm_line.add_child(_silk_label(String(m["name"]), 32, UITheme.COL_SILK_BRIGHT, true))
	var title_lbl := _silk_label(String(m.get("title", "")), 16, UITheme.COL_BRONZE_BRIGHT)
	title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	nm_line.add_child(title_lbl)

	var lv := int(m.get("level", 1))
	var exp_v := int(m.get("exp", 0))
	var exp_max := lv * 100
	var lv_vb := VBoxContainer.new()
	lv_vb.custom_minimum_size.x = 240
	lv_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	lv_vb.add_theme_constant_override("separation", 4)
	top_row.add_child(lv_vb)
	var lv_head := HBoxContainer.new()
	lv_vb.add_child(lv_head)
	lv_head.add_child(_silk_label("等级  Lv.%d" % lv, 20, UITheme.COL_BRONZE_BRIGHT, true))
	var exp_sp := Control.new()
	exp_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv_head.add_child(exp_sp)
	lv_head.add_child(_silk_label("经验 %d / %d" % [exp_v, exp_max], 13, UITheme.COL_SILK_DIM))
	var exp_bar := ProgressBar.new()
	exp_bar.custom_minimum_size.y = 8
	exp_bar.min_value = 0
	exp_bar.max_value = maxi(1, exp_max)
	exp_bar.value = clampi(exp_v, 0, maxi(1, exp_max))
	exp_bar.show_percentage = false
	exp_bar.add_theme_stylebox_override("background", UITheme.make_bar_bg())
	exp_bar.add_theme_stylebox_override("fill", UITheme.make_bar_fill(UITheme.COL_BRONZE_BRIGHT))
	lv_vb.add_child(exp_bar)

	rvb.add_child(_make_divider(true))

	# Vitals + Real Character Features/Virtues
	var vitals_hb := HBoxContainer.new()
	vitals_hb.add_theme_constant_override("separation", 16)
	rvb.add_child(vitals_hb)

	var bars_vb := VBoxContainer.new()
	bars_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars_vb.add_theme_constant_override("separation", 8)
	vitals_hb.add_child(bars_vb)
	bars_vb.add_child(_make_bar_row("气血", int(m["hp"]), int(eff["max_hp"]), UITheme.COL_CINNABAR_BRIGHT))
	bars_vb.add_child(_make_bar_row("内力", int(m["mp"]), int(eff["max_mp"]), UITheme.COL_MP_BLUE))

	var trait_box := PanelContainer.new()
	trait_box.custom_minimum_size.x = 232
	trait_box.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("151e1ce6"), Color(UITheme.COL_BRONZE, 0.36), 10, 6, 1))
	vitals_hb.add_child(trait_box)
	var tr_vb := VBoxContainer.new()
	tr_vb.add_theme_constant_override("separation", 3)
	trait_box.add_child(tr_vb)
	tr_vb.add_child(_silk_label("人物特征", 13, UITheme.COL_BRONZE_BRIGHT, true))
	var jp_pct := SkillTree.get_jp_bonus_pct(m)
	var features: Array[String] = []
	if selected_char_id == GameState.PROTAGONIST_ID:
		features.append("德行：智 %d · 仁 %d · 勇 %d" % [GameState.wisdom, GameState.benevolence, GameState.courage])
	var wf := SkillTree.weapon_family(m)
	if wf != "" and SkillTree.ARMS.has(wf):
		features.append("当前兵器系：%s" % SkillTree.ARMS[wf])
	if jp_pct > 0:
		features.append("战后 JP 加成：+%d%%" % jp_pct)
	if String(m.get("equipped_passive", "")) == "guamu_xiangkan":
		features.append("刮目相看：+%d 层" % GameState.guamu_stacks(m))
	if features.is_empty():
		features.append("无额外特殊修正")
	for fl in features:
		var l := _silk_label(fl, 13, UITheme.COL_SILK)
		l.clip_text = true
		tr_vb.add_child(l)

	# Core Combat Capability Strip (Open-Air Horizontal Metrics — NO SaaS cards!)
	_section_header(rvb, "战斗能力")
	var stat_strip := PanelContainer.new()
	stat_strip.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("151e1cd8"), Color(UITheme.COL_BRONZE, 0.32), 8, 8, 1))
	rvb.add_child(stat_strip)
	var stat_hb := HBoxContainer.new()
	stat_hb.add_theme_constant_override("separation", 6)
	stat_strip.add_child(stat_hb)

	var jp_v := int(m.get("jp", 0))
	var stat_defs := [
		{"k": "攻击", "v": str(eff["atk"]), "c": UITheme.COL_SILK_BRIGHT},
		{"k": "防御", "v": str(eff["def"]), "c": UITheme.COL_SILK_BRIGHT},
		{"k": "速度", "v": str(eff["spd"]), "c": UITheme.COL_SILK_BRIGHT},
		{"k": "移动", "v": "%d 格" % int(eff["move"]), "c": UITheme.COL_SILK_BRIGHT},
		{"k": "可用武学点 (JP)", "v": "%d%s" % [jp_v, (" (+%d%%)" % jp_pct) if jp_pct > 0 else ""], "c": UITheme.COL_BRONZE_BRIGHT}
	]
	for si in range(stat_defs.size()):
		if si > 0:
			stat_hb.add_child(_make_vdivider(true))
		var sd: Dictionary = stat_defs[si]
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		cell.add_theme_constant_override("separation", 2)
		stat_hb.add_child(cell)
		var kl := _silk_label(String(sd["k"]), 13, UITheme.COL_SILK_DIM)
		kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(kl)
		var vl := _silk_label(String(sd["v"]), 22, Color(sd["c"]), true)
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(vl)

	# Bottom Two-Column Summary: Gear + Skills on left; Bio + Codex on right
	var bot_hb := HBoxContainer.new()
	bot_hb.add_theme_constant_override("separation", 14)
	rvb.add_child(bot_hb)

	var gear_vb := VBoxContainer.new()
	gear_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gear_vb.add_theme_constant_override("separation", 6)
	bot_hb.add_child(gear_vb)
	_section_header(gear_vb, "随身穿戴与已装武学")

	for skey in ["weapon", "armor", "accessory"]:
		var iid := String(m.get(skey, ""))
		var item := DataRegistry.get_item(iid) if iid != "" else {}
		var row_btn := Button.new()
		row_btn.custom_minimum_size.y = 38
		row_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.style_dark_button(row_btn)
		row_btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			_equip_slot_filter = skey
			_selected_equip_item_id = iid
			_selected_equip_is_worn = iid != ""
			_selected_equip_slot = skey
			switch_tab("equip")
		)
		gear_vb.add_child(row_btn)
		var rh := HBoxContainer.new()
		rh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		rh.offset_left = 6
		rh.offset_right = -8
		rh.offset_top = 3
		rh.offset_bottom = -3
		rh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_theme_constant_override("separation", 8)
		row_btn.add_child(rh)
		rh.add_child(HanIconBadge.for_item(item, 30.0) if not item.is_empty() else HanIconBadge.for_slot_name(skey, 30.0))
		var nm_l := _silk_label("%s · %s" % [SLOTS[skey], String(item.get("name", "未穿戴"))], 14, UITheme.COL_SILK_BRIGHT if not item.is_empty() else UITheme.COL_SILK_DIM)
		nm_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm_l.clip_text = true
		nm_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nm_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_child(nm_l)
		var b_l := _silk_label(_format_item_bonuses_short(item) if not item.is_empty() else "—", 12, UITheme.COL_JADE_BRIGHT if not item.is_empty() else UITheme.COL_SILK_DIM)
		b_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_child(b_l)

	var eq_act: Array = Array(m.get("equipped_active", []))
	var sk_grid := HFlowContainer.new()
	sk_grid.add_theme_constant_override("h_separation", 6)
	sk_grid.add_theme_constant_override("v_separation", 5)
	gear_vb.add_child(sk_grid)
	var slots_preview: Array = [
		{"tag": "招一", "sid": String(eq_act[0]) if eq_act.size() > 0 else ""},
		{"tag": "招二", "sid": String(eq_act[1]) if eq_act.size() > 1 else ""},
		{"tag": "招三", "sid": String(eq_act[2]) if eq_act.size() > 2 else ""},
		{"tag": "心法", "sid": String(m.get("equipped_passive", ""))},
		{"tag": "身法", "sid": String(m.get("equipped_movement", ""))}
	]
	for sp in slots_preview:
		var sid := String(sp["sid"])
		var sk := DataRegistry.get_skill(sid) if sid != "" else {}
		var sb := Button.new()
		sb.text = "%s·%s" % [String(sp["tag"]), String(sk.get("name", "空"))]
		sb.custom_minimum_size = Vector2(118, 30)
		sb.add_theme_font_size_override("font_size", 13)
		if sk.is_empty():
			UITheme.style_dark_button(sb)
		else:
			UITheme.style_jade_button(sb)
		sb.pressed.connect(func():
			AudioManager.play_sfx("click")
			if sid != "":
				_selected_skill_id = sid
			switch_tab("skills")
		)
		sk_grid.add_child(sb)

	# Right Sub-column: Known Character Bio & Codex
	var bio_vb := VBoxContainer.new()
	bio_vb.custom_minimum_size.x = 248
	bio_vb.add_theme_constant_override("separation", 8)
	bot_hb.add_child(bio_vb)
	_section_header(bio_vb, "人物略传")

	var bio_card := PanelContainer.new()
	bio_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bio_card.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("151e1ce6"), Color(UITheme.COL_BRONZE, 0.34), 10, 8, 1))
	bio_vb.add_child(bio_card)
	var b_inner := VBoxContainer.new()
	b_inner.add_theme_constant_override("separation", 8)
	bio_card.add_child(b_inner)
	var bio_text := String(m.get("bio", ""))
	var bio_lbl := _silk_label(bio_text if not bio_text.is_empty() else "尚无更多传记记载。", 14, UITheme.COL_SILK)
	bio_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bio_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b_inner.add_child(bio_lbl)

	var codex_btn := Button.new()
	codex_btn.text = "于《寻英志》详览"
	codex_btn.custom_minimum_size.y = 32
	codex_btn.add_theme_font_size_override("font_size", 14)
	UITheme.style_dark_button(codex_btn)
	codex_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		Preferences.open_panel("codex_panel", selected_char_id, "person." + selected_char_id)
	)
	b_inner.add_child(codex_btn)

# =============================================================================
# PAGE 2: 武学 (Armillary Star Chart + Character Selector + Detail/Action Panel)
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

func _skill_button(row: Control, title: String, action: Callable, px: int = 14) -> Button:
	var btn := Button.new()
	btn.text = title
	btn.focus_mode = Control.FOCUS_NONE
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", px)
	UITheme.style_dark_button(btn)
	btn.pressed.connect(action)
	row.add_child(btn)
	return btn

func _build_skills_page() -> void:
	var m: Dictionary = GameState.party[selected_char_id]
	if _selected_skill_id == "" or DataRegistry.get_skill(_selected_skill_id).is_empty():
		_selected_skill_id = String(m.learned_skills[0]) if not m.learned_skills.is_empty() else "chuanyun_sword"

	# Top branch jump & utility bar
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 4)
	_body_host.add_child(bar)

	var all_btn := _skill_button(bar, "全图", _show_full_chart, 14)
	all_btn.custom_minimum_size = Vector2(54, 30)
	if _chart_overview:
		UITheme.style_bronze_primary(all_btn)

	for branch in SkillTree.BRANCHES:
		var first: String = SkillTree.BRANCHES[branch][0][0]
		var bb := _skill_button(bar, branch, _focus_skill_branch.bind(branch, first), 14)
		bb.custom_minimum_size = Vector2(48, 30)
		if not _chart_overview and _selected_skill_id != "" and SkillTree.BRANCHES[branch].any(func(ring): return _selected_skill_id in ring):
			UITheme.style_bronze_primary(bb)

	var study_btn := _skill_button(bar, "研习须知", func():
		AudioManager.play_sfx("click")
		Preferences.open_panel("codex_panel", selected_char_id, "study")
	, 13)
	study_btn.custom_minimum_size = Vector2(78, 30)

	var quick_btn := _skill_button(bar, "战斗快捷", func():
		AudioManager.play_sfx("click")
		_quick_char_id = selected_char_id
		_system_cat = "battle_quick"
		switch_tab("system")
	, 13)
	quick_btn.custom_minimum_size = Vector2(78, 30)
	UITheme.style_jade_button(quick_btn)

	# Main 3-column body: Left Roster (156px) | Center Star Chart (expand) | Right Detail Sheet (356px)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 10)
	_body_host.add_child(row)

	row.add_child(_build_vertical_char_roster(174.0, func(cid: String):
		selected_char_id = cid
		rebuild()
	, true))

	# Center Star Chart + Bottom Legend & Zoom Controls
	var field := VBoxContainer.new()
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	field.add_theme_constant_override("separation", 6)
	row.add_child(field)

	_chart = Chart.new()
	_chart.setup(m, _selected_skill_id, _chart_overview)
	_chart.selected.connect(_on_chart_node_clicked)
	field.add_child(_chart)

	var ctrl_bar := HBoxContainer.new()
	ctrl_bar.add_theme_constant_override("separation", 8)
	field.add_child(ctrl_bar)

	var state_glyphs := {"learned": "●", "learnable": "◆", "locked": "○", "restricted": "⊘"}
	for st in Chart.COLORS:
		var sl := _silk_label("%s %s" % [state_glyphs[st], Chart.STATES[st]], 13, Color(Chart.COLORS[st]))
		ctrl_bar.add_child(sl)

	var c_sp := Control.new()
	c_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl_bar.add_child(c_sp)

	var z_out := Button.new()
	z_out.text = "−"
	z_out.custom_minimum_size = Vector2(28, 26)
	UITheme.style_dark_button(z_out)
	z_out.pressed.connect(func():
		if is_instance_valid(_chart):
			_chart.set_zoom_level(_chart.zoom / 1.25)
	)
	ctrl_bar.add_child(z_out)

	_zoom_slider = HSlider.new()
	_zoom_slider.min_value = 1.0
	_zoom_slider.max_value = 3.5
	_zoom_slider.step = 0.05
	_zoom_slider.value = _chart.zoom
	_zoom_slider.custom_minimum_size = Vector2(106, 20)
	_zoom_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_slider(_zoom_slider)
	_zoom_slider.value_changed.connect(func(v: float):
		if is_instance_valid(_chart):
			_chart.set_zoom_level(v)
	)
	_chart.zoom_changed.connect(func(v: float):
		if is_instance_valid(_zoom_slider) and not is_equal_approx(_zoom_slider.value, v):
			_zoom_slider.set_value_no_signal(v)
	)
	ctrl_bar.add_child(_zoom_slider)

	var z_in := Button.new()
	z_in.text = "+"
	z_in.custom_minimum_size = Vector2(28, 26)
	UITheme.style_dark_button(z_in)
	z_in.pressed.connect(func():
		if is_instance_valid(_chart):
			_chart.set_zoom_level(_chart.zoom * 1.25)
	)
	ctrl_bar.add_child(z_in)

	var z_rst := Button.new()
	z_rst.text = "复位"
	z_rst.custom_minimum_size = Vector2(52, 26)
	z_rst.add_theme_font_size_override("font_size", 13)
	UITheme.style_dark_button(z_rst)
	z_rst.pressed.connect(func():
		if is_instance_valid(_chart):
			_chart.reset_view()
	)
	ctrl_bar.add_child(z_rst)

	# Right Node Detail Sheet (Ink-jade scroll matching ui_p0_skills.webp)
	var sheet := PanelContainer.new()
	sheet.custom_minimum_size.x = 358
	sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sheet.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("182320f4"), Color(UITheme.COL_BRONZE, 0.72), 14, 12, 2))
	row.add_child(sheet)

	var view := _scroll(sheet)
	_details = VBoxContainer.new()
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details.add_theme_constant_override("separation", 8)
	view.add_child(_details)
	_describe_node()

	# Bottom Equipped 5-Slot Bar
	var gear := HBoxContainer.new()
	gear.add_theme_constant_override("separation", 6)
	_body_host.add_child(gear)
	var slots: Array = m.equipped_active.duplicate()
	slots.resize(GameState.MAX_ACTIVE_SKILL_SLOTS)
	slots.append_array([m.equipped_passive, m.equipped_movement])
	for i in slots.size():
		var sid := String(slots[i]) if slots[i] != null else ""
		var kind_lbl: String = ["招一", "招二", "招三", "心法", "身法"][i]
		var title_txt: String = DataRegistry.get_skill(sid).get("name", "空槽")
		var btn := _skill_button(gear, "%s · %s" % [kind_lbl, title_txt], _choose_node.bind(sid), 14)
		btn.custom_minimum_size.y = 32
		btn.disabled = sid.is_empty()
		if sid == _selected_skill_id and not sid.is_empty():
			UITheme.style_bronze_primary(btn)

func _show_full_chart() -> void:
	_chart_overview = true
	if is_instance_valid(_chart):
		_chart.overview()
	rebuild()

func _focus_skill_branch(branch: String, first_sid: String) -> void:
	_chart_overview = false
	_selected_skill_id = first_sid
	if is_instance_valid(_chart):
		_chart.focus_branch(branch)
		_chart.select_node_only(first_sid)
	rebuild()
	AudioManager.play_sfx("page")

func _on_chart_node_clicked(sid: String) -> void:
	_selected_skill_id = sid
	if is_instance_valid(_chart):
		_chart_overview = _chart.focus.is_empty()
		_chart.select_node_only(sid)
	_describe_node()
	AudioManager.play_sfx("page")

func _choose_node(sid: String) -> void:
	if sid.is_empty():
		return
	_selected_skill_id = sid
	if is_instance_valid(_chart):
		if _chart_overview:
			_chart.select_node_only(sid)
		else:
			_chart.focus_node(sid)
	_describe_node()
	AudioManager.play_sfx("page")

func _explain(words: String, px: int = 15, col: Color = UITheme.COL_SILK) -> void:
	var label := _silk_label(words, px, col)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.add_child(label)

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
	var terms := {"atk": "攻", "def": "防", "spd": "速", "move": "移", "max_hp": "血上限", "max_mp": "内上限", "jp": "JP加成%"}
	var diff: Array[String] = []
	for k in terms:
		if before[k] != after[k]:
			diff.append("%s %d→%d" % [terms[k], before[k], after[k]])
	var old := String(member.get(slot, ""))
	var label := "装配" if old == "" else "换下" + String(DataRegistry.get_skill(old).name)
	return label + "　" + ("面板不变" if diff.is_empty() else "　".join(diff))

func _describe_node() -> void:
	if _details == null:
		return
	for child in _details.get_children():
		_details.remove_child(child)
		child.queue_free()
	var sc := _details.get_parent() as ScrollContainer
	if sc:
		sc.scroll_vertical = 0
	var sid := _selected_skill_id
	var m: Dictionary = GameState.party[selected_char_id]
	var ev := SkillTree.evaluate_node(m, sid, GameState.world_flags, GameState.inventory)
	var sk := DataRegistry.get_skill(sid)
	var known: bool = ev.status == "learned"
	var branch := ""
	for name_key in SkillTree.BRANCHES:
		for ring in SkillTree.BRANCHES[name_key]:
			if sid in ring:
				branch = name_key

	# Top hero JP & weapon header
	var meta_hb := HBoxContainer.new()
	_details.add_child(meta_hb)
	meta_hb.add_child(_silk_label("%s · Lv.%d" % [m.name, m.level], 14, UITheme.COL_SILK_DIM))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_hb.add_child(sp)
	meta_hb.add_child(_silk_label("余 %d JP" % int(m.jp), 16, UITheme.COL_BRONZE_BRIGHT, true))

	_explain("当前持兵：" + String(DataRegistry.get_item(m.weapon).get("name", "无")), 13, UITheme.COL_JADE_BRIGHT)

	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation", 10)
	_details.add_child(title)
	title.add_child(HanIconBadge.for_skill(sk, 48))
	var t_vb := VBoxContainer.new()
	t_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	title.add_child(t_vb)
	t_vb.add_child(_silk_label(String(sk.name), 22, UITheme.COL_SILK_BRIGHT, true))
	var kind: String = {"active": "招式", "movement": "身法", "passive": "心法"}[sk.kind]
	t_vb.add_child(_silk_label("%s · %s · %s · Lv.%d · %d JP" % [branch, kind, Chart.STATES[ev.status], int(sk.get("min_level", 1)), int(ev.jp_cost)], 13, Color(Chart.COLORS[ev.status])))

	if sk.has("weapon"):
		_explain("修习与施展须持：" + SkillTree.ARMS[sk.weapon], 14, UITheme.COL_BRONZE_BRIGHT)
	_details.add_child(_make_divider(true))

	var equipped := known and _is_skill_equipped(m, sid)
	if known or ev.ok or SkillTree.is_only_jp_short(ev):
		if sk.kind == "active":
			var reach := "周围 %d 格" % int(sk.aoe_radius) if int(sk.get("aoe_radius", 0)) > 0 else "射程 %d 格" % int(sk.range)
			_explain("消耗内力 %d · %s · 时序耗时 %d" % [int(sk.mp_cost), reach, TimelineEngine.skill_delay(sk)], 14, UITheme.COL_BRONZE_BRIGHT)
		_explain(String(sk.description), 15, UITheme.COL_SILK)
		if equipped:
			_explain("✓ 当前已装配", 14, UITheme.COL_JADE_BRIGHT)
		elif known or ev.ok:
			_explain(_loadout_change(m, sk), 14, UITheme.COL_JADE_BRIGHT)
	else:
		_explain("尚未满足参悟条件，须先补齐前置或游历机缘方可窥其详要。", 14, UITheme.COL_SILK_DIM)

	if ev.status == "restricted":
		_explain("此路超出该人物兵器或传承范围，可转修通用心法、身法与守御。", 14, Color("e39282"))
	elif not known:
		if int(ev.get("discount", 0)) > 0:
			_explain("《疾行步要诀》已减 %d JP" % int(ev.discount), 14, UITheme.COL_JADE_BRIGHT)
		if not ev.ok:
			_explain("受限原因：" + String(ev.reason), 14, Color("e89684"))
		var learn := _skill_button(_details, ("升级" if sk.has("replaces") else "研习") + " · %d JP" % int(ev.jp_cost) + ("（余 %d）" % (int(m.jp) - int(ev.jp_cost)) if ev.ok else ""), _learn.bind(sid, m.id), 16)
		learn.custom_minimum_size.y = 38
		learn.disabled = not ev.ok
		if ev.ok:
			UITheme.style_bronze_primary(learn)
	else:
		var need := SkillTree.weapon_reason(m, sk)
		if need != "":
			_explain("提示：" + need + "方可于战中施展", 14, Color("e89684"))
		var eq_btn := _skill_button(_details, "卸下此技" if equipped else "装配此技", _toggle_skill.bind(sid), 16)
		eq_btn.custom_minimum_size.y = 38
		if equipped:
			UITheme.style_dark_button(eq_btn)
		else:
			UITheme.style_jade_button(eq_btn)

	if not sk.get("prereqs", []).is_empty():
		_details.add_child(_make_divider(true))
		_explain("前置条件（本人须全部习得）", 14, UITheme.COL_BRONZE_BRIGHT)
		var req := HFlowContainer.new()
		req.add_theme_constant_override("h_separation", 6)
		req.add_theme_constant_override("v_separation", 5)
		_details.add_child(req)
		for pre in sk.prereqs:
			var has_pre: bool = pre in m.learned_skills
			var pb := _skill_button(req, ("✓ " if has_pre else "○ ") + String(DataRegistry.get_skill(pre).name), _choose_node.bind(pre), 13)
			pb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			pb.custom_minimum_size = Vector2(110, 28)
			if has_pre:
				UITheme.style_jade_button(pb)

	_details.add_child(_make_divider(true))
	var branch_hdr := HBoxContainer.new()
	_details.add_child(branch_hdr)
	branch_hdr.add_child(_silk_label(branch + "一脉", 15, UITheme.COL_BRONZE_BRIGHT, true))
	var bsp := Control.new()
	bsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	branch_hdr.add_child(bsp)
	var drill_btn := Button.new()
	drill_btn.text = "看本脉星路" if _chart_overview else "返回全图"
	drill_btn.custom_minimum_size = Vector2(88, 24)
	drill_btn.add_theme_font_size_override("font_size", 12)
	UITheme.style_dark_button(drill_btn)
	drill_btn.pressed.connect(func():
		if _chart_overview:
			_focus_skill_branch(branch, sid)
		else:
			_show_full_chart()
	)
	branch_hdr.add_child(drill_btn)

	var list := GridContainer.new()
	list.columns = 2
	list.add_theme_constant_override("h_separation", 6)
	list.add_theme_constant_override("v_separation", 5)
	_details.add_child(list)
	for ring in SkillTree.BRANCHES[branch]:
		for id in ring:
			var b := _skill_button(list, String(DataRegistry.get_skill(id).name), _choose_node.bind(id), 13)
			b.custom_minimum_size = Vector2(150, 28)
			b.clip_text = true
			if id == sid:
				UITheme.style_bronze_primary(b)

# =============================================================================
# PAGE 3: 装备 (Paper Doll with 3 Real Slots + Compatible Bag Grid + Comparison)
# =============================================================================
func _get_bag_gear_items(slot_filter: String) -> Array[String]:
	var compat: Array[String] = []
	var restricted: Array[String] = []
	for iid_raw in GameState.inventory.keys():
		var iid := String(iid_raw)
		if GameState.get_item_count(iid) <= 0:
			continue
		var item := DataRegistry.get_item(iid)
		var sl := String(item.get("slot", ""))
		if not SLOTS.has(sl):
			continue
		if slot_filter != "all" and sl != slot_filter:
			continue
		if GameState.can_equip_item(selected_char_id, iid):
			compat.append(iid)
		else:
			restricted.append(iid)
	compat.sort()
	restricted.sort()
	compat.append_array(restricted)
	return compat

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

func _ensure_valid_equip_selection(bag_gear: Array[String]) -> void:
	var m: Dictionary = GameState.party[selected_char_id]
	if _selected_equip_is_worn:
		if SLOTS.has(_selected_equip_slot) and String(m.get(_selected_equip_slot, "")) == _selected_equip_item_id and _selected_equip_item_id != "":
			return
		_selected_equip_is_worn = false
		_selected_equip_item_id = ""
	if _selected_equip_item_id != "" and bag_gear.has(_selected_equip_item_id):
		_selected_equip_slot = String(DataRegistry.get_item(_selected_equip_item_id).get("slot", ""))
		return
	if not bag_gear.is_empty():
		_selected_equip_item_id = bag_gear[0]
		_selected_equip_is_worn = false
		_selected_equip_slot = String(DataRegistry.get_item(_selected_equip_item_id).get("slot", ""))
		return
	# Fallback to worn weapon if bag has no matching gear
	for sk in ["weapon", "armor", "accessory"]:
		var wid := String(m.get(sk, ""))
		if wid != "":
			_selected_equip_item_id = wid
			_selected_equip_is_worn = true
			_selected_equip_slot = sk
			return
	_selected_equip_item_id = ""
	_selected_equip_slot = ""

func _build_equip_page() -> void:
	var m: Dictionary = GameState.party[selected_char_id]
	var eff := GameState.get_effective_stats(selected_char_id)
	var bag_gear := _get_bag_gear_items(_equip_slot_filter)
	_ensure_valid_equip_selection(bag_gear)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 12)
	_body_host.add_child(cols)

	# 1. Left: Vertical Party Roster
	cols.add_child(_build_vertical_char_roster(176.0, func(cid: String):
		selected_char_id = cid
		_selected_equip_item_id = ""
		_selected_equip_is_worn = false
		rebuild()
	))

	# 2. Center: Character Paper Doll surrounded by 3 REAL slots (兵器 / 护甲 / 佩饰)
	var doll_panel := PanelContainer.new()
	doll_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	doll_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	doll_panel.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("16201de2"), Color(UITheme.COL_BRONZE, 0.44), 12, 10, 1))
	cols.add_child(doll_panel)

	var dvb := VBoxContainer.new()
	dvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dvb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dvb.add_theme_constant_override("separation", 8)
	doll_panel.add_child(dvb)

	var d_hdr := HBoxContainer.new()
	d_hdr.add_theme_constant_override("separation", 10)
	dvb.add_child(d_hdr)
	d_hdr.add_child(_silk_label(String(m["name"]), 24, UITheme.COL_SILK_BRIGHT, true))
	d_hdr.add_child(_silk_label("Lv.%d · %s" % [int(m.get("level", 1)), String(m.get("title", ""))], 14, UITheme.COL_BRONZE_BRIGHT))
	var d_sp := Control.new()
	d_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_hdr.add_child(d_sp)
	d_hdr.add_child(_silk_label("攻 %d · 防 %d · 速 %d · 移 %d" % [eff["atk"], eff["def"], eff["spd"], eff["move"]], 14, UITheme.COL_JADE_BRIGHT))

	var stage_hb := HBoxContainer.new()
	stage_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_hb.add_theme_constant_override("separation", 10)
	dvb.add_child(stage_hb)

	# Left Doll Column: Weapon & Armor
	var left_slots := VBoxContainer.new()
	left_slots.custom_minimum_size.x = 152
	left_slots.alignment = BoxContainer.ALIGNMENT_CENTER
	left_slots.add_theme_constant_override("separation", 18)
	stage_hb.add_child(left_slots)
	left_slots.add_child(_build_doll_slot_card(m, "weapon"))
	left_slots.add_child(_build_doll_slot_card(m, "armor"))

	# Center Standing Paper Doll Figure
	stage_hb.add_child(_build_hero_stage(selected_char_id, 180.0))

	# Right Doll Column: Accessory + Live Vitals & JP Bonus
	var right_slots := VBoxContainer.new()
	right_slots.custom_minimum_size.x = 152
	right_slots.alignment = BoxContainer.ALIGNMENT_CENTER
	right_slots.add_theme_constant_override("separation", 18)
	stage_hb.add_child(right_slots)
	right_slots.add_child(_build_doll_slot_card(m, "accessory"))

	var summary_box := PanelContainer.new()
	summary_box.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("131b19e8"), Color(UITheme.COL_BRONZE, 0.34), 9, 8, 1))
	right_slots.add_child(summary_box)
	var sum_vb := VBoxContainer.new()
	sum_vb.add_theme_constant_override("separation", 4)
	summary_box.add_child(sum_vb)
	sum_vb.add_child(_silk_label("当前面板", 13, UITheme.COL_BRONZE_BRIGHT, true))
	sum_vb.add_child(_silk_label("气血 %d / %d" % [int(m["hp"]), int(eff["max_hp"])], 13, UITheme.COL_SILK))
	sum_vb.add_child(_silk_label("内力 %d / %d" % [int(m["mp"]), int(eff["max_mp"])], 13, UITheme.COL_SILK))
	var jp_pct := SkillTree.get_jp_bonus_pct(m)
	sum_vb.add_child(_silk_label("JP加成 +%d%%" % jp_pct, 13, UITheme.COL_BRONZE_BRIGHT if jp_pct > 0 else UITheme.COL_SILK_DIM))

	# 3. Right Column: Compatible Equipment Grid + Live Stat Diff & Equip/Unequip
	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size.x = 408
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("182320f4"), Color(UITheme.COL_BRONZE, 0.72), 14, 10, 2))
	cols.add_child(right_panel)

	var rvb := VBoxContainer.new()
	rvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rvb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rvb.add_theme_constant_override("separation", 8)
	right_panel.add_child(rvb)

	# Slot Filter Tabs
	var filter_hb := HBoxContainer.new()
	filter_hb.add_theme_constant_override("separation", 5)
	rvb.add_child(filter_hb)
	for fd in [{"id": "all", "lbl": "全部装具"}, {"id": "weapon", "lbl": "兵器"}, {"id": "armor", "lbl": "护甲"}, {"id": "accessory", "lbl": "佩饰"}]:
		var fid := String(fd["id"])
		var fb := Button.new()
		fb.text = String(fd["lbl"])
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.custom_minimum_size.y = 28
		fb.add_theme_font_size_override("font_size", 13)
		if _equip_slot_filter == fid:
			UITheme.style_bronze_primary(fb)
		else:
			UITheme.style_dark_button(fb)
		fb.pressed.connect(func():
			AudioManager.play_sfx("click")
			_equip_slot_filter = fid
			_selected_equip_is_worn = false
			_selected_equip_item_id = ""
			rebuild()
		)
		filter_hb.add_child(fb)

	# Compatible Bag Gear Grid
	var grid_frame := PanelContainer.new()
	grid_frame.custom_minimum_size.y = 176
	grid_frame.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("131b19eb"), Color(UITheme.COL_BRONZE, 0.36), 8, 8, 1))
	rvb.add_child(grid_frame)

	var gsc := _scroll(grid_frame)
	var grid_vb := VBoxContainer.new()
	grid_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_vb.add_theme_constant_override("separation", 6)
	gsc.add_child(grid_vb)

	if bag_gear.is_empty():
		var empty_l := _silk_label("行囊中暂无此类兵甲佩饰。", 14, UITheme.COL_SILK_DIM)
		empty_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid_vb.add_child(empty_l)
	else:
		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		grid_vb.add_child(grid)
		for iid in bag_gear:
			var item := DataRegistry.get_item(iid)
			var can_eq := GameState.can_equip_item(selected_char_id, iid)
			var is_sel := (not _selected_equip_is_worn) and (_selected_equip_item_id == iid)
			var cell := _build_item_grid_cell(iid, item, is_sel, can_eq, 66.0, func():
				AudioManager.play_sfx("click")
				_selected_equip_item_id = iid
				_selected_equip_is_worn = false
				_selected_equip_slot = String(item.get("slot", ""))
				rebuild()
			)
			grid.add_child(cell)

	rvb.add_child(_make_divider(true))

	# Selected Equipment Details & Comparison
	var cmp_sc := _scroll(rvb)
	var cmp_vb := VBoxContainer.new()
	cmp_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cmp_vb.add_theme_constant_override("separation", 7)
	cmp_sc.add_child(cmp_vb)

	if _selected_equip_item_id == "":
		cmp_vb.add_child(_silk_label("点击人物穿戴槽位或上方行囊格子以对比换装。", 14, UITheme.COL_SILK_DIM))
	else:
		_build_equip_comparison(cmp_vb, m, _selected_equip_item_id, _selected_equip_slot, _selected_equip_is_worn)

func _build_doll_slot_card(m: Dictionary, skey: String) -> Button:
	var iid := String(m.get(skey, ""))
	var item := DataRegistry.get_item(iid) if iid != "" else {}
	var is_sel := (_selected_equip_is_worn and _selected_equip_slot == skey) or (_equip_slot_filter == skey)

	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(150, 108)
	btn.add_theme_stylebox_override("normal", UITheme.make_doll_slot(is_sel, iid != ""))
	btn.add_theme_stylebox_override("hover", UITheme.make_doll_slot(true, true))
	btn.add_theme_stylebox_override("pressed", UITheme.make_doll_slot(true, true))
	btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_equip_slot_filter = skey
		if iid != "":
			_selected_equip_item_id = iid
			_selected_equip_is_worn = true
			_selected_equip_slot = skey
		else:
			_selected_equip_item_id = ""
			_selected_equip_is_worn = false
			_selected_equip_slot = skey
		rebuild()
	)

	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 8
	vb.offset_right = -8
	vb.offset_top = 7
	vb.offset_bottom = -7
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 3)
	btn.add_child(vb)

	var top_hb := HBoxContainer.new()
	top_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	top_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hb.add_theme_constant_override("separation", 8)
	vb.add_child(top_hb)
	top_hb.add_child(HanIconBadge.for_item(item, 44.0) if iid != "" else HanIconBadge.for_slot_name(skey, 44.0))
	var tag_vb := VBoxContainer.new()
	tag_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	tag_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hb.add_child(tag_vb)
	var sl_l := _silk_label(SLOTS[skey], 13, UITheme.COL_BRONZE_BRIGHT)
	sl_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag_vb.add_child(sl_l)
	var st_l := _silk_label("穿戴中" if iid != "" else "空置", 11, UITheme.COL_JADE_BRIGHT if iid != "" else UITheme.COL_SILK_DIM)
	st_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag_vb.add_child(st_l)

	var nm := _silk_label(String(item.get("name", "未穿戴")), 14, UITheme.COL_SILK_BRIGHT if iid != "" else UITheme.COL_SILK_DIM)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(nm)

	var bonus := _silk_label(_format_item_bonuses_short(item) if iid != "" else "点击筛选行囊", 11, UITheme.COL_JADE_BRIGHT if iid != "" else UITheme.COL_SILK_DIM)
	bonus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bonus.clip_text = true
	bonus.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bonus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(bonus)
	return btn

func _build_equip_comparison(box: VBoxContainer, m: Dictionary, iid: String, slot: String, worn: bool) -> void:
	var item := DataRegistry.get_item(iid)
	if item.is_empty():
		return
	var can_eq := GameState.can_equip_item(selected_char_id, iid)
	var owner_id := String(item.get("owner", ""))

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	box.add_child(hdr)
	hdr.add_child(HanIconBadge.for_item(item, 52.0))
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr.add_child(hv)
	hv.add_child(_silk_label(String(item.get("name", iid)), 20, UITheme.COL_SILK_BRIGHT, true))
	var sub_parts: Array[String] = [String(SLOTS.get(slot, slot))]
	if worn:
		sub_parts.append("当前穿戴中")
	else:
		sub_parts.append("行囊持有 ×%d" % GameState.get_item_count(iid))
	if owner_id != "" and owner_id != "any":
		var owner_nm := String(DataRegistry.get_party_template(owner_id).get("name", owner_id))
		sub_parts.append("专属：%s" % owner_nm)
	hv.add_child(_silk_label(" · ".join(sub_parts), 13, UITheme.COL_BRONZE_BRIGHT if can_eq else Color("e39282")))

	var desc := _silk_label(String(item.get("description", "")), 14, UITheme.COL_SILK)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(desc)

	# Stat comparison against current worn item (or unequip preview when worn)
	var cur_iid := String(m.get(slot, ""))
	var before := _preview_stats_with_item(selected_char_id, slot, cur_iid)
	var target_iid := "" if worn else iid
	var after := _preview_stats_with_item(selected_char_id, slot, target_iid)

	var cmp_card := PanelContainer.new()
	cmp_card.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("131b19e8"), Color(UITheme.COL_BRONZE, 0.36), 10, 8, 1))
	box.add_child(cmp_card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 4)
	cmp_card.add_child(cv)

	var cur_name := String(DataRegistry.get_item(cur_iid).get("name", "未穿戴")) if cur_iid != "" else "未穿戴"
	var cmp_title := "卸下后变化（当前：%s）" % cur_name if worn else "换装对比：%s → %s" % [cur_name, String(item.get("name", ""))]
	cv.add_child(_silk_label(cmp_title, 13, UITheme.COL_BRONZE_BRIGHT, true))

	var names := {"atk": "攻击", "def": "防御", "max_hp": "气血上限", "max_mp": "内力上限", "spd": "速度", "move": "移动", "jp_bonus_pct": "JP加成%"}
	var any_diff := false
	for k in names:
		var bv := int(before[k])
		var av := int(after[k])
		if bv == av:
			continue
		any_diff = true
		var delta := av - bv
		var row_hb := HBoxContainer.new()
		cv.add_child(row_hb)
		row_hb.add_child(_silk_label(names[k], 13, UITheme.COL_SILK_DIM))
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_hb.add_child(sp)
		var arrow_col := UITheme.COL_JADE_BRIGHT if delta > 0 else Color("e88472")
		var glyph := "▲ +%d" % delta if delta > 0 else "▼ %d" % delta
		row_hb.add_child(_silk_label("%d → %d  (%s)" % [bv, av, glyph], 13, arrow_col))
	if not any_diff:
		cv.add_child(_silk_label("面板数值无变化。", 13, UITheme.COL_SILK_DIM))

	if not worn and slot == "weapon" and can_eq:
		var candidate := m.duplicate()
		candidate.weapon = iid
		var blocked: Array[String] = []
		for sid in m.equipped_active:
			var skill := DataRegistry.get_skill(sid)
			if SkillTree.weapon_reason(m, skill) == "" and SkillTree.weapon_reason(candidate, skill) != "":
				blocked.append(String(skill.name))
		if not blocked.is_empty():
			var wl := _silk_label("注意：换持此兵后无法施展「%s」" % "、".join(blocked), 13, Color("e89684"))
			wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			box.add_child(wl)

	if not can_eq:
		var owner_nm2 := String(DataRegistry.get_party_template(owner_id).get("name", owner_id))
		var rl := _silk_label("不可穿戴：此装具为「%s」专属，%s无法使用。" % [owner_nm2, String(m["name"])], 13, Color("e89684"))
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(rl)
	elif worn and slot == "weapon":
		var wl2 := _silk_label("提示：兵器槽不可空置，请点击上方行囊中的新兵器进行替换。", 13, UITheme.COL_SILK_DIM)
		wl2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(wl2)

	var act_hb := HBoxContainer.new()
	act_hb.add_theme_constant_override("separation", 8)
	box.add_child(act_hb)

	var eq_btn := Button.new()
	eq_btn.text = "已穿戴" if worn else ("给%s换上" % String(m["name"]))
	eq_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eq_btn.custom_minimum_size.y = 36
	eq_btn.add_theme_font_size_override("font_size", 15)
	eq_btn.disabled = worn or (not can_eq)
	UITheme.style_bronze_primary(eq_btn)
	eq_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_wear(iid, slot)
	)
	act_hb.add_child(eq_btn)

	var uneq_btn := Button.new()
	uneq_btn.text = "卸下放回行囊"
	uneq_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	uneq_btn.custom_minimum_size.y = 36
	uneq_btn.add_theme_font_size_override("font_size", 15)
	uneq_btn.disabled = (not worn) or (slot == "weapon")
	UITheme.style_dark_button(uneq_btn)
	uneq_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_wear("", slot)
	)
	act_hb.add_child(uneq_btn)

# =============================================================================
# PAGE 4: 行囊 (Left Categories + Real Satchel Cloth Grid + Right Detail/Actions)
# =============================================================================
func _get_bag_items_for_cat(cat: String) -> Array[String]:
	var out: Array[String] = []
	for iid_raw in GameState.inventory.keys():
		var iid := String(iid_raw)
		if GameState.get_item_count(iid) <= 0:
			continue
		var item := DataRegistry.get_item(iid)
		var sl := String(item.get("slot", "quest"))
		var ok := cat == "all"
		if cat == "consumable": ok = (sl == "consumable")
		elif cat == "gear": ok = (sl == "weapon" or sl == "armor" or sl == "accessory")
		elif cat == "trade": ok = (sl == "trade_good")
		elif cat == "quest": ok = (sl == "quest" or sl == "collection" or sl == "scroll")
		if ok:
			out.append(iid)
	out.sort()
	return out

func _slot_tag_short(sl: String) -> String:
	match sl:
		"consumable": return "药"
		"weapon": return "兵"
		"armor": return "甲"
		"accessory": return "佩"
		"trade_good": return "商"
		"scroll": return "卷"
		"collection": return "碑"
		_: return "证"

func _slot_category_label(sl: String) -> String:
	match sl:
		"consumable": return "丹药消耗"
		"weapon": return "兵器"
		"armor": return "护甲"
		"accessory": return "佩饰珍宝"
		"trade_good": return "南北商货"
		"scroll": return "武学秘笈 · 研习自动生效"
		"collection": return "星碑拓片 · 珍藏凭证"
		_: return "任务凭证 · 不可误用"

func _build_item_grid_cell(iid: String, item: Dictionary, is_sel: bool, usable: bool, cell_sz: float, on_click: Callable) -> Button:
	var btn := Button.new()
	btn.name = "BagSlot_" + iid
	btn.focus_mode = Control.FOCUS_NONE
	btn.clip_contents = true
	btn.custom_minimum_size = Vector2(cell_sz, cell_sz)
	btn.add_theme_stylebox_override("normal", UITheme.make_bag_slot(is_sel, true, false))
	btn.add_theme_stylebox_override("hover", UITheme.make_bag_slot(is_sel, true, true))
	btn.add_theme_stylebox_override("pressed", UITheme.make_bag_slot(true, true, true))
	btn.tooltip_text = String(item.get("name", iid))
	btn.pressed.connect(on_click)

	var pad := 7.0
	var icon_sz := cell_sz - pad * 2.0
	var badge := HanIconBadge.for_item(item, icon_sz)
	badge.set_anchors_preset(Control.PRESET_TOP_LEFT)
	badge.offset_left = pad
	badge.offset_top = pad
	badge.offset_right = cell_sz - pad
	badge.offset_bottom = cell_sz - pad
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not usable:
		badge.modulate = Color(0.62, 0.62, 0.62, 0.85)
	btn.add_child(badge)

	var sl := String(item.get("slot", "quest"))
	var tag_bg := PanelContainer.new()
	tag_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color("0d1413d8")
	tsb.set_corner_radius_all(2)
	tsb.content_margin_left = 3
	tsb.content_margin_right = 3
	tsb.content_margin_top = 0
	tsb.content_margin_bottom = 0
	tag_bg.add_theme_stylebox_override("panel", tsb)
	tag_bg.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tag_bg.offset_left = 3
	tag_bg.offset_top = 3
	btn.add_child(tag_bg)
	var tag := _silk_label(_slot_tag_short(sl) if usable else "限", 10, UITheme.COL_BRONZE_BRIGHT if usable else Color("e39282"))
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag_bg.add_child(tag)

	var cnt := GameState.get_item_count(iid)
	var cnt_bg := PanelContainer.new()
	cnt_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color("0d1413e6")
	csb.set_corner_radius_all(2)
	csb.content_margin_left = 4
	csb.content_margin_right = 4
	csb.content_margin_top = 0
	csb.content_margin_bottom = 0
	cnt_bg.add_theme_stylebox_override("panel", csb)
	cnt_bg.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	cnt_bg.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	cnt_bg.grow_vertical = Control.GROW_DIRECTION_BEGIN
	cnt_bg.offset_left = -26
	cnt_bg.offset_top = -18
	cnt_bg.offset_right = -3
	cnt_bg.offset_bottom = -3
	btn.add_child(cnt_bg)
	var cnt_l := _silk_label(str(cnt), 11, UITheme.COL_SILK_BRIGHT)
	cnt_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cnt_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cnt_bg.add_child(cnt_l)
	return btn

func _build_empty_bag_cell(cell_sz: float) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(cell_sz, cell_sz)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", UITheme.make_bag_slot(false, false, false))
	var mark := _silk_label("◇", 16, Color(UITheme.COL_BRONZE, 0.16))
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(mark)
	return p

func _build_items_page() -> void:
	var items := _get_bag_items_for_cat(_item_cat)
	if _selected_bag_item_id == "" or not items.has(_selected_bag_item_id):
		_selected_bag_item_id = items[0] if not items.is_empty() else ""

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 12)
	_body_host.add_child(cols)

	# 1. Left Category Rail
	var cat_panel := PanelContainer.new()
	cat_panel.custom_minimum_size.x = 148
	cat_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cat_panel.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("16201de8"), Color(UITheme.COL_BRONZE, 0.45), 8, 8, 1))
	cols.add_child(cat_panel)

	var cat_vb := VBoxContainer.new()
	cat_vb.add_theme_constant_override("separation", 6)
	cat_panel.add_child(cat_vb)
	cat_vb.add_child(_silk_label("行囊分类", 15, UITheme.COL_BRONZE_BRIGHT, true))
	cat_vb.add_child(_make_divider(true))

	for ct in [
		{"id": "all", "label": "全部"},
		{"id": "consumable", "label": "丹药消耗"},
		{"id": "gear", "label": "兵甲佩饰"},
		{"id": "trade", "label": "南北商货"},
		{"id": "quest", "label": "书卷·凭证"}
	]:
		var cid := String(ct["id"])
		var cnt := _get_bag_items_for_cat(cid).size()
		var b := Button.new()
		b.text = "%s (%d)" % [String(ct["label"]), cnt]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 38
		b.add_theme_font_size_override("font_size", 14)
		UITheme.style_side_category(b, _item_cat == cid)
		b.pressed.connect(func():
			AudioManager.play_sfx("click")
			_item_cat = cid
			_selected_bag_item_id = ""
			rebuild()
		)
		cat_vb.add_child(b)

	# 2. Center Real Satchel Cloth Backdrop + Adaptive 6–8 Column Interactive Grid
	var satchel_host := Control.new()
	satchel_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	satchel_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(satchel_host)

	var stex := UITheme.get_ui_texture(UITheme.TEX_SATCHEL_PATH)
	if stex != null:
		var sbg := TextureRect.new()
		sbg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		sbg.texture = stex
		sbg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sbg.stretch_mode = TextureRect.STRETCH_SCALE
		sbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		satchel_host.add_child(sbg)
	else:
		var fallback := PanelContainer.new()
		fallback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		fallback.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("17201ef2"), Color(UITheme.COL_BRONZE, 0.68), 10, 10, 2))
		satchel_host.add_child(fallback)

	var inset := MarginContainer.new()
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inset.add_theme_constant_override("margin_left", 74 if stex != null else 14)
	inset.add_theme_constant_override("margin_right", 34 if stex != null else 14)
	inset.add_theme_constant_override("margin_top", 66 if stex != null else 14)
	inset.add_theme_constant_override("margin_bottom", 62 if stex != null else 14)
	satchel_host.add_child(inset)

	var grid_root := VBoxContainer.new()
	grid_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_root.add_theme_constant_override("separation", 6)
	inset.add_child(grid_root)

	var top_info := HBoxContainer.new()
	grid_root.add_child(top_info)
	top_info.add_child(_silk_label("行囊格位 · 共 %d 种物品" % items.size(), 14, UITheme.COL_BRONZE_BRIGHT))

	var gsc := _scroll(grid_root)
	var g_wrap := VBoxContainer.new()
	g_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g_wrap.add_theme_constant_override("separation", 8)
	gsc.add_child(g_wrap)

	if items.is_empty():
		var empty_l := _silk_label("行囊中暂无此类物品。", 16, UITheme.COL_SILK_DIM)
		empty_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		g_wrap.add_child(empty_l)

	var vp_w := get_viewport_rect().size.x
	var grid_cols := 8 if vp_w >= 1700.0 else (7 if vp_w >= 1450.0 else 6)
	var cell_sz := 72.0 if vp_w >= 1450.0 else 68.0
	var grid := GridContainer.new()
	grid.name = "InventoryGrid"
	grid.columns = grid_cols
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	g_wrap.add_child(grid)

	for iid in items:
		var item := DataRegistry.get_item(iid)
		grid.add_child(_build_item_grid_cell(iid, item, iid == _selected_bag_item_id, true, cell_sz, func():
			AudioManager.play_sfx("click")
			_selected_bag_item_id = iid
			rebuild()
		))

	var min_cells := maxi(grid_cols * 4, int(ceil(float(maxi(1, items.size())) / float(grid_cols))) * grid_cols)
	for _e in range(items.size(), min_cells):
		grid.add_child(_build_empty_bag_cell(cell_sz))

	# 3. Right Detail & Contextual Action Panel
	var detail_panel := PanelContainer.new()
	detail_panel.custom_minimum_size.x = 356
	detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_panel.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("182320f4"), Color(UITheme.COL_BRONZE, 0.72), 14, 12, 2))
	cols.add_child(detail_panel)

	var dsc := _scroll(detail_panel)
	var dvb := VBoxContainer.new()
	dvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dvb.add_theme_constant_override("separation", 8)
	dsc.add_child(dvb)

	if _selected_bag_item_id == "" or not GameState.has_item(_selected_bag_item_id):
		dvb.add_child(_silk_label("点击左侧布袋格子检视物品详情。", 15, UITheme.COL_SILK_DIM))
		return

	var sel_iid := _selected_bag_item_id
	var sel_item := DataRegistry.get_item(sel_iid)
	var sel_slot := String(sel_item.get("slot", "quest"))

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	dvb.add_child(hdr)
	hdr.add_child(HanIconBadge.for_item(sel_item, 68.0))
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	hv.add_theme_constant_override("separation", 3)
	hdr.add_child(hv)
	hv.add_child(_silk_label(String(sel_item.get("name", sel_iid)), 22, UITheme.COL_SILK_BRIGHT, true))
	hv.add_child(_silk_label("持有数量：%d" % GameState.get_item_count(sel_iid), 14, UITheme.COL_BRONZE_BRIGHT))
	hv.add_child(_silk_label(_slot_category_label(sel_slot), 13, UITheme.COL_JADE_BRIGHT if sel_slot in ["consumable", "weapon", "armor", "accessory"] else UITheme.COL_SILK_DIM))

	dvb.add_child(_make_divider(true))

	if SLOTS.has(sel_slot):
		dvb.add_child(_silk_label("装具效果：" + _format_item_bonuses_short(sel_item), 14, UITheme.COL_JADE_BRIGHT))
		var owner_id := String(sel_item.get("owner", ""))
		if owner_id != "" and owner_id != "any":
			var onm := String(DataRegistry.get_party_template(owner_id).get("name", owner_id))
			dvb.add_child(_silk_label("穿戴限定：%s专属" % onm, 13, UITheme.COL_BRONZE_BRIGHT))
	if int(sel_item.get("price", 0)) > 0:
		dvb.add_child(_silk_label("参考市价：%d 两" % int(sel_item["price"]), 13, UITheme.COL_BRONZE_BRIGHT))
	if sel_slot == "trade_good" and TradeSystem.GOODS.has(sel_iid):
		var tg: Dictionary = TradeSystem.GOODS[sel_iid]
		var t_clue := _silk_label("行商风闻：" + String(tg.get("clue", "")), 14, UITheme.COL_BRONZE_BRIGHT)
		t_clue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dvb.add_child(t_clue)

	var desc := _silk_label(String(sel_item.get("description", "")), 15, UITheme.COL_SILK)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dvb.add_child(desc)

	dvb.add_child(_make_divider(true))

	# Real Contextual Actions (zero fake discard/sell)
	if sel_slot == "consumable" and (int(sel_item.get("heal_hp", 0)) > 0 or int(sel_item.get("heal_mp", 0)) > 0):
		dvb.add_child(_silk_label("选择服用人物", 15, UITheme.COL_BRONZE_BRIGHT, true))
		for cid in GameState.party_order:
			var m: Dictionary = GameState.party[cid]
			var plan := GameState.consumable_preview(cid, sel_iid)
			var use_b := Button.new()
			use_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			use_b.custom_minimum_size.y = 36
			use_b.add_theme_font_size_override("font_size", 14)
			if plan.ok:
				var gains: Array[String] = []
				if int(plan.gained_hp) > 0:
					gains.append("血 %d→%d" % [int(m.hp), int(m.hp) + int(plan.gained_hp)])
				if int(plan.gained_mp) > 0:
					gains.append("内 %d→%d" % [int(m.mp), int(m.mp) + int(plan.gained_mp)])
				use_b.text = "%s · 服用 (%s)" % [String(m.name), " ".join(gains)]
				UITheme.style_bronze_primary(use_b)
				use_b.pressed.connect(func():
					AudioManager.play_sfx("click")
					_take(cid, sel_iid)
				)
			else:
				use_b.text = "%s · %s" % [String(m.name), String(plan.get("full", "不可用")) + ("已满" if plan.has("full") else "")]
				use_b.disabled = true
				UITheme.style_dark_button(use_b)
			dvb.add_child(use_b)
	elif SLOTS.has(sel_slot):
		var go_eq := Button.new()
		go_eq.text = "前往装备页对比穿戴"
		go_eq.custom_minimum_size.y = 38
		go_eq.add_theme_font_size_override("font_size", 15)
		UITheme.style_bronze_primary(go_eq)
		go_eq.pressed.connect(func():
			AudioManager.play_sfx("click")
			_open_bag_equipment(sel_iid)
		)
		dvb.add_child(go_eq)
	elif sel_slot in ["quest", "collection", "scroll"]:
		var guard_l := _silk_label("此为任务或秘笈凭证，已受防误用保护，将在对应剧情、交涉或武学研习时自动发挥效用。", 13, UITheme.COL_SILK_DIM)
		guard_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dvb.add_child(guard_l)

	var codex_b := Button.new()
	codex_b.text = "查阅《寻英志》"
	codex_b.custom_minimum_size.y = 34
	codex_b.add_theme_font_size_override("font_size", 14)
	UITheme.style_dark_button(codex_b)
	codex_b.pressed.connect(func():
		AudioManager.play_sfx("click")
		Preferences.open_panel("codex_panel", selected_char_id, "item." + sel_iid)
	)
	dvb.add_child(codex_b)

# =============================================================================
# PAGE 5: 队伍 (Vertical Roster + Large Standing Figure + Formation/Mentorship)
# =============================================================================
func _build_party_page() -> void:
	var sq := GameState.get_battle_squad()
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 12)
	_body_host.add_child(cols)

	# 1. Left: Vertical Party Roster (出战 vs 待命, zero horizontal overflow, zero spoilers)
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size.x = 330
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("16201de8"), Color(UITheme.COL_BRONZE, 0.48), 10, 10, 1))
	cols.add_child(left_panel)

	var lvb := VBoxContainer.new()
	lvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lvb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lvb.add_theme_constant_override("separation", 6)
	left_panel.add_child(lvb)

	var hdr_hb := HBoxContainer.new()
	lvb.add_child(hdr_hb)
	hdr_hb.add_child(_silk_label("出战阵容 %d/%d" % [sq.size(), GameState.MAX_BATTLE_SQUAD], 16, UITheme.COL_BRONZE_BRIGHT, true))
	var hsp := Control.new()
	hsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_hb.add_child(hsp)
	hdr_hb.add_child(_silk_label("在册 %d 人" % GameState.party_order.size(), 13, UITheme.COL_SILK_DIM))
	lvb.add_child(_make_divider(true))

	var lsc := _scroll(lvb)
	var roster_vb := VBoxContainer.new()
	roster_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster_vb.add_theme_constant_override("separation", 6)
	lsc.add_child(roster_vb)

	for cid in sq:
		roster_vb.add_child(_build_party_roster_row(cid, true))
	for i in range(sq.size(), GameState.MAX_BATTLE_SQUAD):
		var empty_r := PanelContainer.new()
		empty_r.custom_minimum_size.y = 44
		empty_r.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("121a1899"), Color(UITheme.COL_BRONZE, 0.22), 8, 6, 1))
		var el := _silk_label("第 %d 出战席 · 空位" % (i + 1), 13, UITheme.COL_SILK_DIM)
		el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		el.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty_r.add_child(el)
		roster_vb.add_child(empty_r)

	var bench: Array[String] = []
	for cid in GameState.party_order:
		if not sq.has(cid):
			bench.append(cid)

	roster_vb.add_child(_make_divider(true))
	roster_vb.add_child(_silk_label("休整待命（%d）" % bench.size(), 14, UITheme.COL_BRONZE_BRIGHT, true))
	if bench.is_empty():
		roster_vb.add_child(_silk_label("暂无待命同袍。", 13, UITheme.COL_SILK_DIM))
	else:
		for cid in bench:
			roster_vb.add_child(_build_party_roster_row(cid, false))

	# 2. Main Area: Selected Hero Large Figure + Bio, Loadout, Formation & Mentorship Actions
	var main_panel := PanelContainer.new()
	main_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_panel.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("182320e8"), Color(UITheme.COL_BRONZE, 0.50), 14, 12, 1))
	cols.add_child(main_panel)

	var m: Dictionary = GameState.party[_party_selected_id]
	var eff := GameState.get_effective_stats(_party_selected_id)
	var is_active := GameState.is_in_battle_squad(_party_selected_id)

	var m_cols := HBoxContainer.new()
	m_cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m_cols.add_theme_constant_override("separation", 14)
	main_panel.add_child(m_cols)

	# Standing Portrait Showcase
	var fig_vb := VBoxContainer.new()
	fig_vb.custom_minimum_size.x = 248
	fig_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fig_vb.add_theme_constant_override("separation", 6)
	m_cols.add_child(fig_vb)

	fig_vb.add_child(_silk_label(String(m["name"]), 28, UITheme.COL_SILK_BRIGHT, true))
	fig_vb.add_child(_silk_label("%s · %s" % [String(m.get("title", "")), String(m.get("faction", "游侠"))], 14, UITheme.COL_BRONZE_BRIGHT))
	fig_vb.add_child(_build_hero_stage(_party_selected_id, 236.0))

	var mini_st := PanelContainer.new()
	mini_st.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("141d1be8"), Color(UITheme.COL_BRONZE, 0.36), 10, 6, 1))
	fig_vb.add_child(mini_st)
	var msv := VBoxContainer.new()
	msv.add_theme_constant_override("separation", 2)
	mini_st.add_child(msv)
	msv.add_child(_silk_label("Lv.%d  ·  JP %d" % [int(m.get("level", 1)), int(m.get("jp", 0))], 14, UITheme.COL_BRONZE_BRIGHT, true))
	msv.add_child(_silk_label("攻 %d · 防 %d · 速 %d · 移 %d" % [eff["atk"], eff["def"], eff["spd"], eff["move"]], 13, UITheme.COL_SILK))

	# Detail & Actions Column
	var det_vb := VBoxContainer.new()
	det_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	det_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	det_vb.add_theme_constant_override("separation", 8)
	m_cols.add_child(det_vb)

	var dsc := _scroll(det_vb)
	var d_inner := VBoxContainer.new()
	d_inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_inner.add_theme_constant_override("separation", 8)
	dsc.add_child(d_inner)

	_section_header(d_inner, "随身装具与已装武学")
	var eq_hb := HBoxContainer.new()
	eq_hb.add_theme_constant_override("separation", 8)
	d_inner.add_child(eq_hb)
	for skey in ["weapon", "armor", "accessory"]:
		var iid := String(m.get(skey, ""))
		var item := DataRegistry.get_item(iid) if iid != "" else {}
		var chip := PanelContainer.new()
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("141d1be8"), Color(UITheme.COL_BRONZE, 0.36), 6, 5, 1))
		eq_hb.add_child(chip)
		var ch := HBoxContainer.new()
		ch.add_theme_constant_override("separation", 6)
		chip.add_child(ch)
		ch.add_child(HanIconBadge.for_item(item, 28.0) if iid != "" else HanIconBadge.for_slot_name(skey, 28.0))
		var cl := _silk_label(String(item.get("name", "空")), 13, UITheme.COL_SILK if iid != "" else UITheme.COL_SILK_DIM)
		cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cl.clip_text = true
		cl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ch.add_child(cl)

	var eq_names: Array[String] = []
	for sid in m.get("equipped_active", []):
		eq_names.append(String(DataRegistry.get_skill(sid).get("name", sid)))
	if String(m.get("equipped_passive", "")) != "":
		eq_names.append("心·" + String(DataRegistry.get_skill(m["equipped_passive"]).get("name", "")))
	if String(m.get("equipped_movement", "")) != "":
		eq_names.append("步·" + String(DataRegistry.get_skill(m["equipped_movement"]).get("name", "")))
	var sk_l := _silk_label("武学：" + ("  ·  ".join(eq_names) if not eq_names.is_empty() else "暂未装配"), 13, UITheme.COL_JADE_BRIGHT)
	sk_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_inner.add_child(sk_l)

	_section_header(d_inner, "人物简介")
	var bio_l := _silk_label(String(m.get("bio", "")), 14, UITheme.COL_SILK)
	bio_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_inner.add_child(bio_l)

	_section_header(d_inner, "名将师承传技")
	if _party_selected_id == GameState.PROTAGONIST_ID:
		var ml := _silk_label("主角可向已入队名将请教师承，通过考验后可于「武学」页花费 JP 研习专属传承技。", 14, UITheme.COL_SILK_DIM)
		ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_inner.add_child(ml)
	elif MentorSystem.has_mentor_event(_party_selected_id):
		var minfo := MentorSystem.get_mentor_info(_party_selected_id)
		var done := MentorSystem.is_unlocked(GameState, _party_selected_id)
		var ml2 := _silk_label("传承技：【%s】\n状态：%s" % [String(minfo["skill_name"]), "✓ 已通过考验（主角可研习）" if done else "○ 尚未请教"], 14, UITheme.COL_JADE_BRIGHT if done else UITheme.COL_SILK)
		ml2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_inner.add_child(ml2)
		var mbtn := Button.new()
		mbtn.text = "重温师承" if done else ("向%s请教师承" % String(m["name"]))
		mbtn.custom_minimum_size.y = 36
		mbtn.add_theme_font_size_override("font_size", 15)
		if done: UITheme.style_jade_button(mbtn)
		else: UITheme.style_bronze_primary(mbtn)
		mbtn.pressed.connect(func():
			AudioManager.play_sfx("click")
			close_menu()
			mentor_requested.emit(_party_selected_id)
		)
		d_inner.add_child(mbtn)
	else:
		d_inner.add_child(_silk_label("该同袍暂无额外师承考验。", 14, UITheme.COL_SILK_DIM))

	# Bottom Real Action Buttons
	var act_hb := HBoxContainer.new()
	act_hb.add_theme_constant_override("separation", 8)
	det_vb.add_child(act_hb)

	var rot_btn := Button.new()
	rot_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rot_btn.custom_minimum_size.y = 38
	rot_btn.add_theme_font_size_override("font_size", 15)
	if _party_selected_id == GameState.PROTAGONIST_ID:
		rot_btn.text = "领队常驻"
		rot_btn.disabled = true
		UITheme.style_dark_button(rot_btn)
	elif is_active:
		rot_btn.text = "转为休整待命"
		UITheme.style_dark_button(rot_btn)
		rot_btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.toggle_squad_member(_party_selected_id)
			rebuild()
		)
	else:
		rot_btn.text = "调入出战阵容"
		UITheme.style_bronze_primary(rot_btn)
		rot_btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.toggle_squad_member(_party_selected_id)
			rebuild()
		)
	act_hb.add_child(rot_btn)

	var banter_b := Button.new()
	var available := not PartyBanter.get_available_banters(GameState, GameState.current_scene).is_empty()
	var unseen := available and PartyBanter.has_unseen_banter(GameState, GameState.current_scene)
	banter_b.text = "同行闲谈%s [%s]" % [" ●" if unseen else "", Preferences.key_name("talk")]
	banter_b.disabled = not available
	banter_b.custom_minimum_size = Vector2(148, 38)
	banter_b.add_theme_font_size_override("font_size", 14)
	if unseen: UITheme.style_crimson_button(banter_b)
	elif available: UITheme.style_jade_button(banter_b)
	else: UITheme.style_dark_button(banter_b)
	banter_b.pressed.connect(func():
		AudioManager.play_sfx("click")
		close_menu()
		banter_requested.emit()
	)
	act_hb.add_child(banter_b)

	var nav_hb := HBoxContainer.new()
	nav_hb.add_theme_constant_override("separation", 6)
	det_vb.add_child(nav_hb)
	for qd in [{"id": "status", "lbl": "查看状态"}, {"id": "skills", "lbl": "研习武学"}, {"id": "equip", "lbl": "更换装具"}]:
		var qid := String(qd["id"])
		var qb := Button.new()
		qb.text = String(qd["lbl"])
		qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qb.custom_minimum_size.y = 32
		qb.add_theme_font_size_override("font_size", 14)
		UITheme.style_dark_button(qb)
		qb.pressed.connect(func():
			AudioManager.play_sfx("click")
			select_character(_party_selected_id)
			switch_tab(qid)
		)
		nav_hb.add_child(qb)

func _build_party_roster_row(cid: String, is_active: bool) -> Button:
	var m: Dictionary = GameState.party[cid]
	var eff := GameState.get_effective_stats(cid)
	var is_sel := cid == _party_selected_id

	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size.y = 66
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_stylebox_override("normal", UITheme.make_roster_row(is_sel, is_active))
	btn.add_theme_stylebox_override("hover", UITheme.make_roster_row(true, is_active) if is_sel else UITheme.make_ink_panel(Color("283834f5"), Color(UITheme.COL_BRONZE, 0.78), 8, 6, 1))
	btn.add_theme_stylebox_override("pressed", UITheme.make_roster_row(true, is_active))
	btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_party_selected_id = cid
		selected_char_id = cid
		rebuild()
	)

	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 8
	hb.offset_right = -8
	hb.offset_top = 5
	hb.offset_bottom = -5
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 8)
	btn.add_child(hb)

	var pf := PanelContainer.new()
	pf.custom_minimum_size = Vector2(48, 48)
	pf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pf.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("121a18"), UITheme.COL_BRONZE_BRIGHT if is_sel else Color(UITheme.COL_BRONZE, 0.45), 2, 2, 1))
	hb.add_child(pf)
	var pic := TextureRect.new()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(String(m.get("portrait", ""))):
		pic.texture = load(String(m["portrait"]))
	pf.add_child(pic)

	var iv := VBoxContainer.new()
	iv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	iv.alignment = BoxContainer.ALIGNMENT_CENTER
	iv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	iv.add_theme_constant_override("separation", 2)
	hb.add_child(iv)

	var top_l := HBoxContainer.new()
	top_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_l.add_theme_constant_override("separation", 6)
	iv.add_child(top_l)
	var nl := _silk_label("%s  Lv.%d" % [String(m["name"]), int(m.get("level", 1))], 15, UITheme.COL_SILK_BRIGHT if is_sel else UITheme.COL_SILK)
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nl.clip_text = true
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_l.add_child(nl)
	var role_txt := "领队" if cid == GameState.PROTAGONIST_ID else ("出战" if is_active else "待命")
	var rl := _silk_label(role_txt, 12, UITheme.COL_BRONZE_BRIGHT if cid == GameState.PROTAGONIST_ID else (UITheme.COL_JADE_BRIGHT if is_active else UITheme.COL_SILK_DIM))
	rl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_l.add_child(rl)

	var hp_r := _make_bar_row("血", int(m["hp"]), int(eff["max_hp"]), UITheme.COL_CINNABAR_BRIGHT, true)
	hp_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	iv.add_child(hp_r)
	var mp_r := _make_bar_row("内", int(m["mp"]), int(eff["max_mp"]), UITheme.COL_MP_BLUE, true)
	mp_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	iv.add_child(mp_r)
	return btn

# =============================================================================
# PAGE 6: 任务 (Status Rail + Quest List + Aged Parchment Readable Folio)
# =============================================================================
func _build_journal_page() -> void:
	var entries := Journal.entries()
	var counts := {"current": 0, "done": 0, "failed": 0}
	for id in entries:
		var st := String(entries[id].get("state", "current"))
		if counts.has(st):
			counts[st] += 1

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 12)
	_body_host.add_child(cols)

	# 1. Left Status Filter Rail
	var nav_panel := PanelContainer.new()
	nav_panel.custom_minimum_size.x = 148
	nav_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nav_panel.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("16201de8"), Color(UITheme.COL_BRONZE, 0.45), 8, 8, 1))
	cols.add_child(nav_panel)

	var nvb := VBoxContainer.new()
	nvb.add_theme_constant_override("separation", 6)
	nav_panel.add_child(nvb)
	nvb.add_child(_silk_label("任务册", 16, UITheme.COL_BRONZE_BRIGHT, true))
	nvb.add_child(_make_divider(true))

	for st in [
		{"id": "current", "label": "进行中 (%d)" % counts["current"]},
		{"id": "done", "label": "已完成 (%d)" % counts["done"]},
		{"id": "failed", "label": "已失败 (%d)" % counts["failed"]}
	]:
		var sid := String(st["id"])
		var b := Button.new()
		b.text = String(st["label"])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 38
		b.add_theme_font_size_override("font_size", 14)
		UITheme.style_side_category(b, _journal_subtab == sid)
		b.pressed.connect(func():
			AudioManager.play_sfx("click")
			_journal_subtab = sid
			_selected_quest_id = ""
			rebuild()
		)
		nvb.add_child(b)

	nvb.add_child(_make_divider(true))
	nvb.add_child(_silk_label("旅途备录", 13, UITheme.COL_SILK_DIM))
	for aux in [{"id": "ledger", "label": "行迹账"}, {"id": "trade", "label": "跨城行商志"}]:
		var aid := String(aux["id"])
		var ab := Button.new()
		ab.text = String(aux["label"])
		ab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		ab.custom_minimum_size.y = 36
		ab.add_theme_font_size_override("font_size", 14)
		UITheme.style_side_category(ab, _journal_subtab == aid)
		ab.pressed.connect(func():
			AudioManager.play_sfx("click")
			_journal_subtab = aid
			rebuild()
		)
		nvb.add_child(ab)

	# Auxiliary full-width parchment folio for 行迹账 & 跨城行商志
	if _journal_subtab in ["ledger", "trade"]:
		var folio := _make_parchment_host(cols)
		var fsc := _scroll(folio)
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", 10)
		fsc.add_child(box)
		if _journal_subtab == "trade":
			box.add_child(_ink_label("跨城行商志", 26, Color("6d281b"), true))
			box.add_child(_make_divider(false))
			_journal_parchment_line(box, TradeSystem.get_journal_summary(GameState), 16)
			box.add_child(_make_divider(false))
			_journal_parchment_line(box, "上次听到的市井报价（实际成交以柜上为准）", 17, Color("7d2d1d"))
			var quotes: Dictionary = GameState.world_flags.get("quotes", {})
			if quotes.is_empty():
				_journal_parchment_line(box, "尚未向各地商家打听行情。", 15, UITheme.COL_INK_MUTED)
			else:
				for key in quotes:
					_journal_parchment_line(box, "• %s　%d 两／份" % [key, quotes[key]], 16)
		else:
			box.add_child(_ink_label("行迹账", 26, Color("6d281b"), true))
			_journal_parchment_line(box, "只记你亲手做过的抉择、代价与在场见证，不虚构过往，亦不透未遇人物去留。", 14, UITheme.COL_INK_MUTED)
			box.add_child(_make_divider(false))
			var all_acts: Array[Dictionary] = Ledger.all_entries()
			if all_acts.is_empty():
				_journal_parchment_line(box, "尚未留下足以改变乡邻印象的抉择记述。", 17, UITheme.COL_INK_MUTED)
			else:
				for rec in all_acts:
					var pol := String(rec.get("polarity", "neutral"))
					var tint := Color("8a281c") if pol == "negative" else (Color("1e5948") if pol == "positive" else Color("5c3e16"))
					_journal_parchment_line(box, Ledger.format_entry_line(rec), 16, tint)
					box.add_child(_make_divider(false))
		return

	# 2. Middle Column: Quest List with 主线/支线 Secondary Filter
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

	if _selected_quest_id == "" or not ordered_ids.has(_selected_quest_id):
		_selected_quest_id = ordered_ids[0] if not ordered_ids.is_empty() else ""

	var list_panel := PanelContainer.new()
	list_panel.custom_minimum_size.x = 304
	list_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_panel.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("16201de8"), Color(UITheme.COL_BRONZE, 0.45), 10, 10, 1))
	cols.add_child(list_panel)

	var lvb := VBoxContainer.new()
	lvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lvb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lvb.add_theme_constant_override("separation", 8)
	list_panel.add_child(lvb)

	var kind_hb := HBoxContainer.new()
	kind_hb.add_theme_constant_override("separation", 5)
	lvb.add_child(kind_hb)
	for kf in [{"id": "all", "lbl": "全部"}, {"id": "main", "lbl": "主线"}, {"id": "side", "lbl": "支线"}]:
		var kid := String(kf["id"])
		var kb := Button.new()
		kb.text = String(kf["lbl"])
		kb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kb.custom_minimum_size.y = 28
		kb.add_theme_font_size_override("font_size", 13)
		if _journal_kind == kid: UITheme.style_bronze_primary(kb)
		else: UITheme.style_dark_button(kb)
		kb.pressed.connect(func():
			AudioManager.play_sfx("click")
			_journal_kind = kid
			_selected_quest_id = ""
			rebuild()
		)
		kind_hb.add_child(kb)

	var qsc := _scroll(lvb)
	var q_list := VBoxContainer.new()
	q_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	q_list.add_theme_constant_override("separation", 6)
	qsc.add_child(q_list)

	if ordered_ids.is_empty():
		var empty_msg: String = {"current": "如今无事挂心，且去九州走走。", "done": "尚无了结的委托。", "failed": "尚无失约之事。"}[_journal_subtab]
		var el := _silk_label(empty_msg, 14, UITheme.COL_SILK_DIM)
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		q_list.add_child(el)
	else:
		var lead_task := Journal.lead()
		for id in ordered_ids:
			var task: Dictionary = entries[id]
			var is_main := String(task.get("category", "side")) == "main"
			var is_sel := id == _selected_quest_id
			var is_pinned: bool = task.state == "current" and Preferences.options.track and lead_task == task
			var qb := Button.new()
			qb.focus_mode = Control.FOCUS_NONE
			qb.custom_minimum_size.y = 66
			qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			qb.add_theme_stylebox_override("normal", UITheme.make_roster_row(is_sel, is_pinned))
			qb.add_theme_stylebox_override("hover", UITheme.make_roster_row(true, is_pinned) if is_sel else UITheme.make_ink_panel(Color("283834f5"), Color(UITheme.COL_BRONZE, 0.78), 8, 6, 1))
			qb.add_theme_stylebox_override("pressed", UITheme.make_roster_row(true, is_pinned))
			qb.pressed.connect(func():
				AudioManager.play_sfx("click")
				_selected_quest_id = id
				rebuild()
			)
			q_list.add_child(qb)

			var row_hb := HBoxContainer.new()
			row_hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			row_hb.offset_left = 8
			row_hb.offset_right = -8
			row_hb.offset_top = 6
			row_hb.offset_bottom = -6
			row_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row_hb.add_theme_constant_override("separation", 8)
			qb.add_child(row_hb)

			var seal := PanelContainer.new()
			seal.custom_minimum_size = Vector2(36, 44)
			seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
			seal.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("8a3425") if is_main else Color("23574a"), UITheme.COL_BRONZE_BRIGHT if is_main else UITheme.COL_JADE_BRIGHT, 4, 4, 1))
			row_hb.add_child(seal)
			var sl := _silk_label("主\n线" if is_main else "支\n线", 12, UITheme.COL_SILK_BRIGHT)
			sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			seal.add_child(sl)

			var tv := VBoxContainer.new()
			tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tv.alignment = BoxContainer.ALIGNMENT_CENTER
			tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tv.add_theme_constant_override("separation", 2)
			row_hb.add_child(tv)

			var tl := _silk_label(String(task.title) + (" · 追踪" if is_pinned else ""), 16, UITheme.COL_SILK_BRIGHT if is_sel else UITheme.COL_SILK)
			tl.clip_text = true
			tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tv.add_child(tl)

			var sub := _silk_label(String(task.target), 12, UITheme.COL_SILK_DIM)
			sub.clip_text = true
			sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tv.add_child(sub)

	# 3. Right Column: Readable Aged Parchment Folio (p0/parchment.webp)
	var pfolio := _make_parchment_host(cols)
	var psc := _scroll(pfolio)
	var pbox := VBoxContainer.new()
	pbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pbox.add_theme_constant_override("separation", 12)
	psc.add_child(pbox)

	if _selected_quest_id == "" or not entries.has(_selected_quest_id):
		_journal_parchment_line(pbox, "此栏尚无记载。行旅途中所闻所见将自然记入卷中。", 17, UITheme.COL_INK_MUTED)
		return

	var task: Dictionary = entries[_selected_quest_id]
	var is_main := String(task.get("category", "side")) == "main"
	var lead_now := Journal.lead()

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	pbox.add_child(head)

	var tag_p := PanelContainer.new()
	tag_p.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("8f3929") if is_main else Color("23574a"), Color("5a3b20"), 8, 4, 1))
	head.add_child(tag_p)
	tag_p.add_child(_silk_label("主线" if is_main else "支线", 14, UITheme.COL_SILK_BRIGHT))

	var title_l := _ink_label(String(task.title), 28, Color("5a2015") if is_main else Color("1d473b"), true)
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_l)

	if task.state == "current":
		var pinned: bool = Preferences.options.track and lead_now == task
		var trk := Button.new()
		trk.text = "收起追踪" if pinned else "追踪此事"
		trk.custom_minimum_size = Vector2(104, 34)
		trk.add_theme_font_size_override("font_size", 14)
		if pinned: UITheme.style_dark_button(trk)
		else: UITheme.style_jade_button(trk)
		trk.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.world_flags.tracked_task = _selected_quest_id
			Preferences.options.track = not pinned
			Preferences.persist()
			rebuild()
		)
		head.add_child(trk)

	pbox.add_child(_make_divider(false))

	_journal_parchment_line(pbox, "◆ 事情经过", 17, Color("7b2c1d"))
	_journal_parchment_line(pbox, String(task.reason), 17, UITheme.COL_INK_DARK)

	_journal_parchment_line(pbox, "◆ 已知线索与去向", 17, Color("1f5446"))
	_journal_parchment_line(pbox, String(task.target), 17, Color("1c473c"))

	var reward_text := String(task.get("reward", ""))
	if not reward_text.is_empty():
		_journal_parchment_line(pbox, "◆ 已知回报", 17, Color("6d4716"))
		_journal_parchment_line(pbox, reward_text, 16, Color("593c18"))

	var q_acts: Array = task.get("ledger", [])
	if not q_acts.is_empty():
		pbox.add_child(_make_divider(false))
		_journal_parchment_line(pbox, "◆ 亲历行迹记录", 16, Color("5e3e1c"))
		for rec in q_acts:
			var pol := String(rec.get("polarity", "neutral"))
			var l_tint := Color("8a281c") if pol == "negative" else Color("4a3824")
			_journal_parchment_line(pbox, "• " + Ledger.format_entry_line(rec), 15, l_tint)

func _make_parchment_host(parent: Control) -> PanelContainer:
	var folio := PanelContainer.new()
	folio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	folio.size_flags_vertical = Control.SIZE_EXPAND_FILL
	folio.add_theme_stylebox_override("panel", UITheme.make_textured_parchment(24, 18))
	parent.add_child(folio)
	return folio

func _journal_parchment_line(box: Control, words: String, px: int = 16, tint: Color = UITheme.COL_INK_DARK) -> void:
	var entry := _ink_label(words, px, tint)
	entry.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	entry.add_theme_constant_override("line_spacing", 5)
	box.add_child(entry)

# =============================================================================
# PAGE 7: 系统 (Real Settings Categories + Save/Load + R70 Audio + Return/Quit)
# =============================================================================
func _build_system_page() -> void:
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 12)
	_body_host.add_child(cols)

	# 1. Left Real Settings Category Rail
	var nav_panel := PanelContainer.new()
	nav_panel.custom_minimum_size.x = 176
	nav_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nav_panel.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("16201de8"), Color(UITheme.COL_BRONZE, 0.45), 8, 8, 1))
	cols.add_child(nav_panel)

	var nvb := VBoxContainer.new()
	nvb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nvb.add_theme_constant_override("separation", 6)
	nav_panel.add_child(nvb)
	nvb.add_child(_silk_label("系统与设置", 16, UITheme.COL_BRONZE_BRIGHT, true))
	nvb.add_child(_make_divider(true))

	for sc_def in [
		{"id": "save_load", "label": "存档与读取"},
		{"id": "audio", "label": "声音设置"},
		{"id": "display", "label": "画面与行旅"},
		{"id": "controls", "label": "操作键位"},
		{"id": "battle_quick", "label": "战斗快捷"}
	]:
		var sid := String(sc_def["id"])
		var b := Button.new()
		b.text = String(sc_def["label"])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 38
		b.add_theme_font_size_override("font_size", 15)
		UITheme.style_side_category(b, _system_cat == sid)
		b.pressed.connect(func():
			AudioManager.play_sfx("click")
			_recording_key = ""
			_system_cat = sid
			rebuild()
		)
		nvb.add_child(b)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nvb.add_child(sp)
	nvb.add_child(_make_divider(true))

	var b_title := Button.new()
	b_title.text = "返回标题画面"
	b_title.custom_minimum_size.y = 34
	b_title.add_theme_font_size_override("font_size", 14)
	UITheme.style_dark_button(b_title)
	b_title.pressed.connect(func():
		AudioManager.play_sfx("click")
		close_menu()
		SceneRouter.go_to("main_menu")
	)
	nvb.add_child(b_title)

	var b_quit := Button.new()
	b_quit.text = "退出游戏"
	b_quit.custom_minimum_size.y = 34
	b_quit.add_theme_font_size_override("font_size", 14)
	UITheme.style_crimson_button(b_quit)
	b_quit.pressed.connect(AudioManager.quit_game)
	nvb.add_child(b_quit)

	# 2. Right Settings / Save Content Panel
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("182320ee"), Color(UITheme.COL_BRONZE, 0.52), 18, 14, 1))
	cols.add_child(right_panel)

	var rvb := VBoxContainer.new()
	rvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rvb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rvb.add_theme_constant_override("separation", 10)
	right_panel.add_child(rvb)

	var sc := _scroll(rvb)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	sc.add_child(content)

	_sys_note = _silk_label("更改后立即生效，独立于旅途存档。", 14, UITheme.COL_BRONZE_BRIGHT)
	rvb.add_child(_sys_note)

	match _system_cat:
		"save_load":
			_sys_note.text = "自动档由关键节点独立维护，不会覆盖手动档位（一至三）。"
			_build_sys_save_load(content)
		"audio":
			_build_sys_audio(content)
		"display":
			_build_sys_display(content)
		"controls":
			_build_sys_controls(content)
		"battle_quick":
			_build_sys_battle_quick(content)

func _sys_save_pref(display: bool = false) -> void:
	if _sys_note:
		_sys_note.text = "设置已保存并生效。" if Preferences.persist(display) == OK else "设备设置写入失败。"

func _build_sys_save_load(box: VBoxContainer) -> void:
	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 8)
	box.add_child(top_hb)

	var b_save := Button.new()
	b_save.text = "手动存盘"
	b_save.custom_minimum_size = Vector2(132, 36)
	b_save.add_theme_font_size_override("font_size", 15)
	if _system_mode == "save": UITheme.style_bronze_primary(b_save)
	else: UITheme.style_dark_button(b_save)
	b_save.pressed.connect(func():
		AudioManager.play_sfx("click")
		_system_mode = "save"
		rebuild()
	)
	top_hb.add_child(b_save)

	var b_load := Button.new()
	b_load.text = "读取纪要"
	b_load.custom_minimum_size = Vector2(132, 36)
	b_load.add_theme_font_size_override("font_size", 15)
	if _system_mode == "load": UITheme.style_bronze_primary(b_load)
	else: UITheme.style_dark_button(b_load)
	b_load.pressed.connect(func():
		AudioManager.play_sfx("click")
		_system_mode = "load"
		rebuild()
	)
	top_hb.add_child(b_load)

	box.add_child(_make_divider(true))
	for meta in GameState.get_all_slots_metadata():
		box.add_child(_build_system_slot_row(meta))

func _build_system_slot_row(meta: Dictionary) -> PanelContainer:
	var slot_idx := int(meta["slot"])
	var is_auto := bool(meta["is_autosave"])
	var exists := bool(meta["exists"])

	var row := PanelContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_stylebox_override("panel", UITheme.make_roster_row(false, is_auto))

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	row.add_child(hb)

	var info_vb := VBoxContainer.new()
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vb.add_theme_constant_override("separation", 3)
	hb.add_child(info_vb)

	var time_str := String(meta.get("saved_at", "")) if exists else "尚未记录"
	info_vb.add_child(_silk_label("◆ %s  ·  %s" % [String(meta["label"]), time_str], 16, UITheme.COL_JADE_BRIGHT if is_auto else UITheme.COL_BRONZE_BRIGHT, true))

	var body_txt := ""
	if exists:
		var pnames: Array = Array(meta.get("party_names", []))
		var party_str := "、".join(pnames) if not pnames.is_empty() else String(meta["player_name"])
		body_txt = "%s（Lv.%d）｜ %s ｜ 同行：%s ｜ %s ｜ 银 %d 两" % [
			String(meta["player_name"]), int(meta.get("protagonist_level", 1)),
			String(meta.get("scene_title", "九州旅途")), party_str,
			String(meta.get("faction_summary", "魏 0 · 蜀 0 · 吴 0")), int(meta.get("gold", 0))
		]
	else:
		body_txt = "关键节点自动记录，不覆盖手动档。" if is_auto else "空档位，可随时写入当前进度。"
	var body := _silk_label(body_txt, 14, UITheme.COL_SILK if exists else UITheme.COL_SILK_DIM)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_vb.add_child(body)

	var act_btn := Button.new()
	act_btn.custom_minimum_size = Vector2(126, 36)
	act_btn.add_theme_font_size_override("font_size", 14)
	if _system_mode == "save":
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
					toast_requested.emit("已存盘至%s" % String(meta["label"]))
					rebuild()
			)
	else:
		act_btn.text = "读取自动档" if is_auto else "读取此档"
		if is_auto: UITheme.style_jade_button(act_btn)
		else: UITheme.style_bronze_primary(act_btn)
		act_btn.disabled = not exists
		act_btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			if SceneRouter.load_saved_scene(slot_idx):
				close_menu()
		)
	hb.add_child(act_btn)
	return row

func _build_sys_audio(box: VBoxContainer) -> void:
	_section_header(box, "声音设置（R70 独立声道）")
	var names := {"master": "总音量", "music": "乐曲音量", "ambience": "环境声音量", "effects": "音效音量", "voices": "战斗人声"}
	for k in Preferences.BUSES:
		var line := HBoxContainer.new()
		line.custom_minimum_size.y = 44
		line.add_theme_constant_override("separation", 14)
		box.add_child(line)
		var lbl := _silk_label(names[k], 16, UITheme.COL_SILK)
		lbl.custom_minimum_size.x = 128
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.add_child(lbl)

		var slider := HSlider.new()
		slider.name = "Volume_" + k
		slider.min_value = 0
		slider.max_value = 100
		slider.step = 1
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.value = Preferences.options[k]
		UITheme.style_slider(slider)
		line.add_child(slider)

		var num := _silk_label(str(int(slider.value)) + "%", 15, UITheme.COL_BRONZE_BRIGHT)
		num.custom_minimum_size.x = 56
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.add_child(num)

		slider.value_changed.connect(func(v: float):
			num.text = str(int(v)) + "%"
			Preferences.options[k] = int(v)
			_sys_save_pref(false)
		)

	var tip := _silk_label("拖至最左即静音。乐曲与环境声完全独立控制；战斗人声控制出招发力声。", 14, UITheme.COL_SILK_DIM)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(tip)

	var rst := Button.new()
	rst.text = "恢复声音默认"
	rst.custom_minimum_size = Vector2(150, 36)
	rst.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rst.add_theme_font_size_override("font_size", 14)
	UITheme.style_dark_button(rst)
	rst.pressed.connect(func():
		AudioManager.play_sfx("click")
		for k in Preferences.BUSES:
			Preferences.options[k] = Preferences.DEFAULTS[k]
		_sys_save_pref(false)
		rebuild()
	)
	box.add_child(rst)

func _build_sys_display(box: VBoxContainer) -> void:
	_section_header(box, "显示与行旅设置")
	_add_sys_toggle(box, "fullscreen", "显示方式", "全屏", "窗口", true)

	var size_line := HBoxContainer.new()
	size_line.custom_minimum_size.y = 44
	size_line.add_theme_constant_override("separation", 8)
	box.add_child(size_line)
	var sl_lbl := _silk_label("窗口尺寸", 16, UITheme.COL_SILK)
	sl_lbl.custom_minimum_size.x = 136
	sl_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	size_line.add_child(sl_lbl)

	var s_flow := HFlowContainer.new()
	s_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_flow.add_theme_constant_override("h_separation", 6)
	s_flow.add_theme_constant_override("v_separation", 6)
	size_line.add_child(s_flow)
	for i in Preferences.SIZES.size():
		var s: Vector2i = Preferences.SIZES[i]
		var b := Button.new()
		b.text = "%d×%d" % [s.x, s.y]
		b.custom_minimum_size = Vector2(114, 34)
		b.add_theme_font_size_override("font_size", 14)
		b.disabled = Preferences.options.fullscreen
		if Preferences.options.size == i: UITheme.style_bronze_primary(b)
		else: UITheme.style_dark_button(b)
		b.pressed.connect(func():
			AudioManager.play_sfx("click")
			Preferences.options.size = i
			_sys_save_pref(true)
			rebuild()
		)
		s_flow.add_child(b)

	_add_sys_toggle(box, "smooth", "默认纹理采样", "柔和 · 线性", "锐利 · 最近邻", false)
	_add_sys_toggle(box, "camera", "城内镜头", "平滑跟随", "即时跟随", false)
	_add_sys_toggle(box, "track", "任务追踪", "显示", "收起", false)

	var note_l := _silk_label("已单独指定采样的美术沿用原设置。全屏随显示器比例适配，窗口尺寸在窗口模式下即时生效。", 14, UITheme.COL_SILK_DIM)
	note_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(note_l)

	var rst := Button.new()
	rst.text = "恢复画面与行旅默认"
	rst.custom_minimum_size = Vector2(180, 36)
	rst.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rst.add_theme_font_size_override("font_size", 14)
	UITheme.style_dark_button(rst)
	rst.pressed.connect(func():
		AudioManager.play_sfx("click")
		for k in Preferences.DEFAULTS:
			if not (k in Preferences.BUSES):
				Preferences.options[k] = Preferences.DEFAULTS[k]
		_sys_save_pref(true)
		rebuild()
	)
	box.add_child(rst)

func _add_sys_toggle(box: VBoxContainer, key: String, title: String, on_lbl: String, off_lbl: String, apply_display: bool) -> void:
	var line := HBoxContainer.new()
	line.custom_minimum_size.y = 44
	line.add_theme_constant_override("separation", 10)
	box.add_child(line)
	var lbl := _silk_label(title, 16, UITheme.COL_SILK)
	lbl.custom_minimum_size.x = 136
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(lbl)
	for val in [true, false]:
		var b := Button.new()
		b.text = on_lbl if val else off_lbl
		b.custom_minimum_size = Vector2(168, 34)
		b.add_theme_font_size_override("font_size", 14)
		if Preferences.options[key] == val: UITheme.style_bronze_primary(b)
		else: UITheme.style_dark_button(b)
		b.pressed.connect(func():
			AudioManager.play_sfx("click")
			Preferences.options[key] = val
			_sys_save_pref(apply_display)
			rebuild()
		)
		line.add_child(b)

func _build_sys_controls(box: VBoxContainer) -> void:
	_section_header(box, "操作键位绑定")
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)

	for k in Preferences.keys:
		var lbl := _silk_label(Preferences.ACTIONS[k], 15, UITheme.COL_SILK)
		lbl.custom_minimum_size.x = 132
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		grid.add_child(lbl)

		var kb := Button.new()
		kb.text = "请按新键…" if _recording_key == k else Preferences.key_name(k)
		kb.custom_minimum_size = Vector2(146, 34)
		kb.add_theme_font_size_override("font_size", 14)
		if _recording_key == k: UITheme.style_crimson_button(kb)
		else: UITheme.style_dark_button(kb)
		kb.pressed.connect(func():
			AudioManager.play_sfx("click")
			_recording_key = k
			rebuild()
			if _sys_note:
				_sys_note.text = "请按新键 · %s（可用字母、Tab、F1 至 F12；Esc 取消）" % Preferences.ACTIONS[k]
		)
		grid.add_child(kb)

	var tip := _silk_label("方向键亦可行走、选格与翻页。左键全游戏可操作，右键停步、开卷或逐层返回。", 14, UITheme.COL_SILK_DIM)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(tip)

	var rst := Button.new()
	rst.text = "恢复默认键位"
	rst.custom_minimum_size = Vector2(150, 36)
	rst.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rst.add_theme_font_size_override("font_size", 14)
	UITheme.style_dark_button(rst)
	rst.pressed.connect(func():
		AudioManager.play_sfx("click")
		_recording_key = ""
		Preferences.keys = Preferences.KEYS.duplicate()
		_sys_save_pref(false)
		rebuild()
	)
	box.add_child(rst)

func _build_sys_battle_quick(box: VBoxContainer) -> void:
	_section_header(box, "战斗数字快捷栏（1 至 9 键）")
	var m: Dictionary = GameState.party[_quick_char_id]

	var person := HBoxContainer.new()
	person.add_theme_constant_override("separation", 10)
	box.add_child(person)
	person.add_child(_silk_label("当前角色：%s" % String(m["name"]), 17, UITheme.COL_BRONZE_BRIGHT, true))
	if GameState.party_order.size() > 1:
		var sw := Button.new()
		sw.text = "切换人物"
		sw.custom_minimum_size = Vector2(98, 30)
		sw.add_theme_font_size_override("font_size", 13)
		UITheme.style_dark_button(sw)
		sw.pressed.connect(func():
			AudioManager.play_sfx("click")
			_quick_char_id = GameState.party_order[(GameState.party_order.find(_quick_char_id) + 1) % GameState.party_order.size()]
			rebuild()
		)
		person.add_child(sw)
	person.add_child(_silk_label("先选数字键，再指定动作。主动一至三随装配栏变动。", 14, UITheme.COL_SILK_DIM))

	var digits := GridContainer.new()
	digits.columns = 3
	digits.add_theme_constant_override("h_separation", 8)
	digits.add_theme_constant_override("v_separation", 8)
	box.add_child(digits)
	for i in Preferences.QUICK.size():
		var id := Preferences.binding(_quick_char_id, i)
		var known: bool = id in Preferences.QUICK or id == "" or (id in m.learned_skills)
		var cap := Preferences.caption(id) if known else "指定招式"
		var b := Button.new()
		b.text = "%d  %s" % [i + 1, cap]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 36
		b.add_theme_font_size_override("font_size", 14)
		if _quick_slot_idx == i: UITheme.style_bronze_primary(b)
		else: UITheme.style_dark_button(b)
		b.pressed.connect(func():
			AudioManager.play_sfx("click")
			_quick_slot_idx = i
			rebuild()
		)
		digits.add_child(b)

	box.add_child(_silk_label("为数字 %d 键指定动作" % (_quick_slot_idx + 1), 15, UITheme.COL_BRONZE_BRIGHT, true))
	var actions := Preferences.QUICK.duplicate()
	actions.append("")
	actions.append_array(m.equipped_active)

	var choices := HFlowContainer.new()
	choices.add_theme_constant_override("h_separation", 6)
	choices.add_theme_constant_override("v_separation", 6)
	box.add_child(choices)
	for action in actions:
		var cb := Button.new()
		cb.text = "清除" if action == "" else Preferences.caption(action)
		cb.custom_minimum_size = Vector2(126, 34)
		cb.add_theme_font_size_override("font_size", 14)
		if Preferences.binding(_quick_char_id, _quick_slot_idx) == action: UITheme.style_jade_button(cb)
		else: UITheme.style_dark_button(cb)
		cb.pressed.connect(func():
			AudioManager.play_sfx("click")
			var res := Preferences.bind_quick(_quick_char_id, _quick_slot_idx, action)
			rebuild()
			if _sys_note:
				_sys_note.text = "设置已保存并生效。" if res == OK else "设备设置写入失败。"
		)
		choices.add_child(cb)

	var rst := Button.new()
	rst.text = "恢复该角色默认快捷"
	rst.custom_minimum_size = Vector2(174, 34)
	rst.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rst.add_theme_font_size_override("font_size", 14)
	UITheme.style_dark_button(rst)
	rst.pressed.connect(func():
		AudioManager.play_sfx("click")
		Preferences.overrides.erase(_quick_char_id)
		_sys_save_pref(false)
		rebuild()
	)
	box.add_child(rst)

# =============================================================================
# POPUP ENGINE & REAL GAME ACTIONS
# =============================================================================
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
	_popup.position = pos.clamp(Vector2(8, 8), (vp - sz - Vector2(8, 8)).max(Vector2(8, 8)))

func _clamp_popup() -> void:
	if _popup and _popup.is_inside_tree():
		var vp := get_viewport_rect().size
		_popup.position = _popup.position.clamp(Vector2(8, 8), (vp - _popup.size - Vector2(8, 8)).max(Vector2(8, 8)))

func _show_action_popup(at: Vector2, actions: Dictionary, details: String = "") -> void:
	_dismiss_popup()
	if actions.is_empty():
		return
	_popup = PanelContainer.new()
	_popup.add_theme_stylebox_override("panel", UITheme.make_ink_panel(Color("16201df8"), UITheme.COL_BRONZE_BRIGHT, 10, 8, 2))
	add_child(_popup)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 5)
	_popup.add_child(list)
	if details != "":
		var desc := _silk_label(details, 15, UITheme.COL_SILK_BRIGHT)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size.x = 280
		list.add_child(desc)
	for caption in actions:
		var action: Callable = actions[caption]
		var b := Button.new()
		b.text = String(caption)
		b.custom_minimum_size = Vector2(180, 34)
		b.add_theme_font_size_override("font_size", 14)
		b.disabled = not action.is_valid()
		UITheme.style_dark_button(b)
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
		_show_action_popup(get_viewport().get_mouse_position(), actions, "三招主动栏已满，请择一替换：")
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

func _take(cid: String, iid: String) -> void:
	GameState.use_consumable_on_hero(cid, iid)
	rebuild()

func _open_bag_equipment(iid: String) -> void:
	var item := DataRegistry.get_item(iid)
	var wearer := selected_char_id
	if not GameState.can_equip_item(wearer, iid):
		wearer = String(item.get("owner", ""))
	if not GameState.party.has(wearer):
		toast_requested.emit("队中暂无能穿戴此物的人。")
		return
	var slot := String(item.get("slot", ""))
	if GameState.get_item_count(iid) <= 0:
		toast_requested.emit("行囊中已无此物。")
		return
	selected_char_id = wearer
	_equip_slot_filter = slot
	_selected_equip_item_id = iid
	_selected_equip_is_worn = false
	_selected_equip_slot = slot
	switch_tab("equip")

func _wear(iid: String, slot: String) -> void:
	match slot:
		"weapon": GameState.equip_weapon(selected_char_id, iid)
		"armor": GameState.equip_armor(selected_char_id, iid)
		"accessory": GameState.equip_accessory(selected_char_id, iid)
	if iid != "":
		_selected_equip_item_id = iid
		_selected_equip_is_worn = true
		_selected_equip_slot = slot
	else:
		_selected_equip_item_id = ""
		_selected_equip_is_worn = false
	rebuild()

# =============================================================================
# LAYERED INPUT HANDLING (Zero Leak to Scene Behind)
# =============================================================================
func _input(event: InputEvent) -> void:
	if not visible:
		return
	# When another Preferences overlay (e.g. codex_panel) is on top, let it handle input first
	if is_instance_valid(Preferences.overlay):
		return
	if _recording_key != "" and event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		var msg := "已取消改键。" if event.keycode == KEY_ESCAPE else Preferences.rebind(_recording_key, event.keycode)
		_recording_key = ""
		rebuild()
		if _sys_note:
			_sys_note.text = msg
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
	if mouse and event.button_index == MOUSE_BUTTON_RIGHT and active_tab == "skills" and is_instance_valid(_chart) and _chart.get_global_rect().has_point(event.position):
		var sid := _chart._hit(event.position - _chart.global_position)
		if not sid.is_empty():
			get_viewport().set_input_as_handled()
			_on_chart_node_clicked(sid)
			return
	if esc or (mouse and event.button_index == MOUSE_BUTTON_RIGHT):
		AudioManager.play_sfx("click")
		close_menu()
		get_viewport().set_input_as_handled()


class _BronzeFrameOverlay extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var c := Color("c9ae72c8")
		var inner := Rect2(Vector2(6, 6), Vector2(w - 12, h - 12))
		draw_rect(inner, Color("a88e5a40"), false, 1.0)
		var arm := 16.0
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


class _HeroStageBackdrop extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var center := Vector2(w * 0.5, h * 0.52)
		var r := minf(w, h) * 0.44
		# Soft atmospheric ink halo behind standing hero
		draw_circle(center, r, Color("26363242"))
		draw_arc(center, r, 0.0, TAU, 48, Color("a88e5a38"), 1.2, true)
		# Subtle elliptical foot shadow pedestal
		var foot := Vector2(w * 0.5, h - 22.0)
		draw_set_transform(foot, 0.0, Vector2(1.0, 0.28))
		draw_circle(Vector2.ZERO, minf(w * 0.34, 86.0), Color("090f0ea8"))
		draw_arc(Vector2.ZERO, minf(w * 0.36, 92.0), 0.0, TAU, 36, Color("a88e5a48"), 1.5, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
