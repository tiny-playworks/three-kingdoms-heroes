class_name HudOverlay
extends CanvasLayer

signal modal_state_changed(is_open: bool)
signal banter_requested
signal mentor_requested(hero_id: String)

var _root: Control
var _toolbar: PanelContainer
var _btn_banter: Button
var _scene_title_lbl: Label
var _virtues_lbl: Label
var _gold_lbl: Label
var _objective_lbl: Label
var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_timer: float = 0.0

var _party_modal: PanelContainer
var _journal_modal: PanelContainer
var _save_modal: SaveSlotModal
var _selected_char_id: String = "lin_qingyun"
var _party_content_box: HBoxContainer
var _journal_content_box: VBoxContainer

func _ready() -> void:
	layer = 20
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UITheme.get_game_theme()
	add_child(_root)

	_build_top_bar()
	_build_bottom_toolbar()
	_build_toast()
	_build_party_modal()
	_build_journal_modal()
	_save_modal = SaveSlotModal.new()
	_save_modal.closed.connect(func(): modal_state_changed.emit(is_modal_open()))
	_root.add_child(_save_modal)

	GameState.state_changed.connect(refresh)
	GameState.toast_requested.connect(show_toast)
	refresh()

func set_scene_title(title: String) -> void:
	if _scene_title_lbl:
		_scene_title_lbl.text = title

func is_modal_open() -> bool:
	return _party_modal.visible or _journal_modal.visible or (_save_modal != null and _save_modal.visible)

func _build_top_bar() -> void:
	var top_panel := PanelContainer.new()
	top_panel.position = Vector2(16, 12)
	top_panel.size = Vector2(692, 72)
	top_panel.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.20, 0.14, 0.09, 0.90), Color(0.84, 0.68, 0.38), 2, 6))
	_root.add_child(top_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	top_panel.add_child(vbox)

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

	var btn_party := Button.new()
	btn_party.text = "队伍·技能"
	UITheme.style_jade_button(btn_party)
	btn_party.pressed.connect(func(): AudioManager.play_sfx("click"); toggle_party_modal())
	hbox.add_child(btn_party)

	var btn_journal := Button.new()
	btn_journal.text = "见闻志"
	btn_journal.pressed.connect(func(): AudioManager.play_sfx("click"); toggle_journal_modal())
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

	var btn_menu := Button.new()
	btn_menu.text = "主界面"
	btn_menu.pressed.connect(func():
		AudioManager.play_sfx("click")
		SceneRouter.go_to("main_menu")
	)
	hbox.add_child(btn_menu)

func set_toolbar_visible(v: bool) -> void:
	if _toolbar:
		_toolbar.visible = v

func _build_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.position = Vector2(730, 14)
	_toast_panel.custom_minimum_size = Vector2(534, 42)
	_toast_panel.size = Vector2(534, 42)
	_toast_panel.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.54, 0.19, 0.13, 0.94), Color(0.95, 0.80, 0.45), 2, 6))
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
	_toast_lbl.text = msg
	_toast_panel.visible = true
	_toast_timer = 3.2

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_panel.visible = false

func _build_party_modal() -> void:
	_party_modal = PanelContainer.new()
	_party_modal.position = Vector2(74, 106)
	_party_modal.size = Vector2(1132, 534)
	_party_modal.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.95, 0.90, 0.79, 0.98), Color(0.42, 0.25, 0.12), 4, 8))
	_party_modal.visible = false
	_root.add_child(_party_modal)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	_party_modal.add_child(outer)

	var top := HBoxContainer.new()
	outer.add_child(top)
	var htitle := Label.new()
	htitle.text = "群侠整备 · 技能学习与技能装备格（学会技能后须装配至技能槽方可在战棋中施展）"
	htitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	htitle.add_theme_font_override("font", UITheme.get_title_font())
	htitle.add_theme_font_size_override("font_size", 22)
	htitle.add_theme_color_override("font_color", Color(0.38, 0.16, 0.10))
	top.add_child(htitle)

	var close_btn := Button.new()
	close_btn.text = "关闭 [Esc]"
	close_btn.pressed.connect(func(): close_modals())
	top.add_child(close_btn)

	_party_content_box = HBoxContainer.new()
	_party_content_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_party_content_box.add_theme_constant_override("separation", 14)
	outer.add_child(_party_content_box)

func _build_journal_modal() -> void:
	_journal_modal = PanelContainer.new()
	_journal_modal.position = Vector2(180, 90)
	_journal_modal.size = Vector2(920, 520)
	_journal_modal.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.95, 0.90, 0.79, 0.98), Color(0.42, 0.25, 0.12), 4, 8))
	_journal_modal.visible = false
	_root.add_child(_journal_modal)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	_journal_modal.add_child(outer)

	var top := HBoxContainer.new()
	outer.add_child(top)
	var htitle := Label.new()
	htitle.text = "见闻志 · 群侠线索、行囊与九州驿路"
	htitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	htitle.add_theme_font_override("font", UITheme.get_title_font())
	htitle.add_theme_font_size_override("font_size", 22)
	htitle.add_theme_color_override("font_color", Color(0.38, 0.16, 0.10))
	top.add_child(htitle)

	var close_btn := Button.new()
	close_btn.text = "关闭"
	close_btn.pressed.connect(func(): close_modals())
	top.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)

	_journal_content_box = VBoxContainer.new()
	_journal_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_journal_content_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_journal_content_box)

func toggle_party_modal() -> void:
	var will_open := not _party_modal.visible
	_journal_modal.visible = false
	if _save_modal: _save_modal.visible = false
	_party_modal.visible = will_open
	if will_open:
		_rebuild_party_modal()
	modal_state_changed.emit(is_modal_open())

func toggle_journal_modal() -> void:
	var will_open := not _journal_modal.visible
	_party_modal.visible = false
	if _save_modal: _save_modal.visible = false
	_journal_modal.visible = will_open
	if will_open:
		_rebuild_journal_modal()
	modal_state_changed.emit(is_modal_open())

func open_save_modal(p_mode: String) -> void:
	_party_modal.visible = false
	_journal_modal.visible = false
	if _save_modal:
		_save_modal.open_modal(p_mode)
	modal_state_changed.emit(is_modal_open())

func close_modals() -> void:
	_party_modal.visible = false
	_journal_modal.visible = false
	if _save_modal: _save_modal.visible = false
	modal_state_changed.emit(false)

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
	if _party_modal.visible:
		_rebuild_party_modal()
	if _journal_modal.visible:
		_rebuild_journal_modal()
	if _save_modal and _save_modal.visible:
		_save_modal.rebuild()

func _rebuild_party_modal() -> void:
	for c in _party_content_box.get_children():
		c.queue_free()
	if not GameState.party.has(_selected_char_id) and not GameState.party_order.is_empty():
		_selected_char_id = GameState.party_order[0]

	# Col 1: Roster & Character Stats / Squad Formation / Equipment
	var col1 := VBoxContainer.new()
	col1.custom_minimum_size = Vector2(326, 0)
	col1.add_theme_constant_override("separation", 6)
	_party_content_box.add_child(col1)

	var sq_hdr := Label.new()
	var sq_list := GameState.get_battle_squad()
	sq_hdr.text = "出战编成：%d/%d 人（已招 %d 人 · 待命同享成长）" % [sq_list.size(), GameState.MAX_BATTLE_SQUAD, GameState.party_order.size()]
	sq_hdr.add_theme_font_size_override("font_size", 13)
	sq_hdr.add_theme_color_override("font_color", Color(0.45, 0.16, 0.10))
	col1.add_child(sq_hdr)

	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 6)
	tabs.add_theme_constant_override("v_separation", 5)
	col1.add_child(tabs)
	for cid in GameState.party_order:
		var m: Dictionary = GameState.party[cid]
		var in_sq := GameState.is_in_battle_squad(cid)
		var b := Button.new()
		b.text = "%s[%s]" % [m["name"], "出" if in_sq else "待"]
		b.add_theme_font_size_override("font_size", 13)
		if cid == _selected_char_id:
			UITheme.style_crimson_button(b)
		elif in_sq:
			UITheme.style_jade_button(b)
		b.pressed.connect(func():
			AudioManager.play_sfx("click")
			_selected_char_id = cid
			_rebuild_party_modal()
		)
		tabs.add_child(b)

	var member: Dictionary = GameState.party[_selected_char_id]
	var eff := GameState.get_effective_stats(_selected_char_id)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.24, 0.16, 0.10, 0.94), Color(0.84, 0.67, 0.35), 2, 6))
	col1.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	card.add_child(cv)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	cv.add_child(head)
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(88, 88)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(String(member["portrait"])):
		pic.texture = load(String(member["portrait"]))
	head.add_child(pic)

	var info := Label.new()
	var jp_bal := int(member.get("jp", 0))
	var jp_pct := SkillTree.get_jp_bonus_pct(member)
	var jp_suffix := " (+%d%%)" % jp_pct if jp_pct > 0 else ""
	info.text = "%s · %s\nLv.%d  EXP %d/%d\n可用 JP：%d%s\n气血 %d/%d  内力 %d/%d\n攻 %d  防 %d  速 %d  移 %d" % [
		member["name"], member["title"], int(member["level"]),
		int(member["exp"]), int(member["level"]) * 100,
		jp_bal, jp_suffix,
		member["hp"], eff["max_hp"], member["mp"], eff["max_mp"],
		eff["atk"], eff["def"], eff["spd"], eff["move"]
	]
	info.add_theme_font_size_override("font_size", 14)
	info.add_theme_color_override("font_color", Color(0.97, 0.91, 0.78))
	head.add_child(info)

	var bio := Label.new()
	bio.text = String(member.get("bio", ""))
	bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bio.add_theme_font_size_override("font_size", 13)
	bio.add_theme_color_override("font_color", Color(0.87, 0.80, 0.66))
	cv.add_child(bio)

	# Squad Formation Rotation & Famous Hero Mentorship Controls
	if _selected_char_id != GameState.PROTAGONIST_ID:
		var act_row := HBoxContainer.new()
		act_row.add_theme_constant_override("separation", 6)
		col1.add_child(act_row)

		var in_sq_sel := GameState.is_in_battle_squad(_selected_char_id)
		var sq_btn := Button.new()
		sq_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sq_btn.add_theme_font_size_override("font_size", 13)
		sq_btn.text = "转为休整待命" if in_sq_sel else "调入四人出战"
		if not in_sq_sel:
			UITheme.style_jade_button(sq_btn)
		sq_btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.toggle_squad_member(_selected_char_id)
		)
		act_row.add_child(sq_btn)

		if MentorSystem.has_mentor_event(_selected_char_id):
			var minfo := MentorSystem.get_mentor_info(_selected_char_id)
			var m_done := MentorSystem.is_unlocked(GameState, _selected_char_id)
			var m_btn := Button.new()
			m_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			m_btn.add_theme_font_size_override("font_size", 13)
			m_btn.text = "✓ 已承「%s」" % String(minfo["skill_name"]) if m_done else "请教师承（%s）" % String(minfo["skill_name"])
			if not m_done:
				UITheme.style_crimson_button(m_btn)
			var target_hid := _selected_char_id
			m_btn.pressed.connect(func():
				AudioManager.play_sfx("click")
				close_modals()
				mentor_requested.emit(target_hid)
			)
			act_row.add_child(m_btn)

	# Weapon, Armor & Accessory Controls (Scrollable so multi-gear inventory never clips!)
	var eq_lbl := Label.new()
	var w_name := String(DataRegistry.get_item(String(member.get("weapon", ""))).get("name", "无"))
	var ar_id := String(member.get("armor", ""))
	var ar_name := String(DataRegistry.get_item(ar_id).get("name", "未穿戴")) if ar_id != "" else "未穿戴"
	var a_id := String(member.get("accessory", ""))
	var a_name := String(DataRegistry.get_item(a_id).get("name", "未佩戴")) if a_id != "" else "未佩戴"
	eq_lbl.text = "兵器：%s\n护甲：%s\n饰品：%s" % [w_name, ar_name, a_name]
	eq_lbl.add_theme_font_size_override("font_size", 14)
	col1.add_child(eq_lbl)

	var eq_scroll := ScrollContainer.new()
	eq_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col1.add_child(eq_scroll)
	var eq_list := VBoxContainer.new()
	eq_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eq_list.add_theme_constant_override("separation", 5)
	eq_scroll.add_child(eq_list)

	# Weapons in bag compatible with selected character
	for item_id in GameState.inventory.keys():
		var item := DataRegistry.get_item(item_id)
		if String(item.get("slot", "")) == "weapon" and GameState.can_equip_item(_selected_char_id, item_id):
			var wb := Button.new()
			wb.text = "换兵「%s」" % item.get("name", item_id)
			wb.add_theme_font_size_override("font_size", 13)
			UITheme.style_crimson_button(wb)
			wb.pressed.connect(func(): AudioManager.play_sfx("click"); GameState.equip_weapon(_selected_char_id, item_id))
			eq_list.add_child(wb)

	# Armor controls
	if ar_id != "":
		var un_ar := Button.new()
		un_ar.text = "卸下护甲（%s）" % ar_name
		un_ar.add_theme_font_size_override("font_size", 13)
		un_ar.pressed.connect(func(): AudioManager.play_sfx("click"); GameState.equip_armor(_selected_char_id, ""))
		eq_list.add_child(un_ar)
	for item_id in GameState.inventory.keys():
		var item := DataRegistry.get_item(item_id)
		if String(item.get("slot", "")) == "armor" and GameState.can_equip_item(_selected_char_id, item_id):
			var ab := Button.new()
			ab.text = "穿甲「%s」" % item.get("name", item_id)
			ab.add_theme_font_size_override("font_size", 13)
			UITheme.style_jade_button(ab)
			ab.pressed.connect(func(): AudioManager.play_sfx("click"); GameState.equip_armor(_selected_char_id, item_id))
			eq_list.add_child(ab)

	# Accessory controls
	if a_id != "":
		var un_btn := Button.new()
		un_btn.text = "卸下饰品（%s）" % a_name
		un_btn.add_theme_font_size_override("font_size", 13)
		un_btn.pressed.connect(func(): AudioManager.play_sfx("click"); GameState.equip_accessory(_selected_char_id, ""))
		eq_list.add_child(un_btn)
	for item_id in GameState.inventory.keys():
		var item := DataRegistry.get_item(item_id)
		if String(item.get("slot", "")) == "accessory":
			var eq_btn := Button.new()
			eq_btn.text = "佩饰「%s」" % item.get("name", item_id)
			eq_btn.add_theme_font_size_override("font_size", 13)
			UITheme.style_jade_button(eq_btn)
			eq_btn.pressed.connect(func(): AudioManager.play_sfx("click"); GameState.equip_accessory(_selected_char_id, item_id))
			eq_list.add_child(eq_btn)

	# Col 2: Equipped & Learned Skills (Skill Equip Slots)
	var col2 := VBoxContainer.new()
	col2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col2.add_theme_constant_override("separation", 6)
	_party_content_box.add_child(col2)

	var slot_title := Label.new()
	slot_title.text = "已学与装配（主动 %d/3 · 被动 %d/1 · 身法 %d/1）" % [
		member["equipped_active"].size(),
		1 if String(member.get("equipped_passive", "")) != "" else 0,
		1 if String(member.get("equipped_movement", "")) != "" else 0
	]
	slot_title.add_theme_font_size_override("font_size", 16)
	slot_title.add_theme_color_override("font_color", Color(0.45, 0.16, 0.10))
	col2.add_child(slot_title)

	var sc2 := ScrollContainer.new()
	sc2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col2.add_child(sc2)
	var list2 := VBoxContainer.new()
	list2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list2.add_theme_constant_override("separation", 6)
	sc2.add_child(list2)

	for sid in member["learned_skills"]:
		var sk := DataRegistry.get_skill(sid)
		var kstr := String(sk.get("kind", "active"))
		var is_passive := kstr == "passive"
		var is_move := kstr == "movement"
		var is_equipped: bool = (String(member.get("equipped_passive", "")) == String(sid)) if is_passive else ((String(member.get("equipped_movement", "")) == String(sid)) if is_move else member["equipped_active"].has(sid))
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(
			Color(0.90, 0.94, 0.84) if is_equipped else Color(0.94, 0.89, 0.78),
			Color(0.24, 0.50, 0.34) if is_equipped else Color(0.62, 0.48, 0.32), 2, 5
		))
		list2.add_child(row)
		var hb := HBoxContainer.new()
		row.add_child(hb)
		var lb := Label.new()
		var meta := "被动槽" if is_passive else ("身法槽" if is_move else "蓝%d · 耗%d · 射%d" % [int(sk.get("mp_cost", 0)), int(sk.get("delay", 100)), int(sk.get("range", 1))])
		lb.text = "%s（%s）\n%s" % [sk.get("name", sid), meta, sk.get("description", "")]
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.add_theme_font_size_override("font_size", 13)
		hb.add_child(lb)

		var btn := Button.new()
		btn.text = "已装配" if is_equipped else "装配"
		if is_equipped:
			UITheme.style_jade_button(btn)
		btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			var res := GameState.toggle_equip_skill(_selected_char_id, sid)
			if res != "ok":
				show_toast(res)
		)
		hb.add_child(btn)

	# Col 3: DAG Skill Tree — Independent JP Spend, Prerequisite Chains & Secret Art Qualifications!
	var col3 := VBoxContainer.new()
	col3.custom_minimum_size = Vector2(368, 0)
	col3.add_theme_constant_override("separation", 6)
	_party_content_box.add_child(col3)

	var learn_title := Label.new()
	learn_title.text = "技能树研习（当前余额：%d JP）" % int(member.get("jp", 0))
	learn_title.add_theme_font_size_override("font_size", 16)
	learn_title.add_theme_color_override("font_color", Color(0.45, 0.16, 0.10))
	col3.add_child(learn_title)

	if _selected_char_id == GameState.PROTAGONIST_ID:
		var rub_cnt := (1 if GameState.has_item("star_rubbing_1") else 0) + (1 if GameState.has_item("star_rubbing_2") else 0) + (1 if GameState.has_item("star_rubbing_3") else 0)
		var sec_hint := Label.new()
		sec_hint.text = "秘技资格：汉代星碑拓片（%d/3）%s" % [rub_cnt, "✓ 已解锁「九曜星落斩」" if bool(GameState.world_flags.get("qual_tri_star_rubbings", false)) else "（云谷·百工药肆·荒林残碑）"]
		sec_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sec_hint.add_theme_font_size_override("font_size", 12)
		sec_hint.add_theme_color_override("font_color", Color(0.18, 0.44, 0.28) if rub_cnt >= 3 else Color(0.48, 0.28, 0.12))
		col3.add_child(sec_hint)

	var sc3 := ScrollContainer.new()
	sc3.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col3.add_child(sc3)
	var list3 := VBoxContainer.new()
	list3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list3.add_theme_constant_override("separation", 6)
	sc3.add_child(list3)

	for sid in member.get("learnable_skills", []):
		var sk := DataRegistry.get_skill(sid)
		if sk.is_empty():
			continue
		var ev := SkillTree.evaluate_node(member, String(sid), GameState.world_flags, GameState.inventory)
		var st := String(ev.get("status", "locked"))
		var bg_c := Color(0.88, 0.93, 0.85) if st == "learned" else (Color(0.97, 0.92, 0.80) if st == "learnable" else Color(0.90, 0.86, 0.78))
		var bd_c := Color(0.24, 0.50, 0.34) if st == "learned" else (Color(0.68, 0.24, 0.14) if st == "learnable" else Color(0.56, 0.48, 0.38))
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(bg_c, bd_c, 2, 5))
		list3.add_child(row)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 3)
		row.add_child(vb)

		var prereq_names: Array[String] = []
		for pr in ev.get("prereqs", []):
			prereq_names.append(String(DataRegistry.get_skill(String(pr)).get("name", pr)))
		var prereq_str := "前置：" + (" + ".join(prereq_names) if not prereq_names.is_empty() else "无")
		var lb := Label.new()
		lb.text = "%s  [%d JP · %s]\n%s" % [sk.get("name", sid), int(ev.get("jp_cost", 0)), prereq_str, sk.get("description", "")]
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.add_theme_font_size_override("font_size", 12)
		vb.add_child(lb)

		var lbtn := Button.new()
		lbtn.add_theme_font_size_override("font_size", 13)
		if st == "learned":
			lbtn.text = "✓ 已习得"
			lbtn.disabled = true
		elif st == "learnable":
			lbtn.text = "消耗 %d JP 习得" % int(ev.get("jp_cost", 0))
			UITheme.style_crimson_button(lbtn)
			lbtn.pressed.connect(func():
				AudioManager.play_sfx("click")
				var res := GameState.learn_skill_with_jp(_selected_char_id, String(sid))
				if not bool(res.get("ok", false)):
					show_toast(String(res.get("reason", "无法学习")))
			)
		else:
			lbtn.text = String(ev.get("reason", "未满足条件"))
			lbtn.disabled = true
		vb.add_child(lbtn)

func _rebuild_journal_modal() -> void:
	for c in _journal_content_box.get_children():
		c.queue_free()

	# 1. Three-Faction Independent Progress Tracker (魏 / 蜀 / 吴 — NO chapter locks!)
	var fp: Dictionary = GameState.get_faction_progress()
	var fac_lines: Array[String] = []
	for fkey in ["wei", "shu", "wu"]:
		var fd: Dictionary = fp[fkey]
		var hlist: Array = fd["heroes"]
		var hstr := "、".join(hlist) if not hlist.is_empty() else "暂无"
		fac_lines.append("◆ %s — 已归位 %d/%d（%s）｜高阶军师：%s" % [
			String(fd["name"]), int(fd["count"]), int(fd["strategist_target"]), hstr, String(fd["strategist_name"])
		])
		for ev_s in fd["events"]:
			fac_lines.append("    ・" + String(ev_s))

	var sec_fac := Label.new()
	sec_fac.text = "一、三阵营并行归位进度（自由探索，无章节锁）：\n" + "\n".join(fac_lines)
	sec_fac.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sec_fac.add_theme_font_size_override("font_size", 14)
	_journal_content_box.add_child(sec_fac)

	# 2. Active Investigation Clues & Secret Art Collection Tracker
	var rub_1 := "✓" if GameState.has_item("star_rubbing_1") else "○"
	var rub_2 := "✓" if GameState.has_item("star_rubbing_2") else "○"
	var rub_3 := "✓" if GameState.has_item("star_rubbing_3") else "○"
	var rub_cnt := (1 if GameState.has_item("star_rubbing_1") else 0) + (1 if GameState.has_item("star_rubbing_2") else 0) + (1 if GameState.has_item("star_rubbing_3") else 0)
	var xc_clues := (1 if GameState.has_item("xuchang_clue_seal") else 0) + (1 if GameState.has_item("xuchang_clue_ledger") else 0) + (1 if GameState.has_item("xuchang_clue_luheng_letter") else 0)
	var xy_clue := "已平定" if bool(GameState.world_flags.get("xunyu_tuntian_resolved", false)) else ("鱼鳞簿%s · 勘伪笺%s" % ["✓" if GameState.has_item("runan_land_counterfoil") else "○", "✓" if GameState.has_item("cui_forged_deed_note") else "○"])
	var sima_clue := "已持【河内司马氏封缄密札】（静候北道邺城/洛阳废墟）" if bool(GameState.world_flags.get("sima_yi_note_received", false)) else ("已触发！请赴许昌驿亭查收河内密札" if GameState.get_faction_hero_count("wei") >= GameState.STRATEGIST_THRESHOLD else "未开启（需曹魏归位 3/3，当前 %d/3）" % GameState.get_faction_hero_count("wei"))
	var ny_clue := "已持【解良苦主冤状】" if GameState.has_item("xieliang_petition") else ("已阅海捕文书" if bool(GameState.world_flags.get("nanyang_saw_bounty", false)) else "未查探")
	var cs_docs := (1 if GameState.has_item("lusu_cargo_manifest") else 0) + (1 if GameState.has_item("fake_oil_seal") else 0)
	var cs_clue := "已平定" if bool(GameState.world_flags.get("chaisang_ganning_resolved", false)) else ("%d/2 商船赃证（米船货单/火油货票）" % cs_docs)
	var ls_clue := "已化解（鲁肃归心 · 战后银两+25% / 行商单价+4两）" if bool(GameState.world_flags.get("chaisang_lusu_resolved", false)) else ("已持【柴桑水运平粜义约】" if GameState.has_item("chaisang_freight_pact") else ("进行中（可运北货 / 联老船夫与船行签义约 / 出资160两）" if bool(GameState.world_flags.get("chaisang_lusu_started", false)) else "未查探"))
	var sec_clue := Label.new()
	sec_clue.text = "二、各地线索与秘技收集：\n" + \
		"・主角性格印记：智 %d ｜ 仁 %d ｜ 勇 %d\n" % [GameState.wisdom, GameState.benevolence, GameState.courage] + \
		"・汉代星碑拓片（秘技「九曜星落斩」）：%d/3 %s（许昌天枢%s · 南阳天璇%s · 柴桑天玑%s）\n" % [rub_cnt, "【已解锁参悟！】" if bool(GameState.world_flags.get("qual_tri_star_rubbings", false)) else "", rub_1, rub_2, rub_3] + \
		"・许昌假军令案线索：%d/3（伪印朱砂/调粮底簿/暗脉密函）\n" % xc_clues + \
		"・许昌屯田黄册错籍案（荀彧）：%s\n" % xy_clue + \
		"・曹魏高阶线索（司马懿）：%s\n" % sima_clue + \
		"・南阳解良义护线索：%s\n" % ny_clue + \
		"・柴桑失米冤狱线索（甘宁）：%s\n" % cs_clue + \
		"・柴桑指囷平粜线索（鲁肃）：%s\n" % ls_clue + \
		TradeSystem.get_journal_summary(GameState)
	sec_clue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sec_clue.add_theme_font_size_override("font_size", 14)
	_journal_content_box.add_child(sec_clue)

	# 3. Inventory & Silver
	var bag_lines: Array[String] = []
	for item_id in GameState.inventory.keys():
		var item := DataRegistry.get_item(item_id)
		bag_lines.append("・%s ×%d — %s" % [item.get("name", item_id), int(GameState.inventory[item_id]), item.get("description", "")])
	var sec2 := Label.new()
	sec2.text = "三、随身行囊（银两 %d 两）：\n%s" % [GameState.gold, "\n".join(bag_lines) if not bag_lines.is_empty() else "（行囊空空）"]
	sec2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sec2.add_theme_font_size_override("font_size", 14)
	_journal_content_box.add_child(sec2)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and is_modal_open():
			close_modals()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_TAB:
			toggle_party_modal()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_J:
			toggle_journal_modal()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_T and not is_modal_open():
			if GameState.party_order.size() > 1:
				banter_requested.emit()
				get_viewport().set_input_as_handled()
