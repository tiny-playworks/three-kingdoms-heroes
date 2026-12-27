extends Node2D

# Reusable Pure-2D Character Animation Preview & Audit Scene (Round 24)
# Launch directly via: godot res://scenes/dev_anim_audit.tscn
# - Inspects ANY character in manifest.json at real normal-camera town scale (0.48x)
# - Shows live 8-direction ring (N/NE/E/SE/S/SW/W/NW), active treadmill preview,
#   frame-by-frame scrubber, footpoint crosshairs + soft contact shadow check,
#   and transparent asset-debt diagnostics (NEVER disguises missing walk frames!).

const DIRS_RING := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]

var char_ids: Array[String] = []
var current_char_idx: int = 0
var current_dir: String = "SE"
var preview_state: String = "walk" # "idle" | "walk"
var manual_step_mode: bool = false
var manual_frame_idx: int = 0
var show_guides: bool = true

var _ring_sprites: Dictionary = {} # dir8 -> DirectionalSprite2D
var _ring_labels: Dictionary = {}  # dir8 -> Label
var _hero_stage_sprite: DirectionalSprite2D
var _guide_overlay: Node2D

var _char_lbl: Label
var _status_lbl: Label
var _notes_lbl: Label
var _btn_state: Button
var _btn_mode: Button
var _btn_guides: Button

func _ready() -> void:
	_load_char_list()
	_build_stage()
	_build_hud()
	select_character("lin_qingyun")

func _load_char_list() -> void:
	var manifest := DirectionalSprite2D.load_manifest()
	var chars: Dictionary = manifest.get("characters", {})
	var preferred := ["lin_qingyun", "xu_chu", "guojia", "xunyu", "guanyu", "zhaoyun", "ganning", "lusu", "lumeng"]
	for pid in preferred:
		if chars.has(pid):
			char_ids.append(pid)
	for cid in chars.keys():
		var s := String(cid)
		if not char_ids.has(s):
			char_ids.append(s)

func _build_stage() -> void:
	# Authentic town flagstone ground at normal camera scale so shadows & footpoints match in-game!
	var bg := Sprite2D.new()
	if ResourceLoader.exists("res://assets/art_han25d/scenes/huaiyin_iso_ground.webp"):
		bg.texture = load("res://assets/art_han25d/scenes/huaiyin_iso_ground.webp")
		bg.position = Vector2(-320, -200)
	bg.centered = false
	bg.modulate = Color(0.92, 0.90, 0.86)
	add_child(bg)

	# 8-Direction Ring around Left-Center Arena (x=420, y=385, normal 0.48x town scale)
	var center := Vector2(410, 388)
	var rx := 225.0
	var ry := 155.0
	var ring_angles := {
		"N": -90.0, "NE": -45.0, "E": 0.0, "SE": 45.0,
		"S": 90.0, "SW": 135.0, "W": 180.0, "NW": -135.0
	}
	for d in DIRS_RING:
		var ang := deg_to_rad(float(ring_angles[d]))
		var pt := center + Vector2(cos(ang) * rx, sin(ang) * ry)
		var ds := DirectionalSprite2D.new()
		ds.position = pt
		add_child(ds)
		_ring_sprites[d] = ds

		var lbl := Label.new()
		lbl.text = d
		lbl.position = pt + Vector2(-42, 16)
		lbl.size = Vector2(84, 20)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.78))
		lbl.add_theme_color_override("font_outline_color", Color(0.12, 0.08, 0.04, 0.95))
		lbl.add_theme_constant_override("outline_size", 3)
		add_child(lbl)
		_ring_labels[d] = lbl

	# Large 1.0x Close-Up Footpoint/Shadow Inspection Stage on Right-Center (x=905, y=420)
	_hero_stage_sprite = DirectionalSprite2D.new()
	_hero_stage_sprite.position = Vector2(905, 428)
	add_child(_hero_stage_sprite)

	_guide_overlay = Node2D.new()
	_guide_overlay.z_index = 12
	_guide_overlay.draw.connect(_draw_guides)
	add_child(_guide_overlay)

func _build_hud() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 20
	add_child(cl)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.get_game_theme()
	cl.add_child(root)

	# Top Control Bar
	var top := PanelContainer.new()
	top.position = Vector2(16, 12)
	top.size = Vector2(1248, 56)
	top.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.18, 0.13, 0.09, 0.94), Color(0.86, 0.70, 0.38), 2, 6))
	root.add_child(top)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	top.add_child(hb)

	var title := Label.new()
	title.text = "动作与脚点验收台"
	title.add_theme_font_override("font", UITheme.get_title_font())
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.99, 0.88, 0.54))
	hb.add_child(title)

	var b_prev := Button.new()
	b_prev.text = "◀ 上一角色"
	b_prev.pressed.connect(func(): _step_char(-1))
	hb.add_child(b_prev)

	_char_lbl = Label.new()
	_char_lbl.custom_minimum_size = Vector2(150, 0)
	_char_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_char_lbl.add_theme_font_size_override("font_size", 15)
	_char_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84))
	hb.add_child(_char_lbl)

	var b_next := Button.new()
	b_next.text = "下一角色 ▶"
	b_next.pressed.connect(func(): _step_char(1))
	hb.add_child(b_next)

	_btn_state = Button.new()
	_btn_state.text = "状态：行走 [Space]"
	UITheme.style_jade_button(_btn_state)
	_btn_state.pressed.connect(_toggle_state)
	hb.add_child(_btn_state)

	_btn_mode = Button.new()
	_btn_mode.text = "播放：连续"
	_btn_mode.pressed.connect(_toggle_manual_mode)
	hb.add_child(_btn_mode)

	var b_fprev := Button.new()
	b_fprev.text = "◀ 帧"
	b_fprev.pressed.connect(func(): _step_frame(-1))
	hb.add_child(b_fprev)

	var b_fnext := Button.new()
	b_fnext.text = "帧 ▶"
	b_fnext.pressed.connect(func(): _step_frame(1))
	hb.add_child(b_fnext)

	_btn_guides = Button.new()
	_btn_guides.text = "脚点十字：开"
	_btn_guides.pressed.connect(func():
		show_guides = not show_guides
		_btn_guides.text = "脚点十字：开" if show_guides else "脚点十字：关"
		_guide_overlay.queue_redraw()
	)
	hb.add_child(_btn_guides)

	# Direction quick buttons on right-top below bar
	var dir_panel := PanelContainer.new()
	dir_panel.position = Vector2(736, 80)
	dir_panel.size = Vector2(528, 46)
	dir_panel.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.18, 0.13, 0.09, 0.92), Color(0.84, 0.68, 0.36), 2, 6))
	root.add_child(dir_panel)
	var dhb := HBoxContainer.new()
	dhb.add_theme_constant_override("separation", 6)
	dir_panel.add_child(dhb)
	for d in DIRS_RING:
		var db := Button.new()
		db.text = d
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		db.pressed.connect(func(): set_preview_direction(d))
		dhb.add_child(db)

	# Bottom Audit Diagnostic Strip
	var bot := PanelContainer.new()
	bot.position = Vector2(16, 616)
	bot.size = Vector2(1248, 92)
	bot.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.95, 0.90, 0.79, 0.96), Color(0.45, 0.25, 0.12), 2, 7))
	root.add_child(bot)

	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 4)
	bot.add_child(bvb)

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_override("font", UITheme.get_title_font())
	_status_lbl.add_theme_font_size_override("font_size", 15)
	_status_lbl.add_theme_color_override("font_color", Color(0.36, 0.16, 0.08))
	bvb.add_child(_status_lbl)

	_notes_lbl = Label.new()
	_notes_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notes_lbl.add_theme_font_size_override("font_size", 13)
	_notes_lbl.add_theme_color_override("font_color", Color(0.24, 0.15, 0.09))
	bvb.add_child(_notes_lbl)

func select_character(cid: String) -> void:
	var idx := char_ids.find(cid)
	if idx >= 0:
		current_char_idx = idx
	var active_id := char_ids[current_char_idx] if not char_ids.is_empty() else cid
	if _char_lbl:
		_char_lbl.text = active_id
	for d in DIRS_RING:
		var ds: DirectionalSprite2D = _ring_sprites[d]
		ds.setup_character(active_id, "", 0.48)
		ds.set_direction(d)
		ds.set_anim_state(preview_state)
	_hero_stage_sprite.setup_character(active_id, "", 0.92)
	_hero_stage_sprite.set_direction(current_dir)
	_apply_preview_mode()

func set_preview_direction(dir8: String) -> void:
	current_dir = dir8
	_hero_stage_sprite.set_direction(dir8)
	_apply_preview_mode()

func _step_char(delta_i: int) -> void:
	if char_ids.is_empty():
		return
	current_char_idx = (current_char_idx + delta_i + char_ids.size()) % char_ids.size()
	select_character(char_ids[current_char_idx])

func _toggle_state() -> void:
	preview_state = "idle" if preview_state == "walk" else "walk"
	_btn_state.text = "状态：行走 [Space]" if preview_state == "walk" else "状态：静立 [Space]"
	_apply_preview_mode()

func _toggle_manual_mode() -> void:
	manual_step_mode = not manual_step_mode
	_btn_mode.text = "播放：单帧步进" if manual_step_mode else "播放：连续"
	_apply_preview_mode()

func _step_frame(delta_f: int) -> void:
	manual_step_mode = true
	_btn_mode.text = "播放：单帧步进"
	var max_f := maxi(1, _hero_stage_sprite.get_walk_frame_count(current_dir))
	manual_frame_idx = (manual_frame_idx + delta_f + max_f) % max_f
	_apply_preview_mode()

func _apply_preview_mode() -> void:
	for d in DIRS_RING:
		var ds: DirectionalSprite2D = _ring_sprites[d]
		if manual_step_mode:
			ds.set_audit_manual_frame(true, preview_state, d, manual_frame_idx)
		else:
			ds.set_audit_manual_frame(false)
			ds.set_direction(d)
			ds.set_anim_state(preview_state)
		var aud := ds.get_direction_audit()
		var lbl: Label = _ring_labels[d]
		var wcnt := ds.get_walk_frame_count(d)
		lbl.text = "%s (%d帧)" % [d, wcnt] if wcnt > 0 else "%s (仅静立)" % d
		lbl.add_theme_color_override("font_color", Color(0.68, 1.0, 0.80) if wcnt > 0 else Color(1.0, 0.78, 0.42))

	if manual_step_mode:
		_hero_stage_sprite.set_audit_manual_frame(true, preview_state, current_dir, manual_frame_idx)
	else:
		_hero_stage_sprite.set_audit_manual_frame(false)
		_hero_stage_sprite.set_direction(current_dir)
		_hero_stage_sprite.set_anim_state(preview_state)
	_refresh_diagnostics()
	_guide_overlay.queue_redraw()

func _refresh_diagnostics() -> void:
	var aud := _hero_stage_sprite.get_direction_audit()
	var wcnt := _hero_stage_sprite.get_walk_frame_count(current_dir)
	var walk_tag := "原生 %d 帧步态" % wcnt if wcnt > 0 else "⚠ 缺行走帧（严禁伪装/镜像，按规格待补）"
	_status_lbl.text = "角色：%s  ｜  方向：%s (实绘 %s)  ｜  %s  ｜  flip_h=%s  ｜  原生静立 %d 向" % [
		String(aud["character_id"]), String(aud["logical_dir"]), String(aud["rendered_dir"]),
		walk_tag, str(aud["flip_h"]), int(aud["native_idle_count"])
	]
	_status_lbl.add_theme_color_override("font_color", Color(0.14, 0.44, 0.24) if wcnt > 0 else Color(0.64, 0.16, 0.10))
	var notes := String(aud.get("known_art_notes", ""))
	var miss_s: Array = aud.get("missing_states", [])
	_notes_lbl.text = "缺口状态：%s  ｜  说明：%s" % [", ".join(miss_s) if not miss_s.is_empty() else "无", notes]

func _draw_guides() -> void:
	if not show_guides:
		return
	# Draw crisp footpoint crosshairs & vertical body-centerline plumb lines for every ring sprite + closeup stage
	for d in DIRS_RING:
		var ds: DirectionalSprite2D = _ring_sprites[d]
		var p := ds.position
		_guide_overlay.draw_line(p - Vector2(16, 0), p + Vector2(16, 0), Color(0.30, 0.96, 0.72, 0.78), 1.4)
		_guide_overlay.draw_line(p - Vector2(0, 118), p + Vector2(0, 10), Color(1.0, 0.88, 0.34, 0.48), 1.2)
	var hp := _hero_stage_sprite.position
	_guide_overlay.draw_line(hp - Vector2(44, 0), hp + Vector2(44, 0), Color(0.30, 0.96, 0.72, 0.92), 2.0)
	_guide_overlay.draw_line(hp - Vector2(0, 224), hp + Vector2(0, 18), Color(1.0, 0.88, 0.34, 0.72), 1.6)
	_guide_overlay.draw_circle(hp, 4.0, Color(1.0, 0.34, 0.24, 0.95))

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			_toggle_state()
		elif event.keycode == KEY_RIGHT:
			_step_frame(1)
		elif event.keycode == KEY_LEFT:
			_step_frame(-1)
		elif event.keycode == KEY_BRACKETRIGHT:
			_step_char(1)
		elif event.keycode == KEY_BRACKETLEFT:
			_step_char(-1)
