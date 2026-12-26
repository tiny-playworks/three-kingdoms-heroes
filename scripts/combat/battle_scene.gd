extends Node2D

# True 2:1 Isometric Diamond Tactical Grid (8x6) with Classic In-Scene Vertical Command Menu
# (Implements BATTLE_UI_DIRECTION.md: Top Timeline, In-Scene Vertical Main/Submenu, Bottom Status-Only!)

const GRID_W: int = 8
const GRID_H: int = 6
const ISO_ORIGIN := Vector2(675, 255)
const STEP_X := Vector2(50, 23)
const STEP_Y := Vector2(-50, 23)

@export var is_story_battle: bool = true

var astar: AStarGrid2D
var obstacles: Dictionary = {}
var units: Array[Dictionary] = []
var unit_nodes: Dictionary = {}

var current_unit: Dictionary = {}
var turn_start_cell: Vector2i = Vector2i.ZERO
var moved_steps_this_turn: int = 0
var reachable_cells: Dictionary = {}
var selected_skill_id: String = "basic_attack"
var hovered_cell: Vector2i = Vector2i(-1, -1)

# battle_phase: intro | player_input | animating | enemy_turn | victory | defeat | retreated
var battle_phase: String = "intro"
# input_mode: main_menu | submenu_skill | submenu_item | move_select | target_select
var input_mode: String = "main_menu"

var _ysort: Node2D
var _grid_overlay: Node2D
var _ui_layer: CanvasLayer
var _timeline_row: HBoxContainer
var _preview_lbl: Label
var _actor_portrait: TextureRect
var _actor_stats_lbl: Label
var _mode_hint_lbl: Label
var _log_box: RichTextLabel

# Classic In-Scene Vertical Command Menu + Secondary Submenu
var _cmd_menu_panel: PanelContainer
var _cmd_menu_vbox: VBoxContainer
var _cmd_buttons: Array[Button] = []
var _cmd_focus_idx: int = 0

var _submenu_panel: PanelContainer
var _submenu_title: Label
var _submenu_vbox: VBoxContainer
var _submenu_buttons: Array[Button] = []
var _submenu_focus_idx: int = 0

var _result_modal: PanelContainer
var _result_lbl: RichTextLabel
var _result_btn_box: HBoxContainer
var _dialogue: DialogueBox

func _ready() -> void:
	_setup_background_and_layers()
	_setup_grid()
	_spawn_units()
	_build_ui()
	_dialogue = DialogueBox.new()
	add_child(_dialogue)
	_dialogue.dialogue_finished.connect(_on_intro_finished)

	AudioManager.play_bgm("town_bgm")
	_play_route_intro()

func _setup_background_and_layers() -> void:
	var bg := Sprite2D.new()
	bg.texture = load("res://assets/art_han25d/scenes/gudu_iso_battleground.webp")
	bg.centered = false
	add_child(bg)

	_grid_overlay = Node2D.new()
	_grid_overlay.z_index = 2
	_grid_overlay.draw.connect(_draw_tactical_grid)
	add_child(_grid_overlay)

	_ysort = Node2D.new()
	_ysort.y_sort_enabled = true
	_ysort.z_index = 5
	add_child(_ysort)

func cell_to_screen(c: Vector2i) -> Vector2:
	return ISO_ORIGIN + STEP_X * float(c.x) + STEP_Y * float(c.y)

func screen_to_cell(pt: Vector2) -> Vector2i:
	var rel := pt - ISO_ORIGIN
	var u := rel.x / STEP_X.x
	var v := rel.y / STEP_X.y
	var gx := int(round((u + v) * 0.5))
	var gy := int(round((v - u) * 0.5))
	if gx < 0 or gy < 0 or gx >= GRID_W or gy >= GRID_H:
		return Vector2i(-1, -1)
	return Vector2i(gx, gy)

func _setup_grid() -> void:
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, GRID_W, GRID_H)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.update()

	obstacles = {
		Vector2i(3, 1): "boulder",
		Vector2i(4, 3): "palisade",
		Vector2i(3, 4): "boulder"
	}
	for cell in obstacles.keys():
		astar.set_point_solid(cell, true)
		var sp := Sprite2D.new()
		var kind := String(obstacles[cell])
		sp.texture = load("res://assets/art/props/boulder_tile.svg" if kind == "boulder" else "res://assets/art/props/palisade_tile.svg")
		sp.position = cell_to_screen(cell)
		sp.scale = Vector2(0.70, 0.70)
		sp.offset = Vector2(0, -32)
		sp.modulate = Color(0.88, 0.85, 0.78)
		_ysort.add_child(sp)

func _spawn_units() -> void:
	units.clear()
	var ally_spawns := [Vector2i(1, 3), Vector2i(1, 4), Vector2i(0, 4)]
	for i in range(GameState.party_order.size()):
		var cid := GameState.party_order[i]
		var m: Dictionary = GameState.party[cid]
		var eff := GameState.get_effective_stats(cid)
		var display_nm := GameState.get_protagonist_name() if cid == GameState.PROTAGONIST_ID else String(m["name"])
		var u := {
			"uid": cid,
			"char_id": cid,
			"name": display_nm,
			"team": "ally",
			"portrait": String(m["portrait"]),
			"sprite": String(m["sprite"]),
			"hp": int(eff["max_hp"]),
			"max_hp": int(eff["max_hp"]),
			"mp": int(eff["max_mp"]),
			"max_mp": int(eff["max_mp"]),
			"atk": int(eff["atk"]),
			"def": int(eff["def"]),
			"spd": int(eff["spd"]),
			"move": int(eff["move"]),
			"equipped_active": Array(m.get("equipped_active", [])).duplicate(),
			"equipped_passive": String(m.get("equipped_passive", "")),
			"cell": ally_spawns[mini(i, ally_spawns.size() - 1)],
			"alive": true,
			"slow_turns": 0,
			"atk_debuff": 0,
			"shaken": false
		}
		u["next_time"] = TimelineEngine.init_unit_clock(u)
		units.append(u)

	var is_diplomacy := GameState.route_choice == "diplomacy"
	var enemy_defs := [
		{"eid": "tiezhua_xiong", "uid": "enemy_boss", "cell": Vector2i(6, 2), "shaken": is_diplomacy},
		{"eid": "shield_bandit", "uid": "enemy_shield", "cell": Vector2i(5, 2), "shaken": false},
		{"eid": "blade_bandit", "uid": "enemy_blade", "cell": Vector2i(5, 4), "shaken": false}
	]
	if not is_diplomacy:
		enemy_defs.append({"eid": "forest_archer", "uid": "enemy_archer", "cell": Vector2i(7, 1), "shaken": false})

	for ed in enemy_defs:
		var tpl := DataRegistry.get_enemy_template(String(ed["eid"]))
		var bs: Dictionary = tpl.get("base_stats", {})
		var u := {
			"uid": String(ed["uid"]),
			"char_id": String(ed["eid"]),
			"name": String(tpl.get("name", ed["eid"])),
			"team": "enemy",
			"ai_role": String(tpl.get("ai_role", "melee")),
			"portrait": String(tpl.get("portrait", "")),
			"sprite": String(tpl.get("sprite", "")),
			"hp": int(bs.get("max_hp", 90)),
			"max_hp": int(bs.get("max_hp", 90)),
			"mp": int(bs.get("max_mp", 0)),
			"max_mp": int(bs.get("max_mp", 0)),
			"atk": int(bs.get("atk", 22)),
			"def": int(bs.get("def", 10)),
			"spd": int(bs.get("spd", 95)),
			"move": int(bs.get("move", 3)),
			"skills": Array(tpl.get("skills", [])).duplicate(),
			"cell": Vector2i(ed["cell"]),
			"alive": true,
			"slow_turns": 0,
			"atk_debuff": 0,
			"shaken": bool(ed["shaken"])
		}
		u["next_time"] = TimelineEngine.init_unit_clock(u)
		units.append(u)

	for u in units:
		_create_unit_visual(u)

func _create_unit_visual(u: Dictionary) -> void:
	var holder := Node2D.new()
	holder.position = cell_to_screen(u["cell"])
	_ysort.add_child(holder)

	var dsprite := DirectionalSprite2D.new()
	dsprite.name = "DirSprite"
	holder.add_child(dsprite)
	dsprite.setup_character(String(u.get("char_id", "")), String(u["sprite"]), 0.45)
	dsprite.set_direction("SE" if String(u["team"]) == "ally" else "SW")

	var bar_bg := ColorRect.new()
	bar_bg.name = "HpBg"
	bar_bg.position = Vector2(-26, 6)
	bar_bg.size = Vector2(52, 6)
	bar_bg.color = Color(0.14, 0.09, 0.06, 0.90)
	holder.add_child(bar_bg)

	var bar_fg := ColorRect.new()
	bar_fg.name = "HpFg"
	bar_fg.position = Vector2(-25, 7)
	bar_fg.size = Vector2(50, 4)
	bar_fg.color = Color(0.28, 0.78, 0.42) if String(u["team"]) == "ally" else Color(0.86, 0.28, 0.22)
	holder.add_child(bar_fg)

	var nl := Label.new()
	nl.name = "NameLbl"
	nl.text = String(u["name"]) + (" [惊]" if bool(u.get("shaken", false)) else "")
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.position = Vector2(-58, -116 if dsprite.asset_tier == "real_han25d" else -102)
	nl.size = Vector2(116, 20)
	nl.add_theme_font_override("font", UITheme.get_body_font())
	nl.add_theme_font_size_override("font_size", 13)
	nl.add_theme_color_override("font_color", Color(0.96, 0.98, 0.86) if String(u["team"]) == "ally" else Color(1.0, 0.82, 0.74))
	nl.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.04, 0.95))
	nl.add_theme_constant_override("outline_size", 3)
	holder.add_child(nl)

	unit_nodes[String(u["uid"])] = holder

func _face_unit_toward(u: Dictionary, target_pos: Vector2) -> void:
	var uid := String(u["uid"])
	if not unit_nodes.has(uid):
		return
	var holder: Node2D = unit_nodes[uid]
	var ds: DirectionalSprite2D = holder.get_node("DirSprite")
	var diff := target_pos - holder.position
	if diff.length_squared() > 1.0:
		ds.set_facing_vector(diff)

func _refresh_unit_visual(u: Dictionary) -> void:
	var uid := String(u["uid"])
	if not unit_nodes.has(uid):
		return
	var holder: Node2D = unit_nodes[uid]
	if not bool(u["alive"]):
		holder.visible = false
		return
	holder.visible = true
	var bar_fg: ColorRect = holder.get_node("HpFg")
	var ratio := clampf(float(u["hp"]) / maxf(1.0, float(u["max_hp"])), 0.0, 1.0)
	bar_fg.size.x = 50.0 * ratio
	var nl: Label = holder.get_node("NameLbl")
	var tags := ""
	if bool(u.get("shaken", false)): tags += "[惊]"
	if int(u.get("slow_turns", 0)) > 0: tags += "[缓]"
	if int(u.get("atk_debuff", 0)) > 0: tags += "[弱]"
	nl.text = String(u["name"]) + (" " + tags if tags != "" else "")

func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 15
	add_child(_ui_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.get_game_theme()
	_ui_layer.add_child(root)

	# TOP-LEFT SLIM BATTLE BANNER
	var banner := PanelContainer.new()
	banner.position = Vector2(16, 10)
	banner.size = Vector2(396, 62)
	banner.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.20, 0.14, 0.09, 0.90), Color(0.84, 0.68, 0.38), 2, 6))
	root.add_child(banner)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 2)
	banner.add_child(bv)
	var bt := Label.new()
	bt.text = "古渡枯林 · 斜视时序战棋"
	bt.add_theme_font_override("font", UITheme.get_title_font())
	bt.add_theme_font_size_override("font_size", 19)
	bt.add_theme_color_override("font_color", Color(0.98, 0.88, 0.58))
	bv.add_child(bt)
	var bs := Label.new()
	bs.text = "路线：%s" % ("智计诱敌（弓手已溃 · 匪首惊疑减速）" if GameState.route_choice == "diplomacy" else "侠勇突阵（满编4敌强攻 · 夺虎贲铁腕）")
	bs.add_theme_font_size_override("font_size", 12)
	bs.add_theme_color_override("font_color", Color(0.92, 0.86, 0.72))
	bv.add_child(bs)

	# TOP-RIGHT 8-SLOT TIMELINE QUEUE
	var tl_panel := PanelContainer.new()
	tl_panel.position = Vector2(436, 10)
	tl_panel.size = Vector2(828, 108)
	tl_panel.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.18, 0.12, 0.08, 0.92), Color(0.88, 0.70, 0.38), 2, 6))
	root.add_child(tl_panel)

	var tl_v := VBoxContainer.new()
	tl_v.add_theme_constant_override("separation", 4)
	tl_panel.add_child(tl_v)

	var tl_head := HBoxContainer.new()
	tl_v.add_child(tl_head)
	var tl_title := Label.new()
	tl_title.text = "行动时序（速快频高 · 耗时推后）"
	tl_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl_title.add_theme_font_size_override("font_size", 13)
	tl_title.add_theme_color_override("font_color", Color(0.97, 0.86, 0.56))
	tl_head.add_child(tl_title)

	_preview_lbl = Label.new()
	_preview_lbl.text = "当前：准备开战"
	_preview_lbl.add_theme_font_size_override("font_size", 13)
	_preview_lbl.add_theme_color_override("font_color", Color(0.68, 0.96, 0.78))
	tl_head.add_child(_preview_lbl)

	_timeline_row = HBoxContainer.new()
	_timeline_row.add_theme_constant_override("separation", 6)
	tl_v.add_child(_timeline_row)

	# IN-SCENE FLOATING VERTICAL MAIN COMMAND MENU (Classic Tactical RPG, zero battlefield occlusion!)
	_cmd_menu_panel = PanelContainer.new()
	_cmd_menu_panel.size = Vector2(204, 262)
	_cmd_menu_panel.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.19, 0.13, 0.08, 0.95), Color(0.90, 0.73, 0.40), 2, 7))
	_cmd_menu_panel.visible = false
	root.add_child(_cmd_menu_panel)

	_cmd_menu_vbox = VBoxContainer.new()
	_cmd_menu_vbox.add_theme_constant_override("separation", 5)
	_cmd_menu_panel.add_child(_cmd_menu_vbox)

	# IN-SCENE SECONDARY VERTICAL SUBMENU (Skills or Items)
	_submenu_panel = PanelContainer.new()
	_submenu_panel.size = Vector2(262, 232)
	_submenu_panel.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.95, 0.90, 0.79, 0.97), Color(0.45, 0.25, 0.12), 3, 7))
	_submenu_panel.visible = false
	root.add_child(_submenu_panel)

	var sub_outer := VBoxContainer.new()
	sub_outer.add_theme_constant_override("separation", 6)
	_submenu_panel.add_child(sub_outer)

	_submenu_title = Label.new()
	_submenu_title.add_theme_font_override("font", UITheme.get_title_font())
	_submenu_title.add_theme_font_size_override("font_size", 17)
	_submenu_title.add_theme_color_override("font_color", Color(0.46, 0.16, 0.10))
	sub_outer.add_child(_submenu_title)

	_submenu_vbox = VBoxContainer.new()
	_submenu_vbox.add_theme_constant_override("separation", 5)
	sub_outer.add_child(_submenu_vbox)

	# BOTTOM STATUS-ONLY BAR (NO horizontal Pokemon-style skill bar!)
	var dock := PanelContainer.new()
	dock.position = Vector2(18, 602)
	dock.size = Vector2(1244, 106)
	dock.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.95, 0.90, 0.79, 0.95), Color(0.42, 0.25, 0.12), 3, 8))
	root.add_child(dock)

	var dh := HBoxContainer.new()
	dh.add_theme_constant_override("separation", 14)
	dock.add_child(dh)

	_actor_portrait = TextureRect.new()
	_actor_portrait.custom_minimum_size = Vector2(82, 82)
	_actor_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_actor_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dh.add_child(_actor_portrait)

	_actor_stats_lbl = Label.new()
	_actor_stats_lbl.custom_minimum_size = Vector2(260, 0)
	_actor_stats_lbl.add_theme_font_size_override("font_size", 14)
	dh.add_child(_actor_stats_lbl)

	var mid_hint_box := VBoxContainer.new()
	mid_hint_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_hint_box.alignment = BoxContainer.ALIGNMENT_CENTER
	dh.add_child(mid_hint_box)

	_mode_hint_lbl = Label.new()
	_mode_hint_lbl.text = "画面内竖向指令菜单：↑↓/鼠标选择 · 回车/左键确认 · Esc/右键返回"
	_mode_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mode_hint_lbl.add_theme_font_size_override("font_size", 15)
	_mode_hint_lbl.add_theme_color_override("font_color", Color(0.38, 0.20, 0.10))
	mid_hint_box.add_child(_mode_hint_lbl)

	var log_frame := PanelContainer.new()
	log_frame.custom_minimum_size = Vector2(430, 0)
	log_frame.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.21, 0.14, 0.09, 0.92), Color(0.75, 0.58, 0.32), 2, 5))
	dh.add_child(log_frame)

	_log_box = RichTextLabel.new()
	_log_box.scroll_following = true
	_log_box.add_theme_font_override("normal_font", UITheme.get_body_font())
	_log_box.add_theme_font_size_override("normal_font_size", 13)
	_log_box.add_theme_color_override("default_color", Color(0.95, 0.90, 0.78))
	log_frame.add_child(_log_box)

	# Victory / Defeat Scroll Modal
	_result_modal = PanelContainer.new()
	_result_modal.position = Vector2(300, 148)
	_result_modal.size = Vector2(680, 390)
	_result_modal.add_theme_stylebox_override("panel", UITheme.make_scroll_panel(Color(0.96, 0.91, 0.80, 0.98), Color(0.52, 0.22, 0.12), 4, 10))
	_result_modal.visible = false
	root.add_child(_result_modal)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 12)
	_result_modal.add_child(rv)

	_result_lbl = RichTextLabel.new()
	_result_lbl.bbcode_enabled = true
	_result_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_result_lbl.add_theme_font_override("normal_font", UITheme.get_body_font())
	_result_lbl.add_theme_font_size_override("normal_font_size", 19)
	_result_lbl.add_theme_color_override("default_color", Color(0.22, 0.13, 0.08))
	rv.add_child(_result_lbl)

	_result_btn_box = HBoxContainer.new()
	_result_btn_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_result_btn_box.add_theme_constant_override("separation", 16)
	rv.add_child(_result_btn_box)

func _add_log(msg: String) -> void:
	_log_box.append_text("・" + GameState.format_text(msg) + "\n")

func _play_route_intro() -> void:
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	var p_xu := "res://assets/art_han25d/portraits/xu_chu.webp"
	var p_boss := "res://assets/art/portraits/bandit_boss.svg"
	if GameState.route_choice == "diplomacy":
		var prop_text := "盐铁密账与陈年药酒" if (GameState.has_item("salt_ledger") and GameState.has_item("aged_herbal_wine")) else ("盐铁密账" if GameState.has_item("salt_ledger") else ("陈年药酒" if GameState.has_item("aged_herbal_wine") else "黑风寨私贩官盐的底细"))
		_dialogue.start_dialogue([
			{"speaker": "{player_name}", "title": "古渡智辩", "portrait": p_lin,
			 "text": "铁爪熊！你冒充官兵截留救荒粮车，却不知你私通劣吏的" + prop_text + "早已落入我手！识相的立刻放了乡亲！"},
			{"speaker": "铁爪熊", "title": "黑风寨头目", "portrait": p_boss,
			 "text": "什……什么？！外头放哨的弓手怎么先溜了？！哼，少拿假账唬我，抄家伙上，别让这小子走脱！"},
			{"speaker": "许褚", "title": "谯郡虎痴", "portrait": p_xu,
			 "text": "哈哈，{player_name}兄弟这番攻心计真灵！贼众少了埋伏弓手，连那匪首也慌了神（速度下降）！快抢先手拿下他们！"}
		])
		_add_log("【智计诱敌生效】枯林弓手临阵溃逃，铁爪熊陷入「惊疑」（速度 -18%）。")
	else:
		_dialogue.start_dialogue([
			{"speaker": "铁爪熊", "title": "黑风寨头目", "portrait": p_boss,
			 "text": "好大的狗胆！那个背铜锤的大汉居然真敢带帮手硬闯古渡口？弓手、盾匪全员列阵，把他们剁成肉泥！"},
			{"speaker": "许褚", "title": "谯郡虎痴", "portrait": p_xu,
			 "text": "乡亲们退后！{player_name}兄弟，这帮满编贼寇正好拿来试锤，看我一招「虎痴裂地」打乱那匪首的阵脚！"}
		])
		_add_log("【侠勇突阵】黑风寨全员 4 名匪寇列阵迎战，胜后可缴获【虎贲铁腕】！")

func _on_intro_finished() -> void:
	_advance_to_next_turn()

func _advance_to_next_turn() -> void:
	if _check_battle_end():
		return
	current_unit = TimelineEngine.pick_next_actor(units)
	if current_unit.is_empty():
		return
	turn_start_cell = current_unit["cell"]
	moved_steps_this_turn = 0
	selected_skill_id = "basic_attack"
	_hide_action_menus()

	if String(current_unit["team"]) == "ally":
		battle_phase = "player_input"
		_compute_reachable_cells(current_unit)
		_refresh_status_strip()
		_open_main_menu()
		_update_timeline_ui(0, 95, true, "普通攻击")
		_add_log("轮到【%s】行动（速 %d）。" % [current_unit["name"], int(round(TimelineEngine.get_effective_speed(current_unit)))])
		_redraw_grid()
	else:
		battle_phase = "enemy_turn"
		reachable_cells.clear()
		_refresh_status_strip()
		_mode_hint_lbl.text = "敌军正在调度阵势……"
		_update_timeline_ui(0, 95, false)
		_redraw_grid()
		_run_enemy_turn()

func _compute_reachable_cells(actor: Dictionary) -> void:
	reachable_cells.clear()
	var occupied: Dictionary = {}
	for u in units:
		if bool(u["alive"]) and u["uid"] != actor["uid"]:
			occupied[u["cell"]] = true
	var start: Vector2i = actor["cell"]
	var max_m: int = int(actor["move"])
	reachable_cells[start] = 0
	var frontier: Array[Vector2i] = [start]
	while not frontier.is_empty():
		var cur: Vector2i = frontier.pop_front()
		var d: int = int(reachable_cells[cur])
		if d >= max_m:
			continue
		for step in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt: Vector2i = cur + step
			if nxt.x < 0 or nxt.y < 0 or nxt.x >= GRID_W or nxt.y >= GRID_H:
				continue
			if astar.is_point_solid(nxt) or occupied.has(nxt):
				continue
			if not reachable_cells.has(nxt):
				reachable_cells[nxt] = d + 1
				frontier.append(nxt)

func _refresh_status_strip() -> void:
	if current_unit.is_empty():
		return
	if ResourceLoader.exists(String(current_unit["portrait"])):
		_actor_portrait.texture = load(String(current_unit["portrait"]))
	var eff_spd := int(round(TimelineEngine.get_effective_speed(current_unit)))
	var pass_name := "无"
	if String(current_unit.get("equipped_passive", "")) != "":
		pass_name = String(DataRegistry.get_skill(String(current_unit["equipped_passive"])).get("name", "无"))
	var status_str := "正常"
	if int(current_unit.get("slow_turns", 0)) > 0:
		status_str = "缓行(%d)" % int(current_unit["slow_turns"])
	elif int(current_unit.get("atk_debuff", 0)) > 0:
		status_str = "威慑降攻"
	_actor_stats_lbl.text = "%s   [状态：%s]\n气血 %d/%d   内力 %d/%d\n攻 %d  防 %d  速 %d  移 %d\n被动：%s" % [
		current_unit["name"], status_str,
		current_unit["hp"], current_unit["max_hp"],
		current_unit["mp"], current_unit["max_mp"],
		current_unit["atk"], current_unit["def"], eff_spd, current_unit["move"], pass_name
	]

func _hide_action_menus() -> void:
	if _cmd_menu_panel:
		_cmd_menu_panel.visible = false
	if _submenu_panel:
		_submenu_panel.visible = false

func _position_vertical_menu() -> void:
	if current_unit.is_empty():
		return
	var u_pos := cell_to_screen(current_unit["cell"])
	# Anchor cleanly in non-occluding left battlefield margin (or right margin if active unit stands far left!)
	var mx := 20.0 if u_pos.x > 360.0 else 1054.0
	var my := clampf(u_pos.y - 110.0, 155.0, 310.0)
	_cmd_menu_panel.position = Vector2(mx, my)

func _open_main_menu() -> void:
	input_mode = "main_menu"
	_submenu_panel.visible = false
	for c in _cmd_menu_vbox.get_children():
		c.queue_free()
	_cmd_buttons.clear()

	var hdr := Label.new()
	hdr.text = "◆ %s 行动" % String(current_unit["name"])
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_override("font", UITheme.get_title_font())
	hdr.add_theme_font_size_override("font_size", 17)
	hdr.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56))
	_cmd_menu_vbox.add_child(hdr)

	# 1. 移动 / 撤回移动
	var b_move := Button.new()
	b_move.text = "1. 撤回移动" if moved_steps_this_turn > 0 else "1. 移  动"
	b_move.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b_move.pressed.connect(func():
		AudioManager.play_sfx("click")
		if moved_steps_this_turn > 0:
			_undo_move()
		else:
			_enter_move_select()
	)
	_cmd_menu_vbox.add_child(b_move)
	_cmd_buttons.append(b_move)

	# 2. 攻击 / 技能 ▸
	var b_atk := Button.new()
	b_atk.text = "2. 攻击 / 技能 ▸"
	b_atk.alignment = HORIZONTAL_ALIGNMENT_LEFT
	UITheme.style_crimson_button(b_atk)
	b_atk.mouse_entered.connect(func(): _update_timeline_ui(moved_steps_this_turn, 95, true, "攻击/技能"))
	b_atk.pressed.connect(func():
		AudioManager.play_sfx("click")
		_open_skill_submenu()
	)
	_cmd_menu_vbox.add_child(b_atk)
	_cmd_buttons.append(b_atk)

	# 3. 道具 ▸
	var b_item := Button.new()
	var balm_cnt := GameState.get_item_count("jinchuang_balm")
	b_item.text = "3. 道  具 (%d) ▸" % balm_cnt
	b_item.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b_item.mouse_entered.connect(func(): _update_timeline_ui(moved_steps_this_turn, 78, true, "道具"))
	b_item.pressed.connect(func():
		AudioManager.play_sfx("click")
		_open_item_submenu()
	)
	_cmd_menu_vbox.add_child(b_item)
	_cmd_buttons.append(b_item)

	# 4. 待机 (Delay 58)
	var b_wait := Button.new()
	b_wait.text = "4. 待  机（耗58）"
	b_wait.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b_wait.mouse_entered.connect(func(): _update_timeline_ui(moved_steps_this_turn, 58, true, "待机"))
	b_wait.pressed.connect(func():
		AudioManager.play_sfx("click")
		_execute_player_action("rest_wait", current_unit["cell"])
	)
	_cmd_menu_vbox.add_child(b_wait)
	_cmd_buttons.append(b_wait)

	# 5. 休息 (Delay 118, +12% HP & +18 MP — distinct from 待机!)
	var b_rest := Button.new()
	b_rest.text = "5. 休  息（回血蓝·耗118）"
	b_rest.alignment = HORIZONTAL_ALIGNMENT_LEFT
	UITheme.style_jade_button(b_rest)
	b_rest.mouse_entered.connect(func(): _update_timeline_ui(moved_steps_this_turn, 118, true, "休息"))
	b_rest.pressed.connect(func():
		AudioManager.play_sfx("click")
		_execute_player_action("combat_rest", current_unit["cell"])
	)
	_cmd_menu_vbox.add_child(b_rest)
	_cmd_buttons.append(b_rest)

	# 6. 撤退 (Disabled with clear reason in story battles!)
	var b_retreat := Button.new()
	b_retreat.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if is_story_battle:
		b_retreat.text = "6. 撤退（剧情战禁用）"
		b_retreat.disabled = true
		b_retreat.tooltip_text = "乡亲与粮车仍在黑风寨手中，本场剧情战不可撤退。"
	else:
		b_retreat.text = "6. 撤  退（脱离战斗）"
		b_retreat.pressed.connect(func():
			AudioManager.play_sfx("click")
			_execute_retreat()
		)
	_cmd_menu_vbox.add_child(b_retreat)
	_cmd_buttons.append(b_retreat)

	_position_vertical_menu()
	_cmd_menu_panel.visible = true
	_cmd_focus_idx = 0
	_mode_hint_lbl.text = "主指令：↑↓/鼠标选择，回车/左键确认；移动后将自动返回本菜单继续出招。"
	_redraw_grid()

func _position_submenu() -> void:
	var sx := _cmd_menu_panel.position.x + _cmd_menu_panel.size.x + 10.0
	if sx + _submenu_panel.size.x > 1260.0:
		sx = _cmd_menu_panel.position.x - _submenu_panel.size.x - 10.0
	var sy := clampf(_cmd_menu_panel.position.y, 126.0, 355.0)
	_submenu_panel.position = Vector2(sx, sy)

func _open_skill_submenu() -> void:
	input_mode = "submenu_skill"
	_submenu_title.text = "攻击 / 已装配技能（右键或 Esc 返回）"
	for c in _submenu_vbox.get_children():
		c.queue_free()
	_submenu_buttons.clear()

	var skill_list: Array[String] = ["basic_attack"]
	for sid in current_unit.get("equipped_active", []):
		skill_list.append(String(sid))

	for sid in skill_list:
		var sk := DataRegistry.get_skill(sid)
		if sk.is_empty():
			continue
		var mp_cost := int(sk.get("mp_cost", 0))
		var delay_v := int(sk.get("delay", 95))
		var rng := int(sk.get("range", 1))
		var aoe := int(sk.get("aoe_radius", 0))
		var rng_str := "周%d格" % aoe if aoe > 0 else "射程%d" % rng
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "%s  ｜ 蓝%d · 耗%d · %s" % [sk.get("name", sid), mp_cost, delay_v, rng_str]
		btn.tooltip_text = String(sk.get("description", ""))
		btn.disabled = int(current_unit["mp"]) < mp_cost
		btn.add_theme_font_size_override("font_size", 14)
		btn.mouse_entered.connect(func():
			selected_skill_id = sid
			_update_timeline_ui(moved_steps_this_turn, delay_v, true, String(sk.get("name", sid)))
			_redraw_grid()
		)
		btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			selected_skill_id = sid
			if String(sk.get("target_type", "")) == "self_aoe":
				_execute_player_action(sid, current_unit["cell"])
			else:
				_enter_target_select(sid)
		)
		_submenu_vbox.add_child(btn)
		_submenu_buttons.append(btn)

	_position_submenu()
	_submenu_panel.visible = true
	_submenu_focus_idx = 0
	_mode_hint_lbl.text = "二级招式单：仅列普攻与已装配技能，悬停即时预览顶部时序排位，Esc/右键返回。"

func _open_item_submenu() -> void:
	input_mode = "submenu_item"
	_submenu_title.text = "随身可用道具（右键或 Esc 返回）"
	for c in _submenu_vbox.get_children():
		c.queue_free()
	_submenu_buttons.clear()

	var balm_cnt := GameState.get_item_count("jinchuang_balm")
	if balm_cnt > 0:
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "金疮药 ×%d  ｜ 恢复65气血 · 耗78" % balm_cnt
		btn.add_theme_font_size_override("font_size", 14)
		UITheme.style_jade_button(btn)
		btn.mouse_entered.connect(func(): _update_timeline_ui(moved_steps_this_turn, 78, true, "金疮药"))
		btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			_use_balm_on_self()
		)
		_submenu_vbox.add_child(btn)
		_submenu_buttons.append(btn)
	else:
		var empty_l := Label.new()
		empty_l.text = "行囊中暂无战中可用道具。"
		_submenu_vbox.add_child(empty_l)

	_position_submenu()
	_submenu_panel.visible = true
	_submenu_focus_idx = 0
	_mode_hint_lbl.text = "二级道具单：使用后消耗对应时序，Esc/右键返回主菜单。"

func _enter_move_select() -> void:
	input_mode = "move_select"
	_hide_action_menus()
	_mode_hint_lbl.text = "移动选格：左键点击蓝绿可达格移动（每格 +12 耗时）；右键或 Esc 返回主指令菜单。"
	_redraw_grid()

func _enter_target_select(skill_id: String) -> void:
	input_mode = "target_select"
	selected_skill_id = skill_id
	_hide_action_menus()
	var sk := DataRegistry.get_skill(skill_id)
	_update_timeline_ui(moved_steps_this_turn, int(sk.get("delay", 95)), true, String(sk.get("name", skill_id)))
	_mode_hint_lbl.text = "施放【%s】：左键点击红格内目标发动；右键或 Esc 返回招式列表。" % String(sk.get("name", skill_id))
	_redraw_grid()

func _undo_move() -> void:
	current_unit["cell"] = turn_start_cell
	unit_nodes[current_unit["uid"]].position = cell_to_screen(turn_start_cell)
	moved_steps_this_turn = 0
	_open_main_menu()
	_update_timeline_ui(0, 95, true, "普通攻击")

func _execute_retreat() -> void:
	if is_story_battle:
		return
	battle_phase = "retreated"
	_hide_action_menus()
	_add_log("全队有序撤离战场，返回槐荫镇。")
	GameState.heal_party_full()
	SceneRouter.go_to("huaiyin_town", Vector2(1180, 770))

func _update_timeline_ui(preview_steps: int, preview_delay: int, show_preview: bool = true, action_name: String = "") -> void:
	for c in _timeline_row.get_children():
		c.queue_free()

	var queue: Array[Dictionary]
	var highlight_rank := -1
	if show_preview and not current_unit.is_empty() and battle_phase == "player_input":
		var prev := TimelineEngine.preview_after_action(units, String(current_unit["uid"]), preview_steps, preview_delay, {}, 8)
		queue = prev["queue"]
		highlight_rank = int(prev["next_rank"])
		var an := action_name if action_name != "" else String(DataRegistry.get_skill(selected_skill_id).get("name", "普攻"))
		var rank_str := "第 %d 位" % highlight_rank if highlight_rank <= 8 else "8 位之后"
		_preview_lbl.text = "预告【%s】：移%d格(+%d) + 招式%d = 耗时%d → 下次排 %s" % [
			an, preview_steps, preview_steps * TimelineEngine.MOVE_STEP_COST, preview_delay, int(prev["total_cost"]), rank_str
		]
	else:
		queue = TimelineEngine.build_upcoming_queue(units, 8)
		_preview_lbl.text = "行动中：%s" % String(current_unit.get("name", ""))

	for idx in range(queue.size()):
		var item := queue[idx]
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(92, 68)
		var is_ally := String(item["team"]) == "ally"
		var is_predicted := (idx + 1 == highlight_rank and String(item["uid"]) == String(current_unit.get("uid", "")))
		var border_col := Color(1.0, 0.88, 0.30) if is_predicted else (Color(0.32, 0.78, 0.62) if is_ally else Color(0.86, 0.34, 0.28))
		var bg_col := Color(0.36, 0.28, 0.12) if is_predicted else Color(0.24, 0.17, 0.12)
		card.add_theme_stylebox_override("panel", UITheme.make_wood_panel(bg_col, border_col, 3 if is_predicted else 2, 5))
		_timeline_row.add_child(card)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 2)
		card.add_child(vb)

		var top_h := HBoxContainer.new()
		vb.add_child(top_h)
		var pic := TextureRect.new()
		pic.custom_minimum_size = Vector2(34, 34)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if ResourceLoader.exists(String(item["portrait"])):
			pic.texture = load(String(item["portrait"]))
		top_h.add_child(pic)

		var r_lbl := Label.new()
		r_lbl.text = "#%d\n速%d" % [idx + 1, int(item["eff_spd"])]
		r_lbl.add_theme_font_size_override("font_size", 11)
		r_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.66) if is_predicted else Color(0.92, 0.88, 0.78))
		top_h.add_child(r_lbl)

		var n_lbl := Label.new()
		n_lbl.text = ("★" if is_predicted else "") + String(item["name"]).left(4)
		n_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n_lbl.add_theme_font_size_override("font_size", 11)
		n_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84))
		vb.add_child(n_lbl)

func _unhandled_input(event: InputEvent) -> void:
	if battle_phase != "player_input" or _dialogue.is_open():
		return

	# Right-Click or Esc cancels current sub-mode / returns up one menu level
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT) or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE):
		if input_mode == "target_select":
			AudioManager.play_sfx("click")
			_open_main_menu()
			_open_skill_submenu()
			get_viewport().set_input_as_handled()
		elif input_mode == "submenu_skill" or input_mode == "submenu_item" or input_mode == "move_select":
			AudioManager.play_sfx("click")
			_open_main_menu()
			get_viewport().set_input_as_handled()
		return

	# Keyboard vertical menu navigation
	if event is InputEventKey and event.pressed and not event.echo:
		if input_mode == "main_menu" and not _cmd_buttons.is_empty():
			if event.keycode == KEY_DOWN or event.keycode == KEY_S:
				_cmd_focus_idx = (_cmd_focus_idx + 1) % _cmd_buttons.size()
				_cmd_buttons[_cmd_focus_idx].grab_focus()
				get_viewport().set_input_as_handled()
			elif event.keycode == KEY_UP or event.keycode == KEY_W:
				_cmd_focus_idx = (_cmd_focus_idx - 1 + _cmd_buttons.size()) % _cmd_buttons.size()
				_cmd_buttons[_cmd_focus_idx].grab_focus()
				get_viewport().set_input_as_handled()
			elif event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
				if not _cmd_buttons[_cmd_focus_idx].disabled:
					_cmd_buttons[_cmd_focus_idx].pressed.emit()
				get_viewport().set_input_as_handled()
			return
		elif (input_mode == "submenu_skill" or input_mode == "submenu_item") and not _submenu_buttons.is_empty():
			if event.keycode == KEY_DOWN or event.keycode == KEY_S:
				_submenu_focus_idx = (_submenu_focus_idx + 1) % _submenu_buttons.size()
				_submenu_buttons[_submenu_focus_idx].grab_focus()
				get_viewport().set_input_as_handled()
			elif event.keycode == KEY_UP or event.keycode == KEY_W:
				_submenu_focus_idx = (_submenu_focus_idx - 1 + _submenu_buttons.size()) % _submenu_buttons.size()
				_submenu_buttons[_submenu_focus_idx].grab_focus()
				get_viewport().set_input_as_handled()
			elif event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
				if not _submenu_buttons[_submenu_focus_idx].disabled:
					_submenu_buttons[_submenu_focus_idx].pressed.emit()
				get_viewport().set_input_as_handled()
			return

	# Battlefield Mouse Hover & Click in move_select / target_select
	if event is InputEventMouseMotion:
		var c := screen_to_cell(get_global_mouse_position())
		if c != hovered_cell:
			hovered_cell = c
			if input_mode == "move_select" and reachable_cells.has(c):
				_update_timeline_ui(int(reachable_cells[c]), 95, true, "移动后出招")
			_redraw_grid()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var c := screen_to_cell(get_global_mouse_position())
		if c.x < 0:
			return
		if input_mode == "move_select":
			if moved_steps_this_turn == 0 and reachable_cells.has(c) and c != current_unit["cell"] and _get_unit_at_cell(c).is_empty():
				_move_unit_visual(current_unit, c, int(reachable_cells[c]))
		elif input_mode == "target_select":
			var sk := DataRegistry.get_skill(selected_skill_id)
			var rng := int(sk.get("range", 1))
			var ttype := String(sk.get("target_type", "enemy"))
			var target_u := _get_unit_at_cell(c)
			if not target_u.is_empty():
				var d := BattleAI.manhattan(current_unit["cell"], c)
				var valid_team := (ttype == "enemy" and String(target_u["team"]) == "enemy") or (ttype == "ally" and String(target_u["team"]) == "ally")
				if valid_team and d <= rng:
					_execute_player_action(selected_skill_id, c)

func _get_unit_at_cell(c: Vector2i) -> Dictionary:
	for u in units:
		if bool(u["alive"]) and Vector2i(u["cell"]) == c:
			return u
	return {}

func _move_unit_visual(u: Dictionary, dest: Vector2i, steps: int) -> void:
	battle_phase = "animating"
	_hide_action_menus()
	u["cell"] = dest
	if u["uid"] == current_unit["uid"] and String(u["team"]) == "ally":
		moved_steps_this_turn = steps
	var node: Node2D = unit_nodes[String(u["uid"])]
	var ds: DirectionalSprite2D = node.get_node("DirSprite")
	var dest_pt := cell_to_screen(dest)
	_face_unit_toward(u, dest_pt)
	ds.set_anim_state("walk")
	var tw := create_tween()
	tw.tween_property(node, "position", dest_pt, 0.24).set_trans(Tween.TRANS_SINE)
	await tw.finished
	ds.set_anim_state("idle")
	if String(u["team"]) == "ally":
		battle_phase = "player_input"
		_open_main_menu()
		_update_timeline_ui(moved_steps_this_turn, 95, true, "移动后出招")

func _use_balm_on_self() -> void:
	if not GameState.remove_item("jinchuang_balm", 1):
		return
	battle_phase = "animating"
	_hide_action_menus()
	var heal := 65
	current_unit["hp"] = mini(int(current_unit["max_hp"]), int(current_unit["hp"]) + heal)
	_refresh_unit_visual(current_unit)
	_spawn_floating_text(cell_to_screen(current_unit["cell"]) - Vector2(0, 80), "+%d 气血" % heal, Color(0.45, 0.98, 0.56))
	_add_log("%s 使用金疮药恢复 %d 点气血。" % [current_unit["name"], heal])
	current_unit["next_time"] += TimelineEngine.compute_time_delta(current_unit, moved_steps_this_turn, 78)
	await get_tree().create_timer(0.30).timeout
	_advance_to_next_turn()

func _execute_player_action(skill_id: String, target_cell: Vector2i) -> void:
	battle_phase = "animating"
	_hide_action_menus()
	var sk := DataRegistry.get_skill(skill_id)
	var mp_cost := int(sk.get("mp_cost", 0))
	var delay_v := int(sk.get("delay", 95))
	current_unit["mp"] = maxi(0, int(current_unit["mp"]) - mp_cost)

	await _apply_skill_effect(current_unit, sk, target_cell)

	current_unit["next_time"] += TimelineEngine.compute_time_delta(current_unit, moved_steps_this_turn, delay_v)
	if int(current_unit.get("slow_turns", 0)) > 0:
		current_unit["slow_turns"] -= 1
	_refresh_unit_visual(current_unit)
	await get_tree().create_timer(0.28).timeout
	_advance_to_next_turn()

func _run_enemy_turn() -> void:
	await get_tree().create_timer(0.26).timeout
	var plan := BattleAI.choose_action(current_unit, units, astar, Vector2i(GRID_W, GRID_H))
	var dest: Vector2i = plan["dest"]
	var steps: int = int(plan["steps"])
	var sid: String = String(plan["skill_id"])
	var t_uid: String = String(plan["target_uid"])

	if dest != current_unit["cell"]:
		current_unit["cell"] = dest
		var dest_pt := cell_to_screen(dest)
		_face_unit_toward(current_unit, dest_pt)
		var tw := create_tween()
		tw.tween_property(unit_nodes[current_unit["uid"]], "position", dest_pt, 0.22).set_trans(Tween.TRANS_SINE)
		await tw.finished

	var sk := DataRegistry.get_skill(sid)
	var target_cell: Vector2i = current_unit["cell"]
	if t_uid != "":
		for u in units:
			if String(u["uid"]) == t_uid:
				target_cell = u["cell"]
				break
	var mp_cost := int(sk.get("mp_cost", 0))
	current_unit["mp"] = maxi(0, int(current_unit["mp"]) - mp_cost)

	await _apply_skill_effect(current_unit, sk, target_cell)

	var delay_v := int(sk.get("delay", 95))
	current_unit["next_time"] += TimelineEngine.compute_time_delta(current_unit, steps, delay_v)
	if int(current_unit.get("slow_turns", 0)) > 0:
		current_unit["slow_turns"] -= 1
	_refresh_unit_visual(current_unit)
	await get_tree().create_timer(0.28).timeout
	_advance_to_next_turn()

func _apply_skill_effect(attacker: Dictionary, sk: Dictionary, target_cell: Vector2i) -> void:
	var sk_name := String(sk.get("name", "行动"))
	var eff := String(sk.get("effect", "none"))
	var ttype := String(sk.get("target_type", "enemy"))

	if ttype == "self":
		if eff == "rest_recover":
			var rec_hp := maxi(12, int(round(float(attacker["max_hp"]) * 0.12)))
			var rec_mp := int(sk.get("effect_value", 18))
			attacker["hp"] = mini(int(attacker["max_hp"]), int(attacker["hp"]) + rec_hp)
			attacker["mp"] = mini(int(attacker["max_mp"]), int(attacker["mp"]) + rec_mp)
			_refresh_unit_visual(attacker)
			_spawn_floating_text(cell_to_screen(attacker["cell"]) - Vector2(0, 82), "休息 +%d血 +%d蓝" % [rec_hp, rec_mp], Color(0.54, 0.96, 0.72))
			_add_log("%s 原地休息恢复 %d 气血与 %d 内力（承担重时序 118）。" % [attacker["name"], rec_hp, rec_mp])
		else:
			_spawn_floating_text(cell_to_screen(attacker["cell"]) - Vector2(0, 82), "待机（耗58）", Color(0.84, 0.90, 1.0))
			_add_log("%s 选择待机，轻耗时（58）抢占下次顺位。" % attacker["name"])
		return

	if ttype == "ally":
		var ally := _get_unit_at_cell(target_cell)
		if not ally.is_empty():
			var hv := int(sk.get("effect_value", 50))
			ally["hp"] = mini(int(ally["max_hp"]), int(ally["hp"]) + hv)
			_refresh_unit_visual(ally)
			_spawn_floating_text(cell_to_screen(ally["cell"]) - Vector2(0, 84), "+%d 气血" % hv, Color(0.45, 0.98, 0.56))
			_add_log("%s 施展「%s」为 %s 恢复 %d 点气血。" % [attacker["name"], sk_name, ally["name"], hv])
		return

	var targets: Array[Dictionary] = []
	if ttype == "self_aoe":
		var rad := int(sk.get("aoe_radius", 2))
		for u in units:
			if bool(u["alive"]) and String(u["team"]) != String(attacker["team"]):
				if BattleAI.manhattan(attacker["cell"], u["cell"]) <= rad:
					targets.append(u)
	else:
		var single := _get_unit_at_cell(target_cell)
		if not single.is_empty():
			targets.append(single)

	var a_node: Node2D = unit_nodes[String(attacker["uid"])]
	var orig_pos: Vector2 = a_node.position
	var target_pt := cell_to_screen(target_cell)
	_face_unit_toward(attacker, target_pt)
	var dir_vec := (target_pt - orig_pos).normalized() * 20.0
	if dir_vec.length() < 1.0:
		dir_vec = Vector2(0, -14)
	var tw := create_tween()
	tw.tween_property(a_node, "position", orig_pos + dir_vec, 0.10)
	tw.tween_property(a_node, "position", orig_pos, 0.13)
	AudioManager.play_sfx("hit")
	await tw.finished

	if targets.is_empty():
		_add_log("%s 施展「%s」，周围暂无敌军。" % [attacker["name"], sk_name])
		return

	for t in targets:
		var atk_val := float(int(attacker["atk"]) - int(attacker.get("atk_debuff", 0)))
		if String(attacker.get("equipped_passive", "")) == "passive_luoyi" and float(attacker["hp"]) / maxf(1.0, float(attacker["max_hp"])) < 0.6:
			atk_val *= 1.22
		var def_val := float(t["def"])
		if eff == "armor_pierce":
			def_val = maxf(0.0, def_val - float(sk.get("effect_value", 6)))
		var raw := atk_val * float(sk.get("power_mult", 1.0)) - def_val * 0.45
		var dmg := maxi(10, int(round(raw)))
		t["hp"] = maxi(0, int(t["hp"]) - dmg)
		var extra_msg := ""
		if eff == "stagger_push":
			var push := int(sk.get("effect_value", 60))
			t["next_time"] += TimelineEngine.compute_push_delta(t, push)
			extra_msg = "，震击推条 +%d！" % push
		elif eff == "slow_and_push":
			var push := int(sk.get("effect_value", 38))
			t["next_time"] += TimelineEngine.compute_push_delta(t, push)
			t["slow_turns"] = 2
			extra_msg = "，减速并推条 +%d！" % push
		elif eff == "weaken_atk":
			t["atk_debuff"] = int(sk.get("effect_value", 6))
			extra_msg = "，威慑降攻！"

		var pos: Vector2 = cell_to_screen(t["cell"]) - Vector2(0, 82)
		_spawn_floating_text(pos, "-%d" % dmg + (" 震击!" if eff == "stagger_push" else (" 缓行!" if eff == "slow_and_push" else "")), Color(1.0, 0.88, 0.35))
		_add_log("%s 施展「%s」命中 %s 造成 %d 伤害%s" % [attacker["name"], sk_name, t["name"], dmg, extra_msg])

		if int(t["hp"]) <= 0:
			t["alive"] = false
			_add_log("【击破】%s 倒下！" % t["name"])
		_refresh_unit_visual(t)

func _spawn_floating_text(pos: Vector2, txt: String, col: Color) -> void:
	var l := Label.new()
	l.text = txt
	l.position = pos - Vector2(60, 0)
	l.size = Vector2(120, 26)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", UITheme.get_title_font())
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.14, 0.06, 0.03, 0.95))
	l.add_theme_constant_override("outline_size", 4)
	l.z_index = 25
	add_child(l)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 36.0, 0.72)
	tw.tween_property(l, "modulate:a", 0.0, 0.72)
	tw.chain().tween_callback(l.queue_free)

func _check_battle_end() -> bool:
	var ally_alive := 0
	var enemy_alive := 0
	for u in units:
		if bool(u["alive"]):
			if String(u["team"]) == "ally": ally_alive += 1
			else: enemy_alive += 1
	if enemy_alive == 0:
		_show_victory()
		return true
	if ally_alive == 0:
		_show_defeat()
		return true
	return false

func _show_victory() -> void:
	battle_phase = "victory"
	_hide_action_menus()
	AudioManager.play_sfx("fanfare")
	var route_item := "qingyu_pendant" if GameState.route_choice == "diplomacy" else "huben_bracer"
	var route_item_name := String(DataRegistry.get_item(route_item).get("name", route_item))
	GameState.claim_reward_once("gudu_battle_victory", {
		"gold": 120,
		"exp": 110,
		"item": route_item
	})
	GameState.quest_stage = maxi(GameState.quest_stage, 3)
	GameState.heal_party_full()

	_result_lbl.text = GameState.format_text("[center][b]古渡大捷 · 黑风寨溃败！[/b][/center]\n\n" + \
		"救荒粮车与被押乡亲尽数获救，众乡民已连夜押粮返回槐荫镇！\n\n" + \
		"・战利品银两：+120 两\n" + \
		"・全队历练经验：+110（{player_name}与许褚功力精进）\n" + \
		"・路线专属宝物：【%s】（已入行囊，可在「队伍·技能」佩戴）\n\n" % route_item_name + \
		"快返回槐荫集镇向镇长周伯复命，看看镇民们的新变化吧！")

	for c in _result_btn_box.get_children(): c.queue_free()
	var back_btn := Button.new()
	back_btn.text = "押粮凯旋 · 返回槐荫镇"
	back_btn.custom_minimum_size = Vector2(260, 50)
	UITheme.style_crimson_button(back_btn)
	back_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		SceneRouter.go_to("huaiyin_town", Vector2(1180, 770))
	)
	_result_btn_box.add_child(back_btn)
	_result_modal.visible = true

func _show_defeat() -> void:
	battle_phase = "defeat"
	_hide_action_menus()
	_result_lbl.text = "[center][b]暂避锋芒 · 撤回重整[/b][/center]\n\n黑风寨势众，先退回整备调整技能装备格或备些金疮药后再战不迟！"
	for c in _result_btn_box.get_children(): c.queue_free()
	var retry_btn := Button.new()
	retry_btn.text = "重整旗鼓（再战）"
	UITheme.style_crimson_button(retry_btn)
	retry_btn.pressed.connect(func(): SceneRouter.go_to("gudu_battle"))
	_result_btn_box.add_child(retry_btn)

	var town_btn := Button.new()
	town_btn.text = "退回槐荫镇整备"
	town_btn.pressed.connect(func():
		GameState.heal_party_full()
		SceneRouter.go_to("huaiyin_town", Vector2(1180, 770))
	)
	_result_btn_box.add_child(town_btn)
	_result_modal.visible = true

func _redraw_grid() -> void:
	if _grid_overlay:
		_grid_overlay.queue_redraw()

func _draw_tactical_grid() -> void:
	var sk := DataRegistry.get_skill(selected_skill_id)
	var sk_range := int(sk.get("range", 1))
	var sk_aoe := int(sk.get("aoe_radius", 0))
	var ttype := String(sk.get("target_type", "enemy"))
	var hx := STEP_X * 0.48
	var hy := STEP_Y * 0.48

	for y in range(GRID_H):
		for x in range(GRID_W):
			var c := Vector2i(x, y)
			var ctr := cell_to_screen(c)
			var poly := PackedVector2Array([
				ctr - hx - hy,
				ctr + hx - hy,
				ctr + hx + hy,
				ctr - hx + hy
			])

			var fill_col := Color(0.96, 0.92, 0.78, 0.22)
			var line_col := Color(0.30, 0.23, 0.15, 0.48)

			if obstacles.has(c):
				fill_col = Color(0.24, 0.19, 0.14, 0.26)
			elif battle_phase == "player_input" and not current_unit.is_empty():
				var dist_from_cur := BattleAI.manhattan(current_unit["cell"], c)
				if input_mode == "move_select" and moved_steps_this_turn == 0 and reachable_cells.has(c) and c != current_unit["cell"]:
					fill_col = Color(0.18, 0.62, 0.56, 0.38)
					line_col = Color(0.76, 0.98, 0.90, 0.85)
				elif input_mode == "target_select" or input_mode == "submenu_skill":
					if ttype == "self_aoe" and dist_from_cur <= sk_aoe and dist_from_cur >= 1:
						fill_col = Color(0.86, 0.28, 0.20, 0.40)
					elif (ttype == "enemy" or ttype == "ally") and dist_from_cur <= sk_range and dist_from_cur >= 1:
						fill_col = Color(0.86, 0.26, 0.18, 0.40) if ttype == "enemy" else Color(0.30, 0.78, 0.42, 0.40)
						line_col = Color(1.0, 0.84, 0.45, 0.92)
				if c == current_unit["cell"]:
					fill_col = Color(0.98, 0.84, 0.34, 0.44)
					line_col = Color(1.0, 0.96, 0.60, 1.0)
				if c == hovered_cell:
					line_col = Color(1.0, 0.98, 0.80, 1.0)

			_grid_overlay.draw_colored_polygon(poly, fill_col)
			poly.append(poly[0])
			_grid_overlay.draw_polyline(poly, line_col, 2.4 if c == hovered_cell else 1.4)
