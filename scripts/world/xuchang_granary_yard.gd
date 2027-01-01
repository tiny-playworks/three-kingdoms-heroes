extends ExplorationScene

# Xuchang Sub-Scene #3: West Granary Secret Courtyard (许昌 · 城西官仓暗院)
# Supports BOTH stealth clue inspection (Clue #3 without fighting) AND the Courage Route
# independent tactical battle ("xuchang_granary") against masked Lu Heng private guards!

const XuchangLamp := preload("res://scripts/world/xuchang_lamp.gd")
const Paving := preload("res://scripts/world/xuchang_paving.gd")
const XuchangMap := preload("res://scripts/world/xuchang_map.gd")
const SACKS := Vector2(972, 510)

var _npc_captain: CharacterActor
var _crate_label: Label
var _sacks_hint: Label
var _map: XuchangMap

func _get_default_spawn() -> Vector2:
	return Vector2(780, 620)

func _spawn_player() -> void:
	super._spawn_player()
	if occlusion != null:
		occlusion.set_outdoors(true)
	player.name_lbl.hide()
	if player.visual:
		player.visual.use_grounded_exploration()
	if is_instance_valid(_npc_captain) and _npc_captain.visual:
		_npc_captain.visual.use_grounded_exploration()
	_map = XuchangMap.new(self, false)
	hud.add_child(_map)
	hud.menu_modal.map_button.show()
	hud.menu_modal.map_button.pressed.connect(func():
		hud.close_modals()
		_map.enabled = true
	)

func _unhandled_input(event: InputEvent) -> void:
	if dialogue.is_open() or hud.is_modal_open():
		return
	var back: bool = _map != null and _map.enabled and ((event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT) or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE))
	if back or (event is InputEventKey and event.pressed and not event.echo and event.keycode == Preferences.keys.map):
		if _map != null:
			_clear_navigation()
			_map.enabled = not _map.enabled
			get_viewport().set_input_as_handled()
			return
	super._unhandled_input(event)

func _build_scene() -> void:
	map_bounds = Rect2(310, 310, 980, 480)
	hud.set_scene_title("许昌 · 城西官仓暗院")

	# Formal R28 hand-painted dusk stone-brick granary courtyard (1600x900 uniform 16:9, ZERO stretch & ZERO grid!)
	var bg := Sprite2D.new()
	bg.texture = load("res://assets/art_han25d/scenes/xuchang_granary_yard_ground.webp")
	bg.centered = false
	ground_layer.add_child(bg)

	# Modular B1/B3 courtyard granary props (hoarded relief grain carts, railings, lanterns, crate table)
	var granary_cart := add_iso_prop("grain_cart", Vector2(610, 465), 0.72, make_iso_diamond(Vector2(610, 445), 68.0, 44.0))
	if occlusion != null and granary_cart != null:
		occlusion.register_tall_prop(granary_cart)
	add_iso_prop("grain_sacks", Vector2(960, 470), 0.54, make_iso_diamond(Vector2(960, 450), 68.0, 44.0))
	add_spot_interactable("lamp_sacks", SACKS, 62.0)
	_sacks_hint = add_plaque_label("", SACKS + Vector2(8, 36), 14)
	_sacks_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_iso_prop("stone_railing", Vector2(735, 395), 0.62, make_iso_diamond(Vector2(700, 375), 65.0, 24.0))
	add_iso_prop("stone_lantern", Vector2(495, 535), 0.62, make_iso_diamond(Vector2(495, 526), 26.0, 26.0))
	add_iso_prop("stone_lantern", Vector2(1075, 545), 0.62, make_iso_diamond(Vector2(1075, 536), 26.0, 26.0))
	var secret_letter_table_art := add_iso_prop("scroll_table", Vector2(530, 610), 0.64, make_iso_diamond(Vector2(530, 595), 52.0, 44.0))

	_crate_label = add_plaque_label("✦ 偏院木案（潜察密函）", Vector2(530, 488), 14, Color(1.0, 0.90, 0.48))
	_crate_label.hide()
	add_spot_interactable("secret_letter_table", Vector2(530, 610), 86.0)
	interactables.back().silhouette = secret_letter_table_art

	add_plaque_label("↘ 离开官仓暗院 · 返回朱雀大街", Vector2(1045, 720), 16, Color(1.0, 0.94, 0.70), ground_layer)
	add_portal("exit_granary", Rect2(955, 650, 175, 95), "许昌朱雀大街")
	var door: Dictionary = portals.back()
	door.landing = Vector2(1042, 696)

	# Masked Granary Captain blocking the central hoarded grain carts!
	_npc_captain = add_npc("granary_captain", "官仓假校尉", "res://assets/art_han25d/chars/granary_captain/idle_SW.webp", Vector2(790, 485), "", "SW", 0.49)
	_refresh_yard_visuals()

func _process(delta: float) -> void:
	super._process(delta)
	if not is_inside_tree():
		return
	if _sacks_hint and player:
		_sacks_hint.visible = player.position.distance_to(SACKS) < 140.0 and not dialogue.is_open() and not hud.is_modal_open()

func _refresh_yard_visuals() -> void:
	var cleared := bool(GameState.world_flags.get("xuchang_granary_cleared", false)) or bool(GameState.world_flags.get("xuchang_case_resolved", false))
	if _npc_captain:
		_npc_captain.visible = not cleared
		if _npc_captain.visible:
			_npc_captain.set_bubble("！暗脉守仓")
	if _crate_label:
		_crate_label.text = "✓ 偏院木案（已获密函）" if GameState.claimed_rewards.has("xuchang_letter_clue") else "✦ 偏院木案（潜察密函）"
	if _sacks_hint:
		_sacks_hint.text = XuchangLamp.sacks_hint()

func _on_portal_entered(portal_id: String) -> void:
	if portal_id == "exit_granary":
		AudioManager.play_sfx("click")
		SceneRouter.leave_subscene("xuchang_main_street", Paving.granary_return(), "SE")

func _trigger_interact(id: String) -> void:
	AudioManager.play_sfx("click")
	match id:
		"granary_captain":
			_talk_captain()
		"secret_letter_table":
			_inspect_secret_table()
		"lamp_sacks":
			dialogue.start_dialogue(XuchangLamp.sacks())
			_refresh_yard_visuals()

func _inspect_secret_table() -> void:
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	if GameState.claimed_rewards.has("xuchang_letter_clue"):
		dialogue.start_dialogue([{
			"speaker": "{player_name}", "title": "偏院木案", "portrait": p_lin,
			"text": "木案夹层里的【司天暗脉密函】已被你收起。这批屯粮果然与洛阳陆衡旧脉有关。"
		}])
		return
	if GameState.claim_reward_once("xuchang_letter_clue", {"item": "xuchang_clue_luheng_letter", "wisdom": 3}):
		AudioManager.play_sfx("fanfare")
		_refresh_yard_visuals()
		dialogue.start_dialogue([{
			"speaker": "{player_name}", "title": "潜察收获 · 密函线索", "portrait": p_lin,
			"text": "趁守卫未察，在案角竹简下摸出一封【司天暗脉密函】（智 +3）——信中赫然指示王奎借假军令在许昌囤粮生乱，阻挠郭嘉等英杰出仕！现在既可悄然回朱雀大街智辩破案，亦可正面击破这批蒙面私兵！"
		}])

func _talk_captain() -> void:
	var p_cap := "res://assets/art_han25d/portraits/granary_captain.webp"
	dialogue.start_dialogue([
		{"speaker": "官仓假校尉", "title": "司天暗脉管事", "portrait": p_cap,
		 "text": "什么人竟敢夜闯许昌西仓？！这些救荒粮奉洛阳大人之命绝不可外流——识相的立刻滚蛋，否则休怪我等私兵刀戟无眼！",
		 "choices": [
			{"id": "xc_start_granary_battle", "label": "【勇·强突夺粮】正要揪出你们这伙暗脉私兵！开战！（允许撤退）", "style": "crimson"},
			{"id": "xc_back_off", "label": "暂且退避，先去查案或整备队伍"}
		 ]}
	])

func _on_dialogue_choice(choice_id: String) -> void:
	if choice_id == "xc_start_granary_battle":
		EncounterSystem.snapshot_return_point("xuchang_granary_yard", Vector2(780, 620), "NE")
		SceneRouter.start_battle({
			"mode": "xuchang_granary",
			"is_story_battle": false,
			"enemies": ["granary_captain", "masked_halberdier", "masked_crossbowman"],
			"return_scene": "xuchang_granary_yard",
			"return_pos": Vector2(780, 620),
			"title": "许昌城西官仓 · 暗脉私兵突袭战",
			"subtitle": "击破假校尉起获屯粮与密函（允许撤退）"
		})
