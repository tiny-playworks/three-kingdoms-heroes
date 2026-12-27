class_name MentorSystem
extends RefCounted

# Famous General Master-Disciple Mentorship Engine (Round 14)
# - Each recruited companion (Xu Chu / Guo Jia / Guan Yu / Gan Ning) offers 1 personal mentorship event
# - Passing unlocks a unique qualification (`qual_mentor_<hero>`) in GameState.world_flags
# - Protagonist then spends independent JP in SkillTree to learn & equip that heritage skill
# - Strictly preserves each famous general's own exclusive signature skills & specialty!

const DATA_PATH := "res://data/dialogue/mentor_events.json"
static var _cache: Dictionary = {}

static func load_data() -> Dictionary:
	if not _cache.is_empty():
		return _cache
	if not FileAccess.file_exists(DATA_PATH):
		return {"mentors": {}}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if typeof(parsed) == TYPE_DICTIONARY:
		_cache = parsed
	else:
		_cache = {"mentors": {}}
	return _cache

static func get_mentor_info(hero_id: String) -> Dictionary:
	return Dictionary(load_data().get("mentors", {}).get(hero_id, {}))

static func has_mentor_event(hero_id: String) -> bool:
	return not get_mentor_info(hero_id).is_empty()

static func is_unlocked(gs: Node, hero_id: String) -> bool:
	var info := get_mentor_info(hero_id)
	if info.is_empty():
		return false
	return bool(gs.world_flags.get("qual_" + String(info["qual_id"]), false))

static func build_event_lines(gs: Node, hero_id: String) -> Array:
	var info := get_mentor_info(hero_id)
	if info.is_empty():
		return []
	var port := String(info.get("portrait", ""))
	if is_unlocked(gs, hero_id):
		return [{
			"speaker": String(info["hero_name"]),
			"title": String(info["hero_title"]),
			"portrait": port,
			"text": String(info.get("after_line", ""))
		}]
	var out: Array = []
	for raw in info.get("intro_lines", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = Dictionary(raw).duplicate(true)
		d["portrait"] = port
		out.append(d)
	return out

static func handle_choice(gs: Node, choice_id: String) -> Dictionary:
	if not choice_id.begins_with("mentor_"):
		return {"handled": false}
	if choice_id == "mentor_cancel":
		return {"handled": true, "result": "cancel"}
	var mentors: Dictionary = load_data().get("mentors", {})
	for hid in mentors.keys():
		var info: Dictionary = mentors[hid]
		if choice_id == "mentor_fail_" + String(hid):
			return {
				"handled": true,
				"result": "fail",
				"toast": String(info.get("fail_hint", "不妨再细思片刻。"))
			}
		if choice_id == "mentor_pass_" + String(hid):
			var qid := String(info["qual_id"])
			var sname := String(info["skill_name"])
			var newly_unlocked: bool = gs.unlock_qualification(qid, "%s师承·%s" % [String(info["hero_name"]), sname])
			if newly_unlocked:
				var vb: Dictionary = info.get("virtue_bonus", {})
				gs.claim_reward_once("mentor_bonus_" + String(hid), vb)
			return {
				"handled": true,
				"result": "pass",
				"newly_unlocked": newly_unlocked,
				"dialogue": [{
					"speaker": String(info["hero_name"]),
					"title": String(info["hero_title"]),
					"portrait": String(info.get("portrait", "")),
					"text": String(info.get("pass_line", ""))
				}]
			}
	return {"handled": true, "result": "cancel"}
