extends SceneTree

# Builds side-by-side WebP before/after visual comparison sheets (v1 SVG vs v2 @han_25d_town)
# from docs/screenshots_v1/ and docs/screenshots/.

const V1_DIR := "res://docs/screenshots_v1"
const V2_DIR := "res://docs/screenshots"

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	_make_pair("02_town_dialogue.webp", "02_town_dialogue.webp", "compare_town_v1_vs_v2.webp")
	_make_pair("03_tavern_dual_route.webp", "03_tavern_dual_route.webp", "compare_tavern_v1_vs_v2.webp")
	_make_pair("05_battle_timeline_preview.webp", "05_battle_timeline_preview.webp", "compare_battle_v1_vs_v2.webp")
	print("[COMPARE] Generated side-by-side v1 vs v2 WebP comparisons!")
	quit(0)

func _make_pair(f1: String, f2: String, out_name: String) -> void:
	var i1 := Image.new()
	var i2 := Image.new()
	if i1.load(V1_DIR + "/" + f1) != OK or i2.load(V2_DIR + "/" + f2) != OK:
		printerr("[COMPARE] Missing image pair: ", f1, " vs ", f2)
		return
	i1.convert(Image.FORMAT_RGBA8)
	i2.convert(Image.FORMAT_RGBA8)
	i1.resize(800, 450, Image.INTERPOLATE_LANCZOS)
	i2.resize(800, 450, Image.INTERPOLATE_LANCZOS)
	var out := Image.create(1624, 474, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.16, 0.12, 0.09, 1.0))
	out.blit_rect(i1, Rect2i(0, 0, 800, 450), Vector2i(8, 12))
	out.blit_rect(i2, Rect2i(0, 0, 800, 450), Vector2i(816, 12))
	out.save_webp(V2_DIR + "/" + out_name, false, 0.90)
	print("[COMPARE] Saved ", out_name)
