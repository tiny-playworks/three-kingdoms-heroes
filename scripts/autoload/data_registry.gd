extends Node

var skills: Dictionary = {}
var items: Dictionary = {}
var party_templates: Dictionary = {}
var enemies: Dictionary = {}
var quests: Dictionary = {}

func _ready() -> void:
	load_all()

func load_all() -> void:
	skills = _read_json("res://data/skills.json").get("skills", {})
	items = _read_json("res://data/items.json").get("items", {})
	var ch := _read_json("res://data/characters.json")
	party_templates = ch.get("party_templates", {})
	enemies = ch.get("enemies", {})
	quests = _read_json("res://data/quests.json")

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
