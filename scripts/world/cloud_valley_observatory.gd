extends ExplorationScene

# Cloud Valley Observatory — Playable Original Prologue
# Built modularly (empty isometric terrace ground + real B1 keyed Three Hermits +
# real B1 magenta-keyed modular props + independent Y-Sort, contact shadows, 2:1 diamond collisions).

const DIALOGUE_PACK_PATH := "res://data/dialogue/prologue_cloud_valley.json"

var _pack_events: Dictionary = {}
var _npc_nanhua: CharacterActor
var _npc_yuji: CharacterActor
var _npc_zuoci: CharacterActor
var _dummy_label: Label
var _guide_panel: PanelContainer
var _pending_grant_after_dialogue: bool = false

func _get_default_spawn() -> Vector2:
	return Vector2(760, 610)

func _build_scene() -> void:
	# Formal 1600x900 (uniform 16:9) stone terrace ground; lock camera cleanly inside 1600x900!
	map_bounds = Rect2(140, 120, 1340, 760)
	# Walkable inner diamond stone terrace + SE carved stone stairs corridor (prevents walking off cliff edges!)
	walkable_polygons = [
		PackedVector2Array([
			Vector2(795, 155),
			Vector2(1405, 455),
			Vector2(1190, 565),
			Vector2(1045, 640),
			Vector2(795, 755),
			Vector2(195, 455),
			Vector2(395, 355),
			Vector2(355, 315),
			Vector2(465, 255),
			Vector2(585, 245)
		]),
		PackedVector2Array([
			Vector2(1035, 620),
			Vector2(1195, 540),
			Vector2(1355, 725),
			Vector2(1415, 815),
			Vector2(1210, 865),
			Vector2(1125, 775)
		])
	]
	hud.set_scene_title("嵩山南 · 云谷观星台")
	_load_dialogue_pack()

	# 1. Formal R28 hand-painted empty stone terrace ground (1600x900 uniform 16:9, zero stretch!)
	var bg := Sprite2D.new()
	bg.texture = load("res://assets/art_han25d/scenes/cloud_valley_ground.webp")
	bg.centered = false
	ground_layer.add_child(bg)

	# 2. Real B1 Magenta-Keyed Modular Props aligned to the circular altar, NW earthen training yard & stone curbs
	# Central shattered bronze armillary sphere centered directly on the painted circular stone pedestal (800, 452)
	add_iso_prop(
		"armillary_sphere",
		Vector2(800, 472),
		0.78,
		make_iso_diamond(Vector2(800, 454), 76.0, 76.0)
	)
	add_spot_interactable("armillary_sphere", Vector2(800, 472), 104.0)

	# North Stone Scroll Table (symmetrical behind the circular stone altar)
	add_iso_prop(
		"scroll_table",
		Vector2(800, 265),
		0.66,
		make_iso_diamond(Vector2(800, 250), 54.0, 46.0)
	)
	add_spot_interactable("scroll_table", Vector2(800, 270), 88.0)

	# NW Earthen Training Yard Wooden Dummy (aligned on the painted sandy training patch!)
	add_iso_prop(
		"training_dummy",
		Vector2(500, 425),
		0.62,
		make_iso_diamond(Vector2(500, 414), 36.0, 36.0)
	)
	add_spot_interactable("training_dummy", Vector2(500, 428), 88.0)
	_dummy_label = add_plaque_label("⚔ 演武木桩（试招/可跳过）", Vector2(500, 292), 14, Color(0.99, 0.90, 0.56))

	# Terrace Stone Lanterns flanking the upper-east & lower-west walkways
	add_iso_prop(
		"stone_lantern",
		Vector2(1175, 425),
		0.60,
		make_iso_diamond(Vector2(1175, 417), 24.0, 24.0)
	)
	add_iso_prop(
		"stone_lantern",
		Vector2(525, 585),
		0.60,
		make_iso_diamond(Vector2(525, 577), 24.0, 24.0)
	)

	# SE Exit plaque aligned cleanly with the painted stone stairs & descending mountain trail
	add_plaque_label("↘ 下山出谷 · 前往中原大地图", Vector2(1245, 795), 17, Color(1.0, 0.94, 0.68), ground_layer)

	# 3. Real B1 Keyed Three Hermits arranged naturally around the circular stone pedestal
	_npc_nanhua = add_npc("nanhua", "南华道长", "res://assets/art_han25d/chars/nanhua/idle_SE.webp", Vector2(635, 470), "", "SE", 0.49)
	_npc_yuji = add_npc("yuji", "于吉道长", "res://assets/art_han25d/chars/yuji/idle_SE.webp", Vector2(965, 410), "", "SE", 0.49)
	_npc_zuoci = add_npc("zuoci", "左慈道长", "res://assets/art_han25d/chars/zuoci/idle_SE.webp", Vector2(1010, 570), "", "SE", 0.49)

	# 4. SE Exit Portal right at the foot of the carved SE stone stairs
	add_portal("exit_to_overworld", Rect2(1135, 685, 190, 125), "中原大地图")

	_build_first_step_guide()
	_refresh_valley_visuals()
	AudioManager.play_bgm("valley_bgm")
	call_deferred("_check_auto_events")

func _build_first_step_guide() -> void:
	_guide_panel = PanelContainer.new()
	_guide_panel.position = Vector2(16, 656)
	_guide_panel.custom_minimum_size = Vector2(560, 48)
	_guide_panel.size = Vector2(560, 48)
	_guide_panel.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.18, 0.13, 0.09, 0.90), Color(0.84, 0.68, 0.38), 2, 6))
	hud._root.add_child(_guide_panel)
	var gl := Label.new()
	gl.text = "操作指引：左键/WASD 行走 · 靠近按 E 交互 · 右键/Tab 开群侠菜单 · 东南石阶出谷"
	gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	gl.add_theme_font_size_override("font_size", 12)
	gl.add_theme_color_override("font_color", Color(0.98, 0.92, 0.74))
	_guide_panel.add_child(gl)
	dialogue.dialogue_opened.connect(func():
		if _guide_panel: _guide_panel.visible = false
	)
	dialogue.dialogue_finished.connect(func():
		if _guide_panel and not hud.is_modal_open(): _guide_panel.visible = true
	)
	dialogue.choice_selected.connect(func(_cid: String):
		if _guide_panel and not dialogue.is_open() and not hud.is_modal_open(): _guide_panel.visible = true
	)
	hud.modal_state_changed.connect(func(is_open: bool):
		if _guide_panel: _guide_panel.visible = not is_open and not dialogue.is_open()
	)

func _load_dialogue_pack() -> void:
	if not FileAccess.file_exists(DIALOGUE_PACK_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(DIALOGUE_PACK_PATH))
	if typeof(parsed) == TYPE_DICTIONARY:
		_pack_events = Dictionary(parsed.get("events", {}))

func _portrait_for_speaker(speaker: String, explicit_portrait: String) -> String:
	if explicit_portrait != "":
		return explicit_portrait
	if speaker.contains("南华"):
		return "res://assets/art_han25d/portraits/nanhua.webp"
	if speaker.contains("于吉"):
		return "res://assets/art_han25d/portraits/yuji.webp"
	if speaker.contains("左慈"):
		return "res://assets/art_han25d/portraits/zuoci.webp"
	return "res://assets/art_han25d/portraits/lin_qingyun.webp"

func _build_lines_from_event(event_id: String) -> Array:
	var ev: Dictionary = _pack_events.get(event_id, {})
	var out: Array = []
	for raw in ev.get("lines", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = Dictionary(raw).duplicate(true)
		d["portrait"] = _portrait_for_speaker(String(d.get("speaker", "")), String(d.get("portrait", "")))
		out.append(d)
	return out

func _check_auto_events() -> void:
	if not GameState.world_flags.has("cv_awakened"):
		GameState.world_flags["cv_awakened"] = true
		var lines := _build_lines_from_event("cv_awakening_intro")
		if not lines.is_empty():
			dialogue.start_dialogue(lines)
	elif GameState.quest_stage >= 4 and not GameState.world_flags.has("cv_debrief_1_done"):
		GameState.world_flags["cv_debrief_1_done"] = true
		var lines := _build_lines_from_event("cv_post_huaiyin_debrief")
		if not lines.is_empty():
			dialogue.start_dialogue(lines)

func _refresh_valley_visuals() -> void:
	var got_kit := GameState.claimed_rewards.has("cv_starter_kit")
	if _npc_nanhua:
		_npc_nanhua.set_bubble("守史嘱托" if got_kit else "！")
	if _npc_yuji:
		_npc_yuji.set_bubble("济民行囊" if not got_kit else "问候")
	if _npc_zuoci:
		_npc_zuoci.set_bubble("演武指点" if not GameState.tutorial_completed else "观变")
	if _dummy_label:
		_dummy_label.text = "✓ 演武木桩（可再练）" if GameState.tutorial_completed else "⚔ 演武木桩（试招/可跳过）"

func grant_starter_kit_once() -> bool:
	var granted := GameState.claim_reward_once("cv_starter_kit", {
		"gold": 180,
		"items": {
			"jinchuang_balm": 2,
			"cloud_valley_herbs": 2,
			"armillary_shard": 1
		}
	})
	if granted:
		AudioManager.play_sfx("fanfare")
		hud.show_toast("【授剑赐囊】获青锋剑、纹银180两、伤药与浑仪残盘！")
		_refresh_valley_visuals()
	return granted

func _trigger_interact(id: String) -> void:
	AudioManager.play_sfx("click")
	match id:
		"nanhua":
			_talk_nanhua()
		"yuji":
			_talk_yuji()
		"zuoci":
			_talk_zuoci()
		"training_dummy":
			_interact_dummy()
		"armillary_sphere":
			_inspect_armillary()
		"scroll_table":
			_inspect_scroll_table()

func _talk_nanhua() -> void:
	var p := "res://assets/art_han25d/portraits/nanhua.webp"
	if not GameState.claimed_rewards.has("cv_starter_kit"):
		grant_starter_kit_once()
	dialogue.start_dialogue([
		{"speaker": "南华道长", "title": "云谷隐士 · 守史派", "portrait": p,
		 "text": "{player_name}，切记贫道所言：九曜星枢维系天下史脉。魏、蜀、吴三方各有错位名将散落九州，你既可先往近邻汝南槐荫镇察看，亦可待日后实力足备再远行四方。"},
		{"speaker": "南华道长", "title": "云谷隐士 · 守史派", "portrait": p,
		 "text": "青锋剑、行旅银钱与浑仪残盘先前已尽数交付（不再重复授物）。若觉气力未稳，先去西侧木桩试招；否则沿东南石阶出谷即可。"}
	])

func _talk_yuji() -> void:
	var p := "res://assets/art_han25d/portraits/yuji.webp"
	if not GameState.claimed_rewards.has("cv_starter_kit"):
		grant_starter_kit_once()
	dialogue.start_dialogue([
		{"speaker": "于吉道长", "title": "云谷隐士 · 济民派", "portrait": p,
		 "text": "山谷外旱荒初起，听说南面数里外的汝南「槐荫镇」正因救荒粮车遭劫而愁云惨雾。行囊里的云谷草药散与金疮药记得留神用度，切莫轻身涉险。"},
		{"speaker": "于吉道长", "title": "云谷隐士 · 济民派", "portrait": p,
		 "text": "对了——每逢乱世，能救一户便是一户，切勿被死板成规束缚住本心。"}
	])

func _talk_zuoci() -> void:
	var p := "res://assets/art_han25d/portraits/zuoci.webp"
	if not GameState.claimed_rewards.has("cv_starter_kit"):
		grant_starter_kit_once()
	var choices: Array = [
		{"id": "cv_start_tutorial", "label": "【演武试招】立即与木桩演练时序战棋（约2分钟）", "style": "crimson"},
		{"id": "cv_skip_tutorial", "label": "【跳过教学】我已熟知战棋，准备直接出谷", "style": "jade"},
		{"id": "cv_close", "label": "多谢道长指点，我再转转"}
	]
	dialogue.start_dialogue([
		{"speaker": "左慈道长", "title": "云谷隐士 · 观变派", "portrait": p,
		 "text": "哈哈，{player_name}可还习惯这身游侠青衣？出了山谷之后东南西北并无死锁，全凭你脚力与胆识。强敌盘踞之地若力有未逮，记住战棋里还有『撤退』一着保命！",
		 "choices": choices}
	])

func _interact_dummy() -> void:
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	dialogue.start_dialogue([
		{"speaker": "{player_name}", "title": "西侧演武坪", "portrait": p_lin,
		 "text": "这座结实的演武木桩正适合演练竖向战棋指令、移动步数耗时与顶部行动时序预览。要现在试两招吗？",
		 "choices": [
			{"id": "cv_start_tutorial", "label": "【演武试招】开始 1 对 1 教学战（随时可撤退）", "style": "crimson"},
			{"id": "cv_skip_tutorial", "label": "【跳过教学】略过试招，直接下山出谷", "style": "jade"},
			{"id": "cv_close", "label": "稍后再说"}
		 ]}
	])

func _inspect_armillary() -> void:
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	dialogue.start_dialogue([{
		"speaker": "{player_name}", "title": "九曜青铜残仪", "portrait": p_lin,
		"text": "九道青铜环轨断口参差，残余星铭竟与现代博物馆展柜里的那件一模一样。只有让失散的星枢重新共鸣，这面浑仪才会再度指回归乡之途。"
	}])

func _inspect_scroll_table() -> void:
	var p_lin := "res://assets/art_han25d/portraits/lin_qingyun.webp"
	if GameState.claimed_rewards.has("collect_star_rubbing_1"):
		dialogue.start_dialogue([{
			"speaker": "{player_name}", "title": "观星石案竹简", "portrait": p_lin,
			"text": "案上竹简记着十三州舆图与九枢星位；夹在简末的【星碑拓片·天枢】已被你妥善收入行囊。"
		}])
		return
	if GameState.claim_reward_once("collect_star_rubbing_1", {"item": "star_rubbing_1", "wisdom": 2}):
		AudioManager.play_sfx("fanfare")
		dialogue.start_dialogue([{
			"speaker": "{player_name}", "title": "石案拾遗 · 星碑拓片", "portrait": p_lin,
			"text": "翻阅竹简时，简夹间滑出一枚汉代石刻拓片——【星碑拓片·天枢】（1/3）！卷尾附注：若集齐天枢、天璇、天玑三枚星碑拓片，即可参悟主角秘技「九曜星落斩」！"
		}])

func _on_dialogue_choice(choice_id: String) -> void:
	match choice_id:
		"cv_q_wisdom":
			GameState.add_virtues(3, 0, 0)
			_pending_grant_after_dialogue = true
			dialogue.start_dialogue(_build_lines_from_event("cv_three_hermits_debate_wis"))
		"cv_q_benevolence":
			GameState.add_virtues(0, 3, 0)
			_pending_grant_after_dialogue = true
			dialogue.start_dialogue(_build_lines_from_event("cv_three_hermits_debate_ben"))
		"cv_q_courage":
			GameState.add_virtues(0, 0, 3)
			_pending_grant_after_dialogue = true
			dialogue.start_dialogue(_build_lines_from_event("cv_three_hermits_debate_cou"))
		"cv_start_tutorial":
			if not GameState.claimed_rewards.has("cv_starter_kit"):
				grant_starter_kit_once()
			SceneRouter.start_battle({
				"mode": "tutorial",
				"is_story_battle": false,
				"return_scene": "cloud_valley_observatory",
				"return_pos": Vector2(565, 435)
			})
		"cv_skip_tutorial":
			GameState.tutorial_completed = true
			_refresh_valley_visuals()
			hud.show_toast("已跳过演武教学，随时可沿东南石阶出谷前往大地图！")

func _on_dialogue_finished() -> void:
	if _pending_grant_after_dialogue:
		_pending_grant_after_dialogue = false
		grant_starter_kit_once()

func _on_portal_entered(portal_id: String) -> void:
	if portal_id == "exit_to_overworld":
		AudioManager.play_sfx("click")
		if not GameState.claimed_rewards.has("cv_starter_kit"):
			grant_starter_kit_once()
		GameState.prologue_completed = true
		# Write autosave ONLY in normal player mode (keep isolated test runs clean!)
		if GameState.active_save_path == GameState.SAVE_PATH:
			GameState.save_autosave()
		SceneRouter.leave_subscene("overworld_map", Vector2(5790, 2935), "SE")
