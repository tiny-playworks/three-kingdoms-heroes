class_name HudOverlay
extends CanvasLayer

signal modal_state_changed(is_open: bool)

var _root: Control
var _toolbar: PanelContainer
var _scene_title_lbl: Label
var _virtues_lbl: Label
var _gold_lbl: Label
var _objective_lbl: Label
var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_timer: float = 0.0

var _party_modal: PanelContainer
var _journal_modal: PanelContainer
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

	GameState.state_changed.connect(refresh)
	GameState.toast_requested.connect(show_toast)
	refresh()

func set_scene_title(title: String) -> void:
	if _scene_title_lbl:
		_scene_title_lbl.text = title

func is_modal_open() -> bool:
	return _party_modal.visible or _journal_modal.visible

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
	_toolbar.position = Vector2(746, 652)
	_toolbar.size = Vector2(516, 54)
	_toolbar.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.20, 0.14, 0.09, 0.90), Color(0.84, 0.68, 0.38), 2, 6))
	_root.add_child(_toolbar)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 8)
	_toolbar.add_child(hbox)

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
		GameState.save_game()
	)
	hbox.add_child(btn_save)

	var btn_load := Button.new()
	btn_load.text = "读档"
	btn_load.pressed.connect(func():
		AudioManager.play_sfx("click")
		if not SceneRouter.load_saved_scene():
			show_toast("尚未找到已保存的纪要。")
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
	_toast_panel.size = Vector2(534, 42)
	_toast_panel.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.54, 0.19, 0.13, 0.94), Color(0.95, 0.80, 0.45), 2, 6))
	_toast_panel.visible = false
	_root.add_child(_toast_panel)

	_toast_lbl = Label.new()
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_lbl.add_theme_font_size_override("font_size", 18)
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
	_party_modal.visible = will_open
	if will_open:
		_rebuild_party_modal()
	modal_state_changed.emit(is_modal_open())

func toggle_journal_modal() -> void:
	var will_open := not _journal_modal.visible
	_party_modal.visible = false
	_journal_modal.visible = will_open
	if will_open:
		_rebuild_journal_modal()
	modal_state_changed.emit(is_modal_open())

func close_modals() -> void:
	_party_modal.visible = false
	_journal_modal.visible = false
	modal_state_changed.emit(false)

func refresh() -> void:
	if _virtues_lbl == null:
		return
	_virtues_lbl.text = "【智 %d · 仁 %d · 勇 %d】  同行：%d人" % [
		GameState.wisdom, GameState.benevolence, GameState.courage, GameState.party_order.size()
	]
	_gold_lbl.text = "银两：%d 两" % GameState.gold
	_objective_lbl.text = "当前线索：" + GameState.get_quest_objective()
	if _party_modal.visible:
		_rebuild_party_modal()
	if _journal_modal.visible:
		_rebuild_journal_modal()

func _rebuild_party_modal() -> void:
	for c in _party_content_box.get_children():
		c.queue_free()
	if not GameState.party.has(_selected_char_id) and not GameState.party_order.is_empty():
		_selected_char_id = GameState.party_order[0]

	# Col 1: Roster & Character Stats / Equipment
	var col1 := VBoxContainer.new()
	col1.custom_minimum_size = Vector2(310, 0)
	col1.add_theme_constant_override("separation", 8)
	_party_content_box.add_child(col1)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	col1.add_child(tabs)
	for cid in GameState.party_order:
		var m: Dictionary = GameState.party[cid]
		var b := Button.new()
		b.text = "%s (Lv.%d)" % [m["name"], m["level"]]
		if cid == _selected_char_id:
			UITheme.style_crimson_button(b)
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
	info.text = "%s · %s\n%s\n气血 %d/%d  内力 %d/%d\n攻 %d  防 %d  速 %d  移 %d" % [
		member["name"], member["title"], member["faction"],
		member["hp"], eff["max_hp"], member["mp"], eff["max_mp"],
		eff["atk"], eff["def"], eff["spd"], eff["move"]
	]
	info.add_theme_font_size_override("font_size", 15)
	info.add_theme_color_override("font_color", Color(0.97, 0.91, 0.78))
	head.add_child(info)

	var bio := Label.new()
	bio.text = String(member.get("bio", ""))
	bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bio.add_theme_font_size_override("font_size", 14)
	bio.add_theme_color_override("font_color", Color(0.87, 0.80, 0.66))
	cv.add_child(bio)

	# Weapon & Accessory Controls
	var eq_lbl := Label.new()
	var w_name := String(DataRegistry.get_item(String(member.get("weapon", ""))).get("name", "无"))
	var a_id := String(member.get("accessory", ""))
	var a_name := String(DataRegistry.get_item(a_id).get("name", "未佩戴")) if a_id != "" else "未佩戴"
	eq_lbl.text = "兵器：%s\n饰品：%s" % [w_name, a_name]
	eq_lbl.add_theme_font_size_override("font_size", 15)
	col1.add_child(eq_lbl)

	var acc_row := HBoxContainer.new()
	acc_row.add_theme_constant_override("separation", 6)
	col1.add_child(acc_row)
	if a_id != "":
		var un_btn := Button.new()
		un_btn.text = "卸下饰品"
		un_btn.pressed.connect(func(): GameState.equip_accessory(_selected_char_id, ""))
		acc_row.add_child(un_btn)
	for item_id in GameState.inventory.keys():
		var item := DataRegistry.get_item(item_id)
		if String(item.get("slot", "")) == "accessory":
			var eq_btn := Button.new()
			eq_btn.text = "佩「%s」" % item.get("name", item_id)
			UITheme.style_jade_button(eq_btn)
			eq_btn.pressed.connect(func(): GameState.equip_accessory(_selected_char_id, item_id))
			acc_row.add_child(eq_btn)

	# Col 2: Equipped & Learned Skills (Skill Equip Slots)
	var col2 := VBoxContainer.new()
	col2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col2.add_theme_constant_override("separation", 6)
	_party_content_box.add_child(col2)

	var slot_title := Label.new()
	slot_title.text = "已学技能与装备格（主动槽 %d/3 · 被动槽 %d/1）" % [
		member["equipped_active"].size(),
		1 if String(member["equipped_passive"]) != "" else 0
	]
	slot_title.add_theme_font_size_override("font_size", 17)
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
		var is_passive := String(sk.get("kind", "")) == "passive"
		var is_equipped: bool = (String(member["equipped_passive"]) == String(sid)) if is_passive else member["equipped_active"].has(sid)
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(
			Color(0.90, 0.94, 0.84) if is_equipped else Color(0.94, 0.89, 0.78),
			Color(0.24, 0.50, 0.34) if is_equipped else Color(0.62, 0.48, 0.32), 2, 5
		))
		list2.add_child(row)
		var hb := HBoxContainer.new()
		row.add_child(hb)
		var lb := Label.new()
		var meta := "被动" if is_passive else "耗蓝%d · 耗时%d · 射程%d" % [int(sk.get("mp_cost", 0)), int(sk.get("delay", 100)), int(sk.get("range", 1))]
		lb.text = "%s（%s）\n%s" % [sk.get("name", sid), meta, sk.get("description", "")]
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.add_theme_font_size_override("font_size", 14)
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

	# Col 3: Learn New Skills (研习武学)
	var col3 := VBoxContainer.new()
	col3.custom_minimum_size = Vector2(310, 0)
	col3.add_theme_constant_override("separation", 6)
	_party_content_box.add_child(col3)

	var learn_title := Label.new()
	learn_title.text = "研习新技（耗银修习或研读卷轴）"
	learn_title.add_theme_font_size_override("font_size", 17)
	learn_title.add_theme_color_override("font_color", Color(0.45, 0.16, 0.10))
	col3.add_child(learn_title)

	var sc3 := ScrollContainer.new()
	sc3.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col3.add_child(sc3)
	var list3 := VBoxContainer.new()
	list3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list3.add_theme_constant_override("separation", 6)
	sc3.add_child(list3)

	var any_learnable := false
	for sid in member.get("learnable_skills", []):
		if member["learned_skills"].has(sid):
			continue
		any_learnable = true
		var sk := DataRegistry.get_skill(sid)
		var cost := 60
		var need_scroll: bool = (String(sid) == "jifeng_combo" and not GameState.has_item("jixing_scroll") and not GameState.collected_spots.has("huaiyin_shrine_scroll"))
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.93, 0.87, 0.75), Color(0.58, 0.42, 0.25), 2, 5))
		list3.add_child(row)
		var vb := VBoxContainer.new()
		row.add_child(vb)
		var lb := Label.new()
		lb.text = "%s\n%s" % [sk.get("name", sid), sk.get("description", "")]
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.add_theme_font_size_override("font_size", 14)
		vb.add_child(lb)

		var lbtn := Button.new()
		if need_scroll:
			lbtn.text = "需古槐石龛《疾行步要诀》"
			lbtn.disabled = true
		else:
			lbtn.text = "修习（%d两）" % cost
			lbtn.disabled = GameState.gold < cost
			UITheme.style_crimson_button(lbtn)
			lbtn.pressed.connect(func():
				if GameState.gold >= cost:
					GameState.gold -= cost
					AudioManager.play_sfx("click")
					GameState.learn_skill(_selected_char_id, sid)
			)
		vb.add_child(lbtn)

	if not any_learnable:
		var done_lbl := Label.new()
		done_lbl.text = "本角色当前可研习招式已尽数领悟！"
		list3.add_child(done_lbl)

func _rebuild_journal_modal() -> void:
	for c in _journal_content_box.get_children():
		c.queue_free()

	var route_text := "尚未定计"
	if GameState.route_choice == "diplomacy":
		route_text = "【智计诱敌 · 谈判破局】（攻心瓦解伏兵，重智与仁）"
	elif GameState.route_choice == "assault":
		route_text = "【侠勇突阵 · 正面强攻】（与许褚正面破敌，重勇与义）"

	var sec1 := Label.new()
	sec1.text = "一、当前主线：《槐荫古渡护粮记》\n・进度：%s\n・所选路线：%s\n・性格印记：智 %d ｜ 仁 %d ｜ 勇 %d" % [
		GameState.get_quest_objective(), route_text, GameState.wisdom, GameState.benevolence, GameState.courage
	]
	sec1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_journal_content_box.add_child(sec1)

	var bag_lines: Array[String] = []
	for item_id in GameState.inventory.keys():
		var item := DataRegistry.get_item(item_id)
		bag_lines.append("・%s ×%d — %s" % [item.get("name", item_id), int(GameState.inventory[item_id]), item.get("description", "")])
	var sec2 := Label.new()
	sec2.text = "二、随身行囊（银两 %d 两）：\n%s" % [GameState.gold, "\n".join(bag_lines) if not bag_lines.is_empty() else "（行囊空空）"]
	sec2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_journal_content_box.add_child(sec2)

	var region_lines: Array[String] = []
	for r in DataRegistry.quests.get("world_regions_preview", []):
		region_lines.append("・%s [%s]：%s" % [r.get("name", ""), r.get("status", ""), r.get("rumor", "")])
	var sec3 := Label.new()
	sec3.text = "三、神州驿道风闻（镇东路碑所指远方诸城）：\n" + "\n".join(region_lines)
	sec3.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_journal_content_box.add_child(sec3)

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
