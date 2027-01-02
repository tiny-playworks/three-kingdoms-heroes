extends "res://scripts/ui/folio_panel.gd"

const TABS := ["画面与行旅", "声音", "操作键位", "战斗快捷"]
var side_rail: VBoxContainer
var body: VBoxContainer
var note: Label
var recording := ""
var cid := ""
var tab := 0
var slot := 0
var adventure := false

func build(person: String, topic: String) -> void:
	adventure = GameState.party.has(person)
	cid = person if adventure else GameState.PROTAGONIST_ID
	var head := frame("系统设置", Rect2(96, 44, 1088, 632))
	var rst_b := button(head, "恢复本页默认", _defaults, 144)
	head.move_child(rst_b, 1)

	var cols := row(page, 12)
	cols.size_flags_vertical = SIZE_EXPAND_FILL
	side_rail = dark_panel(cols, false, 10, 10)
	side_rail.get_parent().custom_minimum_size.x = 176

	var right_wrap := dark_panel(cols, true, 18, 14)
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = SIZE_EXPAND_FILL
	sc.size_flags_vertical = SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_wrap.add_child(sc)
	body = VBoxContainer.new()
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	sc.add_child(body)

	note = label(page, "", 14, "d4ba7e")
	_show(3 if topic == "battle" else 0)

func _defaults() -> void:
	match tab:
		0, 1:
			for k in Preferences.DEFAULTS:
				if (k in Preferences.BUSES) == (tab == 1):
					Preferences.options[k] = Preferences.DEFAULTS[k]
		2:
			Preferences.keys = Preferences.KEYS.duplicate()
		3:
			Preferences.overrides.erase(cid)
	_show(tab)
	_save(tab == 0)

func _save(display := false) -> void:
	note.text = "设置已保存并生效。" if Preferences.persist(display) == OK else "设备设置写入失败。"

func _section(title: String) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.make_section_banner())
	body.add_child(p)
	var l := label(p, title, 17, "d4ba7e")
	l.add_theme_font_override("font", UITheme.get_title_font())

func _show(index: int) -> void:
	tab = index
	recording = ""
	clear(side_rail)
	clear(body)
	note.text = "更改后立即生效，独立于旅途存档。"
	for i in TABS.size():
		var b := button(side_rail, TABS[i], _show.bind(i), 0, tab == i)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 38
		UITheme.style_side_category(b, tab == i)
	match tab:
		0:
			_section("画面与行旅设置")
			_toggle("fullscreen", "显示方式", "全屏", "窗口")
			var line := _line("窗口尺寸")
			var s_flow := HFlowContainer.new()
			s_flow.size_flags_horizontal = SIZE_EXPAND_FILL
			s_flow.add_theme_constant_override("h_separation", 6)
			s_flow.add_theme_constant_override("v_separation", 6)
			line.add_child(s_flow)
			for i in Preferences.SIZES.size():
				var s: Vector2i = Preferences.SIZES[i]
				var b := button(s_flow, "%d×%d" % [s.x, s.y], func():
					Preferences.options.size = i
					_show(0)
					_save(true)
				, 114, Preferences.options.size == i)
				b.disabled = Preferences.options.fullscreen
			_toggle("smooth", "默认纹理采样", "柔和 · 线性", "锐利 · 最近邻")
			_toggle("camera", "城内镜头", "平滑跟随", "即时跟随")
			_toggle("track", "任务追踪", "显示", "收起")
			var info := label(body, "已单独指定采样的美术沿用原设置。全屏随显示器，窗口尺寸在切回窗口时生效。", 14, "aba594")
			info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		1:
			_section("声音设置（R70 独立声道）")
			for k in Preferences.BUSES:
				var line := _line({"master": "总音量", "music": "乐曲", "ambience": "环境声", "effects": "音效", "voices": "战斗人声"}[k])
				var slider := HSlider.new()
				slider.name = "Volume_" + k
				slider.min_value = 0
				slider.max_value = 100
				slider.step = 1
				slider.size_flags_horizontal = SIZE_EXPAND_FILL
				slider.size_flags_vertical = SIZE_SHRINK_CENTER
				slider.value = Preferences.options[k]
				UITheme.style_slider(slider)
				line.add_child(slider)
				var number := label(line, str(int(slider.value)) + "%", 15, "d4ba7e")
				number.custom_minimum_size.x = 60
				number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				slider.value_changed.connect(func(value: float):
					number.text = str(int(value)) + "%"
					Preferences.options[k] = int(value)
					_save()
				)
			var info := label(body, "拖至最左静音。乐曲与环境声独立；战斗人声指角色出招时的发力声。", 14, "aba594")
			info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		2:
			_section("操作键位绑定")
			var grid := GridContainer.new()
			grid.columns = 4
			grid.add_theme_constant_override("h_separation", 20)
			grid.add_theme_constant_override("v_separation", 10)
			body.add_child(grid)
			for k in Preferences.keys:
				var l := label(grid, Preferences.ACTIONS[k], 15, "e9dec4")
				l.custom_minimum_size.x = 148
				var kb := button(grid, "请按新键…" if recording == k else Preferences.key_name(k), func():
					recording = k
					_show(2)
					note.text = "请按新键 · " + Preferences.ACTIONS[k] + "　可用字母、Tab、F1 至 F12。Esc 取消。"
				, 160, false)
				if recording == k:
					UITheme.style_crimson_button(kb)
			var info1 := label(body, "方向键亦可行走、选格与翻页。回车或空格确认，Esc 返回。左键点地，右键开卷或返回。", 14, "aba594")
			info1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label(body, "数字 1 至 9 在「战斗快捷」中安排。", 14, "aba594")
		3:
			_battle()

func _line(title: String) -> HBoxContainer:
	var line := row(body, 10)
	line.custom_minimum_size.y = 44
	var l := label(line, title, 16, "e9dec4")
	l.custom_minimum_size.x = 140
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return line

func _toggle(k: String, title: String, on: String, off: String) -> void:
	var line := _line(title)
	for value in [true, false]:
		button(line, on if value else off, func():
			Preferences.options[k] = value
			_show(0)
			_save(k == "fullscreen")
		, 180, Preferences.options[k] == value)

func _battle() -> void:
	_section("战斗数字快捷栏")
	var person := row(body)
	var member: Dictionary = GameState.party.get(cid, {})
	label(person, member.name if adventure else "主角", 18, "d4ba7e")
	label(person, "　选数字，再指定动作。主动一至三随装配栏变动。", 14, "aba594")
	if adventure and GameState.party_order.size() > 1:
		button(person, "换人", func():
			cid = GameState.party_order[(GameState.party_order.find(cid) + 1) % GameState.party_order.size()]
			_show(3)
		, 90)
	var digits := GridContainer.new()
	digits.columns = 3
	digits.add_theme_constant_override("h_separation", 8)
	digits.add_theme_constant_override("v_separation", 8)
	body.add_child(digits)
	for i in Preferences.QUICK.size():
		var id := Preferences.binding(cid, i)
		var known: bool = id in Preferences.QUICK or id == "" or (adventure and id in member.learned_skills)
		var title := Preferences.caption(id) if known else "指定招式"
		var b := button(digits, "%d　%s" % [i + 1, title], func():
			slot = i
			_show(3)
		, 220, slot == i)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
	label(body, "为 %d 键指定" % (slot + 1), 16, "d4ba7e")
	var actions := Preferences.QUICK.duplicate()
	actions.append("")
	if adventure:
		actions.append_array(member.equipped_active)
	else:
		note.text = "启程后还可在武学星图旁为每位同伴指定已装配的招式。"
	var choices := HFlowContainer.new()
	choices.add_theme_constant_override("h_separation", 6)
	choices.add_theme_constant_override("v_separation", 6)
	body.add_child(choices)
	for action in actions:
		button(choices, "清除" if action == "" else Preferences.caption(action), func():
			var result := Preferences.bind_quick(cid, slot, action)
			_show(3)
			note.text = "设置已保存并生效。" if result == OK else "设备设置写入失败。"
		, 136, Preferences.binding(cid, slot) == action)

func _input(event: InputEvent) -> void:
	if recording != "" and event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		var result := "已取消改键。" if event.keycode == KEY_ESCAPE else Preferences.rebind(recording, event.keycode)
		_show(2)
		note.text = result
		return
	super._input(event)
