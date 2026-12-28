extends Node

var skills: Dictionary = {}
var items: Dictionary = {}
var party_templates: Dictionary = {}
var enemies: Dictionary = {}
var quests: Dictionary = {}
var huaiyin_events: Dictionary = {}
var xuchang_events: Dictionary = {}
var chaisang_events: Dictionary = {}
var nanyang_events: Dictionary = {}

func _ready() -> void:
	load_all()

func load_all() -> void:
	skills = _read_json("res://data/skills.json").get("skills", {})
	items = _read_json("res://data/items.json").get("items", {})
	var ch := _read_json("res://data/characters.json")
	party_templates = ch.get("party_templates", {})
	enemies = ch.get("enemies", {})
	quests = _read_json("res://data/quests.json")
	huaiyin_events = _read_json("res://data/dialogue/hero_xu_chu_huaiyin.json").get("events", {})
	huaiyin_events.merge(_read_json("res://data/dialogue/city_huaiyin.json").get("events", {}))
	xuchang_events = _read_json("res://data/dialogue/city_xuchang.json").get("events", {})
	chaisang_events = _read_json("res://data/dialogue/city_chaisang.json").get("events", {})
	nanyang_events = _read_json("res://data/dialogue/city_nanyang.json").get("events", {})

func xuchang_lines(event_id: String) -> Array:
	return xuchang_events[event_id]["lines"].duplicate(true)

func chaisang_lines(event_id: String) -> Array:
	return chaisang_events[event_id]["lines"].duplicate(true)

func nanyang_lines(event_id: String) -> Array:
	return nanyang_events[event_id]["lines"].duplicate(true)

func huaiyin_lines(event_id: String) -> Array:
	var lines: Array = huaiyin_events[event_id]["lines"].duplicate(true)
	for line in lines:
		if line.has("cart_replies"):
			line.text = line.cart_replies.get(GameState.world_flags.get("huaiyin_cart", ""), line.text)
	return lines

func huaiyin_virtues(event_id: String, choice_id: String) -> Vector3i:
	for line in huaiyin_events[event_id]["lines"]:
		for choice in line.get("choices", []):
			if choice.id == choice_id:
				var d: Dictionary = choice.virtue_delta
				return Vector3i(int(d.wisdom), int(d.benevolence), int(d.courage))
	push_error("Unknown Huaiyin choice " + choice_id)
	return Vector3i.ZERO

func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("DataRegistry missing file: " + path)
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("DataRegistry invalid JSON: " + path)
		return {}
	return parsed

func get_skill(skill_id: String) -> Dictionary:
	return skills.get(skill_id, {})

func get_item(item_id: String) -> Dictionary:
	return items.get(item_id, {})

func get_party_template(char_id: String) -> Dictionary:
	return party_templates.get(char_id, {})

func get_enemy_template(enemy_id: String) -> Dictionary:
	return enemies.get(enemy_id, {})
