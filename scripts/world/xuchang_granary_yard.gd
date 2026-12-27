extends ExplorationScene

# Xuchang Sub-Scene #3: West Granary Secret Courtyard (许昌 · 城西官仓暗院)
# Supports BOTH stealth clue inspection (Clue #3 without fighting) AND the Courage Route
# independent tactical battle ("xuchang_granary") against masked Lu Heng private guards!

var _npc_captain: CharacterActor
var _crate_label: Label

func _get_default_spawn() -> Vector2:
	return Vector2(780, 620)

func _build_scene() -> void:
	map_bounds = Rect2(310, 310, 980, 480)
	hud.set_scene_title("许昌 · 城西官仓暗院")

	# Clean un-gridded dusk courtyard earth ground (fixes double-grid clash from Round 9 audit!)
	var bg := Sprite2D.new()
	bg.texture = load("res://assets/art_han25d/scenes/granary_battle_ground.webp")
	bg.centered = false
	bg.scale = Vector2(1.25, 1.38)
	ground_layer.add_child(bg)

	# Modular B1/B3 courtyard granary props (hoarded relief grain carts, railings, lanterns, crate table)
	add_iso_prop("grain_cart", Vector2(610, 465), 0.72, make_iso_diamond(Vector2(610, 445), 68.0, 44.0))
	add_iso_prop("grain_sacks", Vector2(960, 470), 0.54, make_iso_diamond(Vector2(960, 450), 68.0, 44.0))
	add_iso_prop("stone_railing", Vector2(735, 395), 0.62, make_iso_diamond(Vector2(700, 375), 65.0, 24.0))
	add_iso_prop("stone_lantern", Vector2(495, 535), 0.62, make_iso_diamond(Vector2(495, 526), 26.0, 26.0))
	add_iso_prop("stone_lantern", Vector2(1075, 545), 0.62, make_iso_diamond(Vector2(1075, 536), 26.0, 26.0))
	add_iso_prop("scroll_table", Vector2(530, 610), 0.64, make_iso_diamond(Vector2(530, 595), 52.0, 44.0))

	_crate_label = add_plaque_label("✦ 偏院木案（潜察密函）", Vector2(530, 488), 14, Color(1.0, 0.90, 0.48))
	add_spot_interactable("secret_letter_table", Vector2(530, 610), 86.0)

	add_plaque_label("↘ 离开官仓暗院 · 返回朱雀大街", Vector2(1045, 720), 16, Color(1.0, 0.94, 0.70), ground_layer)
	add_portal("exit_granary", Rect2(955, 650, 175, 95), "许昌朱雀大街")

	# Masked Granary Captain blocking the central hoarded grain carts!
	_npc_captain = add_npc("granary_captain", "官仓假校尉", "res://assets/art_han25d/chars/tiezhua_xiong/idle_SW.webp", Vector2(790, 485), "", "SW", 0.49)
	_refresh_yard_visuals()

func _refresh_yard_visuals() -> void:
	var cleared := bool(GameState.world_flags.get("xuchang_granary_cleared", false)) or bool(GameState.world_flags.get("xuchang_case_resolved", false))
	if _npc_captain:
		_npc_captain.visible = not cleared
		if _npc_captain.visible:
			_npc_captain.set_bubble("！暗脉守仓")
	if _crate_label:
		_crate_label.text = "✓ 偏院木案（已获密函）" if GameState.claimed_rewards.has("xuchang_letter_clue") else "✦ 偏院木案（潜察密函）"

func _on_portal_entered(portal_id: String) -> void:
	if portal_id == "exit_granary":
		AudioManager.play_sfx("click")
		SceneRouter.leave_subscene("xuchang_main_street", Vector2(360, 415), "SE")

func _trigger_interact(id: String) -> void:
	AudioManager.play_sfx("click")
	match id:
		"granary_captain":
			_talk_captain()
		"secret_letter_table":
			_inspect_secret_table()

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
	var p_cap := "res://assets/art_han25d/portraits/tiezhua_xiong.webp"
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
			"subtitle": "全新独立官仓战棋：击破假校尉起获屯粮与真账（允许撤退，胜后结算 EXP/JP）"
		})
