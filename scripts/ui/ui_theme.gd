class_name UITheme
extends RefCounted

# Classical Han-era Single-Player RPG Theme
# Crisp bevels (radius 1–2), aged rice-paper parchment, deep dark lacquer wood,
# tarnished bronze rims, and ink-ruled ledger rows — zero rounded web-admin cards.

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

static func make_scroll_panel(bg: Color = Color(0.93, 0.87, 0.74, 0.98), border: Color = Color(0.42, 0.27, 0.14, 1.0), border_w: int = 2, radius: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(mini(radius, 3))
	sb.content_margin_left = 11
	sb.content_margin_right = 11
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0.06, 0.04, 0.02, 0.30)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(1, 2)
	return sb

static func make_wood_panel(bg: Color = Color(0.18, 0.12, 0.08, 0.97), border: Color = Color(0.76, 0.59, 0.31, 1.0), border_w: int = 2, radius: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(mini(radius, 3))
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	sb.shadow_color = Color(0.04, 0.02, 0.01, 0.42)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(1, 3)
	return sb

static func make_book_frame() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.09, 0.06, 0.98)
	sb.border_color = Color(0.76, 0.58, 0.30, 1.0)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 9
	sb.content_margin_bottom = 9
	sb.shadow_color = Color(0.02, 0.01, 0.01, 0.62)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 5)
	return sb

static func make_parchment_folio(pad_x: int = 10, pad_y: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.92, 0.86, 0.73, 0.99)
	sb.border_color = Color(0.46, 0.31, 0.17, 0.95)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb

static func make_lacquer_folio(pad_x: int = 10, pad_y: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.19, 0.13, 0.08, 0.98)
	sb.border_color = Color(0.72, 0.56, 0.30, 0.95)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb

static func make_ledger_row(selected: bool, active_tint: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	if selected:
		sb.bg_color = Color(0.97, 0.91, 0.74, 1.0)
		sb.border_color = Color(0.68, 0.20, 0.12, 1.0)
		sb.border_width_left = 4
		sb.border_width_top = 1
		sb.border_width_right = 1
		sb.border_width_bottom = 1
	elif active_tint:
		sb.bg_color = Color(0.87, 0.91, 0.80, 0.92)
		sb.border_color = Color(0.38, 0.50, 0.32, 0.70)
		sb.border_width_left = 3
		sb.border_width_bottom = 1
	else:
		sb.bg_color = Color(0.90, 0.84, 0.71, 0.65)
		sb.border_color = Color(0.56, 0.42, 0.25, 0.48)
		sb.border_width_bottom = 1
	sb.set_corner_radius_all(1)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	return sb

static func make_ink_rule(dark_bg: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.72, 0.56, 0.32, 0.40) if dark_bg else Color(0.48, 0.34, 0.19, 0.45)
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	return sb

static func make_seal_button(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.border_width_bottom = 2
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb

static func get_game_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme
	var t := Theme.new()
	t.default_font = get_body_font()
	t.default_font_size = 16

	t.set_color("font_color", "Label", Color(0.20, 0.13, 0.07))
	t.set_color("font_color", "Button", Color(0.96, 0.91, 0.78))
	t.set_color("font_hover_color", "Button", Color(1.0, 0.96, 0.84))
	t.set_color("font_pressed_color", "Button", Color(0.95, 0.82, 0.50))
	t.set_color("font_disabled_color", "Button", Color(0.62, 0.57, 0.49, 0.72))

	t.set_stylebox("normal", "Button", make_seal_button(Color(0.32, 0.19, 0.11, 0.96), Color(0.78, 0.61, 0.32)))
	t.set_stylebox("hover", "Button", make_seal_button(Color(0.50, 0.21, 0.13, 0.98), Color(0.95, 0.79, 0.42)))
	t.set_stylebox("pressed", "Button", make_seal_button(Color(0.23, 0.13, 0.07, 1.0), Color(0.95, 0.79, 0.42)))
	t.set_stylebox("disabled", "Button", make_seal_button(Color(0.23, 0.19, 0.16, 0.76), Color(0.44, 0.37, 0.29, 0.72)))

	t.set_stylebox("panel", "PanelContainer", make_scroll_panel())
	_cached_theme = t
	return t

static func style_crimson_button(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal", make_seal_button(Color(0.58, 0.17, 0.12, 0.98), Color(0.90, 0.73, 0.38)))
	btn.add_theme_stylebox_override("hover", make_seal_button(Color(0.72, 0.22, 0.15, 1.0), Color(0.98, 0.85, 0.50)))
	btn.add_theme_stylebox_override("pressed", make_seal_button(Color(0.44, 0.12, 0.08, 1.0), Color(0.92, 0.76, 0.42)))

static func style_jade_button(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal", make_seal_button(Color(0.17, 0.38, 0.33, 0.98), Color(0.78, 0.72, 0.48)))
	btn.add_theme_stylebox_override("hover", make_seal_button(Color(0.22, 0.48, 0.42, 1.0), Color(0.92, 0.85, 0.56)))
	btn.add_theme_stylebox_override("pressed", make_seal_button(Color(0.12, 0.28, 0.24, 1.0), Color(0.78, 0.72, 0.48)))

static func style_parchment_tab(btn: Button, active: bool) -> void:
	if active:
		btn.add_theme_stylebox_override("normal", make_seal_button(Color(0.58, 0.17, 0.12, 0.98), Color(0.92, 0.76, 0.42)))
		btn.add_theme_stylebox_override("hover", make_seal_button(Color(0.68, 0.21, 0.15, 1.0), Color(0.98, 0.84, 0.50)))
		btn.add_theme_color_override("font_color", Color(1.0, 0.94, 0.76))
	else:
		btn.add_theme_stylebox_override("normal", make_seal_button(Color(0.84, 0.77, 0.63, 0.95), Color(0.54, 0.39, 0.22)))
		btn.add_theme_stylebox_override("hover", make_seal_button(Color(0.90, 0.83, 0.69, 0.98), Color(0.68, 0.48, 0.26)))
		btn.add_theme_color_override("font_color", Color(0.24, 0.15, 0.08))
