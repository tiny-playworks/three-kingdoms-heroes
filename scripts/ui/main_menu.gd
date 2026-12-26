extends Control

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.get_game_theme()

	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture = load("res://assets/art/scenes/title_bg.svg")
	add_child(bg)

	# Hero trio preview silhouette/portraits on right-bottom
	var lin_sp := TextureRect.new()
	lin_sp.texture = load("res://assets/art/chars/lin_qingyun.svg")
	lin_sp.position = Vector2(760, 320)
	lin_sp.size = Vector2(210, 260)
	lin_sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lin_sp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(lin_sp)

	var xu_sp := TextureRect.new()
	xu_sp.texture = load("res://assets/art/chars/xu_chu.svg")
	xu_sp.position = Vector2(930, 300)
	xu_sp.size = Vector2(230, 285)
	xu_sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	xu_sp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(xu_sp)

	# Left classical wooden/parchment title plaque
	var plaque := PanelContainer.new()
	plaque.position = Vector2(88, 96)
	plaque.size = Vector2(590, 260)
	plaque.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.96, 0.91, 0.80, 0.92), Color(0.45, 0.25, 0.12), 4, 10))
	add_child(plaque)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 10)
	plaque.add_child(pv)

	var main_title := Label.new()
	main_title.text = "三国群侠录"
	main_title.add_theme_font_override("font", UITheme.get_title_font())
	main_title.add_theme_font_size_override("font_size", 64)
	main_title.add_theme_color_override("font_color", Color(0.52, 0.14, 0.09))
	pv.add_child(main_title)

	var sub_title := Label.new()
	sub_title.text = "乱纪寻英  ·  首轮纵切片《槐荫古渡护粮记》"
	sub_title.add_theme_font_override("font", UITheme.get_title_font())
	sub_title.add_theme_font_size_override("font_size", 24)
	sub_title.add_theme_color_override("font_color", Color(0.32, 0.21, 0.11))
	pv.add_child(sub_title)

	var desc := Label.new()
	desc.text = "致敬 2002《三国群侠传》之自由探索、智仁勇抉择、名将结缘、技能装配格与透明时序战棋。全部剧情、美术与音律均为原创重制。"
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 16)
	desc.add_theme_color_override("font_color", Color(0.28, 0.20, 0.13))
	pv.add_child(desc)

	# Menu buttons
	var btn_box := VBoxContainer.new()
	btn_box.position = Vector2(108, 398)
	btn_box.size = Vector2(340, 210)
	btn_box.add_theme_constant_override("separation", 14)
	add_child(btn_box)

	var btn_new := Button.new()
	btn_new.text = "启程入世（新开旅途）"
	btn_new.custom_minimum_size = Vector2(0, 56)
	btn_new.add_theme_font_size_override("font_size", 22)
	UITheme.style_crimson_button(btn_new)
	btn_new.pressed.connect(func():
		AudioManager.play_sfx("click")
		GameState.reset_new_game()
		SceneRouter.go_to("huaiyin_town", Vector2(780, 650))
	)
	btn_box.add_child(btn_new)

	var btn_cont := Button.new()
	btn_cont.text = "再续前缘（读取纪要）" if GameState.has_save_file() else "再续前缘（暂无存档）"
	btn_cont.custom_minimum_size = Vector2(0, 56)
	btn_cont.add_theme_font_size_override("font_size", 22)
	btn_cont.disabled = not GameState.has_save_file()
	UITheme.style_jade_button(btn_cont)
	btn_cont.pressed.connect(func():
		AudioManager.play_sfx("click")
		SceneRouter.load_saved_scene()
	)
	btn_box.add_child(btn_cont)

	var btn_quit := Button.new()
	btn_quit.text = "暂别江湖（退出游戏）"
	btn_quit.custom_minimum_size = Vector2(0, 48)
	btn_quit.add_theme_font_size_override("font_size", 19)
	btn_quit.pressed.connect(func(): get_tree().quit())
	btn_box.add_child(btn_quit)

	var footer := Label.new()
	footer.text = "操作提示：左键点击行走/交互 · WASD/方向键移动 · E/空格交互 · Tab 队伍与技能槽 · J 见闻志"
	footer.position = Vector2(88, 668)
	footer.add_theme_font_size_override("font_size", 15)
	footer.add_theme_color_override("font_color", Color(0.97, 0.91, 0.78))
	footer.add_theme_color_override("font_outline_color", Color(0.14, 0.09, 0.05, 0.92))
	footer.add_theme_constant_override("outline_size", 3)
	add_child(footer)

	AudioManager.play_bgm("town_bgm")
