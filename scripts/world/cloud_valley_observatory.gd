extends "res://scripts/world/valley_scene.gd"

const DIALOGUE_PACK_PATH := "res://data/dialogue/prologue_cloud_valley.json"
var _pack_events: Dictionary = {}
var _answered := false

func _build_scene() -> void:
	_load_dialogue_pack()
	if room.is_empty():
		_ritual = not GameState.prologue_completed and not GameState.world_flags.has("cv_awakened")
		_build_exterior()
		call_deferred("_check_auto_events")
	else:
		_inside()

func npc_quest_badge(_id: String) -> String:
	return ""

func _check_auto_events() -> void:
	if _ritual:
		GameState.world_flags["cv_awakened"] = true
		dialogue.start_dialogue(_build_lines_from_event("cv_awakening_intro"))
	elif GameState.quest_stage >= 4 and not GameState.world_flags.has("cv_debrief_1_done"):
		GameState.world_flags["cv_debrief_1_done"] = true
		dialogue.start_dialogue(_build_lines_from_event("cv_post_huaiyin_debrief"))

func _disperse() -> void:
	_ritual = false
	_feet.clear()
	for it in interactables:
		if it.node == null:
			continue
		it.pos = Layout.ROOMS[it.id].at
		it.node.position = it.pos
		_feet.append(Rect2(it.pos-Vector2(32,16),Vector2(64,32)))
	_prepare_paths()
	occlusion.force_refresh()
	var veil := ColorRect.new()
	veil.color = Color(0.94,0.94,0.86,0.82)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(veil)
	var tween := create_tween()
	tween.tween_property(veil,"modulate:a",0.0,0.38)
	tween.parallel().tween_property(camera,"position",Vector2.ZERO,0.32)
	tween.tween_callback(veil.queue_free)

func _line(id: String, words: String, choices: Array = []) -> void:
	var entry := {"speaker":Layout.ROOMS[id].name, "text":words, "portrait":ART+"portraits/"+id+".webp"}
	if not choices.is_empty():
		entry["choices"] = choices
	dialogue.start_dialogue([entry])

func _trigger_interact(id: String) -> void:
	AudioManager.play_sfx("click")
	if Layout.ROOMS.has(id):
		grant_starter_kit_once()
	match id:
		"nanhua":
			_line(id,"天枢已明。你去过的地方，如今也有人记得你的名字了。" if GameState.quest_stage >= 4 else "你手里的残盘认得回家的路，只是还缺九颗星。循石灯下山，近处是槐荫。先去哪里，你自己定。")
		"yuji","sort":
			_line("yuji","两盘药苗，雨把签子打乱了。你瞧瞧，哪一盘才是我晒在院里的那种？",[
				{"id":"cv_leaf_round","label":"圆叶，叶背光滑"},
				{"id":"cv_leaf_point","label":"尖叶，叶背有白绒"},
				{"id":"cv_close","label":"我先去看看药畦"}])
		"leaves":
			dialogue.start_dialogue([DialogueBox.player_line("竹签下的叶子尖尖的。翻过一片，叶背沾了层白绒，怎么也拂不掉。")])
		"zuoci","training_dummy":
			_line("zuoci","刚才那几步，还想换个走法？" if GameState.tutorial_completed else "看见桩下那两行脚印了？能抢先一步，也能给自己留一步。试试？",[
				{"id":"cv_start_tutorial","label":"再练一场" if GameState.tutorial_completed else "试招切磋","style":"crimson"},
				{"id":"cv_skip_tutorial","label":"略过试招，先下山","style":"jade"},
				{"id":"cv_close","label":"稍后再说"}])
		"steps":
			dialogue.start_dialogue([DialogueBox.player_line("步谱在最后一招前留了个空格。旁边写着小字：留给对手先走。")])
		"roots":
			dialogue.start_dialogue([DialogueBox.player_line("松根两旁各有一道脚印。左边陷得深，右边只蹭掉一层薄苔。")])
		"star_notes":
			dialogue.start_dialogue([DialogueBox.player_line("第一星旁添了五个小点。墨还没干，南华已经记下了那五个人。" if GameState.quest_stage >= 4 else "九处星位都空着。第一处的引线越过山脊，落在汝南。")])
		"shelf":
			dialogue.start_dialogue([DialogueBox.player_line("半卷校注里，同一场雨写了两遍。一次记时辰，一次记哪几户的井又有了水。")])
		"armillary_sphere":
			dialogue.start_dialogue([DialogueBox.player_line("残盘才靠近断环，天枢便亮了。那五个车夫都回家了。" if GameState.quest_stage >= 4 else "青铜环的断口正合掌中的残盘。九道刻痕里，连一星微光也没有。")])
		"scroll_table":
			_inspect_scroll_table()

func _on_dialogue_choice(choice_id: String) -> void:
	match choice_id:
		"cv_q_wisdom","cv_q_benevolence","cv_q_courage":
			if not _ritual or _answered:
				return
			_answered = true
			var choice: Dictionary = _pack_events.cv_awakening_intro.lines.back().choices.filter(
				func(item): return item.id == choice_id).front()
			var delta: Dictionary = choice.virtue_delta
			GameState.add_virtues(delta.wisdom,delta.benevolence,delta.courage)
			dialogue.start_dialogue(_build_lines_from_event(choice.next_event))
		"cv_leaf_point":
			_line("yuji","正是。翻过叶背看清楚，再把两盘分开。救人的事，慢这一眼值得。")
		"cv_leaf_round":
			_line("yuji","别急着落碾。去药畦翻一翻叶背，再回来分也来得及。")
		"cv_start_tutorial":
			grant_starter_kit_once()
			if room == "zuoci" and not GameState.scene_return_stack.is_empty():
				var parent: Dictionary = GameState.scene_return_stack.back()
				if parent.get("anchor") == "enter_zuoci":
					GameState.scene_return_stack.pop_back()
			GameState.player_dir = "SE"
			SceneRouter.start_battle({"mode":"tutorial","is_story_battle":false,
				"return_scene":Layout.OUTSIDE,"return_pos":Layout.TRAINING})
		"cv_skip_tutorial":
			GameState.tutorial_completed = true
			hud.show_toast("想试招时，随时可回西北演武院。")

func _on_dialogue_finished() -> void:
	if _ritual and _answered:
		_disperse()
		grant_starter_kit_once()

func _on_portal_entered(id: String) -> void:
	if id == "exit_to_overworld":
		grant_starter_kit_once()
		GameState.prologue_completed = true
		SceneRouter.leave_subscene("overworld_map",WorldRegistry.gate_return(Layout.OUTSIDE),"SE")
		GameState.save_story_checkpoint()
	elif id == "exit_to_yard":
		var home: Dictionary = Layout.ROOMS[room]
		SceneRouter.leave_subscene(Layout.OUTSIDE,home.return_at,home.out)
	elif id.begins_with("enter_"):
		var home: Dictionary = Layout.ROOMS[id.trim_prefix("enter_")]
		GameState.player_dir = home["in"]
		SceneRouter.enter_subscene(home.scene,home.inside,Layout.OUTSIDE,home.return_at,home.out,id)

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
		hud.show_toast("行囊已备好，内有纹银 180 两、两种伤药与浑仪残盘。")
	return granted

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
			"text": "翻阅竹简时，简夹间滑出一枚汉代石刻拓片——【星碑拓片·天枢】。纸边露出两道星轨，似乎还能接上别的残片。"
		}])
