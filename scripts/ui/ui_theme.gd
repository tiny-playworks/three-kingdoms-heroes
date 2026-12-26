class_name UITheme
extends RefCounted

static var _cached_theme: Theme
static var _title_font: Font
static var _body_font: Font

static func get_title_font() -> Font:
	if _title_font == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["LiSu", "KaiTi", "STKaiti", "Noto Serif SC", "Microsoft YaHei"])
		f.font_weight = 700
		_title_font = f
	return _title_font

static func get_body_font() -> Font:
	if _body_font == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["KaiTi", "STKaiti", "Noto Serif SC", "Microsoft YaHei"])
		f.font_weight = 500
		_body_font = f
	return _body_font

static func make_scroll_panel(bg: Color = Color(0.95, 0.90, 0.78, 0.96), border: Color = Color(0.45, 0.28, 0.14, 1.0), border_w: int = 3, radius: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	sb.shadow_color = Color(0.08, 0.05, 0.03, 0.35)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(2, 4)
	return sb

static func make_wood_panel(bg: Color = Color(0.22, 0.14, 0.09, 0.95), border: Color = Color(0.84, 0.67, 0.35, 1.0), border_w: int = 2, radius: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0.05, 0.03, 0.02, 0.45)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(1, 3)
	return sb

static func make_seal_button(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb

static func get_game_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme
	var t := Theme.new()
	t.default_font = get_body_font()
	t.default_font_size = 17

	t.set_color("font_color", "Label", Color(0.22, 0.14, 0.08))
	t.set_color("font_color", "Button", Color(0.98, 0.93, 0.80))
	t.set_color("font_hover_color", "Button", Color(1.0, 0.97, 0.86))
	t.set_color("font_pressed_color", "Button", Color(0.95, 0.84, 0.56))
	t.set_color("font_disabled_color", "Button", Color(0.65, 0.60, 0.52, 0.75))

	t.set_stylebox("normal", "Button", make_seal_button(Color(0.36, 0.21, 0.12, 0.96), Color(0.84, 0.67, 0.35)))
	t.set_stylebox("hover", "Button", make_seal_button(Color(0.56, 0.23, 0.15, 0.98), Color(0.96, 0.81, 0.45)))
	t.set_stylebox("pressed", "Button", make_seal_button(Color(0.26, 0.14, 0.08, 1.0), Color(0.96, 0.81, 0.45)))
	t.set_stylebox("disabled", "Button", make_seal_button(Color(0.24, 0.20, 0.17, 0.75), Color(0.45, 0.38, 0.30, 0.75)))

	t.set_stylebox("panel", "PanelContainer", make_scroll_panel())
	_cached_theme = t
	return t

static func style_crimson_button(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal", make_seal_button(Color(0.64, 0.19, 0.14, 0.98), Color(0.92, 0.75, 0.40)))
	btn.add_theme_stylebox_override("hover", make_seal_button(Color(0.78, 0.24, 0.17, 1.0), Color(0.99, 0.86, 0.52)))
	btn.add_theme_stylebox_override("pressed", make_seal_button(Color(0.48, 0.13, 0.09, 1.0), Color(0.95, 0.80, 0.44)))

static func style_jade_button(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal", make_seal_button(Color(0.18, 0.42, 0.38, 0.98), Color(0.82, 0.76, 0.52)))
	btn.add_theme_stylebox_override("hover", make_seal_button(Color(0.24, 0.52, 0.47, 1.0), Color(0.95, 0.88, 0.60)))
	btn.add_theme_stylebox_override("pressed", make_seal_button(Color(0.13, 0.31, 0.28, 1.0), Color(0.82, 0.76, 0.52)))
