class_name HanIconBadge
extends Control

# Original Classical Han-Era Procedural 2D Icon Badge (Pure 2D _draw, zero external dependencies!)
# Renders distinct brass/jade/crimson emblem icons for equipment slots, skill types & item categories
# so menus communicate visually at a glance instead of relying on walls of text.

const FORGE := ["saber","spear","bow","hammer"]
const ATLAS := preload("res://assets/art_han25d/props/forge_atlas.webp")
const ITEM_ICON_DIR := "res://assets/art_han25d/ui/p0/items/"

static var _item_tex_cache: Dictionary = {}

var icon_kind: String = "scroll"
var accent_color: Color = Color(0.86, 0.69, 0.36)
var bg_color: Color = Color("16201ef2")
var short_glyph: String = ""
var item_texture: Texture2D = null

func _init(p_kind: String = "scroll", p_size: float = 36.0, p_accent: Color = Color(0.86, 0.69, 0.36), p_glyph: String = "") -> void:
	icon_kind = p_kind
	accent_color = p_accent
	short_glyph = p_glyph
	custom_minimum_size = Vector2(p_size, p_size)
	size = Vector2(p_size, p_size)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

static func for_skill(sk: Dictionary, sz: float = 36.0) -> HanIconBadge:
	if sk.get("weapon","") in FORGE:
		return HanIconBadge.new("forge_"+sk.weapon,sz)
	var kind := String(sk.get("kind", "active"))
	var eff := String(sk.get("effect", "none"))
	var tt := String(sk.get("target_type", "enemy"))
	if kind == "passive":
		return HanIconBadge.new("passive", sz, Color(0.44, 0.78, 0.62), "心")
	if kind == "movement":
		return HanIconBadge.new("wind", sz, Color(0.50, 0.84, 0.90), "步")
	if eff == "star_reversal":
		return HanIconBadge.new("star", sz, Color(0.56, 0.92, 1.0), "星")
	if eff == "zhiqun_sustain" or eff == "logistics_overdrive" or eff == "heal":
		return HanIconBadge.new("gourd", sz, Color(0.46, 0.88, 0.58), "济")
	if eff == "cleanse_ward" or eff == "team_order" or eff == "wangzuo_tactic":
		return HanIconBadge.new("tablet", sz, Color(0.94, 0.82, 0.44), "策")
	if eff == "haste_pull":
		return HanIconBadge.new("fan", sz, Color(0.96, 0.78, 0.36), "速")
	if eff == "timeline_steal":
		return HanIconBadge.new("saber", sz, Color(0.96, 0.56, 0.34), "劫")
	if eff == "stagger_push":
		return HanIconBadge.new("hammer", sz, Color(0.92, 0.54, 0.32), "震")
	if eff == "diplomatic_pacify" or eff == "slow_and_push":
		return HanIconBadge.new("scroll", sz, Color(0.84, 0.72, 0.96), "谋")
	if tt == "self_aoe":
		return HanIconBadge.new("aoe", sz, Color(0.95, 0.46, 0.34), "扫")
	return HanIconBadge.new("sword", sz, Color(0.92, 0.42, 0.32), "武")

static func _load_item_icon(item_id: String) -> Texture2D:
	if item_id.is_empty():
		return null
	if _item_tex_cache.has(item_id):
		return _item_tex_cache[item_id]
	var path := ITEM_ICON_DIR + item_id + ".webp"
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_item_tex_cache[item_id] = tex
	return tex

static func for_item(item: Dictionary, sz: float = 36.0) -> HanIconBadge:
	var iid := String(item.get("id", ""))
	var real_tex := _load_item_icon(iid)
	if real_tex != null:
		var b := HanIconBadge.new("tex_item", sz, UITheme.COL_BRONZE, "")
		b.item_texture = real_tex
		return b
	if item.get("audio_family","") in FORGE:
		return HanIconBadge.new("forge_"+item.audio_family,sz)
	var slot := String(item.get("slot", "quest"))
	match slot:
		"weapon":
			return HanIconBadge.new("sword", sz, Color(0.92, 0.44, 0.34), "兵")
		"armor":
			return HanIconBadge.new("armor", sz, Color(0.48, 0.74, 0.88), "甲")
		"accessory":
			return HanIconBadge.new("jade", sz, Color(0.46, 0.84, 0.64), "佩")
		"consumable":
			var is_mp := int(item.get("heal_mp", 0)) > 0
			var is_smoke := String(item.get("id", "")) == "smoke_bomb"
			if is_smoke:
				return HanIconBadge.new("wind", sz, Color(0.76, 0.78, 0.86), "烟")
			return HanIconBadge.new("gourd", sz, Color(0.48, 0.82, 0.98) if is_mp else Color(0.48, 0.88, 0.56), "气" if is_mp else "药")
		"trade_good":
			return HanIconBadge.new("coin", sz, Color(0.96, 0.80, 0.34), "商")
		"collection":
			return HanIconBadge.new("star", sz, Color(0.60, 0.92, 1.0), "碑")
		"scroll":
			return HanIconBadge.new("scroll", sz, Color(0.94, 0.78, 0.44), "卷")
		_:
			return HanIconBadge.new("tablet", sz, Color(0.86, 0.72, 0.48), "证")

static func for_slot_name(slot_key: String, sz: float = 34.0) -> HanIconBadge:
	match slot_key:
		"weapon": return HanIconBadge.new("sword", sz, Color(0.92, 0.44, 0.34), "兵")
		"armor": return HanIconBadge.new("armor", sz, Color(0.48, 0.74, 0.88), "甲")
		"accessory": return HanIconBadge.new("jade", sz, Color(0.46, 0.84, 0.64), "佩")
		"passive": return HanIconBadge.new("passive", sz, Color(0.44, 0.78, 0.62), "心")
		"movement": return HanIconBadge.new("wind", sz, Color(0.50, 0.84, 0.90), "步")
		_: return HanIconBadge.new("scroll", sz, Color(0.86, 0.69, 0.36), "技")

func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := size * 0.5
	var r := s * 0.46
	var rect := Rect2(c - Vector2(r, r), Vector2(r * 2.0, r * 2.0))
	draw_rect(rect, bg_color, true)
	draw_rect(rect, accent_color, false, 2.0)
	# Inner classical bronze corner hairlines
	var ir := Rect2(rect.position + Vector2(3, 3), rect.size - Vector2(6, 6))
	draw_rect(ir, Color(accent_color.r, accent_color.g, accent_color.b, 0.34), false, 1.0)

	if item_texture != null:
		draw_texture_rect(item_texture, ir, false)
		return
	if icon_kind.begins_with("forge_"):
		var i := FORGE.find(icon_kind.trim_prefix("forge_"))
		draw_texture_rect_region(ATLAS,ir,Rect2((i%2)*320,floori(i*0.5)*320,320,320))
		return
	var sc := r * 0.62
	match icon_kind:
		"sword", "saber":
			draw_line(c + Vector2(-sc * 0.75, sc * 0.75), c + Vector2(sc * 0.75, -sc * 0.75), accent_color, 2.6)
			draw_line(c + Vector2(-sc * 0.55, sc * 0.15), c + Vector2(-sc * 0.15, sc * 0.55), Color(0.98, 0.88, 0.54), 2.4)
		"hammer":
			draw_line(c + Vector2(-sc * 0.7, sc * 0.7), c + Vector2(sc * 0.35, -sc * 0.35), Color(0.84, 0.68, 0.42), 2.4)
			draw_rect(Rect2(c + Vector2(0.0, -sc * 0.82), Vector2(sc * 0.82, sc * 0.56)), accent_color, true)
		"armor":
			var pts := PackedVector2Array([
				c + Vector2(0, -sc * 0.82),
				c + Vector2(sc * 0.72, -sc * 0.36),
				c + Vector2(sc * 0.56, sc * 0.52),
				c + Vector2(0, sc * 0.85),
				c + Vector2(-sc * 0.56, sc * 0.52),
				c + Vector2(-sc * 0.72, -sc * 0.36)
			])
			draw_colored_polygon(pts, Color(accent_color.r, accent_color.g, accent_color.b, 0.28))
			pts.append(pts[0])
			draw_polyline(pts, accent_color, 2.0)
		"jade":
			draw_arc(c, sc * 0.72, 0.0, TAU, 20, accent_color, 2.6)
			draw_circle(c, sc * 0.24, bg_color)
			draw_arc(c, sc * 0.24, 0.0, TAU, 14, Color(0.98, 0.90, 0.58), 1.4)
		"gourd":
			draw_circle(c + Vector2(0, sc * 0.26), sc * 0.48, Color(accent_color.r, accent_color.g, accent_color.b, 0.36))
			draw_arc(c + Vector2(0, sc * 0.26), sc * 0.48, 0.0, TAU, 16, accent_color, 2.0)
			draw_arc(c + Vector2(0, -sc * 0.34), sc * 0.28, 0.0, TAU, 14, accent_color, 2.0)
		"coin":
			draw_arc(c, sc * 0.74, 0.0, TAU, 20, accent_color, 2.4)
			draw_rect(Rect2(c - Vector2(sc * 0.24, sc * 0.24), Vector2(sc * 0.48, sc * 0.48)), accent_color, false, 1.8)
		"star":
			var spts := PackedVector2Array()
			for k in range(8):
				var ang := float(k) * PI * 0.25 - PI * 0.5
				var rad := sc * (0.86 if k % 2 == 0 else 0.34)
				spts.append(c + Vector2(cos(ang), sin(ang)) * rad)
			draw_colored_polygon(spts, Color(accent_color.r, accent_color.g, accent_color.b, 0.42))
			spts.append(spts[0])
			draw_polyline(spts, accent_color, 1.8)
		"fan":
			draw_arc(c + Vector2(0, sc * 0.45), sc * 0.92, -PI * 0.85, -PI * 0.15, 16, accent_color, 2.4)
			draw_line(c + Vector2(0, sc * 0.45), c + Vector2(-sc * 0.72, -sc * 0.30), accent_color, 1.8)
			draw_line(c + Vector2(0, sc * 0.45), c + Vector2(0, -sc * 0.46), accent_color, 1.6)
			draw_line(c + Vector2(0, sc * 0.45), c + Vector2(sc * 0.72, -sc * 0.30), accent_color, 1.8)
		"wind":
			draw_arc(c + Vector2(-sc * 0.15, -sc * 0.22), sc * 0.42, PI * 0.8, TAU, 12, accent_color, 2.0)
			draw_arc(c + Vector2(sc * 0.12, sc * 0.24), sc * 0.42, 0.0, PI * 1.15, 12, accent_color, 2.0)
		"aoe":
			draw_arc(c, sc * 0.74, 0.0, TAU, 18, accent_color, 2.0)
			draw_arc(c, sc * 0.36, 0.0, TAU, 14, Color(1.0, 0.86, 0.44), 2.0)
		"passive":
			var dpts := PackedVector2Array([c + Vector2(0, -sc * 0.78), c + Vector2(sc * 0.74, 0), c + Vector2(0, sc * 0.78), c + Vector2(-sc * 0.74, 0)])
			draw_colored_polygon(dpts, Color(accent_color.r, accent_color.g, accent_color.b, 0.30))
			dpts.append(dpts[0])
			draw_polyline(dpts, accent_color, 2.0)
		"tablet":
			draw_rect(Rect2(c - Vector2(sc * 0.42, sc * 0.78), Vector2(sc * 0.84, sc * 1.56)), Color(accent_color.r, accent_color.g, accent_color.b, 0.26), true)
			draw_rect(Rect2(c - Vector2(sc * 0.42, sc * 0.78), Vector2(sc * 0.84, sc * 1.56)), accent_color, false, 2.0)
		_:
			# Classical scroll
			draw_rect(Rect2(c - Vector2(sc * 0.62, sc * 0.52), Vector2(sc * 1.24, sc * 1.04)), Color(accent_color.r, accent_color.g, accent_color.b, 0.24), true)
			draw_rect(Rect2(c - Vector2(sc * 0.62, sc * 0.52), Vector2(sc * 1.24, sc * 1.04)), accent_color, false, 1.8)
			draw_line(c + Vector2(-sc * 0.34, -sc * 0.16), c + Vector2(sc * 0.34, -sc * 0.16), accent_color, 1.4)
			draw_line(c + Vector2(-sc * 0.34, sc * 0.16), c + Vector2(sc * 0.34, sc * 0.16), accent_color, 1.4)
