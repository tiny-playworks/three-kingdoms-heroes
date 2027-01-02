extends Node2D

# True 2:1 Isometric Diamond Tactical Grid (8x6) with Classic In-Scene Vertical Command Menu
# (Implements BATTLE_UI_DIRECTION.md: Top Timeline, In-Scene Vertical Main/Submenu, Bottom Status-Only!)

const GRID_W: int = 8
const GRID_H: int = 6
# Round 21 Expanded 2:1 Isometric Arena (+111% board area: 896x420 inside slim 68px top / 74px bottom HUD!)
const ISO_ORIGIN := Vector2(576, 192)
const STEP_X := Vector2(64, 30)
const STEP_Y := Vector2(-64, 30)

const BATTLE_ITEMS := [
	{"id": "jinchuang_balm", "name": "金疮药", "sub": "恢复 65 气血  ·  耗 78", "desc": "上好外伤良药，立回 65 点气血（消耗 78 时序）。", "delay": 78, "accent": "jade", "kind": "hp", "val": 65},
	{"id": "cloud_valley_herbs", "name": "云谷草药散", "sub": "恢复 45 气血  ·  耗 72", "desc": "云谷灵草所制轻散，立回 45 点气血（轻量耗时 72）。", "delay": 72, "accent": "jade", "kind": "hp", "val": 45},
	{"id": "huiqi_pill", "name": "回气丸", "sub": "恢复 35 内力  ·  耗 70", "desc": "凝神益气丹药，立回 35 点内力以续发绝技（耗时 70）。", "delay": 70, "accent": "crimson", "kind": "mp", "val": 35}
]

@export var is_story_battle: bool = true

const Board := preload("res://scripts/combat/battle_board.gd")
const Resolver := preload("res://scripts/combat/battle_resolver.gd")
const Outcome := preload("res://scripts/combat/battle_outcome.gd")
var terrain := Board.new()
var rules := Resolver.new(terrain)
var outcome_rule: Dictionary
var _walk_tree := {}
var _old_facing := Vector2i.ZERO
var _objective: Label
var battle_mode := "story"
var return_scene: String = "huaiyin_town"
var return_pos: Vector2 = preload("res://scripts/world/huaiyin_paving.gd").gudu_return()

var astar: AStarGrid2D
var obstacles: Dictionary = {}
var fire_barrels: Dictionary = {}
var units: Array[Dictionary] = []
var unit_nodes: Dictionary = {}

var current_unit: Dictionary = {}
var turn_start_cell: Vector2i = Vector2i.ZERO
var _turn_start_dir := "SE"
var moved_steps_this_turn: int = 0
var reachable_cells: Dictionary = {}
var selected_skill_id: String = "basic_attack"
var hovered_cell: Vector2i = Vector2i(-1, -1)

# battle_phase: intro | player_input | animating | enemy_turn | victory | defeat | retreated
var battle_phase: String = "intro"
# idle | main_menu | submenu_skill | submenu_item | confirm_retreat | move_select | target_select
var input_mode := "idle"
var _menu_anchor := Vector2.ZERO
var _inspected_uid := ""
var _inspector: PanelContainer
var _actor_panel: PanelContainer
var _history: Array[String] = []

var _ysort: Node2D
var _grid_overlay: Node2D
var _ui_layer: CanvasLayer
var _timeline_row: HBoxContainer
var _preview_lbl: Label
var _actor_portrait: TextureRect
var _actor_name_lbl: Label
var _actor_hp_bar: ProgressBar
var _actor_hp_lbl: Label
var _actor_mp_bar: ProgressBar
var _actor_mp_lbl: Label
var _actor_stats_lbl: Label
var _mode_badge_lbl: Label
var _mode_hint_lbl: Label

# Classic In-Scene Vertical Command Menu + In-Place Secondary Submenu (Zero Card Stacking!)
var _cmd_menu_panel: PanelContainer
var _cmd_menu_vbox: VBoxContainer
var _cmd_buttons: Array[Button] = []

var _submenu_panel: PanelContainer
var _submenu_title: Label
var _target_step: Label
var _submenu_vbox: VBoxContainer
var _submenu_desc_lbl: Label
var _submenu_buttons: Array[Button] = []
var _hover_path_cells: Array[Vector2i] = []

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
	GameState.discover("troops")
	var cfg: Dictionary = SceneRouter.battle_config
	battle_mode = String(cfg.get("mode","story"))
	outcome_rule = Outcome.contract(cfg)
	if cfg.has("is_story_battle"):
		is_story_battle = bool(cfg["is_story_battle"])
	else:
		is_story_battle = (battle_mode == "story")
	return_scene = String(cfg.get("return_scene", "cloud_valley_observatory" if battle_mode == "tutorial" else "huaiyin_town"))
	if cfg.has("return_pos") and cfg["return_pos"] is Vector2:
		return_pos = Vector2(cfg["return_pos"])
	elif battle_mode == "tutorial":
		return_pos = GameState.Valley.TRAINING

	_setup_background_and_layers()
	_setup_grid()
	_spawn_units()
	_build_ui()
	_dialogue = DialogueBox.new()
	add_child(_dialogue)
	_dialogue.dialogue_finished.connect(_on_intro_finished)

	AudioManager.set_soundscape("battle", "battle_bgm")
	_play_route_intro()

func _setup_background_and_layers() -> void:
	var bg := Sprite2D.new()
	var wild_biome := String(SceneRouter.battle_config.get("biome", "plains_grassland"))
	if battle_mode == "bowang_rescue" and ResourceLoader.exists("res://assets/art_han25d/scenes/bowang_battle_ground.webp"):
		bg.texture = load("res://assets/art_han25d/scenes/bowang_battle_ground.webp")
	elif battle_mode == "chaisang_lumeng_rescue" and ResourceLoader.exists("res://assets/art_han25d/scenes/chaisang_sandbar_battle_ground.webp"):
		bg.texture = load("res://assets/art_han25d/scenes/chaisang_sandbar_battle_ground.webp")
	elif (battle_mode == "chaisang_dock" or battle_mode == "chaisang_lumeng_rescue" or (battle_mode == "wild" and wild_biome == "yangtze_riverbank")) and ResourceLoader.exists("res://assets/art_han25d/scenes/chaisang_dock_battle_ground.webp"):
		bg.texture = load("res://assets/art_han25d/scenes/chaisang_dock_battle_ground.webp")
	elif battle_mode == "xuchang_granary" and ResourceLoader.exists("res://assets/art_han25d/scenes/xuchang_granary_battle_ground.webp"):
		# Formal R28 dusk stone-brick & rammed-earth granary courtyard (1280x720, zero baked grid!)
		bg.texture = load("res://assets/art_han25d/scenes/xuchang_granary_battle_ground.webp")
	elif (battle_mode == "xuchang_granary" or battle_mode == "xuchang_tuntian" or battle_mode == "nanyang_pursuit" or battle_mode == "bowang_rescue" or battle_mode == "stele_trial" or (battle_mode == "wild" and wild_biome == "mountain_woodland")) and ResourceLoader.exists("res://assets/art_han25d/scenes/granary_battle_ground.webp"):
		# Clean un-gridded packed-earth dusk battleground (fixes Round 9 double-grid clash!)
		bg.texture = load("res://assets/art_han25d/scenes/granary_battle_ground.webp")
		if battle_mode == "nanyang_pursuit" or battle_mode == "bowang_rescue":
			bg.modulate = Color(0.96, 0.92, 0.88)
		elif battle_mode == "xuchang_tuntian":
			bg.modulate = Color(1.0, 0.97, 0.90)
	elif battle_mode=="wild":
		bg.texture = load("res://assets/art_han25d/scenes/granary_battle_ground.webp")
		bg.modulate = Color(0.93,1.0,0.88)
	elif battle_mode == "tutorial" and ResourceLoader.exists("res://assets/art_han25d/scenes/cloud_valley_ground.webp"):
		bg.texture = load("res://assets/art_han25d/scenes/cloud_valley_ground.webp")
		bg.position = Vector2(-160, -90)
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
	return ISO_ORIGIN + STEP_X * float(c.x) + STEP_Y * float(c.y) - Vector2(0,16*terrain.height(c))

func screen_to_cell(pt: Vector2) -> Vector2i:
	# Raised tops overlap the diamond behind them. A cliff face belongs to
	# its upper tile, not the inaccessible sliver underneath the step.
	var best := Vector2i(-1,-1)
	var depth := -1
	for c: Vector2i in terrain.tiles:
		var delta := pt-cell_to_screen(c)
		var dy := delta.y-clampf(delta.y,0.0,16.0*terrain.height(c))
		if absf(delta.x)/64.0+absf(dy)/30.0<=1.0 and c.x+c.y>depth:
			best = c
			depth = c.x+c.y
	return best

# Anchors refer to the walk surface, not the bottom-most opaque pixel.
const TERRAIN_ART := {
	"earth_wall":[Vector2(160,191),0.33], "root_boulder":[Vector2(159,195),0.36],
	"wood_barricade":[Vector2(160,212),0.23], "mud_patch":[Vector2(160,89),0.39],
	"rubble_patch":[Vector2(160,88),0.39],
	"earthen_ramp":[Vector2(160,92),0.4], "rock_slope":[Vector2(160,102),0.4]
}

# Project only the beach top onto the perimeter. The painted soil sides
# belong to a raised tile and would read as a step if shown on deep water.
func _shore(c: Vector2i) -> void:
	var shore := Polygon2D.new()
	shore.texture = preload("res://assets/art_han25d/battle_terrain/river_edge.webp")
	shore.position = cell_to_screen(c)
	shore.z_index = 1
	var points := PackedVector2Array()
	var texels := PackedVector2Array()
	var colors := PackedColorArray()
	var faces: Array[PackedInt32Array] = []
	var axis := [-0.5,-0.32,0.32,0.5]
	for j in 4:
		for i in 4:
			var x: float = axis[i]
			var y: float = axis[j]
			points.append(x*STEP_X+y*STEP_Y)
			# Alternate along the bank so the facing texels agree at seams.
			var along := x if c.x%2==0 else -x
			var across := y if c.y>0 else -y
			texels.append(Vector2(160,104)+along*Vector2(145,73)+across*Vector2(-145,73))
			var bank_end: bool = (i==0 and obstacles.get(c+Vector2i.LEFT)!="river_edge") or (i==3 and obstacles.get(c+Vector2i.RIGHT)!="river_edge")
			colors.append(Color(1,1,1,0 if bank_end or j in [0,3] else 1))
			if j>0 and i>0:
				var k := j*4+i
				faces.append(PackedInt32Array([k-5,k-4,k,k-1]))
	shore.polygon = points
	shore.uv = texels
	shore.vertex_colors = colors
	shore.polygons = faces
	shore.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(shore)

func _terrain_piece(c: Vector2i, kind: String, solid: bool) -> void:
	var sprite := Sprite2D.new()
	var scale_v: float = TERRAIN_ART[kind][1]
	sprite.texture = load("res://assets/art_han25d/battle_terrain/"+kind+".webp")
	sprite.centered = false
	sprite.offset = -Vector2(TERRAIN_ART[kind][0])
	sprite.scale = Vector2.ONE*scale_v
	sprite.position = cell_to_screen(c)
	if kind=="wood_barricade":
		sprite.position += STEP_X*terrain.tiles[c].cover.x*0.41
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if solid:
		_ysort.add_child(sprite)
	else:
		sprite.z_index = 1
		add_child(sprite)

func _setup_grid() -> void:
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, GRID_W, GRID_H)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.update()

	terrain.configure(battle_mode,SceneRouter.battle_config.get("biome","plains_grassland"))
	obstacles = terrain.solids
	for cell: Vector2i in terrain.tiles:
		var tag: String = terrain.tiles[cell].tag
		if Board.FLOOR.has(tag):
			_terrain_piece(cell,Board.FLOOR[tag],false)
	fire_barrels.clear()
	for cell in obstacles.keys():
		astar.set_point_solid(cell, true)
		var kind := String(obstacles[cell])
		if kind == "oil_barrel":
			var bh := Node2D.new()
			bh.position = cell_to_screen(cell)
			var bsp := Sprite2D.new()
			bsp.name = "Barrel"
			if ResourceLoader.exists("res://assets/art_han25d/props/oil_barrel.webp"):
				bsp.texture = load("res://assets/art_han25d/props/oil_barrel.webp")
				bsp.centered = false
				bsp.scale = Vector2(0.46, 0.46)
				var meta: Dictionary = DirectionalSprite2D.load_manifest()["props"]["oil_barrel"]
				bsp.offset = -Vector2(float(meta["anchor_x"]), float(meta["anchor_y"]))
				bsp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			bh.add_child(bsp)
			var blbl := Label.new()
			blbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			blbl.text = "火油桶"
			blbl.position = Vector2(-36, -86)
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
		if kind=="river_edge":
			_shore(cell)
			continue
		if TERRAIN_ART.has(kind):
			_terrain_piece(cell,kind,true)
			continue
		var sp := Sprite2D.new()
		if kind=="pine":
			sp.texture = load("res://assets/art_han25d/props/central_plains_pine.webp")
			sp.scale = Vector2.ONE*0.37
			sp.offset = Vector2(0,-112)
		elif kind=="grain_cart":
			sp.texture = load("res://assets/art_han25d/props/grain_cart.webp")
			sp.scale = Vector2(0.40, 0.40)
			sp.offset = Vector2(0, -82)
		elif kind == "dummy" and ResourceLoader.exists("res://assets/art_han25d/props/training_dummy.webp"):
			sp.texture = load("res://assets/art_han25d/props/training_dummy.webp")
			sp.scale = Vector2(0.36, 0.36)
			sp.offset = Vector2(0, -102)
		elif ResourceLoader.exists("res://assets/art_han25d/props/stone_railing.webp"):
			sp.texture = load("res://assets/art_han25d/props/stone_railing.webp")
			sp.scale = Vector2(0.32, 0.32)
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
	# Spacious staggered 4-hero formation (obstacle-free across ALL maps & >=384px X clear of left menu!)
	var ally_spawns := [Vector2i(1, 1), Vector2i(2, 3), Vector2i(1, 3), Vector2i(2, 1), Vector2i(0, 3)]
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
			"cell": terrain.spawn(ally_spawns[i%ally_spawns.size()],units,"ally"),
			"alive": true,
			"slow_turns": 0,
			"atk_debuff": 0,
			"atk_buff": 0,
			"atk_buff_turns": 0,
			"def_buff": 0,
			"def_buff_turns": 0,
			"shaken": false
		}
		if battle_mode == "wild" or return_scene == "gudu_ford":
			u.hp = clampi(int(m.hp), 1, u.max_hp)
			u.mp = clampi(int(m.mp), 0, u.max_mp)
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
			"cell": terrain.spawn(ally_spawns[g_idx%ally_spawns.size()],units,"ally"),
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
		spawned_ally_ids[gid] = true
		units.append(gu)
		g_idx += 1

	var enemy_defs: Array = []
	if battle_mode == "tutorial":
		enemy_defs = [
			{"eid": "wooden_dummy", "uid": "enemy_dummy", "cell": Vector2i(4, 3), "shaken": false}
		]
	elif battle_mode == "wild" or battle_mode == "xuchang_granary" or battle_mode == "xuchang_tuntian" or battle_mode == "nanyang_pursuit" or battle_mode == "bowang_rescue" or battle_mode == "chaisang_dock" or battle_mode == "chaisang_lumeng_rescue" or battle_mode == "stele_trial":
		var wild_list: Array = Array(SceneRouter.battle_config.get("enemies", ["blade_bandit", "shield_bandit"]))
		var wb := String(SceneRouter.battle_config.get("biome", "plains_grassland"))
		var wild_cells := [Vector2i(5, 2), Vector2i(5, 4), Vector2i(6, 1), Vector2i(6, 3)]
		if battle_mode == "chaisang_dock" or battle_mode == "chaisang_lumeng_rescue" or (battle_mode == "wild" and wb == "yangtze_riverbank"):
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
			{"eid": "shield_bandit", "uid": "enemy_shield", "cell": Vector2i(5, 2), "shaken": GameState.world_flags.get("huaiyin_cart") == "knock"},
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
		u.cell = terrain.spawn(u.cell,units,"enemy")
		units.append(u)

	for u in units:
		u.facing = Vector2i.RIGHT if u.team=="ally" else Vector2i.LEFT
		_create_unit_visual(u)

func _create_unit_visual(u: Dictionary) -> void:
	var holder := Node2D.new()
	holder.position = cell_to_screen(u["cell"])
	_ysort.add_child(holder)

	var dsprite := DirectionalSprite2D.new()
	dsprite.name = "DirSprite"
	holder.add_child(dsprite)
	dsprite.setup_character(String(u.get("char_id", "")), String(u["sprite"]), 0.42, true)
	dsprite.set_direction("SE" if String(u["team"]) == "ally" else "NW")

	var is_ally := String(u["team"]) == "ally"
	var bar_border := ColorRect.new()
	bar_border.name = "HpBorder"
	bar_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_border.position = Vector2(-30, 6)
	bar_border.size = Vector2(60, 9)
	bar_border.color = Color(0.95, 0.90, 0.72, 0.85) if is_ally else Color(0.98, 0.72, 0.62, 0.85)
	holder.add_child(bar_border)

	var bar_bg := ColorRect.new()
	bar_bg.name = "HpBg"
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_bg.position = Vector2(-29, 7)
	bar_bg.size = Vector2(58, 7)
	bar_bg.color = Color(0.11, 0.08, 0.05, 0.94)
	holder.add_child(bar_bg)

	var bar_fg := ColorRect.new()
	bar_fg.name = "HpFg"
	bar_fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_fg.position = Vector2(-28, 8)
	bar_fg.size = Vector2(56, 5)
	bar_fg.color = Color(0.24, 0.84, 0.48) if is_ally else Color(0.92, 0.28, 0.22)
	holder.add_child(bar_fg)

	var npill := PanelContainer.new()
	npill.name = "NamePill"
	npill.position = Vector2(-34, -116 if dsprite.asset_tier == "real_han25d" else -92)
	if dsprite.character_id == "xu_chu":
		npill.position.y = -138 # Clear the hammer even at the top of its arc.
	npill.custom_minimum_size = Vector2(56, 19)
	npill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p_border := Color(0.34, 0.84, 0.62, 0.90) if is_ally else Color(0.94, 0.36, 0.28, 0.92)
	var p_sb := StyleBoxFlat.new()
	p_sb.bg_color = Color(0.10, 0.07, 0.04, 0.84)
	p_sb.border_color = p_border
	p_sb.set_border_width_all(1)
	p_sb.set_corner_radius_all(4)
	p_sb.content_margin_left = 6
	p_sb.content_margin_right = 6
	p_sb.content_margin_top = 1
	p_sb.content_margin_bottom = 1
	npill.add_theme_stylebox_override("panel", p_sb)
	holder.add_child(npill)

	var nl := Label.new()
	nl.name = "NameLbl"
	nl.text = String(u["name"]) + (" [惊]" if bool(u.get("shaken", false)) else "")
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nl.add_theme_font_override("font", UITheme.get_body_font())
	nl.add_theme_font_size_override("font_size", 12)
	nl.add_theme_color_override("font_color", Color(0.96, 0.99, 0.88) if is_ally else Color(1.0, 0.88, 0.80))
	npill.add_child(nl)
	_center_unit_namepill(holder)

	unit_nodes[String(u["uid"])] = holder

func _center_unit_namepill(holder: Node2D) -> void:
	if not holder.has_node("NamePill"):
		return
	var npill: PanelContainer = holder.get_node("NamePill")
	var min_w := maxf(52.0, npill.get_combined_minimum_size().x)
	npill.size = Vector2(min_w, 19.0)
	npill.position.x = -min_w * 0.5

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
	if not bool(u["alive"]) and holder.get_node("DirSprite").anim_state != "hit":
		holder.visible = false
		return
	holder.visible = true
	var bar_fg: ColorRect = holder.get_node("HpFg")
	var ratio := clampf(float(u["hp"]) / maxf(1.0, float(u["max_hp"])), 0.0, 1.0)
	bar_fg.size.x = 56.0 * ratio
	var nl: Label = holder.get_node("NamePill/NameLbl")
	var tags := ""
	if bool(u.get("shaken", false)): tags += "[惊]"
	if int(u.get("slow_turns", 0)) > 0: tags += "[缓]"
	if int(u.get("atk_debuff", 0)) > 0: tags += "[弱]"
	if int(u.get("atk_buff_turns", 0)) > 0 and int(u.get("atk_buff", 0)) > 0: tags += "[鼓]"
	if int(u.get("def_buff_turns", 0)) > 0 and int(u.get("def_buff", 0)) > 0: tags += "[护]"
	nl.text = String(u["name"]) + (" " + tags if tags != "" else "")
	_center_unit_namepill(holder)

var _quick := Label.new()
var _quick_message := ""
var _quick_until := 0

func cursor_at(screen: Vector2) -> String:
	if battle_phase != "player_input" or _dialogue.is_open() or _result_modal.visible:
		return "default_hand"
	var cell := _pointer_cell(screen)
	if input_mode == "target_select":
		return "grab_hand" if _can_target(cell) else "forbidden"
	if not _get_unit_at_cell(cell).is_empty():
		return "inspect"
	return "default_hand" if reachable_cells.has(cell) else "forbidden"

func _quick_note(words: String) -> void:
	_quick_message = words
	_quick_until = Time.get_ticks_msec()+1550

func _process(_delta: float) -> void:
	if not _quick.is_inside_tree():
		return
	_objective.visible = not _dialogue.is_open() and not _result_modal.visible
	var feedback := Time.get_ticks_msec() < _quick_until
	_quick.visible = not _dialogue.is_open() and not _result_modal.visible and (battle_phase == "player_input" or feedback)
	if not _quick.visible:
		return
	if feedback:
		_quick.text = _quick_message
		return
	var titles: Array[String] = []
	for i in Preferences.QUICK.size():
		var action := Preferences.resolved(current_unit.uid,i,current_unit.equipped_active)
		var title := Preferences.caption(action)
		if action == "" or (action not in Preferences.QUICK and action not in current_unit.equipped_active):
			title = "—"
		elif DataRegistry.items.has(action):
			title += "×%d" % GameState.get_item_count(action)
		titles.append("%d %s" % [i+1,title])
	_quick.text = "　".join(titles)

func _weapon_gate(sid: String) -> String:
	if sid in ["basic_attack","rest_wait","combat_rest"]:
		return ""
	var cid := String(current_unit.uid)
	var member: Dictionary = GameState.party.get(cid,DataRegistry.get_party_template(cid))
	var sk := DataRegistry.get_skill(sid)
	if not SkillTree.allowed(cid, sk):
		return "此人不修此路"
	if sid not in member.get("learned_skills",[]) or sid not in current_unit.equipped_active:
		return "这门招式尚未装配"
	return SkillTree.weapon_reason(member,sk)

func _skill_block(sid: String) -> String:
	var gate := _weapon_gate(sid)
	if gate != "":
		return gate
	var missing := int(DataRegistry.get_skill(sid).get("mp_cost", 0)) - int(current_unit.mp)
	return "内力不足，还差 %d 点" % missing if missing > 0 else ""

func _shortcut(index: int) -> void:
	if battle_phase != "player_input" or _dialogue.is_open() or _result_modal.visible or input_mode == "confirm_retreat":
		_quick_note("此刻无法出招")
		return
	var cid := String(current_unit.uid)
	var action := Preferences.resolved(cid,index,current_unit.equipped_active)
	_quick_until = 0
	if action == "":
		_quick_note("此键为空或对应栏位尚未装配")
		return
	for cfg in BATTLE_ITEMS:
		if cfg.id == action:
			_battle_item(cfg)
			return
	if action in ["rest_wait","combat_rest"]:
		_execute_player_action(action,current_unit.cell)
		return
	var sk := DataRegistry.get_skill(action)
	if action != "basic_attack":
		var member: Dictionary = GameState.party.get(cid,DataRegistry.get_party_template(cid))
		if action not in member.get("learned_skills",[]):
			_quick_note("此人尚未习得所绑招式")
			return
		if action not in current_unit.equipped_active or sk.get("kind") != "active":
			_quick_note("这门招式已卸下，请在武学中重新装配")
			return
	var need := _skill_block(action)
	if need != "":
		_quick_note(need)
		return
	_menu_anchor = cell_to_screen(current_unit.cell)
	_enter_target_select(action)

func _battle_item(cfg: Dictionary) -> void:
	if not GameState.has_item(cfg.id):
		_quick_note("行囊中没有" + cfg.name)
		return
	if current_unit[cfg.kind] >= current_unit["max_"+cfg.kind]:
		_quick_note("气血已满" if cfg.kind == "hp" else "内力已满")
		return
	if cfg.kind == "hp":
		_use_healing_item(cfg.id,cfg.name,cfg.val)
	else:
		_use_mp_item(cfg.id,cfg.name,cfg.val)

func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 15
	add_child(_ui_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.get_game_theme()
	_ui_layer.add_child(root)
	_quick.position = Vector2(20,681)
	_quick.size = Vector2(1240,30)
	_quick.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_quick.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_quick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quick.add_theme_color_override("font_color",Color("fff1ca"))
	_quick.add_theme_font_size_override("font_size",16)
	_quick.add_theme_stylebox_override("normal",UITheme.make_wood_panel(Color("211c18ce"),Color("a78859"),1))
	_quick.hide()
	root.add_child(_quick)
	_objective = Label.new()
	_objective.position = Vector2(16,642)
	_objective.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective.add_theme_stylebox_override("normal",UITheme.make_wood_panel(Color("201910ed"),Color("a78859"),1))
	_objective.add_theme_color_override("font_color",Color("fff1c4"))
	_objective.add_theme_font_size_override("font_size",15)
	root.add_child(_objective)
	_objective.text = Board.OBJECTIVES.get(battle_mode,"演阵")

	_inspector = PanelContainer.new()
	_inspector.position = Vector2(12, 8)
	_inspector.custom_minimum_size = Vector2(296, 0)
	_inspector.add_theme_stylebox_override("panel", UITheme.make_parchment_folio(10, 7))
	_inspector.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_inspector.hide()
	root.add_child(_inspector)
	var mid_hint_box := VBoxContainer.new()
	mid_hint_box.add_theme_constant_override("separation", 2)
	_inspector.add_child(mid_hint_box)
	mid_hint_box.size = Vector2(272, 84)
	_target_step = Label.new()
	_target_step.size.x = 272
	_target_step.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_target_step.add_theme_font_size_override("font_size", 15)
	_target_step.add_theme_color_override("font_color", Color("24544b"))
	_target_step.hide()
	mid_hint_box.add_child(_target_step)

	# TOP-RIGHT SLIM 8-SLOT TIMELINE RIBBON (Kept visible — classical lacquer styling)
	var tl_panel := PanelContainer.new()
	tl_panel.position = Vector2(320, 8)
	tl_panel.size = Vector2(948, 68)
	tl_panel.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.16, 0.11, 0.07, 0.94), Color(0.84, 0.67, 0.36), 2, 2))
	root.add_child(tl_panel)

	var tl_v := VBoxContainer.new()
	tl_v.add_theme_constant_override("separation", 3)
	tl_panel.add_child(tl_v)

	var tl_head := HBoxContainer.new()
	tl_head.add_theme_constant_override("separation", 8)
	tl_v.add_child(tl_head)
	var tl_title := Label.new()
	tl_title.text = "行动时序"
	tl_title.add_theme_font_override("font", UITheme.get_title_font())
	tl_title.add_theme_font_size_override("font_size", 13)
	tl_title.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56))
	tl_head.add_child(tl_title)

	_preview_lbl = Label.new()
	_preview_lbl.text = "准备开战"
	_preview_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_preview_lbl.clip_text = true
	_preview_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_preview_lbl.add_theme_font_size_override("font_size", 15)
	_preview_lbl.add_theme_color_override("font_color", Color(0.68, 0.98, 0.80))
	tl_head.add_child(_preview_lbl)

	_timeline_row = HBoxContainer.new()
	_timeline_row.add_theme_constant_override("separation", 5)
	tl_v.add_child(_timeline_row)

	# IN-SCENE FLOATING VERTICAL MAIN COMMAND MENU (Appears nearby on right-click!)
	_cmd_menu_panel = PanelContainer.new()
	_cmd_menu_panel.custom_minimum_size = Vector2(174, 0)
	_cmd_menu_panel.size = Vector2(174, 228)
	_cmd_menu_panel.add_theme_stylebox_override("panel", UITheme.make_lacquer_folio(8, 7))
	_cmd_menu_panel.visible = false
	root.add_child(_cmd_menu_panel)

	_cmd_menu_vbox = VBoxContainer.new()
	_cmd_menu_vbox.add_theme_constant_override("separation", 4)
	_cmd_menu_panel.add_child(_cmd_menu_vbox)

	# IN-PLACE SECONDARY VERTICAL SUBMENU (Steps into same local anchor — zero card stacking!)
	_submenu_panel = PanelContainer.new()
	_submenu_panel.custom_minimum_size = Vector2(268, 0)
	_submenu_panel.size = Vector2(268, 248)
	_submenu_panel.add_theme_stylebox_override("panel", UITheme.make_parchment_folio(9, 8))
	_submenu_panel.visible = false
	root.add_child(_submenu_panel)

	var sub_outer := VBoxContainer.new()
	sub_outer.add_theme_constant_override("separation", 5)
	_submenu_panel.add_child(sub_outer)

	var sub_hdr := HBoxContainer.new()
	sub_hdr.add_theme_constant_override("separation", 6)
	sub_outer.add_child(sub_hdr)

	_submenu_title = Label.new()
	_submenu_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_submenu_title.add_theme_font_override("font", UITheme.get_title_font())
	_submenu_title.add_theme_font_size_override("font_size", 16)
	_submenu_title.add_theme_color_override("font_color", Color(0.46, 0.16, 0.10))
	sub_hdr.add_child(_submenu_title)

	var sub_back := Button.new()
	sub_back.focus_mode = Control.FOCUS_NONE
	sub_back.text = "◀ 返回"
	sub_back.custom_minimum_size = Vector2(68, 26)
	sub_back.add_theme_font_size_override("font_size", 12)
	sub_back.pressed.connect(func():
		AudioManager.play_sfx("click")
		_open_main_menu()
	)
	sub_hdr.add_child(sub_back)

	_submenu_vbox = VBoxContainer.new()
	_submenu_vbox.add_theme_constant_override("separation", 4)
	sub_outer.add_child(_submenu_vbox)

	var desc_box := PanelContainer.new()
	desc_box.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.22, 0.15, 0.10, 0.92), Color(0.76, 0.60, 0.34), 1, 5))
	sub_outer.add_child(desc_box)

	_submenu_desc_lbl = Label.new()
	_submenu_desc_lbl.custom_minimum_size = Vector2(246, 36)
	_submenu_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_submenu_desc_lbl.add_theme_font_size_override("font_size", 14)
	_submenu_desc_lbl.add_theme_color_override("font_color", Color(0.96, 0.91, 0.78))
	desc_box.add_child(_submenu_desc_lbl)
	# ON-DEMAND UNIT STATUS CARD (Top-left 12,8 — hidden by default, appears only when inspecting a unit!)
	_actor_panel = PanelContainer.new()
	_actor_panel.position = Vector2(12, 8)
	_actor_panel.custom_minimum_size = Vector2(296, 0)
	_actor_panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_actor_panel.add_theme_stylebox_override("panel", UITheme.make_parchment_folio(8, 6))
	_actor_panel.hide()
	root.add_child(_actor_panel)

	var dh := HBoxContainer.new()
	dh.add_theme_constant_override("separation", 8)
	_actor_panel.add_child(dh)

	var p_frame := PanelContainer.new()
	p_frame.custom_minimum_size = Vector2(52, 52)
	p_frame.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.18, 0.12, 0.08), Color(0.82, 0.65, 0.35), 2, 2))
	dh.add_child(p_frame)

	_actor_portrait = TextureRect.new()
	_actor_portrait.custom_minimum_size = Vector2(44, 44)
	_actor_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_actor_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p_frame.add_child(_actor_portrait)

	var stat_vb := VBoxContainer.new()
	stat_vb.custom_minimum_size = Vector2(220, 0)
	stat_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	stat_vb.add_theme_constant_override("separation", 3)
	dh.add_child(stat_vb)

	_actor_name_lbl = Label.new()
	_actor_name_lbl.clip_text = true
	_actor_name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_actor_name_lbl.add_theme_font_override("font", UITheme.get_title_font())
	_actor_name_lbl.add_theme_font_size_override("font_size", 14)
	_actor_name_lbl.add_theme_color_override("font_color", Color(0.28, 0.13, 0.06))
	stat_vb.add_child(_actor_name_lbl)

	var bars_hb := HBoxContainer.new()
	bars_hb.add_theme_constant_override("separation", 6)
	stat_vb.add_child(bars_hb)

	var hp_pair := _make_slim_bar(108, Color(0.20, 0.66, 0.36))
	_actor_hp_bar = hp_pair["bar"]
	_actor_hp_lbl = hp_pair["lbl"]
	bars_hb.add_child(hp_pair["box"])

	var mp_pair := _make_slim_bar(104, Color(0.20, 0.48, 0.78))
	_actor_mp_bar = mp_pair["bar"]
	_actor_mp_lbl = mp_pair["lbl"]
	bars_hb.add_child(mp_pair["box"])

	_actor_stats_lbl = Label.new()
	_actor_stats_lbl.clip_text = true
	_actor_stats_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_actor_stats_lbl.add_theme_font_size_override("font_size", 12)
	_actor_stats_lbl.add_theme_color_override("font_color", Color(0.32, 0.20, 0.11))
	stat_vb.add_child(_actor_stats_lbl)


	_mode_badge_lbl = Label.new()
	_mode_badge_lbl.text = "【主指令】"
	_mode_badge_lbl.size.x = 272
	_mode_badge_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mode_badge_lbl.add_theme_font_override("font", UITheme.get_title_font())
	_mode_badge_lbl.add_theme_font_size_override("font_size", 16)
	_mode_badge_lbl.add_theme_color_override("font_color", Color(0.56, 0.18, 0.10))
	mid_hint_box.add_child(_mode_badge_lbl)

	_mode_hint_lbl = Label.new()
	_mode_hint_lbl.size.x = 272
	_mode_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mode_hint_lbl.add_theme_font_size_override("font_size", 14)
	_mode_hint_lbl.add_theme_color_override("font_color", Color(0.28, 0.16, 0.08))
	mid_hint_box.add_child(_mode_hint_lbl)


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

func _make_slim_bar(width_px: int, fill_col: Color) -> Dictionary:
	var box := Control.new()
	box.custom_minimum_size = Vector2(width_px, 16)
	var bar := ProgressBar.new()
	bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.22, 0.16, 0.11, 0.92)
	bg.set_corner_radius_all(3)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_col
	fg.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	box.add_child(bar)

	var lbl := Label.new()
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.98, 0.92))
	lbl.add_theme_color_override("font_outline_color", Color(0.10, 0.06, 0.03, 0.95))
	lbl.add_theme_constant_override("outline_size", 2)
	box.add_child(lbl)
	return {"box": box, "bar": bar, "lbl": lbl}

func _build_tactical_minimap(root: Control) -> void:
	_minimap_panel = PanelContainer.new()
	_minimap_panel.position = Vector2(1092, 486)
	_minimap_panel.size = Vector2(176, 140)
	_minimap_panel.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.17, 0.12, 0.08, 0.92), Color(0.86, 0.70, 0.38), 2, 6))
	root.add_child(_minimap_panel)

	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 3)
	_minimap_panel.add_child(mv)

	var mhdr := HBoxContainer.new()
	mv.add_child(mhdr)
	var mtitle := Label.new()
	mtitle.text = "战局小图"
	mtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mtitle.add_theme_font_override("font", UITheme.get_title_font())
	mtitle.add_theme_font_size_override("font_size", 13)
	mtitle.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56))
	mhdr.add_child(mtitle)

	_minimap_toggle_btn = Button.new()
	_minimap_toggle_btn.text = "收起"
	_minimap_toggle_btn.add_theme_font_size_override("font_size", 11)
	_minimap_toggle_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		set_minimap_collapsed(not minimap_collapsed)
	)
	mhdr.add_child(_minimap_toggle_btn)

	_minimap_view = _BattleMinimapView.new()
	_minimap_view.battle_ref = self
	_minimap_view.custom_minimum_size = Vector2(158, 86)
	_minimap_view.cell_clicked.connect(focus_cell_from_minimap)
	mv.add_child(_minimap_view)

	_minimap_legend = Label.new()
	_minimap_legend.text = "●我 ●敌 ○当前 ■障"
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
		_minimap_toggle_btn.text = "展开" if collapsed else "收起"
	if _minimap_panel:
		if collapsed:
			_minimap_panel.size = Vector2(148, 36)
			_minimap_panel.position = Vector2(1120, 590)
		else:
			_minimap_panel.size = Vector2(176, 140)
			_minimap_panel.position = Vector2(1092, 486)

func focus_cell_from_minimap(c: Vector2i) -> void:
	if battle_phase != "player_input" or _dialogue.is_open():
		return
	if c.x < 0 or c.y < 0 or c.x >= GRID_W or c.y >= GRID_H:
		return
	minimap_focus_cell = c
	if input_mode in ["target_select", "move_select"]:
		AudioManager.play_sfx("click")
		_point_at_cell(c)
		return
	hovered_cell = c
	AudioManager.play_sfx("click")
	var u := _get_unit_at_cell(c)
	if not u.is_empty():
		_inspected_uid = String(u["uid"])
		_refresh_status_strip(u)
		_actor_panel.show()
		_inspector.hide()
	else:
		_inspected_uid = ""
		_actor_panel.hide()
	_redraw_grid()

func _add_log(msg: String) -> void:
	_history.append(GameState.format_text(msg))
	if _history.size() > 6:
		_history.pop_front()
	_preview_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	_preview_lbl.tooltip_text = "\n".join(_history)

func _play_route_intro() -> void:
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	var p_xu := "res://assets/art_han25d/portraits/xu_chu.webp"
	var p_zuoci := "res://assets/art_han25d/portraits/zuoci.webp"
	var p_boss := "res://assets/art_han25d/portraits/tiezhua_xiong.webp"
	if battle_mode == "wild":
		_add_log("【荒林暗雷遭遇】林中蹿出游散流寇！胜后可得 EXP 与 JP，亦允许撤退回原位。")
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
		_add_log("【宛西天璇试锋】击败守碑武人即可赢得【青霜星纹剑】（允许撤退）。")
		_advance_to_next_turn()
		return
	if battle_mode == "chaisang_dock":
		_add_log("【柴桑水坞夜袭】甘宁助阵参战！攻击或波及「火油桶」邻格可引爆范围火伤并推后双方时序。")
		_advance_to_next_turn()
		return
	if battle_mode == "chaisang_lumeng_rescue":
		_add_log("【柴桑沙洲解围】少将吕蒙深陷水贼伏围！善用其「白衣渡江」全额无视防御与「吴下策锋」破甲护阵杀出沙洲（允许撤退）。")
		_advance_to_next_turn()
		return
	if battle_mode == "nanyang_pursuit":
		_add_log("【宛西古驿义护】关羽以助阵同袍挺身迎敌！击败河东追捕领队与骑卒即可破围解困（允许撤退）。")
		_advance_to_next_turn()
		return
	if battle_mode == "bowang_rescue":
		_add_log("【博望坡道护民战】赵云以助阵银枪同袍迎击截道游骑！善用其 5 格高机动与低耗时 2 格长枪破阵（允许撤退）。")
		_advance_to_next_turn()
		return
	if battle_mode == "tutorial":
		_dialogue.start_dialogue([
			{"speaker": "左慈", "title": "云谷演武指点", "portrait": p_zuoci,
			 "text": "{player_name}，先点金色地格走近木桩。点自己或按右键叫出指令，选「攻击」再挑一招。看准木桩脚下的准星，点下去才出手。"},
			{"speaker": "{player_name}", "title": "浑仪游侠", "portrait": p_lin,
			 "text": "我看见上头的顺位了。多走几步，或是换一记重招，下回轮到我就得晚些。"}
		])
		_add_log("【云谷演武】击破木桩或选择「结束演武」并确认，即可返回演武院。")
		return
	var lines: Array = []
	if GameState.route_choice == "diplomacy":
		var callout := "树上那位，官兵来拿私盐贩子。铁爪熊说，盐是你卖的！还替他卖命？"
		if GameState.has_item("salt_ledger"):
			callout = "树上那位，盐铁密账在我手里。铁爪熊领了三份钱，怎么签的全是你的名？"
		elif GameState.has_item("aged_herbal_wine"):
			callout = "树上那位，认得二娘的酒坛吗？昨夜你们寨主喝多了，把私盐的罪全推给了你！"
		lines.append({"speaker": "{player_name}", "title": "古渡智辩", "portrait": p_lin, "text": callout})
		lines.append({"speaker": "铁爪熊", "portrait": p_boss, "text": "胡扯！……人呢？谁叫你下树的！给我回来！"})
		_add_log("【智计诱敌】弓手逃走，铁爪熊惊疑，速度降低 18%。")
	else:
		lines.append({"speaker": "铁爪熊", "portrait": p_boss, "text": "再近一步，我就放箭。盾手，看好了车辕边那五个！"})
		_add_log("【侠勇突阵】黑风寨四人列阵，胜后可缴获【虎贲铁腕】！")
	match GameState.world_flags.get("huaiyin_cart", ""):
		"knock":
			lines.append_array(DataRegistry.huaiyin_lines("knock_battle"))
			_add_log("【车队暗号】盾匪惊疑，速度降低 18%。")
		"pot":
			lines.append_array(DataRegistry.huaiyin_lines("pot_battle"))
	if _party_fighters().has("xu_chu"):
		lines.append({"speaker": "许褚", "title": "谯郡虎痴", "portrait": p_xu,
			"text": "起！……车横稳了！{player_name}，背后交给你。禾儿，数清了人再往岸边撤！"})
	else:
		lines.append({"speaker": "{player_name}", "portrait": p_lin, "text": "都伏低！我把人引开，你们绕到车后去！"})
	_dialogue.start_dialogue(lines)

func _on_intro_finished() -> void:
	_advance_to_next_turn()

func _advance_to_next_turn() -> void:
	if _check_battle_end():
		return
	current_unit = TimelineEngine.pick_next_actor(units)
	if current_unit.is_empty():
		return
	turn_start_cell = current_unit["cell"]
	_old_facing = current_unit.facing
	_turn_start_dir = unit_nodes[current_unit.uid].get_node("DirSprite").logical_dir
	moved_steps_this_turn = 0
	selected_skill_id = "basic_attack"
	_hide_action_menus()

	if String(current_unit["team"]) == "ally":
		battle_phase = "player_input"
		_inspected_uid = ""
		_compute_reachable_cells(current_unit)
		_enter_move_ready()
		_add_log("轮到【%s】行动（速 %d）。" % [current_unit["name"], int(round(TimelineEngine.get_effective_speed(current_unit)))])
		_redraw_grid()
	else:
		battle_phase = "enemy_turn"
		_inspected_uid = ""
		reachable_cells.clear()
		_hover_path_cells.clear()
		_hide_action_menus()
		_update_timeline_ui(0, 95, false)
		_redraw_grid()
		_run_enemy_turn()

func _compute_reachable_cells(actor: Dictionary) -> void:
	_walk_tree = terrain.routes(actor.cell,actor.move,units)
	reachable_cells = _walk_tree.costs

func _refresh_status_strip(u: Dictionary = {}) -> void:
	var target: Dictionary = u if not u.is_empty() else current_unit
	if target.is_empty():
		return
	if ResourceLoader.exists(String(target.get("portrait", ""))):
		_actor_portrait.texture = load(String(target["portrait"]))
	var eff_spd := int(round(TimelineEngine.get_effective_speed(target)))
	var pass_name := ""
	if String(target.get("equipped_passive", "")) != "":
		pass_name = String(DataRegistry.get_skill(String(target["equipped_passive"])).get("name", ""))
	var tags: Array[String] = []
	if bool(target.get("shaken", false)):
		tags.append("惊")
	if int(target.get("slow_turns", 0)) > 0:
		tags.append("缓%d" % int(target["slow_turns"]))
	if int(target.get("atk_debuff", 0)) > 0:
		tags.append("弱-%d" % int(target["atk_debuff"]))
	if int(target.get("atk_buff_turns", 0)) > 0 and int(target.get("atk_buff", 0)) > 0:
		tags.append("鼓+%d" % int(target["atk_buff"]))
	if int(target.get("def_buff_turns", 0)) > 0 and int(target.get("def_buff", 0)) > 0:
		tags.append("护+%d" % int(target["def_buff"]))
	var side := "我方" if String(target.get("team", "ally")) == "ally" else "敌军"
	var tag_suffix := (" [%s]" % "·".join(tags)) if not tags.is_empty() else ""
	var disp_atk := int(target["atk"]) + int(target.get("atk_buff", 0)) - int(target.get("atk_debuff", 0))
	var disp_def := int(target["def"]) + int(target.get("def_buff", 0))
	if _actor_name_lbl:
		_actor_name_lbl.text = "%s · %s%s" % [side, String(target["name"]), tag_suffix]
		_actor_name_lbl.add_theme_color_override("font_color", Color(0.16, 0.38, 0.24) if side == "我方" else Color(0.56, 0.14, 0.10))
	if _actor_hp_bar:
		_actor_hp_bar.max_value = maxf(1.0, float(target["max_hp"]))
		_actor_hp_bar.value = float(target["hp"])
		_actor_hp_lbl.text = "血 %d/%d" % [int(target["hp"]), int(target["max_hp"])]
	if _actor_mp_bar:
		var max_mp := int(target.get("max_mp", 0))
		_actor_mp_bar.get_parent().visible = max_mp > 0
		if max_mp > 0:
			_actor_mp_bar.max_value = maxf(1.0, float(max_mp))
			_actor_mp_bar.value = float(target.get("mp", 0))
			_actor_mp_lbl.text = "蓝 %d/%d" % [int(target.get("mp", 0)), max_mp]
	var p_tail := ("  ·  " + pass_name) if pass_name != "" else ""
	_actor_stats_lbl.text = "攻%d 防%d 速%d 移%d%s" % [disp_atk, disp_def, eff_spd, int(target["move"]), p_tail]
	_actor_stats_lbl.text += "\n"+terrain.describe(target.cell)
	_actor_panel.reset_size()

func _set_mode_prompt(badge: String, hint: String) -> void:
	if _mode_badge_lbl:
		_mode_badge_lbl.text = badge
	if _mode_hint_lbl:
		_mode_hint_lbl.text = hint

func _is_shidan_active(u: Dictionary, board: Array) -> bool:
	if String(u.get("equipped_passive", "")) != "yishen_shidan":
		return false
	if float(u.get("hp", 1)) / maxf(1.0, float(u.get("max_hp", 1))) < 0.65:
		return true
	var nearby_foes := 0
	for other in board:
		if bool(other.get("alive", false)) and String(other.get("team", "")) != String(u.get("team", "")):
			if BattleAI.manhattan(Vector2i(u["cell"]), Vector2i(other["cell"])) <= 2:
				nearby_foes += 1
	return nearby_foes >= 2

func _has_honed_blade(attacker: Dictionary, sk: Dictionary) -> bool:
	return battle_mode != "tutorial" and String(attacker.get("uid", "")) == GameState.PROTAGONIST_ID and float(sk.get("power_mult", 0.0)) > 0.0 and int(GameState.world_flags.get("forge_honed_charges", 0)) > 0

func _consume_honed_blade() -> void:
	if battle_mode == "tutorial":
		return
	var charges := int(GameState.world_flags.get("forge_honed_charges", 0))
	if charges > 0:
		GameState.world_flags["forge_honed_charges"] = maxi(0, charges - 1)
		_add_log("炉前淬锋之刃经此一战锋芒已卸。")

func _battle_defense(target: Dictionary, board: Array) -> int:
	return int(target.def) + int(target.get("def_buff", 0)) + (6 if _is_shidan_active(target, board) else 0)

func _estimate_skill_damage(attacker: Dictionary, sk: Dictionary, target: Dictionary, board: Array) -> int:
	var atk_val := float(int(attacker["atk"]) + int(attacker.get("atk_buff", 0)) - int(attacker.get("atk_debuff", 0)))
	if String(attacker.get("equipped_passive", "")) == "passive_luoyi" and float(attacker["hp"]) / maxf(1.0, float(attacker["max_hp"])) < 0.6:
		atk_val *= 1.22
	if _is_shidan_active(attacker, board):
		atk_val *= 1.18
	var def_val := float(_battle_defense(target, board))
	var eff := String(sk.get("effect", "none"))
	if eff == "armor_pierce" or eff == "armor_break_and_ward":
		def_val = maxf(0.0, def_val - float(sk.get("effect_value", 6)))
	elif eff == "true_armor_ignore" or eff == "shibie_burst":
		def_val = 0.0
	elif eff == "star_reversal":
		def_val = maxf(0.0, def_val - float(sk.get("armor_pierce", 8)))
	var raw := atk_val * float(sk.get("power_mult", 1.0)) - def_val * 0.45
	if _has_honed_blade(attacker, sk):
		raw += 5.0
	var pct := int(rules.modifiers(attacker,target,board).percent)
	return maxi(1,roundi(maxf(10.0,raw)*pct/100.0))

func _compute_move_path(from_c: Vector2i, to_c: Vector2i) -> Array[Vector2i]:
	if not reachable_cells.has(to_c) or int(_walk_tree.costs.get(from_c,-1))!=0:
		return []
	return Board.path(_walk_tree,to_c)

func _update_hover_inspector(c: Vector2i) -> void:
	if battle_phase != "player_input" or current_unit.is_empty():
		return
	var u := _get_unit_at_cell(c)
	if input_mode == "move_select":
		if reachable_cells.has(c) and c != current_unit["cell"] and u.is_empty():
			var steps := int(reachable_cells[c])
			_preview_basic_attack(steps)
			_set_mode_prompt(terrain.describe(c),"行走 %d 格 · 移动力 %d/%d · 耗时 +%d" % [_hover_path_cells.size()-1,steps,current_unit.move,steps*TimelineEngine.MOVE_STEP_COST])
		else:
			_update_timeline_ui(0, 0, false)
			_preview_lbl.text = "轮到 %s" % String(current_unit["name"])
		if not u.is_empty():
			_refresh_status_strip(u)
		elif fire_barrels.has(c):
			_set_mode_prompt("火油 · 敌我同伤","十字一格 · 每桶伤 36 / 推后 38 · 相邻连爆")
		elif terrain.tiles.has(c) and not reachable_cells.has(c):
			_set_mode_prompt(terrain.describe(c),"本回合不可达" if terrain.tiles[c].walkable else "请绕开此格")
		return
	if input_mode == "target_select":
		_update_target_prompt(c, u)
		return
	if not u.is_empty():
		_refresh_status_strip(u)
	elif fire_barrels.has(c):
		_set_mode_prompt("【火油桶】", "引爆波及周 1 格：灼伤 36 · 时序 +38")

func _update_target_prompt(c: Vector2i, u: Dictionary) -> void:
	var sk := DataRegistry.get_skill(selected_skill_id)
	var kind := String(sk.get("target_type", "enemy"))
	var targets := _legal_targets()
	if _wasted_heal(sk, u) and u.team == current_unit.team and BattleAI.manhattan(current_unit.cell, c) <= int(sk.range):
		_update_timeline_ui(0, 0, false)
		_preview_lbl.text = "气血已满 · 不耗内力与行动"
		_set_mode_prompt("%s · 气血已满" % u.name, "请另选伤员。" if not targets.is_empty() else "范围内没有伤员，可返回换招。")
		return
	var reason := rules.reason(units,current_unit,sk,c,fire_barrels)
	if reason!="" and terrain.tiles.has(c) and not kind in ["self_aoe","ally_aoe"]:
		_update_timeline_ui(0,0,false)
		_set_mode_prompt(reason,terrain.describe(c))
		return
	if targets.is_empty():
		_update_timeline_ui(0, 0, false)
		_preview_lbl.text = "还未出招 · 可返回换招或调整站位"
		_set_mode_prompt("范围内没有伤员" if sk.get("effect") == "heal" else "范围内没有可选目标", "按 Esc 换招，再按一次返回指令。")
		return
	var forecast := _preview_skill(sk, c)
	if kind in ["self_aoe", "ally_aoe"]:
		var count := _skill_targets(units, current_unit, sk, current_unit.cell).size()
		if kind == "ally_aoe":
			var hp_total := 0
			var mp_total := 0
			for change in forecast.assists.values():
				hp_total += int(change.hp)
				mp_total += int(change.mp)
			var hint := "点自身或回车施放" if c == current_unit.cell else "请点自身确认"
			var mp_tail := "（含回补）" if int(forecast.actor_mp_gain) > 0 else ""
			var self_change: Dictionary = forecast.assists.get(current_unit.uid, {})
			var self_sum := _support_summary(self_change) if not self_change.is_empty() else "无增益"
			_set_mode_prompt("援护 %d 人 · 共回气血 %d · 内力 %d" % [count, hp_total, mp_total],
				"自身内力 %d→%d%s\n自身 · %s\n%s" % [forecast.actor_mp_before, forecast.actor_mp_after, mp_tail, self_sum, hint])
			return
		var lines: Array[String] = []
		for t in units:
			if forecast.hits.has(t.uid):
				lines.append("%s %d→%d" % [t.name,t.hp,forecast.hits[t.uid].hp])
		if not forecast.barrels.is_empty():
			lines.append("火油 · "+forecast.summary)
		_set_mode_prompt("波及 %d 人 · 内力 %d→%d" % [count,forecast.actor_mp_before,forecast.actor_mp_after],"\n".join(lines)+"\n点自己或回车确认")
		return
	var index := targets.find(c)
	if index < 0:
		var who := "友军" if kind == "ally" else "敌军或火油桶"
		var hint := "请选择%s" % who
		if not u.is_empty() and u.team != kind:
			hint = "这招只能选择%s" % who
		elif not u.is_empty() or (kind == "enemy" and fire_barrels.has(c)):
			hint = "超出射程 · 相距 %d 格 / 射程 %d 格" % [BattleAI.manhattan(current_unit.cell, c), sk.get("range", 1)]
		_set_mode_prompt(hint, "点准星或按方向键选目标，回车确认。")
		return
	var controls := "%d/%d　方向键切换 · 点击或回车" % [index + 1, targets.size()]
	if fire_barrels.has(c):
		_set_mode_prompt("连爆 %d 桶 · 敌我同伤" % forecast.barrels.size(),forecast.summary+"\n内力 %d→%d · 每桶推后 38" % [forecast.actor_mp_before,forecast.actor_mp_after])
	elif kind == "ally":
		var change: Dictionary = forecast.assists[u.uid]
		var effect_text := _support_summary(change)
		var price := "施术者内力 %d→%d" % [forecast.actor_mp_before, forecast.actor_mp_after]
		_set_mode_prompt("援护 %s · 血 %d→%d" % [u.name, u.hp, int(u.hp) + int(change.hp)],
			effect_text + "\n" + price + "\n" + controls)
	else:
		var hit: Dictionary = forecast.hits[u.uid]
		var damage := int(hit.damage)
		var defense := _battle_defense(u, units)
		var eff_tags: Array[String] = hit.tags.duplicate()
		if _has_honed_blade(current_unit, sk):
			eff_tags.append("淬锋+5")
		var sk_eff := String(sk.get("effect", "none"))
		match sk_eff:
			"stagger_push":
				eff_tags.append("震退+%d" % hit.push)
			"slow_and_push":
				eff_tags.append(("免减速" if hit.immune else "减速两动") + "/推条+%d" % hit.push)
			"timeline_steal":
				eff_tags.append("窃时 敌+%d/己-%d" % [hit.push, int(sk.delay) - TimelineEngine.skill_delay(sk)])
			"star_reversal":
				eff_tags.append("破甲%d/逆时" % int(sk.get("armor_pierce", 8)))
			"armor_pierce":
				eff_tags.append("破甲%d" % mini(defense, int(sk.get("effect_value", 6))))
			"armor_break_and_ward":
				eff_tags.append("破甲%d/自防+%d" % [int(sk.get("effect_value", 6)), int(sk.get("def_bonus", 6))])
			"true_armor_ignore", "shibie_burst":
				eff_tags.append("无视防御")
			"weaken_atk":
				eff_tags.append("免降攻" if hit.immune else "降攻-%d" % int(sk.get("effect_value", 6)))
			"diplomatic_pacify":
				eff_tags.append(("免降攻" if hit.immune else "降攻-%d" % int(hit.atk_drop)) + "/推条+%d/回蓝+%d" % [int(hit.push), int(hit.mp_gain)])
		if hit.blast > 0:
			eff_tags.append("另受火油伤%d" % hit.blast)
		if hit.hp == 0:
			eff_tags.append("可击破")
		var tail := ("\n" + " · ".join(eff_tags)) if not eff_tags.is_empty() else ""
		var stats := "血 %d→%d · 防 %d · 内力 %d→%d" % [u.hp, hit.hp, defense, int(forecast.actor_mp_before), int(forecast.actor_mp_after)]
		if hit.hp > 0 and hit.delta > 0:
			stats += "\n敌方行动延后 %.1f · 速 %d→%d" % [hit.delta, roundi(TimelineEngine.get_effective_speed(u)), hit.speed]
		if not forecast.barrels.is_empty():
			stats += "\n"+forecast.summary
		_set_mode_prompt("%s · 预计伤 %d%s" % [u.name, damage, tail], stats + "\n" + controls)

func _enter_move_ready() -> void:
	input_mode = "move_select"
	_hide_action_menus()
	_hover_path_cells.clear()
	hovered_cell = Vector2i(-1, -1)
	_update_timeline_ui(0, 0, false)
	_preview_lbl.text = "轮到 %s" % String(current_unit.get("name", ""))
	_redraw_grid()

func _idle_board() -> void:
	input_mode = "idle"
	_hide_action_menus()
	_hover_path_cells.clear()
	hovered_cell = Vector2i(-1, -1)
	_update_timeline_ui(0, 0, false)
	_preview_lbl.text = "轮到 %s" % String(current_unit.get("name", ""))
	_redraw_grid()

func _hide_action_menus() -> void:
	minimap_focus_cell = Vector2i(-1, -1)
	_inspector.hide()
	_actor_panel.hide()
	if _cmd_menu_panel:
		_cmd_menu_panel.visible = false
	if _submenu_panel:
		_submenu_panel.visible = false

func get_rect_unit_overlap_count(panel_rect: Rect2, except_uid := "") -> int:
	var count := 0
	for u in units:
		if not bool(u.get("alive", false)) or u.uid == except_uid:
			continue
		var p := cell_to_screen(Vector2i(u["cell"]))
		# Tight sprite bounding box around character standing on isometric tile
		var u_rect := Rect2(p.x - 40.0, p.y - 104.0, 80.0, 114.0)
		if panel_rect.intersects(u_rect):
			count += 1
	return count

func _place_command(panel: PanelContainer) -> void:
	panel.reset_size()
	var sz := panel.size
	var best := INF
	var bounds := Rect2(Vector2(8, 84), Vector2(1264, 628))
	var anchor := _menu_anchor if _menu_anchor != Vector2.ZERO else cell_to_screen(current_unit.get("cell", Vector2i(2, 2)))
	# Place right beside the cursor / active hero without teleporting across the arena
	for gap in [14.0, 38.0, 76.0, 128.0]:
		for side in [1, -1]:
			var x: float = anchor.x + gap if side == 1 else anchor.x - sz.x - gap
			var pos := Vector2(x, anchor.y - sz.y * 0.30).clamp(bounds.position, bounds.end - sz)
			var rect := Rect2(pos, sz)
			var score := rect.get_center().distance_to(anchor) + get_rect_unit_overlap_count(rect) * 180.0
			if rect.has_point(anchor) or (_minimap_panel != null and rect.intersects(_minimap_panel.get_global_rect())):
				score += 4000.0
			if score < best:
				panel.position = pos
				best = score

func _position_vertical_menu() -> void:
	_place_command(_cmd_menu_panel)
	_place_command.call_deferred(_cmd_menu_panel)

func _preview_basic_attack(steps: int) -> void:
	var delay := TimelineEngine.skill_delay(DataRegistry.get_skill("basic_attack"))
	_update_timeline_ui(steps, delay, true, "移动后普攻" if steps > 0 else "普通攻击")

func _preview_first_item() -> void:
	for item in BATTLE_ITEMS:
		if GameState.has_item(item["id"]) and current_unit[item.kind] < current_unit["max_"+item.kind]:
			_update_timeline_ui(moved_steps_this_turn, item["delay"], true, item["name"])
			return
	_update_timeline_ui(0, 0, false)
	_preview_lbl.text = "当前没有可用药物"

func _item_delay(item_id: String) -> int:
	for item in BATTLE_ITEMS:
		if item["id"] == item_id:
			return item["delay"]
	push_error("Missing battle item delay: " + item_id)
	return TimelineEngine.BASE_SIM_DELAY

# The focused button owns both the forecast and keyboard confirmation.
# A second index can drift when the player swaps between pointer and keys.
func _focus_menu(buttons: Array[Button], preferred: int) -> void:
	var outline := StyleBoxFlat.new()
	outline.draw_center = false
	outline.border_color = Color("ffe8a1")
	outline.set_border_width_all(2)
	outline.set_corner_radius_all(4)
	for button in buttons:
		button.add_theme_stylebox_override("focus", outline)
		button.gui_input.connect(_focus_on_motion.bind(button))
	for offset in buttons.size():
		var button := buttons[(preferred + offset) % buttons.size()]
		if not button.disabled:
			button.grab_focus()
			return

func _focus_on_motion(event: InputEvent, button: Button) -> void:
	# A menu reopening beneath a stationary mouse must keep its restored row.
	if not event is InputEventMouseMotion or event.relative == Vector2.ZERO:
		return
	if button.disabled:
		var reason := String(button.get_meta("blocked_reason", "此项不可用"))
		if get_viewport().gui_get_focus_owner() != null or _preview_lbl.text != reason:
			_update_timeline_ui(0, 0, false)
			_preview_lbl.text = reason
			if input_mode in ["submenu_skill", "submenu_item"]:
				_submenu_desc_lbl.text = _preview_lbl.text
		get_viewport().gui_release_focus()
	elif not button.has_focus():
		button.grab_focus()

func _open_main_menu() -> void:
	var previous := input_mode
	_inspector.hide()
	_actor_panel.hide()
	input_mode = "main_menu"
	_hover_path_cells.clear()
	_submenu_panel.visible = false
	for c in _cmd_menu_vbox.get_children():
		_cmd_menu_vbox.remove_child(c)
		c.queue_free()
	_cmd_buttons.clear()

	var hdr := Label.new()
	hdr.text = "◆ %s" % String(current_unit["name"])
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_override("font", UITheme.get_title_font())
	hdr.add_theme_font_size_override("font_size", 16)
	hdr.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56))
	_cmd_menu_vbox.add_child(hdr)

	# 1. 移动 / 撤回移动
	var b_move := Button.new()
	b_move.text = "撤回移动" if moved_steps_this_turn > 0 else "移  动"
	b_move.custom_minimum_size = Vector2(162, 32)
	b_move.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b_move.add_theme_font_size_override("font_size", 14)
	b_move.focus_entered.connect(func():
		_update_timeline_ui(0, 0, false)
		_preview_lbl.text = "撤回到起点 · 不耗行动" if moved_steps_this_turn > 0 else "选定落脚处后再出招"
	)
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
	b_atk.text = "攻击 · 选招式 ▸"
	b_atk.custom_minimum_size = Vector2(162, 32)
	b_atk.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b_atk.add_theme_font_size_override("font_size", 14)
	UITheme.style_crimson_button(b_atk)
	b_atk.focus_entered.connect(func(): _preview_basic_attack(moved_steps_this_turn))
	b_atk.pressed.connect(func():
		AudioManager.play_sfx("click")
		_open_skill_submenu()
	)
	_cmd_menu_vbox.add_child(b_atk)
	_cmd_buttons.append(b_atk)

	# 3. 道具 ▸
	var b_item := Button.new()
	var balm_cnt := GameState.get_item_count("jinchuang_balm") + GameState.get_item_count("cloud_valley_herbs") + GameState.get_item_count("huiqi_pill")
	b_item.text = "道  具 (%d) ▸" % balm_cnt
	b_item.custom_minimum_size = Vector2(162, 32)
	b_item.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b_item.add_theme_font_size_override("font_size", 14)
	b_item.focus_entered.connect(_preview_first_item)
	b_item.pressed.connect(func():
		AudioManager.play_sfx("click")
		_open_item_submenu()
	)
	_cmd_menu_vbox.add_child(b_item)
	_cmd_buttons.append(b_item)

	# 4. 待机 (Delay 58)
	var b_wait := Button.new()
	b_wait.text = "待  机 · 耗58"
	b_wait.custom_minimum_size = Vector2(162, 32)
	b_wait.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b_wait.add_theme_font_size_override("font_size", 14)
	b_wait.focus_entered.connect(func(): _preview_skill(DataRegistry.get_skill("rest_wait")))
	b_wait.pressed.connect(func():
		AudioManager.play_sfx("click")
		_execute_player_action("rest_wait", current_unit["cell"])
	)
	_cmd_menu_vbox.add_child(b_wait)
	_cmd_buttons.append(b_wait)

	# 5. 休息 (Delay 118, +12% HP & +18 MP — distinct from 待机!)
	var b_rest := Button.new()
	b_rest.text = "休  息 · 耗118"
	b_rest.custom_minimum_size = Vector2(162, 32)
	b_rest.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b_rest.add_theme_font_size_override("font_size", 14)
	UITheme.style_jade_button(b_rest)
	b_rest.focus_entered.connect(func(): _preview_skill(DataRegistry.get_skill("combat_rest")))
	b_rest.pressed.connect(func():
		AudioManager.play_sfx("click")
		_execute_player_action("combat_rest", current_unit["cell"])
	)
	_cmd_menu_vbox.add_child(b_rest)
	_cmd_buttons.append(b_rest)

	# 6. 撤退 (Disabled with clear reason in story battles!)
	var b_retreat := Button.new()
	b_retreat.custom_minimum_size = Vector2(162, 32)
	b_retreat.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b_retreat.add_theme_font_size_override("font_size", 14)
	b_retreat.focus_entered.connect(func():
		_update_timeline_ui(0, 0, false)
		_preview_lbl.text = "结束演武，返回云谷" if battle_mode == "tutorial" else "撤离战场，返回遭遇地点"
	)
	if is_story_battle:
		b_retreat.text = "撤退（禁用）"
		b_retreat.disabled = true
		b_retreat.set_meta("blocked_reason", "本场剧情战不可撤退")
		b_retreat.tooltip_text = "乡亲与粮车仍在黑风寨手中，本场剧情战不可撤退。"
	else:
		b_retreat.text = "结束演武 ▸" if battle_mode == "tutorial" else "撤  退 ▸"
		b_retreat.pressed.connect(func():
			AudioManager.play_sfx("click")
			_open_retreat_confirmation()
		)
	_cmd_menu_vbox.add_child(b_retreat)
	_cmd_buttons.append(b_retreat)

	_position_vertical_menu()
	_cmd_menu_panel.visible = true
	var preferred := 0
	if previous == "submenu_skill" or moved_steps_this_turn > 0:
		preferred = 1
	if previous == "submenu_item":
		preferred = 2
	elif previous == "confirm_retreat":
		preferred = 5
	_focus_menu(_cmd_buttons, preferred)
	_redraw_grid()

func _position_submenu() -> void:
	_inspector.hide()
	_actor_panel.hide()
	_place_command(_submenu_panel)
	_place_command.call_deferred(_submenu_panel)

func _make_submenu_entry_button(ic: HanIconBadge, title_txt: String, badge_txt: String, sub_txt: String, is_disabled: bool, accent: String = "") -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(248, 52)
	btn.disabled = is_disabled
	if is_disabled:
		btn.set_meta("blocked_reason", title_txt + " · " + sub_txt)
	if accent == "crimson":
		UITheme.style_crimson_button(btn)
	elif accent == "jade":
		UITheme.style_jade_button(btn)

	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 7
	hb.offset_right = -7
	hb.offset_top = 4
	hb.offset_bottom = -4
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(hb)

	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(ic)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 1)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(vb)

	var top_r := HBoxContainer.new()
	top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(top_r)

	var t_lbl := Label.new()
	t_lbl.text = title_txt
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_lbl.clip_text = true
	t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t_lbl.add_theme_font_size_override("font_size", 16)
	t_lbl.add_theme_color_override("font_color", Color("e4daca") if is_disabled else Color(1.0, 0.96, 0.86))
	top_r.add_child(t_lbl)

	var b_lbl := Label.new()
	b_lbl.text = badge_txt
	b_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b_lbl.add_theme_font_size_override("font_size", 14)
	b_lbl.add_theme_color_override("font_color", Color(0.98, 0.86, 0.50) if not is_disabled else Color("ffd3a4"))
	top_r.add_child(b_lbl)

	var s_lbl := Label.new()
	s_lbl.text = sub_txt
	s_lbl.clip_text = true
	s_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s_lbl.add_theme_font_size_override("font_size", 13)
	s_lbl.add_theme_color_override("font_color", Color("ffdfaf") if is_disabled else Color("eee7da"))
	vb.add_child(s_lbl)
	return btn

func _prepare_submenu(mode: String, title: String) -> void:
	_hover_path_cells.clear()
	hovered_cell = Vector2i(-1, -1)
	minimap_focus_cell = Vector2i(-1, -1)
	input_mode = mode
	_cmd_menu_panel.hide()
	_submenu_title.text = title
	for c in _submenu_vbox.get_children():
		_submenu_vbox.remove_child(c)
		c.queue_free()
	_submenu_buttons.clear()

func _open_retreat_confirmation() -> void:
	var tutorial := battle_mode == "tutorial"
	_prepare_submenu("confirm_retreat", "结束演武？" if tutorial else "撤离战场？")
	_submenu_desc_lbl.text = "返回左慈演武院，结束本次试招。" if tutorial else "全队返回遭遇地点，获得 14 步避敌保护。"
	var stay := Button.new()
	stay.text = "继续战斗"
	stay.pressed.connect(_open_main_menu)
	var leave := Button.new()
	leave.text = "结束演武" if tutorial else "确认撤退"
	UITheme.style_crimson_button(leave)
	leave.pressed.connect(_execute_retreat)
	for button: Button in [stay, leave]:
		button.custom_minimum_size = Vector2(248, 36)
		_submenu_vbox.add_child(button)
		_submenu_buttons.append(button)
	_submenu_panel.show()
	_focus_menu(_submenu_buttons, 0)
	_position_submenu()
	_redraw_grid()

func _open_skill_submenu() -> void:
	var restore := selected_skill_id if input_mode == "target_select" else "basic_attack"
	var preferred := 0
	_prepare_submenu("submenu_skill", "① 选招式 → ② 选目标")
	var skill_list: Array[String] = ["basic_attack"]
	for sid in current_unit.get("equipped_active", []):
		skill_list.append(String(sid))

	for sid in skill_list:
		var sk := DataRegistry.get_skill(sid)
		if sk.is_empty():
			continue
		var mp_cost := int(sk.get("mp_cost", 0))
		var delay_v := TimelineEngine.skill_delay(sk)
		var rng := int(sk.get("range", 1))
		var aoe := int(sk.get("aoe_radius", 0))
		var ttype := String(sk.get("target_type", "enemy"))
		var rng_str := ("周 %d 格群体" % aoe) if aoe > 0 else ("射程 %d 格" % rng)
		var badge := "蓝 %d" % mp_cost if mp_cost > 0 else "无耗"
		var icon_badge := HanIconBadge.for_skill(sk, 28.0)
		var desc_s := String(sk.get("description", "常规兵器出招。"))
		var accent := "jade" if (ttype == "ally" or ttype == "ally_aoe") else ("crimson" if sid != "basic_attack" else "")
		var need := _skill_block(sid)
		var btn := _make_submenu_entry_button(icon_badge, String(sk.get("name", sid)), badge, need if need != "" else "耗时 %d  ·  %s" % [delay_v, rng_str], need != "", accent)
		if sid == restore and not btn.disabled:
			preferred = _submenu_buttons.size()
		if btn.disabled:
			btn.tooltip_text = need + "。" + desc_s
		btn.focus_entered.connect(func():
			selected_skill_id = sid
			var count := _legal_targets().size()
			var summary := "范围内无伤员" if String(sk.get("effect", "")) == "heal" else "射程内无目标"
			if count > 0:
				if ttype in ["self_aoe", "ally_aoe"]:
					summary = "点自身 · 波及 %d 人" % _skill_targets(units, current_unit, sk, current_unit.cell).size()
				else:
					summary = "可选目标 %d" % count
			_submenu_desc_lbl.text = "%s　%s" % [summary, desc_s]
			_preview_skill(sk)
			_redraw_grid()
		)
		btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			_enter_target_select(sid)
		)
		_submenu_vbox.add_child(btn)
		_submenu_buttons.append(btn)

	_submenu_panel.visible = true
	_focus_menu(_submenu_buttons, preferred)
	_position_submenu()
	_redraw_grid()

func _open_item_submenu() -> void:
	_prepare_submenu("submenu_item", "战中道具")
	var first_desc := "行囊中暂无战中可用道具。"
	_preview_first_item()
	for cfg in BATTLE_ITEMS:
		var iid := String(cfg["id"])
		var cnt := GameState.get_item_count(iid)
		if cnt <= 0:
			continue
		var gain := mini(cfg.val, int(current_unit["max_" + cfg.kind]) - int(current_unit[cfg.kind]))
		var resource := "气血" if cfg.kind == "hp" else "内力"
		var desc_s := "%s已满，不消耗药物和行动。" % resource if gain == 0 else "%s可恢复 %d 点%s（最多 %d）。" % [current_unit.name, gain, resource, cfg.val]
		if first_desc == "行囊中暂无战中可用道具。":
			first_desc = desc_s
		var item_badge := HanIconBadge.for_item(DataRegistry.get_item(iid), 28.0)
		var btn := _make_submenu_entry_button(item_badge, String(cfg["name"]), "×%d" % cnt, "%s +%d · 耗 %d" % [resource, gain, cfg.delay] if gain > 0 else resource + "已满", gain == 0, String(cfg["accent"]))
		var preview_item := func():
			if _submenu_desc_lbl:
				_submenu_desc_lbl.text = desc_s
			_update_timeline_ui(moved_steps_this_turn, int(cfg["delay"]), true, String(cfg["name"]))
		btn.focus_entered.connect(preview_item)
		btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			_battle_item(cfg)
		)
		_submenu_vbox.add_child(btn)
		_submenu_buttons.append(btn)

	if _submenu_buttons.is_empty():
		var empty_l := Label.new()
		empty_l.text = "行囊中暂无战中可用道具。"
		empty_l.add_theme_font_size_override("font_size", 13)
		_submenu_vbox.add_child(empty_l)

	if _submenu_desc_lbl:
		_submenu_desc_lbl.text = first_desc
	_position_submenu()
	_submenu_panel.visible = true
	_focus_menu(_submenu_buttons, 0)
	_redraw_grid()

func _enter_move_select(with_commands := false) -> void:
	input_mode = "move_select"
	hovered_cell = Vector2i(-1, -1)
	_hover_path_cells.clear()
	if with_commands:
		_place_command(_cmd_menu_panel)
	else:
		_hide_action_menus()
	_update_timeline_ui(0, 0, false)
	_preview_lbl.text = "轮到 %s" % String(current_unit.get("name", ""))
	_redraw_grid()

func _enter_target_select(skill_id: String) -> void:
	input_mode = "target_select"
	selected_skill_id = skill_id
	_hide_action_menus()
	var sk := DataRegistry.get_skill(skill_id)
	_target_step.text = "选目标 · %s　Esc 换招" % sk.get("name", "攻击")
	var targets := _legal_targets()
	# Focus one legal cell without spending the turn. Area skills have just
	# the caster as their confirmation cell. Barrels follow actual units.
	_point_at_cell(targets[0] if not targets.is_empty() else Vector2i(-1, -1))

func _undo_move() -> void:
	current_unit["cell"] = turn_start_cell
	unit_nodes[current_unit["uid"]].position = cell_to_screen(turn_start_cell)
	unit_nodes[current_unit.uid].get_node("DirSprite").set_direction(_turn_start_dir)
	current_unit.facing = _old_facing
	moved_steps_this_turn = 0
	_enter_move_ready()

func _execute_retreat() -> void:
	if is_story_battle:
		return
	battle_phase = "retreated"
	_hide_action_menus()
	if battle_mode == "tutorial":
		GameState.tutorial_completed = true
		GameState.world_flags["cv_trial_retreated"] = true
		_add_log("演武试招结束，返回左慈演武院。")
		GameState.heal_party_full()
		SceneRouter.go_to("cloud_valley_observatory", return_pos)
		return
	var ret := EncounterSystem.consume_return_point(return_scene, return_pos)
	GameState.player_dir = String(ret["dir"])
	GameState.encounter_cooldown = maxi(GameState.encounter_cooldown, 14)
	_add_log("全队有序撤离战场，返回原位（获 14 步避敌冷却）。")
	_consume_honed_blade()
	if battle_mode == "wild" or return_scene == "gudu_ford":
		_carry_wounds(false)
	else:
		GameState.heal_party_full()
	SceneRouter.go_to(String(ret["scene"]), Vector2(ret["pos"]))

func _spend_skill_mp(actor: Dictionary, sk: Dictionary) -> void:
	var mp_cost := int(sk.get("mp_cost", 0))
	actor["mp"] = maxi(0, int(actor["mp"]) - mp_cost)

func _apply_strike_hit(attacker: Dictionary, target: Dictionary, sk: Dictionary, board: Array) -> Dictionary:
	var dmg := _estimate_skill_damage(attacker, sk, target, board)
	var immune := _team_has_passive(String(target["team"]), "qingyi_mingbian", board)
	var clock := float(target["next_time"])
	var tags: Array[String] = rules.modifiers(attacker,target,board).tags
	var push := TimelineEngine.apply_hit(attacker, target, sk, dmg, immune)
	var eff := String(sk.get("effect", "none"))
	var mp_gain := 0
	var atk_drop := 0
	if eff == "weaken_atk":
		if not immune:
			atk_drop = int(sk.get("effect_value", 6))
			target["atk_debuff"] = atk_drop
	elif eff == "diplomatic_pacify":
		var drop := int(sk.get("atk_drop", 8))
		if not immune:
			atk_drop = drop
			target["atk_debuff"] = maxi(int(target.get("atk_debuff", 0)), drop)
		var mp_back := int(sk.get("self_mp_gain", 10))
		if mp_back > 0:
			var before_mp := int(attacker["mp"])
			var after_mp := mini(int(attacker["max_mp"]), before_mp + mp_back)
			attacker["mp"] = after_mp
			mp_gain = maxi(0, after_mp - before_mp)
	elif eff == "true_armor_ignore":
		var drop := int(sk.get("atk_drop", 0))
		if drop > 0 and not immune:
			atk_drop = drop
			target["atk_debuff"] = maxi(int(target.get("atk_debuff", 0)), drop)
	elif eff == "armor_break_and_ward":
		var db := int(sk.get("def_bonus", 6))
		attacker["def_buff"] = maxi(int(attacker.get("def_buff", 0)), db)
		attacker["def_buff_turns"] = 2
	var debuff_warded := immune and (eff in ["slow_and_push", "weaken_atk", "diplomatic_pacify"] or (eff == "true_armor_ignore" and int(sk.get("atk_drop", 0)) > 0))
	var displacement := rules.displace(attacker,target,sk,board)
	if displacement!="":
		tags.append(displacement)
	return {
		"tags":tags,"cell":target.cell,
		"damage": dmg,
		"push": push,
		"immune": immune,
		"debuff_warded": debuff_warded,
		"clock": clock,
		"hp": int(target["hp"]),
		"mp_gain": mp_gain,
		"atk_drop": atk_drop,
	}

# The forecast runs on copied combatants. No MP, inventory, nodes or barrel
# state may change while moving the pointer over a potential target.
func _wasted_heal(sk: Dictionary, target: Dictionary) -> bool:
	return sk.get("target_type") == "ally" and sk.get("effect") == "heal" and not target.is_empty() and int(target.hp) >= int(target.max_hp)

func _preview_skill(sk: Dictionary, cell := Vector2i(-1,-1)) -> Dictionary:
	if sk.target_type in ["self","ally_aoe","self_aoe"]:
		cell = current_unit.cell
	var reason := rules.reason(units,current_unit,sk,cell,fire_barrels)
	if reason!="":
		var mp := int(current_unit.mp)
		_update_timeline_ui(0,0,false)
		_preview_lbl.text = sk.name+" · "+reason if terrain.tiles.has(cell) else sk.name+" · 待选目标"
		return {"assists":{}, "hits":{}, "blocked":true, "reason":reason, "actor_mp_before":mp,
			"actor_mp_after":mp, "actor_mp_gain":0, "delta_time":0.0, "net_time":0.0,
			"total_cost":0, "next_rank":1, "queue":TimelineEngine.build_upcoming_queue(units)}
	var prev := _simulate(units,current_unit,sk,cell,moved_steps_this_turn,true)
	var label := String(sk.name)
	if sk.target_type=="self" and prev.assists.has(current_unit.uid):
		label += " "+_support_summary(prev.assists[current_unit.uid])
	_update_timeline_ui(moved_steps_this_turn,TimelineEngine.skill_delay(sk),true,label,prev)
	return prev

func _simulate(source: Array, acting: Dictionary, sk: Dictionary, cell: Vector2i, cost: int, queue: bool) -> Dictionary:
	var board := source.duplicate(true)
	var actor: Dictionary = board[source.find(acting)]
	var actor_mp_before := int(actor.mp)
	var kind := String(sk.target_type)
	var targets := _skill_targets(board,actor,sk,cell)
	var hits := {}
	var assists := {}
	_spend_skill_mp(actor, sk)
	if kind == "self" and sk.get("effect") == "rest_recover":
		assists[actor.uid] = TimelineEngine.resolve_support(actor, sk)
	var barrels: Array[Vector2i] = []
	var total_mp_gain := int(assists[actor.uid].mp) if assists.has(actor.uid) else 0
	if kind == "enemy" and fire_barrels.has(cell):
		Resolver.ignite(fire_barrels,cell,barrels,true)
	for target in targets:
		if kind in ["ally", "ally_aoe"]:
			assists[target.uid] = TimelineEngine.resolve_support(target, sk)
			if target.uid == actor.uid:
				total_mp_gain += int(assists[target.uid].mp)
		else:
			var hit := _apply_strike_hit(actor, target, sk, board)
			total_mp_gain += int(hit.mp_gain)
			hits[target.uid] = hit
			_collect_barrels(target["cell"], barrels)
	var affected := {}
	for barrel in barrels:
		for u in Resolver.blast(board,barrel):
			affected[u.uid] = u
	var details: Array[String] = []
	for i in board.size():
		var t: Dictionary = board[i]
		if affected.has(t.uid):
			details.append("%s%s %d→%d" % ["我" if t.team==actor.team else "敌",t.name,source[i].hp,t.hp])
		if hits.has(t.uid):
			var hit: Dictionary = hits[t.uid]
			hit.blast = hit.hp-t.hp
			hit.hp = t.hp
			hit.delta = t.next_time-hit.clock
			hit.speed = roundi(TimelineEngine.get_effective_speed(t))
	var prev := {}
	if queue:
		prev = TimelineEngine.preview_after_action(board,actor.uid,cost,TimelineEngine.skill_delay(sk))
		prev.net_time = float(prev.delta_time)+float(actor.next_time)-float(acting.next_time)
	prev.merge({"roster":board,"blocked":false,"hits":hits,"assists":assists,"barrels":barrels,
		"summary":" · ".join(details) if not details.is_empty() else "仅清障，无人受伤",
		"actor_mp_before":actor_mp_before,"actor_mp_after":actor.mp,"actor_mp_gain":total_mp_gain})
	return prev

func _skill_targets(board: Array, actor: Dictionary, sk: Dictionary, cell: Vector2i) -> Array[Dictionary]:
	if sk.target_type=="self":
		return []
	return rules.targets(board,actor,sk,cell)

func _collect_barrels(cell: Vector2i, barrels: Array[Vector2i]) -> void:
	Resolver.ignite(fire_barrels,cell,barrels)

func _update_timeline_ui(preview_steps: int, preview_delay: int, show_preview: bool = true, action_name: String = "", forecast: Dictionary = {}) -> void:
	for c in _timeline_row.get_children():
		_timeline_row.remove_child(c)
		c.queue_free()

	var queue: Array[Dictionary]
	var highlight_rank := -1
	if show_preview and not current_unit.is_empty() and battle_phase == "player_input":
		var prev := forecast if not forecast.is_empty() else TimelineEngine.preview_after_action(units, String(current_unit["uid"]), preview_steps, preview_delay)
		queue = prev["queue"]
		highlight_rank = int(prev["next_rank"])
		var an := action_name if action_name != "" else String(DataRegistry.get_skill(selected_skill_id).get("name", "普攻"))
		var rank_str := "第 %d 位" % highlight_rank if highlight_rank <= 8 else "8 位之后"
		_preview_lbl.text = "预估【%s】 移动费%d(+%d) + 行动%d = 耗时%d　净计时 %+.1f　下次排 %s" % [
			an, preview_steps, preview_steps * TimelineEngine.MOVE_STEP_COST, preview_delay, int(prev["total_cost"]), float(prev.get("net_time", prev.delta_time)), rank_str
		]
	else:
		queue = TimelineEngine.build_upcoming_queue(units, 8)
		_preview_lbl.text = "行动中：%s" % String(current_unit.get("name", ""))

	for idx in range(queue.size()):
		var item := queue[idx]
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(110, 38)
		var is_ally := String(item["team"]) == "ally"
		var is_predicted := (idx + 1 == highlight_rank and String(item["uid"]) == String(current_unit.get("uid", "")))
		var border_col := Color(1.0, 0.88, 0.30) if is_predicted else (Color(0.32, 0.82, 0.64) if is_ally else Color(0.88, 0.34, 0.28))
		var bg_col := Color(0.38, 0.29, 0.11) if is_predicted else Color(0.22, 0.16, 0.11)
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg_col
		sb.border_color = border_col
		sb.set_border_width_all(2 if is_predicted else 1)
		sb.set_corner_radius_all(4)
		sb.content_margin_left = 4
		sb.content_margin_right = 4
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
		card.add_theme_stylebox_override("panel", sb)
		_timeline_row.add_child(card)

		var row_h := HBoxContainer.new()
		row_h.add_theme_constant_override("separation", 5)
		card.add_child(row_h)

		var pic := TextureRect.new()
		pic.custom_minimum_size = Vector2(30, 30)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if ResourceLoader.exists(String(item["portrait"])):
			pic.texture = load(String(item["portrait"]))
		row_h.add_child(pic)

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.alignment = BoxContainer.ALIGNMENT_CENTER
		info_v.add_theme_constant_override("separation", 0)
		row_h.add_child(info_v)

		var n_lbl := Label.new()
		n_lbl.text = ("%s%s" % ["★" if is_predicted else "", String(item["name"]).left(4)])
		n_lbl.clip_text = true
		n_lbl.add_theme_font_size_override("font_size", 14)
		n_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.56) if is_predicted else Color(1.0, 0.96, 0.86))
		info_v.add_child(n_lbl)

		var r_lbl := Label.new()
		r_lbl.text = "#%d · 速%d" % [idx + 1, int(item["eff_spd"])]
		r_lbl.add_theme_font_size_override("font_size", 12)
		r_lbl.add_theme_color_override("font_color", Color(0.96, 0.86, 0.54) if is_predicted else Color(0.84, 0.80, 0.70))
		info_v.add_child(r_lbl)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == Preferences.keys.map:
		AudioManager.play_sfx("click")
		set_minimap_collapsed(not minimap_collapsed)
		get_viewport().set_input_as_handled()
		return
	if battle_phase != "player_input" or _dialogue.is_open():
		return

	var clicked: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if not clicked and not event is InputEventMouseMotion:
		return
	var c := _pointer_cell(event.position)
	if c != hovered_cell:
		_point_at_cell(c)
	if clicked:
		if input_mode == "target_select":
			_confirm_cell(hovered_cell)
		elif moved_steps_this_turn == 0 and input_mode in ["move_select", "main_menu"] and reachable_cells.has(c) and c != current_unit.cell and _get_unit_at_cell(c).is_empty():
			# Immediate click-to-move on any highlighted reachable tile!
			_inspected_uid = ""
			input_mode = "move_select"
			_confirm_cell(c)
		elif c == current_unit.cell:
			_inspected_uid = ""
			_menu_anchor = event.position
			_open_main_menu()
		else:
			var clicked_u := _get_unit_at_cell(c)
			if not clicked_u.is_empty():
				_hide_action_menus()
				input_mode = "move_select" if moved_steps_this_turn == 0 else "idle"
				_inspected_uid = String(clicked_u["uid"])
				_refresh_status_strip(clicked_u)
				_actor_panel.show()
				_redraw_grid()
			else:
				_inspected_uid = ""
				if moved_steps_this_turn == 0:
					_enter_move_ready()
				else:
					_idle_board()
				_point_at_cell(c)
		get_viewport().set_input_as_handled()

func _pointer_cell(point: Vector2) -> Vector2i:
	var pt := make_canvas_position_local(point)
	var tile := screen_to_cell(pt)
	# A rear foot or barrel may project exactly onto a foreground torso.
	# Keep both candidates, including the floor at the exposed sides.
	var cells: Array[Vector2i] = [tile]
	for u in units:
		if not u.alive:
			continue
		var delta := pt - cell_to_screen(u.cell)
		if absf(delta.x) <= 24.0 and delta.y >= -80.0 and delta.y <= -25.0 and u.cell != tile:
			cells.append(u.cell)
	for cell in fire_barrels:
		var barrel: Sprite2D = fire_barrels[cell].get_node("Barrel")
		if cell != tile and barrel.texture != null and barrel.is_pixel_opaque(barrel.to_local(to_global(pt))):
			cells.append(cell)
	if cells.size() == 1:
		return tile

	# Prefer a legal cast, then the frontmost body in the same Y order as
	# the board. A bare tile is only the fallback, including during movement.
	var best := tile
	var aiming := input_mode == "target_select"
	var best_legal := aiming and _can_target(tile)
	var depth := -INF
	for i in range(1, cells.size()):
		var cell := cells[i]
		var legal := aiming and _can_target(cell)
		var foot_y := cell_to_screen(cell).y
		if (legal and not best_legal) or (legal == best_legal and foot_y > depth):
			best = cell
			best_legal = legal
			depth = foot_y
	return best

func _back_or_open(at: Vector2, right_click: bool) -> void:
	match input_mode:
		"target_select":
			AudioManager.play_sfx("click")
			_open_skill_submenu()
		"submenu_skill", "submenu_item", "confirm_retreat":
			AudioManager.play_sfx("click")
			_open_main_menu()
		"main_menu":
			AudioManager.play_sfx("click")
			if moved_steps_this_turn == 0:
				_enter_move_ready()
			else:
				_idle_board()
		"move_select", "idle":
			if right_click:
				AudioManager.play_sfx("click")
				_inspected_uid = ""
				_menu_anchor = at
				_open_main_menu()
			elif _inspected_uid != "":
				_inspected_uid = ""
				_actor_panel.hide()
			else:
				AudioManager.play_sfx("click")
				_menu_anchor = cell_to_screen(current_unit.cell)
				_open_main_menu()


# Handle keys before Control focus navigation can consume an arrow or
# activate the last focused button instead of the highlighted command.
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and KEY_1 <= event.keycode and event.keycode <= KEY_9:
		get_viewport().set_input_as_handled()
		if not event.echo:
			_shortcut(event.keycode - KEY_1)
		return
	if battle_phase == "player_input" and not _dialogue.is_open() and not _result_modal.visible:
		var right: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT
		if right or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE):
			_back_or_open(event.position if right else Vector2.ZERO, right)
			get_viewport().set_input_as_handled()
			return
	if not event is InputEventKey or not event.pressed or battle_phase != "player_input" or _dialogue.is_open():
		return
	var key: Key = Preferences.direction(event.keycode)
	var accept := key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
	var back := key in [KEY_W, KEY_UP, KEY_A, KEY_LEFT]
	var forward := key in [KEY_S, KEY_DOWN, KEY_D, KEY_RIGHT]
	if not (accept or back or forward):
		return
	get_viewport().set_input_as_handled()
	if accept and event.echo:
		return
	if input_mode == "idle":
		_menu_anchor = cell_to_screen(current_unit.cell)
		_open_main_menu()
		return
	if input_mode in ["move_select", "target_select"]:
		if accept:
			if input_mode == "move_select" and (hovered_cell == current_unit.cell or not astar.region.has_point(hovered_cell)):
				_menu_anchor = cell_to_screen(current_unit.cell)
				_open_main_menu()
			else:
				_confirm_cell(hovered_cell)
		elif input_mode == "target_select":
			var choices := _legal_targets()
			if choices.is_empty():
				return
			var at := choices.find(hovered_cell)
			var idx := (0 if forward else -1) if at < 0 else posmod(at + (1 if forward else -1), choices.size())
			_point_at_cell(choices[idx])
		else:
			var delta := Vector2i.ZERO
			match key:
				KEY_W, KEY_UP: delta = Vector2i.UP
				KEY_S, KEY_DOWN: delta = Vector2i.DOWN
				KEY_A, KEY_LEFT: delta = Vector2i.LEFT
				KEY_D, KEY_RIGHT: delta = Vector2i.RIGHT
			var start: Vector2i = hovered_cell if astar.region.has_point(hovered_cell) else current_unit.cell
			var dest := start + delta
			if astar.region.has_point(dest):
				_point_at_cell(dest)
		return
	var main := input_mode == "main_menu"
	var buttons := _cmd_buttons if main else _submenu_buttons
	if buttons.is_empty():
		return
	var focus := get_viewport().gui_get_focus_owner()
	var index := buttons.find(focus) if focus is Button else -1
	if index < 0:
		for button in buttons:
			if not button.disabled:
				button.grab_focus()
				break
		return
	if accept:
		if not buttons[index].disabled:
			buttons[index].pressed.emit()
		return
	for i in buttons.size():
		index = posmod(index + (1 if forward else -1), buttons.size())
		if not buttons[index].disabled:
			buttons[index].grab_focus()
			return

func _point_at_cell(c: Vector2i) -> void:
	if minimap_focus_cell != c:
		minimap_focus_cell = Vector2i(-1, -1)
	hovered_cell = c
	if input_mode == "move_select" and moved_steps_this_turn == 0 and reachable_cells.has(c) and c != current_unit.cell and _get_unit_at_cell(c).is_empty():
		_hover_path_cells = _compute_move_path(current_unit.cell, c)
	else:
		_hover_path_cells.clear()
	_update_hover_inspector(c)
	var u := _get_unit_at_cell(c)
	if input_mode == "target_select":
		_inspector.show()
		_actor_panel.hide()
	elif input_mode in ["move_select", "idle"]:
		if not u.is_empty():
			_actor_panel.visible = true
			_inspector.visible = false
		elif terrain.tiles.has(c) and input_mode=="move_select":
			_actor_panel.visible = false
			_inspector.visible = true
		elif _inspected_uid != "":
			for pu in units:
				if bool(pu.get("alive", false)) and String(pu.get("uid", "")) == _inspected_uid:
					_refresh_status_strip(pu)
					break
			_actor_panel.visible = true
			_inspector.visible = false
		else:
			_actor_panel.visible = false
			_inspector.visible = false
	else:
		_actor_panel.visible = false
		_inspector.visible = false
	if _inspector.visible:
		_inspector.reset_size()
		# Wrapped labels can report a one-character-wide height on the
		# first layout. Refit after Godot assigns the actual column width.
		_inspector.reset_size.call_deferred()
	if _actor_panel.visible:
		_actor_panel.reset_size()
	_redraw_grid()

func _legal_targets() -> Array[Vector2i]:
	var choices: Array[Vector2i] = []
	for u in units:
		if u.alive and _can_target(u.cell):
			choices.append(u.cell)
	for cell in fire_barrels:
		if _can_target(cell):
			choices.append(cell)
	return choices

func _can_target(c: Vector2i) -> bool:
	var sk := DataRegistry.get_skill(selected_skill_id)
	return rules.reason(units,current_unit,sk,c,fire_barrels)==""

func _confirm_cell(c: Vector2i) -> void:
	if c.x < 0:
		return
	if input_mode == "move_select":
		if moved_steps_this_turn == 0 and reachable_cells.has(c) and c != current_unit.cell and _get_unit_at_cell(c).is_empty():
			_move_unit_visual(current_unit, c, int(reachable_cells[c]))
	elif input_mode == "target_select" and _can_target(c):
		_execute_player_action(selected_skill_id, c)

func _get_unit_at_cell(c: Vector2i) -> Dictionary:
	for u in units:
		if bool(u["alive"]) and Vector2i(u["cell"]) == c:
			return u
	return {}

func _move_unit_visual(u: Dictionary, dest: Vector2i, steps: int) -> void:
	var path := _compute_move_path(u.cell, dest)
	if path.size() < 2:
		return
	var allied: bool = u.team == "ally"
	if allied:
		moved_steps_this_turn = steps
		_begin_player_action()
	var node: Node2D = unit_nodes[String(u["uid"])]
	var ds: DirectionalSprite2D = node.get_node("DirSprite")
	ds.set_anim_state("walk")
	for cell in path.slice(1):
		var pt := cell_to_screen(cell)
		_face_unit_toward(u, pt)
		var tw := create_tween()
		tw.tween_property(node, "position", pt, 0.125 if allied else 0.10)
		await tw.finished
		u.facing = cell-u.cell
		u.cell = cell
		_redraw_grid()
	ds.set_anim_state("idle")
	if allied:
		battle_phase = "player_input"
		_menu_anchor = cell_to_screen(dest)
		_open_main_menu()

func _use_balm_on_self() -> void:
	await _use_healing_item("jinchuang_balm", "金疮药", 65)

func _use_healing_item(item_id: String, item_name: String, heal: int) -> void:
	if not GameState.remove_item(item_id, 1):
		return
	_begin_player_action()
	heal = mini(heal, current_unit.max_hp - current_unit.hp)
	current_unit["hp"] = mini(int(current_unit["max_hp"]), int(current_unit["hp"]) + heal)
	_refresh_unit_visual(current_unit)
	_spawn_floating_text(cell_to_screen(current_unit["cell"]) - Vector2(0, 80), "+%d 气血" % heal, Color(0.45, 0.98, 0.56))
	_add_log("%s 使用%s恢复 %d 点气血。" % [current_unit["name"], item_name, heal])
	TimelineEngine.advance_clock(current_unit, moved_steps_this_turn, _item_delay(item_id))
	_tick_unit_buffs(current_unit)
	await get_tree().create_timer(0.30).timeout
	_advance_to_next_turn()

func _use_mp_item(item_id: String, item_name: String, mp_gain: int) -> void:
	if not GameState.remove_item(item_id, 1):
		return
	_begin_player_action()
	mp_gain = mini(mp_gain, current_unit.max_mp - current_unit.mp)
	current_unit["mp"] = mini(int(current_unit["max_mp"]), int(current_unit["mp"]) + mp_gain)
	_refresh_unit_visual(current_unit)
	_spawn_floating_text(cell_to_screen(current_unit["cell"]) - Vector2(0, 80), "+%d 内力" % mp_gain, Color(0.48, 0.82, 1.0))
	_add_log("%s 服用%s恢复 %d 点内力。" % [current_unit["name"], item_name, mp_gain])
	TimelineEngine.advance_clock(current_unit, moved_steps_this_turn, _item_delay(item_id))
	_tick_unit_buffs(current_unit)
	await get_tree().create_timer(0.30).timeout
	_advance_to_next_turn()

func _begin_player_action() -> void:
	battle_phase = "animating"
	_hide_action_menus()
	_update_timeline_ui(0, 0, false)
	_redraw_grid()

func _execute_player_action(skill_id: String, target_cell: Vector2i) -> void:
	var sk := DataRegistry.get_skill(skill_id)
	var need := _skill_block(skill_id)
	if need != "":
		_quick_note(need)
		return
	if _wasted_heal(sk, _get_unit_at_cell(target_cell)):
		_quick_note("气血已满，请另选伤员")
		return
	var reason := rules.reason(units,current_unit,sk,target_cell,fire_barrels)
	if battle_phase!="player_input" or reason!="":
		_quick_note(reason)
		return
	_begin_player_action()
	_spend_skill_mp(current_unit, sk)

	await _apply_skill_effect(current_unit, sk, target_cell)

	TimelineEngine.advance_clock(current_unit, moved_steps_this_turn, TimelineEngine.skill_delay(sk))
	_tick_unit_buffs(current_unit)
	_refresh_unit_visual(current_unit)
	await get_tree().create_timer(0.07 if sk.target_type in ["enemy", "self_aoe"] else 0.28).timeout
	_advance_to_next_turn()

func _run_enemy_turn() -> void:
	await get_tree().create_timer(0.26).timeout
	if current_unit.has("charge"):
		await _release_charge()
		return
	var warning := rules.windup(current_unit,units)
	if not warning.is_empty():
		current_unit.committed = true
		current_unit.charge = warning
		current_unit.facing = warning.direction
		_face_unit_toward(current_unit,cell_to_screen(current_unit.cell+warning.direction))
		_add_log("%s 蓄势「%s」，下次行动打击红格。" % [current_unit.name,warning.name])
		TimelineEngine.advance_clock(current_unit,0,116)
		# Guarantee an opportunity to move even after a long recovery.
		var response := INF
		for hero in units:
			if hero.alive and hero.team=="ally":
				response = minf(response,hero.next_time)
		current_unit.next_time = maxf(current_unit.next_time,response+1)
		_tick_unit_buffs(current_unit)
		_advance_to_next_turn()
		return
	var plan := BattleAI.choose_action(current_unit,units,rules,fire_barrels,_simulate)
	var steps: int = plan.steps
	if plan.dest!=current_unit.cell:
		_compute_reachable_cells(current_unit)
		await _move_unit_visual(current_unit,plan.dest,steps)
		reachable_cells.clear()
	var sk := DataRegistry.get_skill(plan.skill_id)
	var target_cell: Vector2i = plan.cell
	if rules.reason(units,current_unit,sk,target_cell,fire_barrels)!="":
		sk = DataRegistry.get_skill("rest_wait")
		target_cell = current_unit.cell
	_spend_skill_mp(current_unit, sk)

	await _apply_skill_effect(current_unit, sk, target_cell)

	TimelineEngine.advance_clock(current_unit, steps, TimelineEngine.skill_delay(sk))
	_tick_unit_buffs(current_unit)
	_refresh_unit_visual(current_unit)
	await get_tree().create_timer(0.07 if sk.target_type in ["enemy", "self_aoe"] else 0.28).timeout
	_advance_to_next_turn()

func _release_charge() -> void:
	var charge: Dictionary = current_unit.charge
	current_unit.erase("charge")
	var hits := 0
	_redraw_grid()
	for c in charge.cells:
		var target := _get_unit_at_cell(c)
		if target.is_empty() or target.team==current_unit.team:
			continue
		hits += 1
		TimelineEngine.apply_hit(current_unit,target,{},charge.damage,false)
		_spawn_floating_text(cell_to_screen(c)-Vector2(0,90),"−%d" % charge.damage,Color.ORANGE)
		_refresh_unit_visual(target)
	AudioManager.play_sfx("heavy")
	_add_log("%s · %s" % [charge.name,"落空" if hits==0 else "击中 %d 人" % hits])
	TimelineEngine.advance_clock(current_unit,0,132)
	_tick_unit_buffs(current_unit)
	await get_tree().create_timer(0.40).timeout
	_advance_to_next_turn()

func _team_has_passive(team_name: String, passive_id: String, board: Array = units) -> bool:
	for u in board:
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

func _support_summary(change: Dictionary) -> String:
	var parts: Array[String] = []
	if change.hp > 0:
		parts.append("血+%d" % change.hp)
	if change.mp > 0:
		parts.append("内+%d" % change.mp)
	if change.pull > 0:
		parts.append("计时−%.1f" % change.pull)
	if change.cleared_slow:
		parts.append("解缓")
	if change.cleared_weak:
		parts.append("解弱")
	if change.attack > 0:
		parts.append("攻势 %d%s" % [change.attack, "（续）" if bool(change.get("attack_kept", false)) else ""])
	if change.defense > 0:
		parts.append("护阵 %d%s" % [change.defense, "（续）" if bool(change.get("defense_kept", false)) else ""])
	return "　".join(parts) if not parts.is_empty() else "无增益"

func _apply_ally_support_effect(attacker: Dictionary, sk: Dictionary, ally: Dictionary) -> void:
	var change := TimelineEngine.resolve_support(ally, sk)
	_refresh_unit_visual(ally)
	var summary := _support_summary(change)
	var tag := summary
	if tag.length() > 14:
		var short_parts: Array[String] = []
		if change.hp > 0:
			short_parts.append("血+%d" % change.hp)
		if change.mp > 0:
			short_parts.append("内+%d" % change.mp)
		tag = " ".join(short_parts) if not short_parts.is_empty() else "援护生效"
	_spawn_floating_text(cell_to_screen(ally.cell) - Vector2(0, 84), tag, Color(0.54, 0.96, 0.72))
	_add_log("%s施「%s」助%s · %s" % [attacker.name, sk.name, ally.name, summary])

func _loose_arrow(actor: DirectionalSprite2D, origin: Vector2, aim: Vector2) -> void:
	actor.show_combat_frame("attack", 0)
	await get_tree().create_timer(0.13).timeout
	actor.show_combat_frame("attack", 1)
	await get_tree().create_timer(0.21).timeout
	actor.show_combat_frame("attack", 2)
	AudioManager.play_weapon_release("bow")
	var shaft := Line2D.new()
	shaft.points = PackedVector2Array([Vector2(-26,0),Vector2(0,0)])
	shaft.width = 2.5
	shaft.default_color = Color("f6db94")
	shaft.z_index = 4
	var direction := origin.direction_to(aim)
	var end := aim - Vector2(0,46)
	shaft.position = origin - Vector2(0,56) + direction * 34
	shaft.rotation = shaft.position.angle_to_point(end)
	_ysort.add_child(shaft)
	var flight := create_tween()
	flight.tween_property(shaft,"position",end,clampf(shaft.position.distance_to(end)/1250.0,0.09,0.26))
	await flight.finished
	shaft.queue_free()

# Authored strategy gestures are tied to the exact historical hero and skill,
# not power_mult, equipment, or a generic "attack" pose.
func _has_strategy_pose(actor: DirectionalSprite2D, sk: Dictionary) -> bool:
	if actor == null or actor.pose_count("skill") != 3:
		return false
	var sid := String(sk.get("id", ""))
	match actor.character_id:
		"guojia":
			return sid in ["yihuo_ce", "yihuo_ce_2", "shisheng_shibai", "binggui_shensu"]
		"xunyu":
			return sid in ["wangzuo_ce", "wangzuo_ce_2", "qingyi_cleanse", "juding_qiankun", "ruya_cefeng"]
	return false

func _support_strategy_actor(attacker: Dictionary, sk: Dictionary, target_cell: Vector2i) -> DirectionalSprite2D:
	var holder: Node2D = unit_nodes.get(String(attacker.uid))
	if holder == null:
		return null
	var actor: DirectionalSprite2D = holder.get_node("DirSprite")
	if not _has_strategy_pose(actor, sk):
		return null
	# Support previously did not turn the caster. Never force a turn merely
	# to select art; a single target off the native direction keeps fallback.
	if String(sk.get("target_type", "")) == "ally" and target_cell != attacker.cell:
		var direction := DirectionalSprite2D.vector_to_dir8(cell_to_screen(target_cell) - holder.position)
		if direction != actor.logical_dir:
			return null
	return actor

func _apply_skill_effect(attacker: Dictionary, sk: Dictionary, target_cell: Vector2i) -> void:
	var sk_name := String(sk.get("name", "行动"))
	var eff := String(sk.get("effect", "none"))
	var ttype := String(sk.get("target_type", "enemy"))

	if ttype == "self":
		if eff == "rest_recover":
			var rest := TimelineEngine.resolve_support(attacker, sk)
			var rec_hp := int(rest.hp)
			var rec_mp := int(rest.mp)
			_refresh_unit_visual(attacker)
			_spawn_floating_text(cell_to_screen(attacker["cell"]) - Vector2(0, 82), "休息 +%d血 +%d蓝" % [rec_hp, rec_mp], Color(0.54, 0.96, 0.72))
			_add_log("%s 原地休息恢复 %d 气血与 %d 内力（承担重时序 118）。" % [attacker["name"], rec_hp, rec_mp])
		else:
			_spawn_floating_text(cell_to_screen(attacker["cell"]) - Vector2(0, 82), "待机（耗58）", Color(0.84, 0.90, 1.0))
			_add_log("%s 选择待机，轻耗时（58）抢占下次顺位。" % attacker["name"])
		return

	var targets := _skill_targets(units, attacker, sk, target_cell)
	if ttype in ["ally", "ally_aoe"]:
		var support_actor: DirectionalSprite2D = _support_strategy_actor(attacker, sk, target_cell) if not targets.is_empty() else null
		if support_actor != null:
			support_actor.show_combat_frame("skill", 0)
			await get_tree().create_timer(0.13).timeout
			support_actor.show_combat_frame("skill", 1)
		if not targets.is_empty():
			AudioManager.play_sfx("item")
		for ally in targets:
			_apply_ally_support_effect(attacker, sk, ally)
		if support_actor != null:
			await get_tree().create_timer(0.10).timeout
			support_actor.show_combat_frame("skill", 2)
			await get_tree().create_timer(0.10).timeout
			support_actor.set_anim_state("idle")
		return

	# A single clock owns pose changes and resolution. The holder, HP bar
	# and grid cell never move during a strike, even for static art.
	var origin := cell_to_screen(attacker.cell)
	var aim := cell_to_screen(target_cell)
	if ttype == "self_aoe" and not targets.is_empty():
		aim = cell_to_screen(targets[0].cell)
	if target_cell!=attacker.cell:
		attacker.facing = (target_cell-Vector2i(attacker.cell)).sign()
	_face_unit_toward(attacker, aim)
	var actor: DirectionalSprite2D = unit_nodes[attacker.uid].get_node("DirSprite")
	var native_attack := actor.pose_count("attack") > 0 if actor.weapon_art == "" else actor.has_combat_frames("attack", actor.logical_dir)
	var reach := 4.0 if native_attack else 14.0
	var sound_family := AudioManager.weapon_family_for_unit(attacker)
	var heavy := sound_family == "hammer"
	var physical := float(sk.get("power_mult", 0.0)) > 0.0
	var forward := origin.direction_to(aim)
	_preview_lbl.text = "%s · %s" % [attacker.name, sk_name]
	# Keep a foreground ally's nameplate out of the action in stacked rows.
	var obscuring: Array[Node2D] = []
	var labels: Array[Control] = []
	for holder: Node2D in unit_nodes.values():
		if not holder.visible:
			continue
		for focus: Vector2 in [origin, aim]:
			var offset := holder.position - focus
			if offset.x == 0 and offset.y > 0 and offset.y <= 120:
				labels.append(holder.get_node("NamePill"))
				labels.back().hide()
				if holder.position != origin and holder.position != aim:
					obscuring.append(holder)
					holder.modulate.a = 0.38
				break
	actor.z_index = 2
	var strategy_pose := _has_strategy_pose(actor, sk)
	if not strategy_pose:
		AudioManager.play_attack_voice(actor.character_id)
	var shooting: bool = actor.weapon_art == "bow" and actor.pose_count("attack") >= 3 and physical and (sk.get("weapon") == "bow" or sk.id == "basic_attack")
	var casting := actor.weapon_art == "bow" and not shooting
	if strategy_pose:
		actor.show_combat_frame("skill", 0)
		await get_tree().create_timer(0.18).timeout
		actor.show_combat_frame("skill", 1)
	elif shooting:
		await _loose_arrow(actor, origin, aim)
	elif casting:
		await get_tree().create_timer(0.20).timeout
	else:
		actor.show_combat_frame("attack", 0)
		var swing := create_tween()
		swing.tween_property(actor, "position", -forward * 3.0, 0.28 if heavy else 0.18)
		if physical:
			swing.tween_callback(func(): AudioManager.play_weapon_release(sound_family))
		swing.tween_property(actor, "position", forward * reach, 0.16 if sound_family == "bow" else 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await swing.finished
		actor.show_combat_frame("attack", 1)
	var reactions := {}
	var outcome := _resolve_strike(attacker, sk, target_cell, targets, reactions)
	outcome["physical"] = physical
	outcome["strategy"] = strategy_pose
	outcome["casting"] = casting
	AudioManager.play_strike_outcome(sound_family, outcome)
	_refresh_status_strip()
	_redraw_grid()
	await get_tree().create_timer(0.11 if heavy else 0.09).timeout

	if strategy_pose:
		actor.show_combat_frame("skill", 2)
	elif shooting and actor.pose_count("attack") == 4:
		actor.show_combat_frame("attack", 3)
	elif not shooting and not casting:
		actor.show_combat_frame("attack", 2)
	var recover := create_tween().set_parallel()
	recover.tween_property(actor, "position", Vector2.ZERO, 0.11)
	for victim in reactions:
		victim.show_combat_frame("hit", 1)
		victim.modulate = Color.WHITE
		recover.tween_property(victim, "position", Vector2.ZERO, 0.11)
	await recover.finished
	for victim in reactions:
		victim.show_combat_frame("hit", 2)
	await get_tree().create_timer(0.09).timeout
	actor.set_anim_state("idle")
	actor.z_index = 0
	for holder in obscuring:
		holder.modulate.a = 1.0
	for label in labels:
		label.show()
	for victim in reactions:
		victim.z_index = 0
		victim.set_direction(reactions[victim].facing)
		victim.set_anim_state("idle")
		_refresh_unit_visual(reactions[victim].unit)

func _start_reaction(u: Dictionary, source: Vector2, reactions: Dictionary) -> void:
	var holder: Node2D = unit_nodes[u.uid]
	var victim: DirectionalSprite2D = holder.get_node("DirSprite")
	# Direct + splash damage on one beat produce just one recoil.
	if reactions.has(victim):
		return
	reactions[victim] = {"unit": u, "facing": victim.logical_dir}
	_face_unit_toward(u, source)
	victim.z_index = 1
	victim.show_combat_frame("hit", 0)
	victim.modulate = Color(1.35, 0.84, 0.76)
	victim.position = source.direction_to(holder.position) * 5.0

func _resolve_strike(attacker: Dictionary, sk: Dictionary, target_cell: Vector2i, targets: Array[Dictionary], reactions: Dictionary) -> Dictionary:
	var sk_name := String(sk.get("name", "行动"))
	var eff := String(sk.get("effect", "none"))
	var outcome := {
		"hit_count": 0,
		"hurt_count": 0,
		"barrel_hit": false,
		"shield_contact": false,
		"warded_count": 0,
		"ko_count": 0,
	}

	if targets.is_empty():
		if fire_barrels.has(target_cell):
			outcome["barrel_hit"] = true
			var bres := detonate_fire_barrel(target_cell, String(attacker["name"]), reactions)
			if bres > 0:
				outcome["hit_count"] = bres
				outcome["hurt_count"] = reactions.size()
		else:
			_add_log("%s 施展「%s」，周围暂无敌军。" % [attacker["name"], sk_name])
		return outcome

	var barrels_to_pop: Array[Vector2i] = []
	for t in targets:
		var hp_before := int(t["hp"])
		_start_reaction(t, cell_to_screen(attacker.cell), reactions)
		var hit := _apply_strike_hit(attacker, t, sk, units)
		unit_nodes[t.uid].position = cell_to_screen(t.cell)
		outcome["hit_count"] = int(outcome["hit_count"]) + 1
		if AudioManager.is_shielded_unit(t):
			outcome["shield_contact"] = true
		if bool(hit.get("debuff_warded", false)):
			outcome["warded_count"] = int(outcome["warded_count"]) + 1
		if hp_before > 0 and int(t["hp"]) <= 0:
			outcome["ko_count"] = int(outcome["ko_count"]) + 1
		var dmg := int(hit.damage)
		var target_has_mingbian := bool(hit.immune)
		var push := int(hit.push)
		var extra_msg := ""
		if eff == "stagger_push":
			extra_msg = "，震退时序 +%d！" % push
		elif eff == "star_reversal":
			var pull := int(sk.delay) - TimelineEngine.skill_delay(sk)
			extra_msg = "，九曜破防并逆转时序（敌+%d / 己-%d）！" % [push, pull]
		elif eff == "timeline_steal":
			var pull := int(sk.delay) - TimelineEngine.skill_delay(sk)
			extra_msg = "，窃取时序（敌+%d / 己-%d）！" % [push, pull]
		elif eff == "slow_and_push":
			if target_has_mingbian:
				extra_msg = "，时序推后 +%d（缓行被荀彧「清议明辨」化解）！" % push
			else:
				extra_msg = "，减速并推后时序 +%d！" % push
		elif eff == "weaken_atk":
			if target_has_mingbian:
				extra_msg = "（降攻被荀彧「清议明辨」化解）！"
			else:
				extra_msg = "，威慑降攻！"
		elif eff == "diplomatic_pacify":
			if int(hit.mp_gain) > 0:
				_refresh_unit_visual(attacker)
			var debuff_txt := "降攻被荀彧「清议明辨」化解" if target_has_mingbian else "降攻-%d" % int(hit.atk_drop)
			extra_msg = "，调停折锋（敌时序+%d · %s · 自回+%d内力）！" % [push, debuff_txt, int(hit.mp_gain)]
		elif eff == "true_armor_ignore":
			if int(hit.atk_drop) > 0:
				extra_msg = "，白衣奇袭全额破甲并降攻-%d！" % int(hit.atk_drop)
			else:
				extra_msg = "，白衣奇袭全额无视防御！"
		elif eff == "armor_break_and_ward":
			_refresh_unit_visual(attacker)
			extra_msg = "，破甲伤敌且自固护阵（自身防+%d）！" % int(sk.get("def_bonus", 6))
		elif eff == "shibie_burst":
			_refresh_unit_visual(attacker)
			extra_msg = "，士别三日全额破甲、时序+%d且净除自身异常！" % push

		if not hit.tags.is_empty():
			extra_msg += " · "+" · ".join(hit.tags)
		var pos: Vector2 = cell_to_screen(t["cell"]) - Vector2(0, 169)
		var tag_txt := " 九曜星落!" if eff == "star_reversal" else (" 士别三日!" if eff == "shibie_burst" else (" 白衣破甲!" if eff == "true_armor_ignore" else (" 策锋护阵!" if eff == "armor_break_and_ward" else (" 调停折锋!" if eff == "diplomatic_pacify" else (" 窃时!" if eff == "timeline_steal" else (" 震击!" if eff == "stagger_push" else (" 缓行!" if eff == "slow_and_push" else "")))))))
		var float_col := Color(0.55, 0.96, 1.0) if eff == "star_reversal" else Color(1.0, 0.88, 0.35)
		_spawn_floating_text(pos, "-%d%s" % [dmg, tag_txt], float_col)
		_add_log("%s 施展「%s」命中 %s 造成 %d 伤害%s" % [attacker["name"], sk_name, t["name"], dmg, extra_msg])

		if int(t["hp"]) <= 0:
			_add_log("【击破】%s 倒下！" % t["name"])
		_refresh_unit_visual(t)

		# Pure tactical rule: striking an enemy adjacent to a live Fire-Oil Barrel ignites it!
		_collect_barrels(t["cell"], barrels_to_pop)

	for bcell in barrels_to_pop:
		detonate_fire_barrel(bcell, String(attacker["name"]), reactions)
	outcome["hurt_count"] = reactions.size()
	return outcome

func detonate_fire_barrel(barrel_cell: Vector2i, trigger_name: String, reactions = null) -> int:
	var chain: Array[Vector2i] = []
	Resolver.ignite(fire_barrels,barrel_cell,chain,true)
	var hits := 0
	for cell in chain:
		var holder: Node2D = fire_barrels[cell]
		fire_barrels.erase(cell)
		terrain.set_tile(cell,".")
		astar.set_point_solid(cell,false)
		if is_instance_valid(holder):
			holder.queue_free()
		AudioManager.play_sfx("heavy")
		_spawn_floating_text(cell_to_screen(cell)-Vector2(0,56),"火油 · 推后38",Color(1,0.48,0.16))
		for u in Resolver.blast(units,cell):
			if reactions!=null:
				_start_reaction(u,cell_to_screen(cell),reactions)
			hits += 1
			_spawn_floating_text(cell_to_screen(u.cell)-Vector2(0,102),"灼伤 -36",Color(1,0.42,0.16))
			_refresh_unit_visual(u)
	if not chain.is_empty():
		_add_log("%s 引爆 %d 桶，敌我共受灼伤 %d 人次，桶位已打通。" % [trigger_name,chain.size(),hits])
		_redraw_grid()
	return hits

func _spawn_floating_text(pos: Vector2, txt: String, col: Color) -> void:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var border_col := Color(col.r, col.g, col.b, 0.88)
	pill.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.09, 0.06, 0.04, 0.90), border_col, 2, 6))
	pill.z_index = 26

	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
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

	# Reserve the entire upward sweep until the fade actually finishes.
	# Wall time diverges from tween time on slow frames or fixed-FPS runs.
	var lane := _float_lane(pos, pill.size)
	var place := lane.position + Vector2(0, 24)
	pill.position = place
	var entry := {"rect": lane}
	_active_float_rects.append(entry)

	var tw := create_tween()
	tw.tween_property(pill, "position:y", place.y - 24.0, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(pill, "modulate:a", 0.0, 0.36)
	tw.tween_callback(func():
		_active_float_rects.erase(entry)
		pill.queue_free()
	)

func _float_lane(pos: Vector2, size: Vector2) -> Rect2:
	var lane_size := size + Vector2(6, 30)
	var base := Vector2(clampf(pos.x - size.x * 0.5, 120, 1160 - size.x), clampf(pos.y - 40, 84, 532))
	var above := floori((base.y - 84) / lane_size.y)
	for row in 10:
		var offset := -row if row <= above else row - above
		for col in [0, 1, -1, 2, -2, 3, -3, 4, -4]:
			var pt := base + Vector2(col, offset) * lane_size
			if pt.x < 80 or pt.x + size.x > 1200 or pt.y > 548:
				continue
			var rect := Rect2(pt, lane_size)
			if not _active_float_rects.any(func(item): return rect.intersects(item.rect)):
				return rect
	return Rect2(base, lane_size)

func _check_battle_end() -> bool:
	if battle_phase in ["victory", "defeat", "recovering", "retreated"]:
		return true
	match Outcome.result(units,battle_mode):
		"defeat": _show_defeat()
		"victory": _show_victory()
		_: return false
	return true


# Award the whole bundle behind one persistent receipt, including EXP and
# equipment-adjusted JP. A replay still needs a usable return button.
func _claim_story_victory(receipt: String, rewards: Dictionary) -> bool:
	var old_trial := battle_mode == "stele_trial" and bool(GameState.world_flags.get("nanyang_stele_trial_won", false))
	if not old_trial and GameState.claim_reward_once(receipt, rewards):
		return true
	_result_lbl.text = "[center][b]战事已了[/b][/center]\n\n此前已经领过此战的奖励。"
	var back := Button.new()
	back.text = "返回战前地点"
	UITheme.style_jade_button(back)
	back.pressed.connect(func():
		var point := EncounterSystem.consume_return_point(return_scene, return_pos)
		GameState.player_dir = point.dir
		SceneRouter.go_to(point.scene, point.pos)
	)
	_result_btn_box.add_child(back)
	_result_modal.visible = true
	return false

func _hero_jp() -> int:
	return int(GameState.party[GameState.PROTAGONIST_ID].get("jp", 0))

func _show_victory() -> void:
	if battle_phase in ["victory","defeat","retreated","recovering"]:
		return
	battle_phase = "victory"
	_hide_action_menus()
	AudioManager.play_sfx("fanfare")
	_consume_honed_blade()
	if battle_mode == "tutorial":
		GameState.tutorial_completed = true
		GameState.world_flags["cv_trial_won"] = true
		GameState.heal_party_full()
		_result_lbl.text = GameState.format_text("[center][b]演武试招完成！[/b][/center]\n\n" + \
			"左慈抚须笑道：「不错！{player_name}已摸清移动步数、招式耗时与顺位推演的窍门。今后纵横九州，善用快慢时序与撤退保命，方能以弱胜强！」\n\n" + \
			"随时可沿东南石阶出谷进入中原山野，自由前往槐荫镇或探索四方！")
		for c in _result_btn_box.get_children(): c.queue_free()
		var back_cv := Button.new()
		back_cv.text = "返回云谷演武院"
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
		var before := _growth_before()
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
		_carry_wounds(false)
		GameState.grant_party_exp(exp_sum)
		GameState.grant_party_jp(jp_sum)
		GameState.encounter_cooldown = maxi(GameState.encounter_cooldown, 18)
		TradeSystem.restock_all_cities(GameState, 1)
		var drop_line := ""
		if drop_id != "":
			GameState.add_item(drop_id, 1)
			var drop := DataRegistry.get_item(drop_id)
			drop_line = "入袋　%s ×1" % drop.get("name", drop_id)
			if drop.get("slot", "") in ["weapon", "armor", "accessory"]:
				drop_line += "　可从行囊前往装备页比较"
			drop_line += "\n"
		var weak_note := "（轻取低阶游寇，此番收获略有折减。）\n" if bool(rw.get("is_weak_zone", false)) else ""
		var silver_note := "（含「敦厚长者」+%d%%）" % silver_pct if silver_pct > 0 else ""
		var report := "[center][b]野外遭遇大捷[/b][/center]\n"
		report += "银两 +%d%s　现有 %d 两　每人 EXP +%d　基础 JP +%d\n" % [silver_drop, silver_note, GameState.gold, exp_sum, jp_sum]
		report += weak_note + drop_line + _growth_table(before, _party_fighters())
		report += "返回原地后，避敌保护还剩 %d 步。" % GameState.encounter_cooldown
		_show_growth_report(report)
		for c in _result_btn_box.get_children(): c.queue_free()
		var back_ow := Button.new()
		back_ow.text = "整装返回大地图原位"
		back_ow.custom_minimum_size = Vector2(240, 50)
		UITheme.style_jade_button(back_ow)
		back_ow.pressed.connect(func():
			back_ow.disabled = true
			AudioManager.play_sfx("click")
			var ret := EncounterSystem.consume_return_point(return_scene, return_pos)
			GameState.player_dir = String(ret["dir"])
			SceneRouter.go_to(String(ret["scene"]), Vector2(ret["pos"]))
		)
		_result_btn_box.add_child(back_ow)
		_result_modal.visible = true
		back_ow.grab_focus()
		return

	var jp_before := _hero_jp()
	if battle_mode == "xuchang_tuntian":
		if not _claim_story_victory("xuchang_tuntian_battle_victory", {"exp": 88, "jp": 96, "gold": 95}):
			return
		GameState.world_flags["xuchang_tuntian_won"] = true
		GameState.heal_party_full()
		_result_lbl.text = GameState.format_text("[center][b]许昌护田大捷 · 崔氏豪奴溃散！[/b][/center]\n\n" + \
			"你与荀彧联手击退企图强拔流民田界的崔氏豪奴与私庄弩手，保住四十户屯田青苗！\n\n" + \
			"・缴获官罚银：+95 两\n" + \
			"・全队 EXP +%d · 独立 JP +%d\n\n" % [88, _hero_jp() - jp_before] + \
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
		if not _claim_story_victory("xuchang_granary_victory", {"exp": 80, "jp": 95, "gold": 90, "item": "xuchang_clue_luheng_letter"}):
			return
		GameState.world_flags["xuchang_granary_cleared"] = true
		GameState.heal_party_full()
		_result_lbl.text = GameState.format_text("[center][b]城西官仓大捷 · 暗脉私兵溃散！[/b][/center]\n\n" + \
			"成功击破官仓假校尉与蒙面私兵，起获被私扣的三百石救荒粮与【司天暗脉密函】！\n\n" + \
			"・缴获银两：+90 两\n" + \
			"・全队 EXP +%d · 独立 JP +%d\n\n" % [80, _hero_jp() - jp_before] + \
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
		if not _claim_story_victory("nanyang_stele_battle_victory", {"exp": 78, "jp": 84}):
			return
		GameState.world_flags["nanyang_stele_trial_won"] = true
		GameState.heal_party_full()
		_result_lbl.text = GameState.format_text("[center][b]宛西天璇试锋胜出！[/b][/center]\n\n" + \
			"守碑武人拱手赞叹你的剑意，已开启古碑暗匣！\n\n" + \
			"・全队 EXP +%d · 独立 JP +%d\n\n" % [78, _hero_jp() - jp_before] + \
			"返回宛西古驿领取【青霜星纹剑】！")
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

	if battle_mode == "chaisang_lumeng_rescue":
		if not _claim_story_victory("chaisang_lumeng_battle_victory", {"exp": 86, "jp": 94, "gold": 90}):
			return
		GameState.world_flags["chaisang_lumeng_battle_won"] = true
		GameState.heal_party_full()
		_result_lbl.text = GameState.format_text("[center][b]柴桑沙洲解围 · 少将吕蒙脱险！[/b][/center]\n\n" + \
			"你与吕蒙联手击退沙洲暗礁伏兵，助这位冲动冒进的江东少将化险为夷！\n\n" + \
			"・缴获水贼军资：+90 两\n" + \
			"・全队 EXP +%d · 独立 JP +%d\n\n" % [86, _hero_jp() - jp_before] + \
			"返回柴桑水坞栈桥，听听脱险后的吕子明有何省悟！")
		for c in _result_btn_box.get_children(): c.queue_free()
		var back_lm := Button.new()
		back_lm.text = "返回柴桑水坞栈桥"
		back_lm.custom_minimum_size = Vector2(240, 50)
		UITheme.style_jade_button(back_lm)
		back_lm.pressed.connect(func():
			AudioManager.play_sfx("click")
			var ret := EncounterSystem.consume_return_point("chaisang_dock_pier", Vector2(1095, 575))
			GameState.player_dir = String(ret["dir"])
			SceneRouter.go_to(String(ret["scene"]), Vector2(ret["pos"]))
		)
		_result_btn_box.add_child(back_lm)
		_result_modal.visible = true
		return

	if battle_mode == "chaisang_dock":
		if not _claim_story_victory("chaisang_dock_victory", {"exp": 90, "jp": 98, "gold": 100, "item": "fake_oil_seal"}):
			return
		GameState.world_flags["chaisang_dock_cleared"] = true
		GameState.heal_party_full()
		_result_lbl.text = GameState.format_text("[center][b]柴桑水坞大捷 · 伪商走私团溃散！[/b][/center]\n\n" + \
			"你与甘宁借火油桶阵破敌击溃伪商水贼督领，当场查获【暗脉火油货票】并洗清船夫与甘宁冤屈！\n\n" + \
			"・缴获银两：+100 两\n" + \
			"・全队 EXP +%d · 独立 JP +%d\n\n" % [90, _hero_jp() - jp_before] + \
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

	if battle_mode == "bowang_rescue":
		if not _claim_story_victory("bowang_rescue_victory", {"exp": 90, "jp": 98, "gold": 95}):
			return
		GameState.world_flags["bowang_rescue_cleared"] = true
		GameState.heal_party_full()
		_result_lbl.text = GameState.format_text("[center][b]博望坡道大捷 · 游骑截杀击溃！[/b][/center]\n\n" + \
			"你与常山赵子龙双线并进，杀散暗脉截道游骑，护住西谷难民并夺回东岭【博望急报密函】！\n\n" + \
			"・缴获军资：+95 两\n" + \
			"・全队 EXP +%d · 独立 JP +%d\n\n" % [90, _hero_jp() - jp_before] + \
			"返回宛西古驿博望坡口，与赵云正式定盟同行！")
		for c in _result_btn_box.get_children(): c.queue_free()
		var back_bw := Button.new()
		back_bw.text = "收枪返回宛西博望坡口"
		back_bw.custom_minimum_size = Vector2(250, 50)
		UITheme.style_jade_button(back_bw)
		back_bw.pressed.connect(func():
			AudioManager.play_sfx("click")
			var ret := EncounterSystem.consume_return_point("nanyang_west_post", Vector2(455, 560))
			GameState.player_dir = String(ret["dir"])
			SceneRouter.go_to(String(ret["scene"]), Vector2(ret["pos"]))
		)
		_result_btn_box.add_child(back_bw)
		_result_modal.visible = true
		return

	if battle_mode == "nanyang_pursuit":
		if not _claim_story_victory("nanyang_pursuit_victory", {"exp": 88, "jp": 96, "gold": 95}):
			return
		GameState.world_flags["nanyang_pursuit_cleared"] = true
		GameState.heal_party_full()
		_result_lbl.text = GameState.format_text("[center][b]宛西破围大捷 · 河东追兵溃退！[/b][/center]\n\n" + \
			"你与关羽并肩击退河东追捕校尉与骑卒，宛西古驿危机解除！\n\n" + \
			"・缴获盘缠：+95 两\n" + \
			"・全队 EXP +%d · 独立 JP +%d\n\n" % [88, _hero_jp() - jp_before] + \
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

	if battle_mode=="story":
		_settle_gudu()
	else:
		_result_lbl.text = "演阵完成。"
		_result_modal.visible = true
		_loss_button("返回",func(): SceneRouter.go_to(return_scene,return_pos))

# Keep knocked-out participants in the record. Reordering the squad after
# returning to town (or recruiting Xu Chu later) must not rewrite this battle.
func _party_fighters() -> Array[String]:
	var fighters: Array[String] = []
	for unit in units:
		if unit.team == "ally" and not unit.get("is_guest", false):
			fighters.append(unit.char_id)
	return fighters

func _growth_before() -> Dictionary:
	var before := {}
	for cid in GameState.party_order:
		var member: Dictionary = GameState.party[cid]
		before[cid] = {"level": member.level, "jp": member.get("jp", 0)}
	return before

func _growth_table(before: Dictionary, fighters: Array[String]) -> String:
	var report := ""
	report += "[table=5]"
	for title in ["阵位", "人物", "等级", "实得 JP / 余额", "研习进修"]:
		report += "[cell][color=#834921][b]%s[/b][/color]　[/cell]" % title
	# Both settlement paths have applied each member’s own JP bonuses.
	# Read back the balances instead of estimating them from equipment.
	for cid in GameState.party_order:
		var member: Dictionary = GameState.party[cid]
		var role := "出战" if fighters.has(cid) else "待命"
		var hero := GameState.get_protagonist_name() if cid == GameState.PROTAGONIST_ID else String(member.name)
		var level := "Lv.%d" % member.level
		if before[cid].level != member.level:
			level = "[color=#28634b]Lv.%d → %d[/color]" % [before[cid].level, member.level]
		var gain := int(member.jp) - int(before[cid].jp)
		var balance := "+%d / %d" % [gain, member.jp]
		for field in [role, hero.replace("[", "[lb]"), level, balance, _learnable_example(member)]:
			report += "[cell]%s　[/cell]" % field
	return report + "[/table]\n\n「技能」选人 → 点招式研习 → 习得后装配。主动槽满时可选一招换下。\n"

func _show_growth_report(report: String) -> void:
	_result_lbl.text = report
	_result_lbl.add_theme_font_size_override("normal_font_size", 18)
	_result_modal.size = Vector2(860, 354 + 30 * GameState.party_order.size())
	_result_modal.position = (Vector2(1280, 720) - _result_modal.size) * 0.5

# Only the participating squad carries wounds. A rescued cart has emergency
# dressings. Level gains increase both current and maximum stats by the delta.
func _carry_wounds(rescue: bool) -> void:
	for unit in units:
		if unit.team != "ally" or unit.get("is_guest", false) or not GameState.party.has(unit.char_id):
			continue
		var member: Dictionary = GameState.party[unit.char_id]
		var stats := GameState.get_effective_stats(unit.char_id)
		var floor_hp := ceili(stats.max_hp * 0.35) if rescue else 1
		member.hp = clampi(unit.hp + stats.max_hp - unit.max_hp, floor_hp, stats.max_hp)
		member.mp = clampi(unit.mp + stats.max_mp - unit.max_mp, 0, stats.max_mp)
	GameState.state_changed.emit()

func _settle_gudu() -> void:
	var fighters := _party_fighters()
	var before := _growth_before()
	var diplomacy := GameState.route_choice == "diplomacy"
	var rewards := {"gold": 120, "exp": 110, "jp": 95, "item": "qingyu_pendant" if diplomacy else "huben_bracer"}
	if not _claim_story_victory("gudu_battle_victory", rewards):
		return
	GameState.world_flags["gudu_xu_fought"] = fighters.has("xu_chu")
	GameState.quest_stage = maxi(GameState.quest_stage, 3)
	GameState.world_flags["ford_rescue_pending"] = return_scene == "gudu_ford"
	var battle_ledger := preload("res://scripts/systems/behavior_ledger.gd")
	var b_wit: Array = ["heer", "cartman_shisheng", "cartman_mancang", "cartman_tianqi", "cartman_alu"]
	if fighters.has("xu_chu"):
		b_wit.append("xu_chu")
	battle_ledger.record({
		"event_id": "huaiyin.ford_resolution.battle",
		"quest_id": "grain",
		"actor": "tiezhua_xiong",
		"place": "gudu_ford",
		"outcome": "battle_diplomacy" if diplomacy else "battle_assault",
		"polarity": "positive",
		"cost": "正面交锋承受战损与药耗",
		"witnesses": b_wit,
		"spread": ["gudu_ford", "huaiyin_grain_depot"],
		"summary": "在古渡枯林正面击溃铁爪熊一众救出五位赶车人（%s）。" % ("智计诱敌" if diplomacy else "侠勇突阵"),
		"feedback_ref": "journal:grain"
	})
	if GameState.world_flags.get("bowl_tags","") == "asked":
		GameState.world_flags.bowl_tags = "lost"
		battle_ledger.record({
			"event_id": "huaiyin.ford_tags.lost",
			"quest_id": "tags",
			"actor": "elder_zhou",
			"place": "gudu_ford",
			"outcome": "lost",
			"polarity": "negative",
			"cost": "未先收木签便开战，涨水冲走五枚木签",
			"witnesses": ["heer"],
			"spread": ["gudu_ford", "huaiyin_grain_depot"],
			"summary": "交锋期间河水漫过渡口木棚，五枚领粮木签被急流冲失。",
			"feedback_ref": "journal:tags"
		})
	_carry_wounds(true)

	var item := DataRegistry.get_item(rewards.item)
	var route := "智计诱敌" if diplomacy else "侠勇突阵"
	var report := "[center][b]古渡大捷 · %s[/b][/center]\n" % route
	report += "五人脱险，随车医药救急。银两 +%d　每人 EXP +%d　基础 JP +%d　伤员保底三成半气血\n" % [rewards.gold, rewards.exp, rewards.jp]
	report += "[color=#773e23]饰品入袋　%s ×1[/color]　%s\n\n" % [item.name, item.description]
	report += _growth_table(before, fighters)
	if GameState.world_flags.get("bowl_tags","") == "lost":
		report += "支线失败 · 水涨冲走了棚下木签。"
	else:
		report += "「装备」选饰品可换上%s。" % item.name
	report += "回渡口清点五人，从西北小路回镇找周伯。" if return_scene == "gudu_ford" else "回镇找周伯复命。"
	if GameState.has_met("xu_chu") and not GameState.has_hero("xu_chu"):
		report += "也可回醉月酒肆，把好消息带给许褚。"
	_show_growth_report(report)
	var back_btn := Button.new()
	back_btn.text = "回渡口 · 清点人手" if return_scene == "gudu_ford" else "返回出发地"
	back_btn.custom_minimum_size = Vector2(260, 50)
	UITheme.style_crimson_button(back_btn)
	back_btn.pressed.connect(func():
		back_btn.disabled = true
		AudioManager.play_sfx("click")
		var point := EncounterSystem.consume_return_point(return_scene, return_pos)
		GameState.player_dir = point.dir
		SceneRouter.go_to(point.scene, point.pos)
		GameState.save_story_checkpoint()
	)
	_result_btn_box.add_child(back_btn)
	_result_modal.show()
	back_btn.grab_focus()

func _learnable_example(member: Dictionary) -> String:
	var order := SkillTree.study_order(member, GameState.world_flags, GameState.inventory)
	if order.is_empty():
		return "暂无研习条目"
	var sid := order[0]
	var node := SkillTree.evaluate_node(member, sid, GameState.world_flags, GameState.inventory)
	var title: String = DataRegistry.get_skill(sid).name
	if node.ok:
		return "[color=#28634b]%s · %d JP[/color]" % [title, node.jp_cost]
	if node.status == "learned":
		return "本册已习全"
	if SkillTree.is_only_jp_short(node):
		return "%s · 差 %d JP" % [title, int(node.jp_cost) - int(member.jp)]
	if not node.missing_qualification.is_empty():
		return "尚需解锁资格"
	if not String(node.get("weapon", "")).is_empty():
		return "另有武学 · " + String(node.weapon)
	if not node.missing_prereqs.is_empty():
		return "尚缺前置武学"
	return "尚需提升等级"

func _loss_button(title: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.pressed.connect(callback)
	UITheme.style_crimson_button(button)
	_result_btn_box.add_child(button)
	if _result_btn_box.get_child_count()==1:
		button.grab_focus.call_deferred()

func _show_defeat() -> void:
	if battle_phase in ["defeat","victory","recovering","retreated"]:
		return
	battle_phase = "defeat"
	_hide_action_menus()
	for child in _result_btn_box.get_children():
		_result_btn_box.remove_child(child)
		child.queue_free()
	_result_modal.visible = true
	var origin := SceneRouter.battle_origin_name()
	match outcome_rule.type:
		"wild":
			_result_lbl.text = "[center][b]全军败退[/b][/center]\n\n野外失利，本次旅途结束。读取最近一次保存的进度，或回标题选择其他存档。"
			var recent := GameState.get_most_recent_slot()
			if not recent.is_empty():
				_loss_button("读取"+String(recent.label),_load_after_loss.bind(int(recent.slot)))
			_loss_button("回到标题",_end_journey)
		"story_branch":
			_result_lbl.text = outcome_rule.branch.line
			_loss_button("继续",_continue_branch)
		_:
			var title := "切磋失利 · 未获胜" if outcome_rule.type=="sparring" else "战败 · 任务尚未完成"
			_result_lbl.text = "[center][b]"+title+"[/b][/center]\n\n重试或回到【"+origin+"】整备，恢复开战前的状态与消耗。"
			_loss_button("重整旗鼓（再战）",_recover_defeat.bind(true))
			_loss_button("返回"+origin,_recover_defeat.bind(false))
			var recent := GameState.get_most_recent_slot()
			if outcome_rule.type=="required_win" and not recent.is_empty():
				_loss_button("读取"+String(recent.label),_load_after_loss.bind(int(recent.slot)))

func _load_after_loss(slot: int) -> void:
	if battle_phase!="defeat":
		return
	battle_phase = "recovering"
	if not SceneRouter.load_saved_scene(slot):
		battle_phase = "defeat"
		_result_lbl.text = "此档无法读取，请另选。"

func _end_journey() -> void:
	if battle_phase=="defeat" and outcome_rule.type=="wild":
		battle_phase = "recovering"
		SceneRouter.go_to("main_menu")

func _continue_branch() -> void:
	if battle_phase=="defeat" and outcome_rule.type=="story_branch":
		battle_phase = "recovering"
		Outcome.conclude_loss(outcome_rule,GameState)
		SceneRouter.go_to(outcome_rule.branch.scene,outcome_rule.branch.position)

func _recover_defeat(retry: bool) -> void:
	if battle_phase!="defeat" or outcome_rule.type not in ["sparring","required_win"]:
		return
	battle_phase = "recovering"
	SceneRouter.recover_defeat(retry)

func _redraw_grid() -> void:
	if _objective:
		_objective.visible = not _result_modal.visible
		_objective.text = Board.OBJECTIVES.get(battle_mode,"演阵")
		if battle_mode in Outcome.BREAKOUT:
			_objective.text += "　全歼，或击破首领后在青色边线内结束行动"
		for enemy in units:
			if enemy.alive and enemy.has("charge"):
				_objective.text = "%s · %s将打击红格，伤害 %d。离开或贴身击退破招，蓄势时受伤 +25%%" % [enemy.name,enemy.charge.name,enemy.charge.damage]
				break
	if _target_step:
		_target_step.visible = input_mode == "target_select" and battle_phase == "player_input"
	# Stacked diamonds share a screen column. A front nameplate above
	# the weapon would otherwise sit across the rear unit's face.
	for u in units:
		if not u.alive:
			continue
		var holder: Node2D = unit_nodes[u.uid]
		var label: Control = holder.get_node("NamePill")
		var top := -138.0 if u.char_id == "xu_chu" else -116.0
		var plate := Rect2(holder.position + Vector2(label.position.x, top), label.size)
		label.position.y = 18.0 if plate.position.y < 82 or get_rect_unit_overlap_count(plate, u.uid) > 0 else top
	if _grid_overlay:
		_grid_overlay.queue_redraw()
	if _minimap_view:
		_minimap_view.queue_redraw()

func _draw_tactical_grid() -> void:
	if battle_phase != "player_input" or current_unit.is_empty():
		return
	var sk := DataRegistry.get_skill(selected_skill_id)
	var sk_range := int(sk.get("range", 1))
	var sk_aoe := int(sk.get("aoe_radius", 0))
	var ttype := String(sk.get("target_type", "enemy"))
	var hx := STEP_X * 0.48
	var hy := STEP_Y * 0.48
	var aiming := input_mode in ["target_select", "submenu_skill"]
	var radius := sk_aoe if ttype in ["self_aoe", "ally_aoe"] else sk_range
	var moving := input_mode in ["move_select", "main_menu"] and moved_steps_this_turn == 0

	for y in range(GRID_H):
		for x in range(GRID_W):
			var c := Vector2i(x, y)
			var dist_from_cur := BattleAI.manhattan(current_unit.cell, c)
			if battle_mode in Outcome.BREAKOUT and c.x>=6 and not obstacles.has(c):
				var edge := cell_to_screen(c)
				_grid_overlay.draw_polyline(PackedVector2Array([edge+hx-hy,edge+hx+hy,edge-hx+hy]),Color("6edecb"),2)
			var in_range := aiming and dist_from_cur<=radius and terrain.obstruction(current_unit.cell,c,sk)==""
			var movable := moving and reachable_cells.has(c)
			if not in_range and not movable and c != current_unit.cell and c != minimap_focus_cell:
				continue
			var ctr := cell_to_screen(c)
			var poly := PackedVector2Array([
				ctr - hx - hy,
				ctr + hx - hy,
				ctr + hx + hy,
				ctr - hx + hy
			])

			var fill_col := Color(0.96, 0.92, 0.78, 0.13)
			var line_col := Color(0.28, 0.21, 0.14, 0.36)
			var line_w := 1.2

			if fire_barrels.has(c):
				fill_col = Color(0.95, 0.44, 0.14, 0.36)
				line_col = Color(1.0, 0.80, 0.30, 0.90)
				line_w = 2.0
			elif obstacles.has(c):
				fill_col = Color(0.20, 0.16, 0.12, 0.24)
			else:
				if movable and c != current_unit.cell:
					fill_col = Color(0.98, 0.73, 0.20, 0.32)
					line_col = Color(1.0, 0.87, 0.45, 0.86)
					line_w = 2.0
				elif in_range:
					if ttype == "self_aoe" and dist_from_cur <= sk_aoe and dist_from_cur >= 1:
						fill_col = Color(0.88, 0.26, 0.18, 0.36)
						line_col = Color(1.0, 0.68, 0.42, 0.90)
						line_w = 2.0
					elif ttype == "ally_aoe" and dist_from_cur <= sk_aoe:
						fill_col = Color(0.18, 0.76, 0.54, 0.36)
						line_col = Color(0.72, 1.0, 0.86, 0.92)
						line_w = 2.0
					elif (ttype == "enemy" or ttype == "ally") and dist_from_cur <= sk_range and (dist_from_cur >= 1 or ttype == "ally"):
						fill_col = Color(0.88, 0.24, 0.18, 0.32) if ttype == "enemy" else Color(0.24, 0.78, 0.48, 0.34)
						line_col = Color(1.0, 0.78, 0.42, 0.90) if ttype == "enemy" else Color(0.72, 1.0, 0.82, 0.92)
						line_w = 2.0

				if c == current_unit["cell"]:
					fill_col = Color(0.98, 0.84, 0.30, 0.42)
					line_col = Color(1.0, 0.97, 0.64, 1.0)
					line_w = 2.6
				if c == hovered_cell:
					line_col = Color(1.0, 0.99, 0.84, 1.0)
					line_w = 2.8

			var is_valid_target_cell := in_range and _can_target(c)
			var focused := is_valid_target_cell and input_mode == "target_select" and c == hovered_cell
			if focused:
				fill_col.a = 0.66
				line_col = Color("fff4bc")
				line_w = 3.5
			_grid_overlay.draw_colored_polygon(poly, fill_col)
			var closed := poly.duplicate()
			closed.append(poly[0])
			_grid_overlay.draw_polyline(closed, line_col, line_w)

			# Crisp inner target reticle for clickable in-range enemies/allies/barrels!
			if is_valid_target_cell:
				var ihx := STEP_X * 0.36
				var ihy := STEP_Y * 0.36
				var inner := PackedVector2Array([
					ctr - ihx - ihy, ctr + ihx - ihy, ctr + ihx + ihy, ctr - ihx + ihy, ctr - ihx - ihy
				])
				var rcol := Color(1.0, 0.92, 0.34, 0.96) if ttype in ["enemy", "self_aoe"] else Color(0.74, 1.0, 0.84, 0.96)
				_grid_overlay.draw_polyline(inner, rcol, 2.4)
				_grid_overlay.draw_arc(ctr, 18.0, 0.0, TAU, 24, rcol, 2.2)
				if focused:
					# Outside the feet so a large sprite cannot cover both pointers.
					for side in [-1, 1]:
						var tip := ctr + Vector2(42 * side, 0)
						var wing := Vector2(12 * side, 8)
						_grid_overlay.draw_colored_polygon(PackedVector2Array([tip, tip + wing, tip + Vector2(wing.x, -wing.y)]), Color("fff4bc"))

			if c == minimap_focus_cell:
				_grid_overlay.draw_arc(ctr, 28.0, 0.0, TAU, 24, Color(1.0, 0.92, 0.34, 0.92), 2.8)

	for enemy in units:
		if not enemy.alive or not enemy.has("charge"):
			continue
		for cell in enemy.charge.cells:
			var mid := cell_to_screen(cell)
			var ring := PackedVector2Array([mid-hx-hy,mid+hx-hy,mid+hx+hy,mid-hx+hy,mid-hx-hy])
			_grid_overlay.draw_colored_polygon(ring,Color(0.82,0.06,0.02,0.58))
			_grid_overlay.draw_polyline(ring,Color("ffbb78"),3)

	# Subtle team ground rings beneath every living unit (+ double golden halo for active hero!)
	for u in units:
		if not bool(u.get("alive", false)):
			continue
		var uctr := cell_to_screen(Vector2i(u["cell"]))
		var facing: Vector2i = u.get("facing",Vector2i.ZERO)
		var tip := uctr + (STEP_X*facing.x+STEP_Y*facing.y)*0.48
		var direction := uctr.direction_to(tip)
		var cross := direction.orthogonal()*4
		_grid_overlay.draw_colored_polygon(PackedVector2Array([tip+direction*5,tip-direction*5+cross,tip-direction*5-cross]),Color("fff1b0"))
		var is_cur: bool = (not current_unit.is_empty() and String(u["uid"]) == String(current_unit.get("uid", "")))
		var ring_col := Color(0.28, 0.86, 0.58, 0.65) if String(u["team"]) == "ally" else Color(0.92, 0.30, 0.24, 0.65)
		_draw_iso_ellipse(_grid_overlay, uctr, 26.0, 12.0, ring_col, 2.0)
		if is_cur:
			_draw_iso_ellipse(_grid_overlay, uctr, 34.0, 16.0, Color(1.0, 0.92, 0.36, 0.95), 2.8)

	# Glowing step-by-step A* path preview during move_select!
	if input_mode == "move_select" and _hover_path_cells.size() >= 2:
		var pts := PackedVector2Array()
		for pc in _hover_path_cells:
			pts.append(cell_to_screen(pc))
		_grid_overlay.draw_polyline(pts, Color(1.0, 0.94, 0.44, 0.95), 3.4)
		for i in range(1, pts.size()):
			_grid_overlay.draw_circle(pts[i], 5.5 if i == pts.size() - 1 else 3.5, Color(1.0, 0.96, 0.62, 0.98))

func _draw_iso_ellipse(canvas: CanvasItem, center: Vector2, rx: float, ry: float, col: Color, width: float) -> void:
	var pts := PackedVector2Array()
	var segs := 24
	for i in range(segs + 1):
		var ang := TAU * float(i) / float(segs)
		pts.append(center + Vector2(cos(ang) * rx, sin(ang) * ry))
	canvas.draw_polyline(pts, col, width)


class _BattleMinimapView extends Control:
	signal cell_clicked(cell: Vector2i)

	var battle_ref: Node = null

	func _cell_pt(c: Vector2i) -> Vector2:
		var ox := size.x * 0.52
		var oy := 14.0
		var sx := Vector2(8.6, 4.0)
		var sy := Vector2(-8.6, 4.0)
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
				if battle_ref.terrain.height(c)>0:
					col = Color("e0bf87")
				elif battle_ref.terrain.tiles[c].move_cost>1:
					col = Color("754837")
				elif battle_ref.terrain.tiles[c].cover!=Vector2i.ZERO:
					col = Color("72bebe")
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
