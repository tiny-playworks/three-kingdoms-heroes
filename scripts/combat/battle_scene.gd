extends Node2D

# True 2:1 Isometric Diamond Tactical Grid (8x6) with Classic In-Scene Vertical Command Menu
# (Implements BATTLE_UI_DIRECTION.md: Top Timeline, In-Scene Vertical Main/Submenu, Bottom Status-Only!)

const GRID_W: int = 8
const GRID_H: int = 6
const ISO_ORIGIN := Vector2(616, 276)
const STEP_X := Vector2(48, 22)
const STEP_Y := Vector2(-48, 22)

@export var is_story_battle: bool = true

var battle_mode: String = "story" # "story" | "tutorial" | "skirmish"
var return_scene: String = "huaiyin_town"
var return_pos: Vector2 = Vector2(1180, 770)

var astar: AStarGrid2D
var obstacles: Dictionary = {}
var fire_barrels: Dictionary = {}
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

# Compact Collapsible Tactical Battle Minimap (AGENTS.md & producer 01:44 spec)
var _minimap_panel: PanelContainer
var _minimap_toggle_btn: Button
var _minimap_view: Control
var _minimap_legend: Label
var minimap_collapsed: bool = false
var minimap_focus_cell: Vector2i = Vector2i(-1, -1)
var _active_float_rects: Array[Dictionary] = []

func _ready() -> void:
	var cfg: Dictionary = SceneRouter.battle_config
	battle_mode = String(cfg.get("mode", "story"))
	if cfg.has("is_story_battle"):
		is_story_battle = bool(cfg["is_story_battle"])
	else:
		is_story_battle = (battle_mode == "story")
	return_scene = String(cfg.get("return_scene", "cloud_valley_observatory" if battle_mode == "tutorial" else "huaiyin_town"))
	if cfg.has("return_pos") and cfg["return_pos"] is Vector2:
		return_pos = Vector2(cfg["return_pos"])
	elif battle_mode == "tutorial":
		return_pos = Vector2(540, 590)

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
	var wild_biome := String(SceneRouter.battle_config.get("biome", "plains_grassland"))
	if (battle_mode == "chaisang_dock" or (battle_mode == "wild" and wild_biome == "yangtze_riverbank")) and ResourceLoader.exists("res://assets/art_han25d/scenes/chaisang_dock_battle_ground.webp"):
		bg.texture = load("res://assets/art_han25d/scenes/chaisang_dock_battle_ground.webp")
	elif (battle_mode == "xuchang_granary" or battle_mode == "xuchang_tuntian" or battle_mode == "nanyang_pursuit" or battle_mode == "stele_trial" or (battle_mode == "wild" and wild_biome == "mountain_woodland")) and ResourceLoader.exists("res://assets/art_han25d/scenes/granary_battle_ground.webp"):
		# Clean un-gridded packed-earth dusk battleground (fixes Round 9 double-grid clash!)
		bg.texture = load("res://assets/art_han25d/scenes/granary_battle_ground.webp")
		if battle_mode == "nanyang_pursuit":
			bg.modulate = Color(0.96, 0.92, 0.88)
		elif battle_mode == "xuchang_tuntian":
			bg.modulate = Color(1.0, 0.97, 0.90)
	elif battle_mode == "tutorial" and ResourceLoader.exists("res://assets/art_han25d/scenes/cloud_valley_ground.webp"):
		bg.texture = load("res://assets/art_han25d/scenes/cloud_valley_ground.webp")
		bg.position = Vector2(-160, -140)
	else:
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

	if battle_mode == "tutorial":
		obstacles = {
			Vector2i(3, 1): "railing"
		}
	elif battle_mode == "xuchang_granary":
		obstacles = {
			Vector2i(2, 2): "grain_cart",
			Vector2i(4, 1): "railing",
			Vector2i(4, 4): "grain_cart"
		}
	elif battle_mode == "xuchang_tuntian":
		obstacles = {
			Vector2i(3, 1): "railing",
			Vector2i(3, 4): "railing",
			Vector2i(4, 2): "grain_cart"
		}
	elif battle_mode == "chaisang_dock":
		obstacles = {
			Vector2i(3, 1): "railing",
			Vector2i(4, 2): "oil_barrel",
			Vector2i(5, 4): "oil_barrel",
			Vector2i(3, 4): "grain_cart"
		}
	elif battle_mode == "nanyang_pursuit":
		obstacles = {
			Vector2i(3, 1): "railing",
			Vector2i(3, 4): "grain_cart",
			Vector2i(5, 3): "railing"
		}
	elif battle_mode == "wild":
		var wild_biome := String(SceneRouter.battle_config.get("biome", "plains_grassland"))
		if wild_biome == "yangtze_riverbank":
			obstacles = {
				Vector2i(3, 1): "railing",
				Vector2i(4, 2): "oil_barrel",
				Vector2i(3, 4): "grain_cart"
			}
		elif wild_biome == "mountain_woodland":
			obstacles = {
				Vector2i(3, 1): "railing",
				Vector2i(4, 2): "railing",
				Vector2i(3, 4): "grain_cart"
			}
		else:
			obstacles = {
				Vector2i(3, 1): "railing",
				Vector2i(4, 4): "dummy"
			}
	else:
		obstacles = {
			Vector2i(3, 1): "railing",
			Vector2i(4, 3): "grain_cart",
			Vector2i(3, 4): "dummy"
		}
	fire_barrels.clear()
	for cell in obstacles.keys():
		astar.set_point_solid(cell, true)
		var kind := String(obstacles[cell])
		if kind == "oil_barrel":
			var bh := Node2D.new()
			bh.position = cell_to_screen(cell)
			var bsp := Sprite2D.new()
			if ResourceLoader.exists("res://assets/art_han25d/props/village_well.webp"):
				bsp.texture = load("res://assets/art_han25d/props/village_well.webp")
				bsp.scale = Vector2(0.32, 0.34)
				bsp.offset = Vector2(0, -86)
				bsp.modulate = Color(1.0, 0.62, 0.34)
			bh.add_child(bsp)
			var blbl := Label.new()
			blbl.text = "火油桶"
			blbl.position = Vector2(-36, -66)
			blbl.size = Vector2(72, 20)
			blbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			blbl.add_theme_font_size_override("font_size", 12)
			blbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.32))
			blbl.add_theme_color_override("font_outline_color", Color(0.45, 0.08, 0.04, 0.96))
			blbl.add_theme_constant_override("outline_size", 3)
			bh.add_child(blbl)
			_ysort.add_child(bh)
			fire_barrels[cell] = bh
			continue
		var sp := Sprite2D.new()
		if kind == "grain_cart" and ResourceLoader.exists("res://assets/art_han25d/props/grain_cart.webp"):
			sp.texture = load("res://assets/art_han25d/props/grain_cart.webp")
			sp.scale = Vector2(0.36, 0.36)
			sp.offset = Vector2(0, -82)
		elif kind == "dummy" and ResourceLoader.exists("res://assets/art_han25d/props/training_dummy.webp"):
			sp.texture = load("res://assets/art_han25d/props/training_dummy.webp")
			sp.scale = Vector2(0.32, 0.32)
			sp.offset = Vector2(0, -102)
		elif ResourceLoader.exists("res://assets/art_han25d/props/stone_railing.webp"):
			sp.texture = load("res://assets/art_han25d/props/stone_railing.webp")
			sp.scale = Vector2(0.28, 0.28)
			sp.offset = Vector2(0, -110)
		else:
			sp.texture = load("res://assets/art/props/boulder_tile.svg")
			sp.scale = Vector2(0.70, 0.70)
			sp.offset = Vector2(0, -32)
		sp.position = cell_to_screen(cell)
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_ysort.add_child(sp)

func _spawn_units() -> void:
	units.clear()
	# Staggered 4-hero crescent formation with distinct isometric screen-X columns (zero sprite/nameplate overlap!)
	var ally_spawns := [Vector2i(1, 1), Vector2i(2, 3), Vector2i(1, 3), Vector2i(0, 3), Vector2i(0, 5)]
	var spawned_ally_ids: Dictionary = {}
	var squad: Array[String] = GameState.get_battle_squad()
	for i in range(squad.size()):
		var cid := squad[i]
		spawned_ally_ids[cid] = true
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
			"atk_buff": 0,
			"atk_buff_turns": 0,
			"def_buff": 0,
			"def_buff_turns": 0,
			"shaken": false
		}
		u["next_time"] = TimelineEngine.init_unit_clock(u)
		units.append(u)

	# Support temporary Guest Allies (e.g. Fugitive Guan Yu / Gan Ning / Xun Yu fighting alongside player before formal recruitment!)
	var guest_list: Array = Array(SceneRouter.battle_config.get("guest_allies", []))
	var g_idx: int = squad.size()
	for gid_raw in guest_list:
		var gid := String(gid_raw)
		if spawned_ally_ids.has(gid):
			continue
		var gtpl := DataRegistry.get_party_template(gid)
		if gtpl.is_empty():
			continue
		var bs: Dictionary = gtpl.get("base_stats", {})
		var gu := {
			"uid": gid,
			"char_id": gid,
			"name": String(gtpl.get("name", gid)) + "(助阵)",
			"team": "ally",
			"is_guest": true,
			"portrait": String(gtpl.get("portrait", "")),
			"sprite": String(gtpl.get("sprite", "")),
			"hp": int(bs.get("max_hp", 150)),
			"max_hp": int(bs.get("max_hp", 150)),
			"mp": int(bs.get("max_mp", 60)),
			"max_mp": int(bs.get("max_mp", 60)),
			"atk": int(bs.get("atk", 32)) + 10,
			"def": int(bs.get("def", 16)) + 4,
			"spd": int(bs.get("spd", 110)) + 3,
			"move": int(bs.get("move", 4)),
			"equipped_active": Array(gtpl.get("equipped_active", [])).duplicate(),
			"equipped_passive": String(gtpl.get("equipped_passive", "")),
			"cell": ally_spawns[mini(g_idx, ally_spawns.size() - 1)],
			"alive": true,
			"slow_turns": 0,
			"atk_debuff": 0,
			"atk_buff": 0,
			"atk_buff_turns": 0,
			"def_buff": 0,
			"def_buff_turns": 0,
			"shaken": false
		}
		gu["next_time"] = TimelineEngine.init_unit_clock(gu)
		units.append(gu)
		g_idx += 1

	var enemy_defs: Array = []
	if battle_mode == "tutorial":
		enemy_defs = [
			{"eid": "wooden_dummy", "uid": "enemy_dummy", "cell": Vector2i(4, 3), "shaken": false}
		]
	elif battle_mode == "wild" or battle_mode == "xuchang_granary" or battle_mode == "xuchang_tuntian" or battle_mode == "nanyang_pursuit" or battle_mode == "chaisang_dock" or battle_mode == "stele_trial":
		var wild_list: Array = Array(SceneRouter.battle_config.get("enemies", ["blade_bandit", "shield_bandit"]))
		var wb := String(SceneRouter.battle_config.get("biome", "plains_grassland"))
		var wild_cells := [Vector2i(5, 2), Vector2i(5, 4), Vector2i(6, 3), Vector2i(6, 1)]
		if battle_mode == "chaisang_dock" or (battle_mode == "wild" and wb == "yangtze_riverbank"):
			wild_cells = [Vector2i(5, 2), Vector2i(5, 3), Vector2i(6, 2), Vector2i(6, 1)]
		elif battle_mode == "wild" and wb == "mountain_woodland":
			wild_cells = [Vector2i(5, 1), Vector2i(5, 3), Vector2i(6, 2), Vector2i(6, 4)]
		for wi in range(wild_list.size()):
			var weid := String(wild_list[wi])
			enemy_defs.append({
				"eid": weid,
				"uid": "wild_enemy_%d" % wi,
				"cell": wild_cells[mini(wi, wild_cells.size() - 1)],
				"shaken": false
			})
	else:
		var is_diplomacy := GameState.route_choice == "diplomacy"
		enemy_defs = [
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
			"atk_buff": 0,
			"atk_buff_turns": 0,
			"def_buff": 0,
			"def_buff_turns": 0,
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
	if battle_mode == "tutorial":
		bt.text = "云谷演武坪 · 时序战棋试招"
	elif battle_mode == "xuchang_tuntian":
		bt.text = String(SceneRouter.battle_config.get("title", "许昌城郊屯田 · 驱逐崔氏豪奴战"))
	elif battle_mode == "wild" or battle_mode == "xuchang_granary" or battle_mode == "nanyang_pursuit" or battle_mode == "chaisang_dock" or battle_mode == "stele_trial":
		bt.text = String(SceneRouter.battle_config.get("title", "汝南荒林 · 野外暗雷遭遇战"))
	else:
		bt.text = "古渡枯林 · 斜视时序战棋"
	bt.add_theme_font_override("font", UITheme.get_title_font())
	bt.add_theme_font_size_override("font_size", 19)
	bt.add_theme_color_override("font_color", Color(0.98, 0.88, 0.58))
	bv.add_child(bt)
	var bs := Label.new()
	if battle_mode == "tutorial":
		bs.text = "演武教学：熟悉竖向指令、时序预览与自由撤退（可随时撤退跳过）"
	elif battle_mode == "xuchang_tuntian":
		bs.text = String(SceneRouter.battle_config.get("subtitle", "荀彧王佐助阵：清议明辨光环护全队，清议明心与王佐策算破敌（允许撤退）"))
	elif battle_mode == "wild" or battle_mode == "xuchang_granary" or battle_mode == "nanyang_pursuit" or battle_mode == "chaisang_dock" or battle_mode == "stele_trial":
		bs.text = String(SceneRouter.battle_config.get("subtitle", "可重复野外遭遇（胜后结算 EXP/JP，可撤退回大地图原位）"))
	else:
		bs.text = "路线：%s" % ("智计诱敌（弓手已溃 · 匪首惊疑减速）" if GameState.route_choice == "diplomacy" else "侠勇突阵（满编4敌强攻 · 夺虎贲铁腕）")
	bs.custom_minimum_size = Vector2(368, 0)
	bs.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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

	_build_tactical_minimap(root)

func _build_tactical_minimap(root: Control) -> void:
	_minimap_panel = PanelContainer.new()
	_minimap_panel.position = Vector2(1078, 434)
	_minimap_panel.size = Vector2(184, 158)
	_minimap_panel.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.18, 0.13, 0.09, 0.92), Color(0.86, 0.70, 0.38), 2, 6))
	root.add_child(_minimap_panel)

	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 4)
	_minimap_panel.add_child(mv)

	var mhdr := HBoxContainer.new()
	mv.add_child(mhdr)
	var mtitle := Label.new()
	mtitle.text = "战局小图"
	mtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mtitle.add_theme_font_override("font", UITheme.get_title_font())
	mtitle.add_theme_font_size_override("font_size", 14)
	mtitle.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56))
	mhdr.add_child(mtitle)

	_minimap_toggle_btn = Button.new()
	_minimap_toggle_btn.text = "收起 [M]"
	_minimap_toggle_btn.add_theme_font_size_override("font_size", 11)
	_minimap_toggle_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		set_minimap_collapsed(not minimap_collapsed)
	)
	mhdr.add_child(_minimap_toggle_btn)

	_minimap_view = _BattleMinimapView.new()
	_minimap_view.battle_ref = self
	_minimap_view.custom_minimum_size = Vector2(166, 98)
	_minimap_view.cell_clicked.connect(focus_cell_from_minimap)
	mv.add_child(_minimap_view)

	_minimap_legend = Label.new()
	_minimap_legend.text = "●我 ●敌 ○当前 ■障 点格定位"
	_minimap_legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_minimap_legend.add_theme_font_size_override("font_size", 10)
	_minimap_legend.add_theme_color_override("font_color", Color(0.90, 0.86, 0.74))
	mv.add_child(_minimap_legend)

func set_minimap_collapsed(collapsed: bool) -> void:
	minimap_collapsed = collapsed
	if _minimap_view:
		_minimap_view.visible = not collapsed
	if _minimap_legend:
		_minimap_legend.visible = not collapsed
	if _minimap_toggle_btn:
		_minimap_toggle_btn.text = "展开 [M]" if collapsed else "收起 [M]"
	if _minimap_panel:
		if collapsed:
			_minimap_panel.size = Vector2(154, 38)
			_minimap_panel.position = Vector2(1108, 554)
		else:
			_minimap_panel.size = Vector2(184, 158)
			_minimap_panel.position = Vector2(1078, 434)

func focus_cell_from_minimap(c: Vector2i) -> void:
	if c.x < 0 or c.y < 0 or c.x >= GRID_W or c.y >= GRID_H:
		return
	minimap_focus_cell = c
	hovered_cell = c
	AudioManager.play_sfx("click")
	var u := _get_unit_at_cell(c)
	if not u.is_empty():
		var team_str := "我方" if String(u["team"]) == "ally" else "敌军"
		_mode_hint_lbl.text = "【小图定位 (%d,%d)】%s %s — 气血 %d/%d · 攻 %d · 防 %d · 速 %d" % [
			c.x, c.y, team_str, String(u["name"]), int(u["hp"]), int(u["max_hp"]),
			int(u["atk"]), int(u["def"]), int(round(TimelineEngine.get_effective_speed(u)))
		]
	elif obstacles.has(c):
		_mode_hint_lbl.text = "【小图定位 (%d,%d)】地形障碍（不可通行）。" % [c.x, c.y]
	else:
		_mode_hint_lbl.text = "【小图定位 (%d,%d)】平地空位。" % [c.x, c.y]
	_redraw_grid()

func _add_log(msg: String) -> void:
	_log_box.append_text("・" + GameState.format_text(msg) + "\n")

func _play_route_intro() -> void:
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	var p_xu := "res://assets/art_han25d/portraits/xu_chu.webp"
	var p_zuoci := "res://assets/art_han25d/portraits/zuoci.webp"
	var p_boss := "res://assets/art_han25d/portraits/tiezhua_xiong.webp"
	if battle_mode == "wild":
		_add_log("【荒林暗雷遭遇】林中蹿出游散流寇！击败敌军可获 EXP 与独立技能经验 JP，亦允许撤退回原位。")
		_advance_to_next_turn()
		return
	if battle_mode == "xuchang_granary":
		_add_log("【许昌官仓突袭】司天暗脉假校尉率私兵把守粮车！破敌可起获屯粮与密函，亦允许随时撤退重整。")
		_advance_to_next_turn()
		return
	if battle_mode == "xuchang_tuntian":
		_add_log("【许昌护田驱奴战】荀彧亲临助阵！荀彧的「清议明辨」可令全队免疫缓行/降攻，并可用「清议明心」「王佐策算」群体护阵与赋能同袍（允许撤退）。")
		_advance_to_next_turn()
		return
	if battle_mode == "stele_trial":
		_add_log("【宛西天璇试锋】击败守碑武人即可赢得【星碑拓片·天璇】与【青霜星纹剑】（允许撤退）。")
		_advance_to_next_turn()
		return
	if battle_mode == "chaisang_dock":
		_add_log("【柴桑水坞夜袭】甘宁以助阵水侠参战！攻击或技能波及「火油桶」邻格（或直击火油桶）可引爆范围火伤与重推条！")
		_advance_to_next_turn()
		return
	if battle_mode == "nanyang_pursuit":
		_add_log("【宛西古驿义护】关羽以助阵同袍挺身迎敌！击败河东追捕领队与骑卒即可破围解困（允许撤退）。")
		_advance_to_next_turn()
		return
	if battle_mode == "tutorial":
		_dialogue.start_dialogue([
			{"speaker": "左慈", "title": "云谷演武指点", "portrait": p_zuoci,
			 "text": "{player_name}，这便是汉末阵前较技的『透明时序战棋』：移动步数与不同招式都会改变顶部行动顺位。左侧竖向菜单可选移动、攻技、道具、待机、休息——若遇强敌不敌，亦可选择『撤退』保命。"},
			{"speaker": "{player_name}", "title": "浑仪游侠", "portrait": p_lin,
			 "text": "明白了！我先拿眼前这座演武木桩试试手，熟悉顺位变化后再出谷游历！"}
		])
		_add_log("【云谷演武】击破演武木桩或随时点击「撤退」均可结束试招返回观星台。")
		return
	if GameState.route_choice == "diplomacy":
		var prop_text := "盐铁密账与陈年药酒" if (GameState.has_item("salt_ledger") and GameState.has_item("aged_herbal_wine")) else ("盐铁密账" if GameState.has_item("salt_ledger") else ("陈年药酒" if GameState.has_item("aged_herbal_wine") else "黑风寨私贩官盐的底细"))
		var lines: Array = [
			{"speaker": "{player_name}", "title": "古渡智辩", "portrait": p_lin,
			 "text": "铁爪熊！你冒充官兵截留救荒粮车，却不知你私通劣吏的" + prop_text + "早已落入我手！识相的立刻放了乡亲！"},
			{"speaker": "铁爪熊", "title": "黑风寨头目", "portrait": p_boss,
			 "text": "什……什么？！外头放哨的弓手怎么先溜了？！哼，少拿假账唬我，抄家伙上，别让这小子走脱！"}
		]
		if GameState.has_hero("xu_chu"):
			lines.append({"speaker": "许褚", "title": "谯郡虎痴", "portrait": p_xu,
			 "text": "哈哈，{player_name}兄弟这番攻心计真灵！贼众少了埋伏弓手，连那匪首也慌了神（速度下降）！快抢先手拿下他们！"})
		_dialogue.start_dialogue(lines)
		_add_log("【智计诱敌生效】枯林弓手临阵溃逃，铁爪熊陷入「惊疑」（速度 -18%）。")
	else:
		var lines_a: Array = [
			{"speaker": "铁爪熊", "title": "黑风寨头目", "portrait": p_boss,
			 "text": "好大的狗胆！竟敢闯进黑风寨把守的古渡口？弓手、盾匪全员列阵，把他们剁成肉泥！"}
		]
		if GameState.has_hero("xu_chu"):
			lines_a.append({"speaker": "许褚", "title": "谯郡虎痴", "portrait": p_xu,
			 "text": "乡亲们退后！{player_name}兄弟，这帮满编贼寇正好拿来试锤，看我一招「虎痴裂地」打乱那匪首的阵脚！"})
		else:
			lines_a.append({"speaker": "{player_name}", "title": "浑仪游侠", "portrait": p_lin,
			 "text": "孤身闯阵虽险，且先试探敌势——若力有未逮，亦可相机撤退回镇再觅帮手！"})
		_dialogue.start_dialogue(lines_a)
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
	var tags: Array[String] = []
	if int(current_unit.get("slow_turns", 0)) > 0:
		tags.append("缓行(%d)" % int(current_unit["slow_turns"]))
	if int(current_unit.get("atk_debuff", 0)) > 0:
		tags.append("降攻-%d" % int(current_unit["atk_debuff"]))
	if int(current_unit.get("atk_buff_turns", 0)) > 0 and int(current_unit.get("atk_buff", 0)) > 0:
		tags.append("鼓舞+%d攻" % int(current_unit["atk_buff"]))
	if int(current_unit.get("def_buff_turns", 0)) > 0 and int(current_unit.get("def_buff", 0)) > 0:
		tags.append("护阵+%d防" % int(current_unit["def_buff"]))
	var status_str := "·".join(tags) if not tags.is_empty() else "正常"
	var disp_atk := int(current_unit["atk"]) + int(current_unit.get("atk_buff", 0)) - int(current_unit.get("atk_debuff", 0))
	var disp_def := int(current_unit["def"]) + int(current_unit.get("def_buff", 0))
	_actor_stats_lbl.text = "%s   [状态：%s]\n气血 %d/%d   内力 %d/%d\n攻 %d  防 %d  速 %d  移 %d\n被动：%s" % [
		current_unit["name"], status_str,
		current_unit["hp"], current_unit["max_hp"],
		current_unit["mp"], current_unit["max_mp"],
		disp_atk, disp_def, eff_spd, current_unit["move"], pass_name
	]

func _hide_action_menus() -> void:
	if _cmd_menu_panel:
		_cmd_menu_panel.visible = false
	if _submenu_panel:
		_submenu_panel.visible = false

func get_rect_unit_overlap_count(panel_rect: Rect2) -> int:
	var count := 0
	for u in units:
		if not bool(u.get("alive", false)):
			continue
		var p := cell_to_screen(Vector2i(u["cell"]))
		# Tight sprite bounding box around character standing on isometric tile
		var u_rect := Rect2(p.x - 42.0, p.y - 112.0, 84.0, 124.0)
		if panel_rect.intersects(u_rect):
			count += 1
	return count

func _position_vertical_menu() -> void:
	if current_unit.is_empty():
		return
	var u_pos := cell_to_screen(current_unit["cell"])
	var my := clampf(u_pos.y - 110.0, 152.0, 310.0)
	var left_rect := Rect2(Vector2(18.0, my), _cmd_menu_panel.size)
	var right_rect := Rect2(Vector2(1058.0, my), _cmd_menu_panel.size)
	if get_rect_unit_overlap_count(left_rect) <= get_rect_unit_overlap_count(right_rect):
		_cmd_menu_panel.position = left_rect.position
	else:
		_cmd_menu_panel.position = right_rect.position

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
	var balm_cnt := GameState.get_item_count("jinchuang_balm") + GameState.get_item_count("cloud_valley_herbs") + GameState.get_item_count("huiqi_pill")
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
	# Evaluate clean non-occluding dock positions so secondary submenu NEVER covers chessboard characters
	# AND stays 100% inside the 1280x720 viewport without right-edge clipping!
	var main_rect := Rect2(_cmd_menu_panel.position, _cmd_menu_panel.size)
	var min_sz := _submenu_panel.get_combined_minimum_size()
	var sub_w := maxf(262.0, min_sz.x)
	var sub_h := maxf(220.0, min_sz.y)
	_submenu_panel.size = Vector2(sub_w, sub_h)
	var sub_sz := _submenu_panel.size
	var right_x := clampf(1264.0 - sub_sz.x, 956.0, 1002.0)
	var sy := clampf(_cmd_menu_panel.position.y, 132.0, 342.0)
	var candidates: Array[Vector2] = [
		Vector2(right_x, 146.0),                                # Clear far-right margin, guaranteed inside 1280px
		Vector2(right_x, 336.0),                                # Clear lower-right margin
		Vector2(18.0, 146.0),                                   # Clear far-left margin (if main menu on right)
		Vector2(main_rect.position.x + main_rect.size.x + 10.0, sy),
		Vector2(main_rect.position.x - sub_sz.x - 10.0, sy)
	]
	var best_pos := candidates[0]
	var best_score := 9999
	for pos in candidates:
		if pos.x < 10.0 or pos.x + sub_sz.x > 1270.0 or pos.y < 124.0 or pos.y + sub_sz.y > 594.0:
			continue
		var cand_rect := Rect2(pos, sub_sz)
		if cand_rect.intersects(main_rect):
			continue
		var overlaps := get_rect_unit_overlap_count(cand_rect)
		if overlaps < best_score:
			best_score = overlaps
			best_pos = pos
			if best_score == 0:
				break
	_submenu_panel.position = best_pos

func _open_skill_submenu() -> void:
	input_mode = "submenu_skill"
	_submenu_title.text = "攻击 / 技能（Esc返回）"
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
			var tt := String(sk.get("target_type", ""))
			if tt == "self_aoe" or tt == "ally_aoe":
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
	_submenu_title.text = "可用道具（Esc返回）"
	for c in _submenu_vbox.get_children():
		c.queue_free()
	_submenu_buttons.clear()

	var balm_cnt := GameState.get_item_count("jinchuang_balm")
	var herb_cnt := GameState.get_item_count("cloud_valley_herbs")
	var huiqi_cnt := GameState.get_item_count("huiqi_pill")
	if balm_cnt > 0:
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "金疮药 ×%d  ｜ 恢复65气血 · 耗78" % balm_cnt
		btn.add_theme_font_size_override("font_size", 14)
		UITheme.style_jade_button(btn)
		btn.mouse_entered.connect(func(): _update_timeline_ui(moved_steps_this_turn, 78, true, "金疮药"))
		btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			_use_healing_item("jinchuang_balm", "金疮药", 65)
		)
		_submenu_vbox.add_child(btn)
		_submenu_buttons.append(btn)
	if herb_cnt > 0:
		var btn_h := Button.new()
		btn_h.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn_h.text = "云谷草药散 ×%d ｜ 恢复45气血 · 耗72" % herb_cnt
		btn_h.add_theme_font_size_override("font_size", 14)
		UITheme.style_jade_button(btn_h)
		btn_h.mouse_entered.connect(func(): _update_timeline_ui(moved_steps_this_turn, 72, true, "草药散"))
		btn_h.pressed.connect(func():
			AudioManager.play_sfx("click")
			_use_healing_item("cloud_valley_herbs", "云谷草药散", 45)
		)
		_submenu_vbox.add_child(btn_h)
		_submenu_buttons.append(btn_h)
	if huiqi_cnt > 0:
		var btn_m := Button.new()
		btn_m.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn_m.text = "回气丸 ×%d  ｜ 恢复35内力 · 耗70" % huiqi_cnt
		btn_m.add_theme_font_size_override("font_size", 14)
		UITheme.style_crimson_button(btn_m)
		btn_m.mouse_entered.connect(func(): _update_timeline_ui(moved_steps_this_turn, 70, true, "回气丸"))
		btn_m.pressed.connect(func():
			AudioManager.play_sfx("click")
			_use_mp_item("huiqi_pill", "回气丸", 35)
		)
		_submenu_vbox.add_child(btn_m)
		_submenu_buttons.append(btn_m)
	if balm_cnt <= 0 and herb_cnt <= 0 and huiqi_cnt <= 0:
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
	if battle_mode == "tutorial":
		GameState.tutorial_completed = true
		_add_log("演武试招结束，返回云谷观星台。")
		GameState.heal_party_full()
		SceneRouter.go_to("cloud_valley_observatory", return_pos)
		return
	var ret := EncounterSystem.consume_return_point(return_scene, return_pos)
	GameState.player_dir = String(ret["dir"])
	GameState.encounter_cooldown = maxi(GameState.encounter_cooldown, 14)
	_add_log("全队有序撤离战场，返回原位（获 14 步避敌冷却）。")
	GameState.heal_party_full()
	SceneRouter.go_to(String(ret["scene"]), Vector2(ret["pos"]))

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
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		AudioManager.play_sfx("click")
		set_minimap_collapsed(not minimap_collapsed)
		get_viewport().set_input_as_handled()
		return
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
			var d := BattleAI.manhattan(current_unit["cell"], c)
			var target_u := _get_unit_at_cell(c)
			if not target_u.is_empty():
				var valid_team := (ttype == "enemy" and String(target_u["team"]) == "enemy") or (ttype == "ally" and String(target_u["team"]) == "ally")
				if valid_team and d <= rng:
					_execute_player_action(selected_skill_id, c)
			elif ttype == "enemy" and fire_barrels.has(c) and d <= rng:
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
	await _use_healing_item("jinchuang_balm", "金疮药", 65)

func _use_healing_item(item_id: String, item_name: String, heal: int) -> void:
	if not GameState.remove_item(item_id, 1):
		return
	battle_phase = "animating"
	_hide_action_menus()
	current_unit["hp"] = mini(int(current_unit["max_hp"]), int(current_unit["hp"]) + heal)
	_refresh_unit_visual(current_unit)
	_spawn_floating_text(cell_to_screen(current_unit["cell"]) - Vector2(0, 80), "+%d 气血" % heal, Color(0.45, 0.98, 0.56))
	_add_log("%s 使用%s恢复 %d 点气血。" % [current_unit["name"], item_name, heal])
	var cost_v := 72 if item_id == "cloud_valley_herbs" else 78
	current_unit["next_time"] += TimelineEngine.compute_time_delta(current_unit, moved_steps_this_turn, cost_v)
	await get_tree().create_timer(0.30).timeout
	_advance_to_next_turn()

func _use_mp_item(item_id: String, item_name: String, mp_gain: int) -> void:
	if not GameState.remove_item(item_id, 1):
		return
	battle_phase = "animating"
	_hide_action_menus()
	current_unit["mp"] = mini(int(current_unit["max_mp"]), int(current_unit["mp"]) + mp_gain)
	_refresh_unit_visual(current_unit)
	_spawn_floating_text(cell_to_screen(current_unit["cell"]) - Vector2(0, 80), "+%d 内力" % mp_gain, Color(0.48, 0.82, 1.0))
	_add_log("%s 服用%s恢复 %d 点内力。" % [current_unit["name"], item_name, mp_gain])
	current_unit["next_time"] += TimelineEngine.compute_time_delta(current_unit, moved_steps_this_turn, 70)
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

	var eff_delay := delay_v
	var eff_name := String(sk.get("effect", ""))
	if eff_name == "timeline_steal" or eff_name == "star_reversal":
		eff_delay = maxi(42, delay_v - int(sk.get("steal_pull", 20)))
	current_unit["next_time"] += TimelineEngine.compute_time_delta(current_unit, moved_steps_this_turn, eff_delay)
	if int(current_unit.get("slow_turns", 0)) > 0:
		current_unit["slow_turns"] -= 1
	_tick_unit_buffs(current_unit)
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
	_tick_unit_buffs(current_unit)
	_refresh_unit_visual(current_unit)
	await get_tree().create_timer(0.28).timeout
	_advance_to_next_turn()

func _team_has_passive(team_name: String, passive_id: String) -> bool:
	for u in units:
		if bool(u.get("alive", false)) and String(u.get("team", "")) == team_name and String(u.get("equipped_passive", "")) == passive_id:
			return true
	return false

func _tick_unit_buffs(u: Dictionary) -> void:
	if int(u.get("atk_buff_turns", 0)) > 0:
		u["atk_buff_turns"] = int(u["atk_buff_turns"]) - 1
		if int(u["atk_buff_turns"]) <= 0:
			u["atk_buff"] = 0
	if int(u.get("def_buff_turns", 0)) > 0:
		u["def_buff_turns"] = int(u["def_buff_turns"]) - 1
		if int(u["def_buff_turns"]) <= 0:
			u["def_buff"] = 0

func _apply_ally_support_effect(attacker: Dictionary, sk: Dictionary, ally: Dictionary) -> void:
	var sk_name := String(sk.get("name", "策术"))
	var eff := String(sk.get("effect", "heal"))
	if eff == "haste_pull":
		var pull_val := int(sk.get("effect_value", 45))
		var pull_delta := TimelineEngine.compute_push_delta(ally, pull_val)
		ally["next_time"] = maxf(0.0, float(ally["next_time"]) - pull_delta)
		var heal_v := int(sk.get("heal_value", 24 if String(sk.get("id", "")) == "binggui_shensu" else 0))
		if heal_v > 0:
			ally["hp"] = mini(int(ally["max_hp"]), int(ally["hp"]) + heal_v)
		_refresh_unit_visual(ally)
		var ftxt := "神速拉条! +%d血" % heal_v if heal_v > 0 else "策引抢先! -%d" % pull_val
		_spawn_floating_text(cell_to_screen(ally["cell"]) - Vector2(0, 84), ftxt, Color(0.98, 0.88, 0.36))
		var heal_msg := "并回复 %d 气血" % heal_v if heal_v > 0 else ""
		_add_log("%s 施展「%s」使 %s 行动顺位大幅提前（-%d 时序）%s！" % [attacker["name"], sk_name, ally["name"], pull_val, heal_msg])
	elif eff == "wangzuo_tactic":
		var pull_val := int(sk.get("effect_value", 32))
		var pull_delta := TimelineEngine.compute_push_delta(ally, pull_val)
		ally["next_time"] = maxf(0.0, float(ally["next_time"]) - pull_delta)
		ally["slow_turns"] = 0
		ally["atk_debuff"] = 0
		var ab := int(sk.get("atk_bonus", 7))
		var db := int(sk.get("def_bonus", 0))
		if ab > 0:
			ally["atk_buff"] = maxi(int(ally.get("atk_buff", 0)), ab)
			ally["atk_buff_turns"] = 2
		if db > 0:
			ally["def_buff"] = maxi(int(ally.get("def_buff", 0)), db)
			ally["def_buff_turns"] = 2
		_refresh_unit_visual(ally)
		var ftag := "王佐鼓舞 +%d攻!" % ab if db <= 0 else "王佐 +%d攻+%d防!" % [ab, db]
		_spawn_floating_text(cell_to_screen(ally["cell"]) - Vector2(0, 84), ftag, Color(0.56, 0.96, 0.84))
		_add_log("%s 施展「%s」净除 %s 异常、提前顺位 -%d 并赋予攻+%d%s！" % [attacker["name"], sk_name, ally["name"], pull_val, ab, (" 防+%d" % db) if db > 0 else ""])
	elif eff == "cleanse_ward":
		ally["slow_turns"] = 0
		ally["atk_debuff"] = 0
		var hv := int(sk.get("effect_value", 34))
		var mv := int(sk.get("mp_restore", 12))
		var db := int(sk.get("def_bonus", 6))
		ally["hp"] = mini(int(ally["max_hp"]), int(ally["hp"]) + hv)
		ally["mp"] = mini(int(ally["max_mp"]), int(ally["mp"]) + mv)
		if db > 0:
			ally["def_buff"] = maxi(int(ally.get("def_buff", 0)), db)
			ally["def_buff_turns"] = 2
		_refresh_unit_visual(ally)
		_spawn_floating_text(cell_to_screen(ally["cell"]) - Vector2(0, 84), "清议 +%d血 +%d蓝" % [hv, mv], Color(0.46, 0.98, 0.78))
		_add_log("%s 施展「%s」净除 %s 异常，回复 %d 气血 / %d 内力并赋予护阵防+%d！" % [attacker["name"], sk_name, ally["name"], hv, mv, db])
	elif eff == "team_order":
		ally["slow_turns"] = 0
		ally["atk_debuff"] = 0
		var pull_val := int(sk.get("effect_value", 26))
		var pull_delta := TimelineEngine.compute_push_delta(ally, pull_val)
		ally["next_time"] = maxf(0.0, float(ally["next_time"]) - pull_delta)
		var db := int(sk.get("def_bonus", 6))
		if db > 0:
			ally["def_buff"] = maxi(int(ally.get("def_buff", 0)), db)
			ally["def_buff_turns"] = 2
		_refresh_unit_visual(ally)
		_spawn_floating_text(cell_to_screen(ally["cell"]) - Vector2(0, 84), "定策 -%d 防+%d" % [pull_val, db], Color(0.98, 0.92, 0.44))
		_add_log("%s 施展「%s」统筹 %s 净除异常、提前顺位 -%d 并护阵防+%d！" % [attacker["name"], sk_name, ally["name"], pull_val, db])
	elif eff == "zhiqun_sustain":
		var hv := int(sk.get("effect_value", 42))
		var mv := int(sk.get("mp_restore", 22))
		var pv := int(sk.get("pull_value", 0))
		ally["hp"] = mini(int(ally["max_hp"]), int(ally["hp"]) + hv)
		ally["mp"] = mini(int(ally["max_mp"]), int(ally["mp"]) + mv)
		if pv > 0:
			ally["next_time"] = maxf(0.0, float(ally["next_time"]) - TimelineEngine.compute_push_delta(ally, pv))
		_refresh_unit_visual(ally)
		var tag := "指囷 +%d血 +%d蓝" % [hv, mv]
		if pv > 0:
			tag += " -%d" % pv
		_spawn_floating_text(cell_to_screen(ally["cell"]) - Vector2(0, 84), tag, Color(0.54, 0.96, 0.72))
		var pmsg := "并微拉顺位 -%d" % pv if pv > 0 else ""
		_add_log("%s 施展「%s」为 %s 补给 %d 气血与 %d 内力%s！" % [attacker["name"], sk_name, ally["name"], hv, mv, pmsg])
	elif eff == "logistics_overdrive":
		var hv := int(sk.get("effect_value", 55))
		var mv := int(sk.get("mp_restore", 35))
		var pv := int(sk.get("pull_value", 38))
		var ab := int(sk.get("atk_bonus", 6))
		var db := int(sk.get("def_bonus", 6))
		ally["hp"] = mini(int(ally["max_hp"]), int(ally["hp"]) + hv)
		ally["mp"] = mini(int(ally["max_mp"]), int(ally["mp"]) + mv)
		ally["next_time"] = maxf(0.0, float(ally["next_time"]) - TimelineEngine.compute_push_delta(ally, pv))
		ally["atk_buff"] = maxi(int(ally.get("atk_buff", 0)), ab)
		ally["atk_buff_turns"] = 2
		ally["def_buff"] = maxi(int(ally.get("def_buff", 0)), db)
		ally["def_buff_turns"] = 2
		_refresh_unit_visual(ally)
		_spawn_floating_text(cell_to_screen(ally["cell"]) - Vector2(0, 84), "筹饷 +%d血+%d蓝 -%d" % [hv, mv, pv], Color(1.0, 0.90, 0.40))
		_add_log("%s 施展「%s」倾囊补给 %s（+%d血/+%d蓝/顺位-%d/攻防+%d）！" % [attacker["name"], sk_name, ally["name"], hv, mv, pv, ab])
	else:
		var hv := int(sk.get("effect_value", 50))
		ally["hp"] = mini(int(ally["max_hp"]), int(ally["hp"]) + hv)
		_refresh_unit_visual(ally)
		_spawn_floating_text(cell_to_screen(ally["cell"]) - Vector2(0, 84), "+%d 气血" % hv, Color(0.45, 0.98, 0.56))
		_add_log("%s 施展「%s」为 %s 恢复 %d 点气血。" % [attacker["name"], sk_name, ally["name"], hv])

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
			_apply_ally_support_effect(attacker, sk, ally)
		return

	if ttype == "ally_aoe":
		var rad := int(sk.get("aoe_radius", 2))
		AudioManager.play_sfx("click")
		var ally_targets: Array[Dictionary] = []
		for u in units:
			if bool(u["alive"]) and String(u["team"]) == String(attacker["team"]):
				if BattleAI.manhattan(attacker["cell"], u["cell"]) <= rad:
					ally_targets.append(u)
		for u in ally_targets:
			_apply_ally_support_effect(attacker, sk, u)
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
		if fire_barrels.has(target_cell):
			detonate_fire_barrel(target_cell, String(attacker["name"]))
		else:
			_add_log("%s 施展「%s」，周围暂无敌军。" % [attacker["name"], sk_name])
		return

	var barrels_to_pop: Array[Vector2i] = []
	for t in targets:
		var atk_val := float(int(attacker["atk"]) + int(attacker.get("atk_buff", 0)) - int(attacker.get("atk_debuff", 0)))
		if String(attacker.get("equipped_passive", "")) == "passive_luoyi" and float(attacker["hp"]) / maxf(1.0, float(attacker["max_hp"])) < 0.6:
			atk_val *= 1.22
		var def_val := float(int(t["def"]) + int(t.get("def_buff", 0)))
		if eff == "armor_pierce":
			def_val = maxf(0.0, def_val - float(sk.get("effect_value", 6)))
		elif eff == "star_reversal":
			def_val = maxf(0.0, def_val - float(sk.get("armor_pierce", 8)))
		var raw := atk_val * float(sk.get("power_mult", 1.0)) - def_val * 0.45
		var dmg := maxi(10, int(round(raw)))
		t["hp"] = maxi(0, int(t["hp"]) - dmg)
		var extra_msg := ""
		var target_has_mingbian := _team_has_passive(String(t.get("team", "")), "qingyi_mingbian")
		if eff == "stagger_push":
			var push := int(sk.get("effect_value", 60))
			t["next_time"] += TimelineEngine.compute_push_delta(t, push)
			extra_msg = "，震击推条 +%d！" % push
		elif eff == "star_reversal":
			var push := int(sk.get("effect_value", 54))
			var pull := int(sk.get("steal_pull", 18))
			t["next_time"] += TimelineEngine.compute_push_delta(t, push)
			extra_msg = "，九曜破防并逆转时序（敌+%d / 己-%d）！" % [push, pull]
		elif eff == "timeline_steal":
			var push := int(sk.get("effect_value", 44))
			var pull := int(sk.get("steal_pull", 26))
			t["next_time"] += TimelineEngine.compute_push_delta(t, push)
			extra_msg = "，窃取时序（敌+%d / 己-%d）！" % [push, pull]
		elif eff == "slow_and_push":
			var push := int(sk.get("effect_value", 38))
			t["next_time"] += TimelineEngine.compute_push_delta(t, push)
			if target_has_mingbian:
				extra_msg = "，推条 +%d（缓行被荀彧「清议明辨」化解）！" % push
			else:
				t["slow_turns"] = 2
				extra_msg = "，减速并推条 +%d！" % push
		elif eff == "weaken_atk":
			if target_has_mingbian:
				extra_msg = "（降攻被荀彧「清议明辨」化解）！"
			else:
				t["atk_debuff"] = int(sk.get("effect_value", 6))
				extra_msg = "，威慑降攻！"
		elif eff == "diplomatic_pacify":
			var push := int(sk.get("effect_value", 40))
			var drop := int(sk.get("atk_drop", 8))
			var mp_back := int(sk.get("self_mp_gain", 10))
			t["next_time"] += TimelineEngine.compute_push_delta(t, push)
			if not target_has_mingbian:
				t["atk_debuff"] = maxi(int(t.get("atk_debuff", 0)), drop)
			if mp_back > 0:
				attacker["mp"] = mini(int(attacker["max_mp"]), int(attacker["mp"]) + mp_back)
				_refresh_unit_visual(attacker)
			extra_msg = "，调停折锋（敌推条+%d · 降攻-%d · 自回+%d蓝）！" % [push, drop, mp_back]

		var pos: Vector2 = cell_to_screen(t["cell"]) - Vector2(0, 82)
		var tag_txt := " 九曜星落!" if eff == "star_reversal" else (" 调停折锋!" if eff == "diplomatic_pacify" else (" 窃条!" if eff == "timeline_steal" else (" 震击!" if eff == "stagger_push" else (" 缓行!" if eff == "slow_and_push" else ""))))
		var float_col := Color(0.55, 0.96, 1.0) if eff == "star_reversal" else Color(1.0, 0.88, 0.35)
		_spawn_floating_text(pos, "-%d%s" % [dmg, tag_txt], float_col)
		_add_log("%s 施展「%s」命中 %s 造成 %d 伤害%s" % [attacker["name"], sk_name, t["name"], dmg, extra_msg])

		if int(t["hp"]) <= 0:
			t["alive"] = false
			_add_log("【击破】%s 倒下！" % t["name"])
		_refresh_unit_visual(t)

		# Pure tactical rule: striking an enemy adjacent to a live Fire-Oil Barrel ignites it!
		for bcell in fire_barrels.keys():
			if BattleAI.manhattan(Vector2i(t["cell"]), Vector2i(bcell)) <= 1 and not barrels_to_pop.has(bcell):
				barrels_to_pop.append(bcell)

	for bcell in barrels_to_pop:
		detonate_fire_barrel(bcell, String(attacker["name"]))

func detonate_fire_barrel(barrel_cell: Vector2i, trigger_name: String) -> int:
	if not fire_barrels.has(barrel_cell):
		return 0
	var holder: Node2D = fire_barrels[barrel_cell]
	fire_barrels.erase(barrel_cell)
	obstacles.erase(barrel_cell)
	astar.set_point_solid(barrel_cell, false)
	if is_instance_valid(holder):
		holder.queue_free()
	AudioManager.play_sfx("hit")
	_spawn_floating_text(cell_to_screen(barrel_cell) - Vector2(0, 56), "火油引爆! +38推条", Color(1.0, 0.48, 0.16))
	var hit_cnt := 0
	for u in units:
		if bool(u["alive"]) and String(u["team"]) == "enemy":
			if BattleAI.manhattan(Vector2i(u["cell"]), barrel_cell) <= 1:
				hit_cnt += 1
				u["hp"] = maxi(0, int(u["hp"]) - 36)
				u["next_time"] += TimelineEngine.compute_push_delta(u, 38)
				_spawn_floating_text(cell_to_screen(u["cell"]) - Vector2(0, 102), "灼伤 -36", Color(1.0, 0.42, 0.16))
				if int(u["hp"]) <= 0:
					u["alive"] = false
					_add_log("【火油焚破】%s 在爆炸中溃倒！" % u["name"])
				_refresh_unit_visual(u)
	_add_log("【火油引爆】%s 触发柴桑水坞火油桶！波及 %d 名敌军（各受 36 灼伤、时序推后 +38）且打通该格路径！" % [trigger_name, hit_cnt])
	_redraw_grid()
	return hit_cnt

func _spawn_floating_text(pos: Vector2, txt: String, col: Color) -> void:
	# Prune expired float boxes and resolve non-overlapping vertical/horizontal lanes
	var now_ms := Time.get_ticks_msec()
	var kept: Array[Dictionary] = []
	for item in _active_float_rects:
		if int(item["expire_ms"]) > now_ms:
			kept.append(item)
	_active_float_rects = kept

	var pill := PanelContainer.new()
	var border_col := Color(col.r, col.g, col.b, 0.88)
	pill.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.09, 0.06, 0.04, 0.90), border_col, 2, 6))
	pill.z_index = 26

	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", UITheme.get_title_font())
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.03, 0.02, 0.98))
	l.add_theme_constant_override("outline_size", 3)
	pill.add_child(l)
	add_child(pill)

	# Compute compact bounding box width from character count (CJK ~16px, ASCII ~9px) + padding
	var est_w := 24.0
	for i in range(txt.length()):
		est_w += 16.0 if txt.unicode_at(i) > 127 else 9.5
	est_w = clampf(est_w, 84.0, 236.0)
	var est_h := 28.0
	pill.custom_minimum_size = Vector2(est_w, est_h)
	pill.size = Vector2(est_w, est_h)

	var place := Vector2(clampf(pos.x - est_w * 0.5, 304.0, 990.0 - est_w), clampf(pos.y - 16.0, 128.0, 540.0))
	var cand_rect := Rect2(place, Vector2(est_w + 6.0, est_h + 6.0))
	for _attempt in range(12):
		var hit := false
		for item in _active_float_rects:
			if cand_rect.intersects(Rect2(item["rect"])):
				hit = true
				break
		if not hit:
			break
		# Prefer stacking cleanly upward first; if near top timeline bar, fan laterally inside safe arena
		if place.y - 32.0 >= 126.0:
			place.y -= 32.0
		else:
			var nudge := est_w + 10.0 if (_attempt % 2 == 0) else -(est_w + 10.0)
			place.x = clampf(place.x + nudge, 304.0, 990.0 - est_w)
			place.y = clampf(pos.y - 16.0 - float((_attempt / 2) * 30), 126.0, 540.0)
		cand_rect = Rect2(place, Vector2(est_w + 6.0, est_h + 6.0))

	pill.position = place
	_active_float_rects.append({"rect": cand_rect, "expire_ms": now_ms + 980})

	var tw := create_tween()
	tw.tween_property(pill, "position:y", place.y - 24.0, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(pill, "modulate:a", 0.0, 0.36)
	tw.tween_callback(pill.queue_free)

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
	if battle_mode == "tutorial":
		GameState.tutorial_completed = true
		GameState.heal_party_full()
		_result_lbl.text = GameState.format_text("[center][b]演武试招完成！[/b][/center]\n\n" + \
			"左慈抚须笑道：「不错！{player_name}已摸清移动步数、招式耗时与顺位推演的窍门。今后纵横九州，善用快慢时序与撤退保命，方能以弱胜强！」\n\n" + \
			"随时可沿东南石阶出谷进入中原局部大地图，自由前往槐荫镇或探索四方！")
		for c in _result_btn_box.get_children(): c.queue_free()
		var back_cv := Button.new()
		back_cv.text = "返回云谷观星台"
		back_cv.custom_minimum_size = Vector2(240, 50)
		UITheme.style_jade_button(back_cv)
		back_cv.pressed.connect(func():
			AudioManager.play_sfx("click")
			SceneRouter.go_to("cloud_valley_observatory", return_pos)
		)
		_result_btn_box.add_child(back_cv)
		_result_modal.visible = true
		return

	if battle_mode == "wild":
		var enemy_ids: Array = []
		for u in units:
			if String(u.get("team", "")) == "enemy":
				enemy_ids.append(String(u.get("char_id", "")))
		var reg_id := String(SceneRouter.battle_config.get("region_id", "plains_grassland"))
		var rw := EncounterSystem.compute_wild_rewards(GameState, reg_id, enemy_ids)
		var exp_sum := int(rw["exp"])
		var jp_sum := int(rw["jp"])
		var silver_pct := GameState.get_party_silver_bonus_pct()
		var silver_drop := int(round(float(int(rw["silver"])) * (1.0 + float(silver_pct) / 100.0)))
		var drop_id := String(rw.get("drop_item", ""))
		GameState.gold += silver_drop
		GameState.grant_party_exp(exp_sum)
		var jp_gained: Dictionary = GameState.grant_party_jp(jp_sum)
		GameState.encounter_cooldown = maxi(GameState.encounter_cooldown, 18)
		TradeSystem.restock_all_cities(GameState, 1)
		var drop_line := ""
		if drop_id != "":
			GameState.add_item(drop_id, 1)
			var dname := String(DataRegistry.get_item(drop_id).get("name", drop_id))
			drop_line = "・地貌战利掉落：【%s】×1\n" % dname
		var weak_note := "（低阶草野区保持固定强度，重复清剿收益适度递减）\n" if bool(rw.get("is_weak_zone", false)) else ""
		var silver_note := "（含鲁肃「敦厚长者」+%d%%）" % silver_pct if silver_pct > 0 else ""
		var jp_lines: Array[String] = []
		for cid in GameState.party_order:
			var m: Dictionary = GameState.party[cid]
			jp_lines.append("%s +%d JP（余 %d）" % [m["name"], int(jp_gained.get(cid, jp_sum)), int(m.get("jp", 0))])
		_result_lbl.text = GameState.format_text("[center][b]野外遭遇大捷！[/b][/center]\n\n" + \
			"成功击退地貌敌群，战利与武学心得已独立结算：\n" + weak_note + "\n" + \
			"・缴获银两：+%d 两%s（当前 %d 两）\n" % [silver_drop, silver_note, GameState.gold] + \
			drop_line + \
			"・全队等级经验 EXP：+%d\n" % exp_sum + \
			"・角色独立 JP：%s\n\n" % "；".join(jp_lines) + \
			"已附带 18 步安全冷却，返回大地图原位后可继续探索或回城补给！")
		for c in _result_btn_box.get_children(): c.queue_free()
		var back_ow := Button.new()
		back_ow.text = "整装返回大地图原位"
		back_ow.custom_minimum_size = Vector2(240, 50)
		UITheme.style_jade_button(back_ow)
		back_ow.pressed.connect(func():
			AudioManager.play_sfx("click")
			var ret := EncounterSystem.consume_return_point(return_scene, return_pos)
			GameState.player_dir = String(ret["dir"])
			SceneRouter.go_to(String(ret["scene"]), Vector2(ret["pos"]))
		)
		_result_btn_box.add_child(back_ow)
		_result_modal.visible = true
		return

	if battle_mode == "xuchang_tuntian":
		GameState.world_flags["xuchang_tuntian_won"] = true
		var exp_t := 88
		var jp_t := 96
		GameState.grant_party_exp(exp_t)
		var jp_map_t: Dictionary = GameState.grant_party_jp(jp_t)
		GameState.claim_reward_once("xuchang_tuntian_battle_victory", {"gold": 95})
		GameState.heal_party_full()
		_result_lbl.text = GameState.format_text("[center][b]许昌护田大捷 · 崔氏豪奴溃散！[/b][/center]\n\n" + \
			"你与荀彧联手击退企图强拔流民田界的崔氏豪奴与私庄弩手，保住四十户屯田青苗！\n\n" + \
			"・缴获官罚银：+95 两\n" + \
			"・全队 EXP +%d · 独立 JP +%d\n\n" % [exp_t, int(jp_map_t.get(GameState.PROTAGONIST_ID, jp_t))] + \
			"快回朱雀大街官署前与荀彧定策归田！")
		for c in _result_btn_box.get_children(): c.queue_free()
		var back_xc := Button.new()
		back_xc.text = "返回许昌朱雀大街"
		back_xc.custom_minimum_size = Vector2(240, 50)
		UITheme.style_jade_button(back_xc)
		back_xc.pressed.connect(func():
			AudioManager.play_sfx("click")
			var ret := EncounterSystem.consume_return_point("xuchang_main_street", Vector2(960, 560))
			GameState.player_dir = String(ret["dir"])
			SceneRouter.go_to(String(ret["scene"]), Vector2(ret["pos"]))
		)
		_result_btn_box.add_child(back_xc)
		_result_modal.visible = true
		return

	if battle_mode == "xuchang_granary":
		GameState.world_flags["xuchang_granary_cleared"] = true
		var exp_g := 80
		var jp_g := 95
		GameState.grant_party_exp(exp_g)
		var jp_map_g: Dictionary = GameState.grant_party_jp(jp_g)
		GameState.claim_reward_once("xuchang_granary_victory", {"gold": 90, "item": "xuchang_clue_luheng_letter"})
		GameState.heal_party_full()
		_result_lbl.text = GameState.format_text("[center][b]城西官仓大捷 · 暗脉私兵溃散！[/b][/center]\n\n" + \
			"成功击破官仓假校尉与蒙面私兵，起获被私扣的三百石救荒粮与【司天暗脉密函】！\n\n" + \
			"・缴获银两：+90 两\n" + \
			"・全队 EXP +%d · 独立 JP +%d\n\n" % [exp_g, int(jp_map_g.get(GameState.PROTAGONIST_ID, jp_g))] + \
			"快回朱雀大街告知郭嘉先生，共结同行之盟！")
		for c in _result_btn_box.get_children(): c.queue_free()
		var back_yard := Button.new()
		back_yard.text = "押账返回城西官仓"
		back_yard.custom_minimum_size = Vector2(240, 50)
		UITheme.style_crimson_button(back_yard)
		back_yard.pressed.connect(func():
			AudioManager.play_sfx("click")
			var ret := EncounterSystem.consume_return_point("xuchang_granary_yard", Vector2(780, 620))
			GameState.player_dir = String(ret["dir"])
			SceneRouter.go_to(String(ret["scene"]), Vector2(ret["pos"]))
		)
		_result_btn_box.add_child(back_yard)
		_result_modal.visible = true
		return

	if battle_mode == "stele_trial":
		GameState.world_flags["nanyang_stele_trial_won"] = true
		var exp_s := 78
		var jp_s := 84
		GameState.grant_party_exp(exp_s)
		var jp_map_s: Dictionary = GameState.grant_party_jp(jp_s)
		GameState.heal_party_full()
		_result_lbl.text = GameState.format_text("[center][b]宛西天璇试锋胜出！[/b][/center]\n\n" + \
			"守碑武人拱手赞叹你的剑意，已开启古碑暗匣！\n\n" + \
			"・全队 EXP +%d · 独立 JP +%d\n\n" % [exp_s, int(jp_map_s.get(GameState.PROTAGONIST_ID, jp_s))] + \
			"返回宛西古驿领取【星碑拓片·天璇】与【青霜星纹剑】！")
		for c in _result_btn_box.get_children(): c.queue_free()
		var back_st := Button.new()
		back_st.text = "返回宛西古驿领奖"
		back_st.custom_minimum_size = Vector2(240, 50)
		UITheme.style_jade_button(back_st)
		back_st.pressed.connect(func():
			AudioManager.play_sfx("click")
			var ret := EncounterSystem.consume_return_point("nanyang_west_post", Vector2(780, 480))
			GameState.player_dir = String(ret["dir"])
			SceneRouter.go_to(String(ret["scene"]), Vector2(ret["pos"]))
		)
		_result_btn_box.add_child(back_st)
		_result_modal.visible = true
		return

	if battle_mode == "chaisang_dock":
		GameState.world_flags["chaisang_dock_cleared"] = true
		var exp_c := 90
		var jp_c := 98
		GameState.grant_party_exp(exp_c)
		var jp_map_c: Dictionary = GameState.grant_party_jp(jp_c)
		GameState.claim_reward_once("chaisang_dock_victory", {"gold": 100, "item": "fake_oil_seal"})
		GameState.heal_party_full()
		_result_lbl.text = GameState.format_text("[center][b]柴桑水坞大捷 · 伪商走私团溃散！[/b][/center]\n\n" + \
			"你与甘宁借火油桶阵破敌击溃伪商水贼督战，当场查获【暗脉火油货票】并洗清船夫与甘宁冤屈！\n\n" + \
			"・缴获银两：+100 两\n" + \
			"・全队 EXP +%d · 独立 JP +%d\n\n" % [exp_c, int(jp_map_c.get(GameState.PROTAGONIST_ID, jp_c))] + \
			"返回柴桑水坞栈桥，与甘宁、鲁肃共商江东之盟！")
		for c in _result_btn_box.get_children(): c.queue_free()
		var back_pier := Button.new()
		back_pier.text = "返回柴桑水坞栈桥"
		back_pier.custom_minimum_size = Vector2(240, 50)
		UITheme.style_crimson_button(back_pier)
		back_pier.pressed.connect(func():
			AudioManager.play_sfx("click")
			var ret := EncounterSystem.consume_return_point("chaisang_dock_pier", Vector2(720, 560))
			GameState.player_dir = String(ret["dir"])
			SceneRouter.go_to(String(ret["scene"]), Vector2(ret["pos"]))
		)
		_result_btn_box.add_child(back_pier)
		_result_modal.visible = true
		return

	if battle_mode == "nanyang_pursuit":
		GameState.world_flags["nanyang_pursuit_cleared"] = true
		var exp_n := 88
		var jp_n := 96
		GameState.grant_party_exp(exp_n)
		var jp_map_n: Dictionary = GameState.grant_party_jp(jp_n)
		GameState.claim_reward_once("nanyang_pursuit_victory", {"gold": 95})
		GameState.heal_party_full()
		_result_lbl.text = GameState.format_text("[center][b]宛西破围大捷 · 河东追兵溃退！[/b][/center]\n\n" + \
			"你与关羽并肩击退河东追捕校尉与骑卒，宛西古驿危机解除！\n\n" + \
			"・缴获盘缠：+95 两\n" + \
			"・全队 EXP +%d · 独立 JP +%d\n\n" % [exp_n, int(jp_map_n.get(GameState.PROTAGONIST_ID, jp_n))] + \
			"返回宛西古驿，与关云长正式结盟同行！")
		for c in _result_btn_box.get_children(): c.queue_free()
		var back_post := Button.new()
		back_post.text = "收刀返回宛西古驿"
		back_post.custom_minimum_size = Vector2(240, 50)
		UITheme.style_crimson_button(back_post)
		back_post.pressed.connect(func():
			AudioManager.play_sfx("click")
			var ret := EncounterSystem.consume_return_point("nanyang_west_post", Vector2(720, 560))
			GameState.player_dir = String(ret["dir"])
			SceneRouter.go_to(String(ret["scene"]), Vector2(ret["pos"]))
		)
		_result_btn_box.add_child(back_post)
		_result_modal.visible = true
		return

	var route_item := "qingyu_pendant" if GameState.route_choice == "diplomacy" else "huben_bracer"
	var route_item_name := String(DataRegistry.get_item(route_item).get("name", route_item))
	GameState.claim_reward_once("gudu_battle_victory", {
		"gold": 120,
		"exp": 110,
		"jp": 95,
		"item": route_item
	})
	GameState.quest_stage = maxi(GameState.quest_stage, 3)
	GameState.heal_party_full()

	var partner_text := "{player_name}与许褚功力精进" if GameState.has_hero("xu_chu") else "{player_name}独战建功，功力精进"
	_result_lbl.text = GameState.format_text("[center][b]古渡大捷 · 黑风寨溃败！[/b][/center]\n\n" + \
		"救荒粮车与被押乡亲尽数获救，众乡民已连夜押粮返回槐荫镇！\n\n" + \
		"・战利品银两：+120 两\n" + \
		"・全队历练经验：+110（%s）\n" % partner_text + \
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
	if _minimap_view:
		_minimap_view.queue_redraw()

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

			if fire_barrels.has(c):
				fill_col = Color(0.95, 0.44, 0.14, 0.42)
				line_col = Color(1.0, 0.80, 0.30, 0.92)
			elif obstacles.has(c):
				fill_col = Color(0.24, 0.19, 0.14, 0.26)
			elif battle_phase == "player_input" and not current_unit.is_empty():
				var dist_from_cur := BattleAI.manhattan(current_unit["cell"], c)
				if input_mode == "move_select" and moved_steps_this_turn == 0 and reachable_cells.has(c) and c != current_unit["cell"]:
					fill_col = Color(0.18, 0.62, 0.56, 0.38)
					line_col = Color(0.76, 0.98, 0.90, 0.85)
				elif input_mode == "target_select" or input_mode == "submenu_skill":
					if ttype == "self_aoe" and dist_from_cur <= sk_aoe and dist_from_cur >= 1:
						fill_col = Color(0.86, 0.28, 0.20, 0.40)
					elif ttype == "ally_aoe" and dist_from_cur <= sk_aoe:
						fill_col = Color(0.24, 0.78, 0.56, 0.42)
						line_col = Color(0.76, 0.98, 0.86, 0.92)
					elif (ttype == "enemy" or ttype == "ally") and dist_from_cur <= sk_range and dist_from_cur >= 1:
						fill_col = Color(0.86, 0.26, 0.18, 0.40) if ttype == "enemy" else Color(0.30, 0.78, 0.42, 0.40)
						line_col = Color(1.0, 0.84, 0.45, 0.92)
				if c == current_unit["cell"]:
					fill_col = Color(0.98, 0.84, 0.34, 0.44)
					line_col = Color(1.0, 0.96, 0.60, 1.0)
				if c == hovered_cell:
					line_col = Color(1.0, 0.98, 0.80, 1.0)
				if c == minimap_focus_cell:
					_grid_overlay.draw_arc(ctr, 24.0, 0.0, TAU, 24, Color(1.0, 0.92, 0.34, 0.92), 2.8)

			_grid_overlay.draw_colored_polygon(poly, fill_col)
			poly.append(poly[0])
			_grid_overlay.draw_polyline(poly, line_col, 2.4 if c == hovered_cell else 1.4)


class _BattleMinimapView extends Control:
	signal cell_clicked(cell: Vector2i)

	var battle_ref: Node = null

	func _cell_pt(c: Vector2i) -> Vector2:
		var ox := size.x * 0.52
		var oy := 16.0
		var sx := Vector2(9.2, 4.4)
		var sy := Vector2(-9.2, 4.4)
		return Vector2(ox, oy) + sx * float(c.x) + sy * float(c.y)

	func _gui_input(event: InputEvent) -> void:
		if battle_ref == null:
			return
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var best_c := Vector2i(-1, -1)
			var best_d := 14.0
			for y in range(6):
				for x in range(8):
					var c := Vector2i(x, y)
					var d: float = event.position.distance_to(_cell_pt(c))
					if d < best_d:
						best_d = d
						best_c = c
			if best_c.x >= 0:
				cell_clicked.emit(best_c)
				accept_event()

	func _draw() -> void:
		if battle_ref == null:
			return
		# Viewport frame border representing current visible tactical arena
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.11, 0.09, 0.07, 0.92), true)
		draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)), Color(0.84, 0.72, 0.44, 0.55), false, 1.2)

		var hx := Vector2(4.4, 2.1)
		var hy := Vector2(-4.4, 2.1)
		for y in range(6):
			for x in range(8):
				var c := Vector2i(x, y)
				var ctr := _cell_pt(c)
				var poly := PackedVector2Array([ctr - hx - hy, ctr + hx - hy, ctr + hx + hy, ctr - hx + hy])
				var col := Color(0.58, 0.50, 0.36, 0.55)
				if battle_ref.fire_barrels.has(c):
					col = Color(1.0, 0.52, 0.14, 0.95)
				elif battle_ref.obstacles.has(c):
					col = Color(0.32, 0.30, 0.28, 0.95)
				elif c == battle_ref.minimap_focus_cell:
					col = Color(0.98, 0.88, 0.36, 0.80)
				draw_colored_polygon(poly, col)

		for u in battle_ref.units:
			if not bool(u.get("alive", false)):
				continue
			var ctr := _cell_pt(Vector2i(u["cell"]))
			var is_ally := String(u["team"]) == "ally"
			var is_cur: bool = (not battle_ref.current_unit.is_empty()) and String(u["uid"]) == String(battle_ref.current_unit.get("uid", ""))
			if is_cur:
				draw_arc(ctr, 6.2, 0.0, TAU, 16, Color(1.0, 0.93, 0.36), 1.8)
			draw_circle(ctr, 3.8, Color(0.28, 0.88, 0.64) if is_ally else Color(0.95, 0.30, 0.24))
