extends "res://scripts/world/valley_scene.gd"

const DIALOGUE_PACK_PATH := "res://data/dialogue/prologue_cloud_valley.json"
var _pack_events: Dictionary = {}
var _answered := false
var _pending_presence_sync := false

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
	_sync_hermit_presence(true, true)

func _trigger_interact(id: String) -> void:
	AudioManager.play_sfx("click")
	if Layout.ROOMS.has(id):
		grant_starter_kit_once()
	match id:
		"nanhua":
			dialogue.start_dialogue(Events.talk_nanhua(room))
		"yuji":
			dialogue.start_dialogue(Events.talk_yuji(room))
		"zuoci":
			dialogue.start_dialogue(Events.talk_zuoci(room, false))
		"training_dummy":
			dialogue.start_dialogue(Events.talk_zuoci(room, true))
		"scroll_table":
			_inspect_scroll_table()
		_:
			var lines := Events.inspect_prop(id, room)
			if not lines.is_empty():
				dialogue.start_dialogue(lines)

func _on_dialogue_choice(choice_id: String) -> void:
	match choice_id:
		"cv_q_wisdom", "cv_q_benevolence", "cv_q_courage":
			if not _ritual or _answered:
				return
			_answered = true
			var choice: Dictionary = _pack_events.cv_awakening_intro.lines.back().choices.filter(
				func(item): return item.id == choice_id).front()
			var delta: Dictionary = choice.virtue_delta
			GameState.add_virtues(delta.wisdom, delta.benevolence, delta.courage)
			dialogue.start_dialogue(_build_lines_from_event(choice.next_event))
		"cv_start_tutorial":
			grant_starter_kit_once()
			if room == "zuoci" and not GameState.scene_return_stack.is_empty():
				var parent: Dictionary = GameState.scene_return_stack.back()
				if parent.get("anchor") == "enter_zuoci":
					GameState.scene_return_stack.pop_back()
			GameState.player_dir = "SE"
			SceneRouter.start_battle({
				"mode": "tutorial",
				"is_story_battle": false,
				"return_scene": Layout.OUTSIDE,
				"return_pos": Layout.TRAINING
			})
		"cv_skip_tutorial":
			GameState.tutorial_completed = true
			hud.show_toast("想试招时，随时可回西北演武院。")
		_:
			var outcome := Events.handle_choice(choice_id, room)
			if bool(outcome.get("handled", false)):
				if bool(outcome.get("sync_presence", false)):
					_pending_presence_sync = true
				var toast_msg := String(outcome.get("toast", ""))
				if toast_msg != "":
					hud.show_toast(toast_msg)
				var next_lines: Array = outcome.get("lines", [])
				if not next_lines.is_empty():
					dialogue.start_dialogue(next_lines)

func _on_dialogue_finished() -> void:
	if _ritual and _answered:
		_disperse()
		grant_starter_kit_once()
	elif _pending_presence_sync:
		_pending_presence_sync = false
		_sync_hermit_presence(true)

func _on_portal_entered(id: String) -> void:
	if id == "exit_to_overworld":
		grant_starter_kit_once()
		GameState.prologue_completed = true
		SceneRouter.leave_subscene("overworld_map", WorldRegistry.gate_return(Layout.OUTSIDE), "SE")
		GameState.save_story_checkpoint()
	elif id == "exit_to_yard":
		var home: Dictionary = Layout.ROOMS[room]
		SceneRouter.leave_subscene(Layout.OUTSIDE, home.return_at, home.out)
	elif id.begins_with("enter_"):
		var home: Dictionary = Layout.ROOMS[id.trim_prefix("enter_")]
		GameState.player_dir = home["in"]
		SceneRouter.enter_subscene(home.scene, home.inside, Layout.OUTSIDE, home.return_at, home.out, id)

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
