extends Control

# Playable Skippable Layered-Still Opening Sequence (S01-S05)
# Implements Producer Decision D5:
# - Primary narrative via crisp 2D layered stills with smooth Ken Burns pan/zoom + subtitles
# - Optional native Godot .ogv video slots for S02 and S04; gracefully falls back to layered stills when .ogv absent
# - S01 uses real B1 art (art_reference/opening_s01_museum.webp -> assets/art_han25d/opening/s01_museum_hall.webp)

const BEATS := [
	{
		"id": "S01",
		"tag": "分镜 1/5 · 现代博物馆闭馆夜",
		"still": "res://assets/art_han25d/opening/s01_museum_hall.webp",
		"asset_status": "实装手绘静帧 (B1)",
		"video_slot": "",
		"speaker": "{player_name}",
		"text": "闭馆铃已经响过两遍。展厅里只剩下这座汉末残缺的「九曜青铜仪」还在微光里沉默——展签上写着：建安乱纪，九枢失位。"
	},
	{
		"id": "S02",
		"tag": "分镜 2/5 · 铜仪异响与时序裂隙",
		"still": "res://assets/art_han25d/opening/s02_armillary_rift.webp",
		"asset_status": "实装手绘静帧（S02 兼容 .ogv 槽位已预留）",
		"video_slot": "res://assets/video/opening_s02.ogv",
		"speaker": "旁白",
		"text": "忽然间，展柜内的青铜环轨自行错动！细碎铜鸣化作一道金色裂隙，表盘时间定格在零点整，展厅地板在脚下无声崩散。"
	},
	{
		"id": "S03",
		"tag": "分镜 3/5 · 乱纪星穹与神州错位",
		"still": "res://assets/art_han25d/opening/s03_star_sky.webp",
		"asset_status": "实装手绘静帧",
		"video_slot": "",
		"speaker": "旁白",
		"text": "星河倒悬，东汉末年的山河在裂隙中层层展开——洛阳残火未熄，本该并肩立世的群英各自失散在错位的风雪与烽烟之间。"
	},
	{
		"id": "S04",
		"tag": "分镜 4/5 · 云谷三隐士的夺仪之夜",
		"still": "res://assets/art_han25d/opening/s04_three_hermits_ritual.webp",
		"asset_status": "实装手绘静帧（S04 兼容 .ogv 槽位已预留）",
		"video_slot": "res://assets/video/opening_s04.ogv",
		"speaker": "南华 · 于吉 · 左慈",
		"text": "嵩山之南，云谷观星台。南华、于吉、左慈联手稳固残仪，却遭洛阳旧脉仪官陆衡远程夺仪——阵眼骤裂，唯有命无汉籍的{player_name}被逆引而入。"
	},
	{
		"id": "S05",
		"tag": "分镜 5/5 · 九曜散落九州",
		"still": "res://assets/art_han25d/opening/s05_nine_pivots_scatter.webp",
		"asset_status": "实装手绘静帧",
		"video_slot": "",
		"speaker": "旁白",
		"text": "九枚因果星枢化作流光坠往东南西北四方州郡。松涛拂面、青苔湿冷——你在一千八百年前的清晨缓缓睁开了双眼。"
	}
]

var current_index: int = 0
var _using_video_slot: bool = false
var _finished: bool = false

var _still_rect: TextureRect
var _video_player: VideoStreamPlayer
var _star_overlay: Control
var _fade_rect: ColorRect
var _tag_lbl: Label
var _speaker_lbl: Label
var _body_lbl: RichTextLabel
var _next_btn: Button
var _skip_btn: Button
var _pan_tween: Tween

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.get_game_theme()

	var bg_fill := ColorRect.new()
	bg_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_fill.color = Color(0.06, 0.05, 0.04, 1.0)
	add_child(bg_fill)

	# Clipped frame container for smooth 2D Ken Burns pan/zoom without overflow
	var stage := Control.new()
	stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage.clip_contents = true
	add_child(stage)

	_still_rect = TextureRect.new()
	_still_rect.position = Vector2(-40, -24)
	_still_rect.size = Vector2(1360, 768)
	_still_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_still_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	stage.add_child(_still_rect)

	_video_player = VideoStreamPlayer.new()
	_video_player.set_anchors_preset(Control.PRESET_FULL_RECT)
	_video_player.expand = true
	_video_player.visible = false
	_video_player.finished.connect(func():
		if _using_video_slot and not _finished:
			advance_beat()
	)
	stage.add_child(_video_player)

	_star_overlay = _StarlightOverlay.new()
	_star_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_star_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_star_overlay)

	# Top-left storyboard chapter tag
	var top_tag := PanelContainer.new()
	top_tag.position = Vector2(22, 18)
	top_tag.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.16, 0.11, 0.08, 0.86), Color(0.84, 0.68, 0.38), 2, 6))
	add_child(top_tag)

	_tag_lbl = Label.new()
	_tag_lbl.add_theme_font_override("font", UITheme.get_title_font())
	_tag_lbl.add_theme_font_size_override("font_size", 18)
	_tag_lbl.add_theme_color_override("font_color", Color(0.98, 0.89, 0.60))
	top_tag.add_child(_tag_lbl)

	# Top-right prominent Skip Opening button
	_skip_btn = Button.new()
	_skip_btn.text = "跳过开场 [Esc]"
	_skip_btn.position = Vector2(1090, 18)
	_skip_btn.size = Vector2(168, 42)
	_skip_btn.add_theme_font_size_override("font_size", 16)
	UITheme.style_jade_button(_skip_btn)
	_skip_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		skip_opening()
	)
	add_child(_skip_btn)

	# Bottom classical subtitle scroll
	var sub_panel := PanelContainer.new()
	sub_panel.position = Vector2(64, 548)
	sub_panel.size = Vector2(1152, 148)
	sub_panel.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.96, 0.91, 0.80, 0.94), Color(0.45, 0.25, 0.12), 3, 9))
	add_child(sub_panel)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	sub_panel.add_child(sv)

	var hdr_row := HBoxContainer.new()
	sv.add_child(hdr_row)

	_speaker_lbl = Label.new()
	_speaker_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speaker_lbl.add_theme_font_override("font", UITheme.get_title_font())
	_speaker_lbl.add_theme_font_size_override("font_size", 22)
	_speaker_lbl.add_theme_color_override("font_color", Color(0.50, 0.15, 0.10))
	hdr_row.add_child(_speaker_lbl)

	_next_btn = Button.new()
	_next_btn.text = "下一幕 ▸"
	_next_btn.custom_minimum_size = Vector2(138, 34)
	UITheme.style_crimson_button(_next_btn)
	_next_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		advance_beat()
	)
	hdr_row.add_child(_next_btn)

	_body_lbl = RichTextLabel.new()
	_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_lbl.bbcode_enabled = false
	_body_lbl.add_theme_font_override("normal_font", UITheme.get_body_font())
	_body_lbl.add_theme_font_size_override("normal_font_size", 19)
	_body_lbl.add_theme_color_override("default_color", Color(0.18, 0.12, 0.08))
	sv.add_child(_body_lbl)

	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.05, 0.04, 0.03, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade_rect)

	AudioManager.set_soundscape("opening", "valley_bgm")
	show_beat(0)

func show_beat(idx: int) -> void:
	if idx < 0 or idx >= BEATS.size():
		finish_opening()
		return
	current_index = idx
	var beat: Dictionary = BEATS[idx]
	_tag_lbl.text = "序章 · %s" % String(beat["tag"])
	_speaker_lbl.text = GameState.format_text(String(beat["speaker"]))
	_body_lbl.text = GameState.format_text(String(beat["text"]))
	_next_btn.text = "醒于云谷 ▸" if idx == BEATS.size() - 1 else "继续 ▸"

	# Optional native .ogv video slot (S02 / S04); gracefully uses layered still when absent!
	_using_video_slot = false
	_video_player.stop()
	_video_player.visible = false
	var vpath := String(beat.get("video_slot", ""))
	if vpath != "" and FileAccess.file_exists(vpath) and ResourceLoader.exists(vpath):
		var vstream = load(vpath)
		if vstream is VideoStream:
			_video_player.stream = vstream
			_video_player.visible = true
			_video_player.play()
			_using_video_slot = true

	var spath := String(beat.get("still", ""))
	if spath != "" and ResourceLoader.exists(spath):
		_still_rect.texture = load(spath)
	_still_rect.visible = not _using_video_slot

	if _pan_tween and _pan_tween.is_valid():
		_pan_tween.kill()
	_still_rect.position = Vector2(-24 if idx % 2 == 0 else -56, -18)
	_still_rect.scale = Vector2(1.02, 1.02)
	_pan_tween = create_tween()
	_pan_tween.set_parallel(true)
	_pan_tween.tween_property(_still_rect, "position:x", -56.0 if idx % 2 == 0 else -24.0, 5.5).set_trans(Tween.TRANS_SINE)
	_pan_tween.tween_property(_still_rect, "scale", Vector2(1.07, 1.07), 5.5).set_trans(Tween.TRANS_SINE)

func advance_beat() -> void:
	if _finished:
		return
	if current_index + 1 >= BEATS.size():
		finish_opening()
	else:
		show_beat(current_index + 1)

func skip_opening() -> void:
	if _finished:
		return
	GameState.world_flags["opening_skipped"] = true
	finish_opening()

func finish_opening() -> void:
	if _finished:
		return
	_finished = true
	GameState.world_flags["opening_completed"] = true
	_video_player.stop()
	SceneRouter.go_to("cloud_valley_observatory", GameState.Valley.AWAKEN)

func _unhandled_input(event: InputEvent) -> void:
	if _finished:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			AudioManager.play_sfx("click")
			get_viewport().set_input_as_handled()
			skip_opening()
		elif event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			AudioManager.play_sfx("click")
			get_viewport().set_input_as_handled()
			advance_beat()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var mp := get_global_mouse_position()
		if not _skip_btn.get_global_rect().has_point(mp):
			AudioManager.play_sfx("click")
			get_viewport().set_input_as_handled()
			advance_beat()


class _StarlightOverlay extends Control:
	var _t: float = 0.0
	var _pts: Array[Vector2] = []

	func _ready() -> void:
		for i in range(28):
			_pts.append(Vector2(fmod(float(i * 173 + 91), 1240.0) + 20.0, fmod(float(i * 97 + 43), 500.0) + 24.0))

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		for i in range(_pts.size()):
			var p: Vector2 = _pts[i]
			var drift := Vector2(sin(_t * 0.5 + float(i)) * 8.0, cos(_t * 0.4 + float(i) * 1.3) * 6.0)
			var a := 0.22 + 0.30 * absf(sin(_t * 1.1 + float(i) * 0.7))
			draw_circle(p + drift, 2.2 if i % 3 == 0 else 1.4, Color(0.99, 0.90, 0.62, a))
