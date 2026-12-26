extends Node

signal state_changed
signal toast_requested(message: String)

const SAVE_PATH := "user://save_slot_1.json"
const MAX_ACTIVE_SKILL_SLOTS := 3
const PROTAGONIST_ID := "lin_qingyun"
const DEFAULT_PLAYER_NAME := "林青云"

var active_save_path: String = SAVE_PATH
var schema_version: int = 2
var player_name: String = DEFAULT_PLAYER_NAME
var current_scene: String = "huaiyin_town"
var player_pos: Vector2 = Vector2(930, 650)
var player_dir: String = "SE"

# 三维人格：智 / 仁 / 勇
var wisdom: int = 10
var benevolence: int = 10
var courage: int = 10
var gold: int = 180

# 任务与世界状态
# 0=未接委托, 1=已接镇长委托(寻访许褚/调查), 2=许褚入队准备出征, 3=古渡大胜待回镇复命, 4=复命完成
var quest_stage: int = 0
var route_choice: String = "" # "" | "diplomacy" | "assault"
var party: Dictionary = {}    # char_id -> character runtime dictionary
var party_order: Array[String] = []
var inventory: Dictionary = {} # item_id -> count
var claimed_rewards: Dictionary = {} # reward_id -> true (防重复领奖)
var collected_spots: Dictionary = {} # spot_id -> true (隐藏探索点)
var world_flags: Dictionary = {}     # flag_id -> variant

func _ready() -> void:
	reset_new_game()

static func validate_player_name(raw: String) -> Dictionary:
	var trimmed := raw.strip_edges()
	if trimmed.is_empty():
		return {"ok": false, "error": "侠名不可为空，请输入 1 至 8 个字符。", "name": ""}
	if trimmed.length() > 8:
		return {"ok": false, "error": "侠名请控制在 8 字以内。", "name": trimmed}
	return {"ok": true, "error": "", "name": trimmed}

func set_player_name(raw_name: String) -> Dictionary:
	var res := validate_player_name(raw_name)
	if not bool(res["ok"]):
		return res
	player_name = String(res["name"])
	if party.has(PROTAGONIST_ID):
		party[PROTAGONIST_ID]["name"] = player_name
	state_changed.emit()
	return res

func get_protagonist_name() -> String:
	return player_name if not player_name.is_empty() else DEFAULT_PLAYER_NAME

func format_text(raw: String) -> String:
	return raw.replace("{player_name}", get_protagonist_name())

func reset_new_game(custom_name: String = DEFAULT_PLAYER_NAME) -> void:
	var v := validate_player_name(custom_name)
	player_name = String(v["name"]) if bool(v["ok"]) else DEFAULT_PLAYER_NAME
	current_scene = "huaiyin_town"
	player_pos = Vector2(930, 650)
	player_dir = "SE"
	wisdom = 10
	benevolence = 10
	courage = 10
	gold = 180
	quest_stage = 0
	route_choice = ""
	party.clear()
	party_order.clear()
	inventory = {
		"jinchuang_balm": 2
	}
	claimed_rewards.clear()
	collected_spots.clear()
	world_flags.clear()
	_add_party_member_from_template(PROTAGONIST_ID)
	if party.has(PROTAGONIST_ID):
		party[PROTAGONIST_ID]["name"] = player_name
	state_changed.emit()

func _add_party_member_from_template(char_id: String) -> Dictionary:
	var tpl := DataRegistry.get_party_template(char_id)
	if tpl.is_empty():
		return {}
	var stats: Dictionary = tpl.get("base_stats", {}).duplicate(true)
	var member := {
		"id": char_id,
		"name": tpl.get("name", char_id),
		"title": tpl.get("title", ""),
		"faction": tpl.get("faction", ""),
		"portrait": tpl.get("portrait", ""),
		"sprite": tpl.get("sprite", ""),
		"level": int(tpl.get("level", 1)),
		"exp": int(tpl.get("exp", 0)),
		"base_stats": stats,
		"hp": int(stats.get("max_hp", 100)),
		"mp": int(stats.get("max_mp", 50)),
		"learned_skills": Array(tpl.get("learned_skills", [])).duplicate(),
		"learnable_skills": Array(tpl.get("learnable_skills", [])).duplicate(),
		"equipped_active": Array(tpl.get("equipped_active", [])).duplicate(),
		"equipped_passive": String(tpl.get("equipped_passive", "")),
		"weapon": String(tpl.get("weapon", "")),
		"accessory": String(tpl.get("accessory", "")),
		"bio": String(tpl.get("bio", ""))
	}
	party[char_id] = member
	if not party_order.has(char_id):
		party_order.append(char_id)
	# Refresh hp/mp to effective max
	var eff := get_effective_stats(char_id)
	member["hp"] = eff["max_hp"]
	member["mp"] = eff["max_mp"]
	return member

func recruit_hero(char_id: String) -> bool:
	if party.has(char_id):
		return false
	var m := _add_party_member_from_template(char_id)
	if m.is_empty():
		return false
	world_flags["recruited_" + char_id] = true
	toast_requested.emit("【名将归心】%s 加入队伍！" % m["name"])
	state_changed.emit()
	return true

func has_hero(char_id: String) -> bool:
	return party.has(char_id)

func get_effective_stats(char_id: String) -> Dictionary:
	var m: Dictionary = party.get(char_id, {})
	if m.is_empty():
		return {"max_hp": 100, "max_mp": 50, "atk": 20, "def": 10, "spd": 100, "move": 3}
	var base: Dictionary = m.get("base_stats", {})
	var lvl_bonus: int = maxi(0, int(m.get("level", 1)) - 1)
	var out := {
		"max_hp": int(base.get("max_hp", 100)) + lvl_bonus * 12,
		"max_mp": int(base.get("max_mp", 50)) + lvl_bonus * 5,
		"atk": int(base.get("atk", 20)) + lvl_bonus * 3,
		"def": int(base.get("def", 10)) + lvl_bonus * 2,
		"spd": int(base.get("spd", 100)) + lvl_bonus * 2,
		"move": int(base.get("move", 3))
	}
	# Passive skill bonuses
	var passive_id := String(m.get("equipped_passive", ""))
	if passive_id != "":
		var sk := DataRegistry.get_skill(passive_id)
		var b: Dictionary = sk.get("bonuses", {})
		for k in ["max_hp", "max_mp", "atk", "def", "spd", "move"]:
			if b.has(k):
				out[k] += int(b[k])
	# Equipment bonuses
	for slot_key in ["weapon", "accessory"]:
		var item_id := String(m.get(slot_key, ""))
		if item_id != "":
			var item := DataRegistry.get_item(item_id)
			var ib: Dictionary = item.get("bonuses", {})
			for k in ["max_hp", "max_mp", "atk", "def", "spd", "move"]:
				if ib.has(k):
					out[k] += int(ib[k])
	out["spd"] = clampi(out["spd"], 50, 165)
	return out

func learn_skill(char_id: String, skill_id: String) -> bool:
	if not party.has(char_id):
		return false
	var m: Dictionary = party[char_id]
	var learned: Array = m["learned_skills"]
	if learned.has(skill_id):
		return false
	if DataRegistry.get_skill(skill_id).is_empty():
		return false
	learned.append(skill_id)
	var sk := DataRegistry.get_skill(skill_id)
	toast_requested.emit("%s 习得技能「%s」！（请前往技能槽装配）" % [m["name"], sk.get("name", skill_id)])
	state_changed.emit()
	return true

func toggle_equip_skill(char_id: String, skill_id: String) -> String:
	if not party.has(char_id):
		return "角色不在队中"
	var m: Dictionary = party[char_id]
	if not m["learned_skills"].has(skill_id):
		return "尚未习得此技"
	var sk := DataRegistry.get_skill(skill_id)
	var kind := String(sk.get("kind", "active"))
	if kind == "passive":
		if m["equipped_passive"] == skill_id:
			m["equipped_passive"] = ""
		else:
			m["equipped_passive"] = skill_id
		var eff := get_effective_stats(char_id)
		m["hp"] = mini(int(m["hp"]), int(eff["max_hp"]))
		m["mp"] = mini(int(m["mp"]), int(eff["max_mp"]))
		state_changed.emit()
		return "ok"
	else:
		var active: Array = m["equipped_active"]
		if active.has(skill_id):
			active.erase(skill_id)
		else:
			if active.size() >= MAX_ACTIVE_SKILL_SLOTS:
				return "主动技能装备格已满（上限 %d 格），请先卸下一招" % MAX_ACTIVE_SKILL_SLOTS
			active.append(skill_id)
		state_changed.emit()
		return "ok"

func equip_accessory(char_id: String, item_id: String) -> bool:
	if not party.has(char_id):
		return false
	var m: Dictionary = party[char_id]
	if item_id != "" and get_item_count(item_id) <= 0:
		return false
	# Unequip old accessory back to bag
	var old_acc := String(m.get("accessory", ""))
	if old_acc != "":
		add_item(old_acc, 1)
	if item_id != "":
		remove_item(item_id, 1)
	m["accessory"] = item_id
	state_changed.emit()
	return true

func add_virtues(d_wis: int, d_ben: int, d_cou: int) -> void:
	wisdom = clampi(wisdom + d_wis, 0, 99)
	benevolence = clampi(benevolence + d_ben, 0, 99)
	courage = clampi(courage + d_cou, 0, 99)
	var parts: Array[String] = []
	if d_wis != 0: parts.append("智%+d" % d_wis)
	if d_ben != 0: parts.append("仁%+d" % d_ben)
	if d_cou != 0: parts.append("勇%+d" % d_cou)
	if not parts.is_empty():
		toast_requested.emit("性情变化：" + "  ".join(parts))
	state_changed.emit()

func add_item(item_id: String, count: int = 1) -> void:
	inventory[item_id] = int(inventory.get(item_id, 0)) + count
	state_changed.emit()

func remove_item(item_id: String, count: int = 1) -> bool:
	var cur := int(inventory.get(item_id, 0))
	if cur < count:
		return false
	if cur == count:
		inventory.erase(item_id)
	else:
		inventory[item_id] = cur - count
	state_changed.emit()
	return true

func get_item_count(item_id: String) -> int:
	return int(inventory.get(item_id, 0))

func has_item(item_id: String) -> bool:
	return get_item_count(item_id) > 0

func claim_reward_once(reward_id: String, reward_data: Dictionary) -> bool:
	if claimed_rewards.has(reward_id):
		return false
	claimed_rewards[reward_id] = true
	if reward_data.has("gold"):
		gold += int(reward_data["gold"])
	if reward_data.has("wisdom") or reward_data.has("benevolence") or reward_data.has("courage"):
		add_virtues(
			int(reward_data.get("wisdom", 0)),
			int(reward_data.get("benevolence", 0)),
			int(reward_data.get("courage", 0))
		)
	if reward_data.has("item"):
		add_item(String(reward_data["item"]), int(reward_data.get("item_count", 1)))
	if reward_data.has("exp"):
		grant_party_exp(int(reward_data["exp"]))
	state_changed.emit()
	return true

func grant_party_exp(amount: int) -> void:
	for cid in party_order:
		var m: Dictionary = party[cid]
		m["exp"] = int(m["exp"]) + amount
		while int(m["exp"]) >= int(m["level"]) * 100:
			m["exp"] = int(m["exp"]) - int(m["level"]) * 100
			m["level"] = int(m["level"]) + 1
			var eff := get_effective_stats(cid)
			m["hp"] = eff["max_hp"]
			m["mp"] = eff["max_mp"]
			toast_requested.emit("%s 升至 Lv.%d！" % [m["name"], m["level"]])

func heal_party_full() -> void:
	for cid in party_order:
		var eff := get_effective_stats(cid)
		party[cid]["hp"] = eff["max_hp"]
		party[cid]["mp"] = eff["max_mp"]
	state_changed.emit()

func get_quest_objective() -> String:
	var stages: Dictionary = DataRegistry.quests.get("main_quest", {}).get("stages", {})
	return String(stages.get(str(quest_stage), "自由游历槐荫镇。"))

func to_save_dict() -> Dictionary:
	return {
		"schema_version": schema_version,
		"saved_at": Time.get_datetime_string_from_system(),
		"player_name": player_name,
		"current_scene": current_scene,
		"player_pos": [player_pos.x, player_pos.y],
		"player_dir": player_dir,
		"wisdom": wisdom,
		"benevolence": benevolence,
		"courage": courage,
		"gold": gold,
		"quest_stage": quest_stage,
		"route_choice": route_choice,
		"party": party.duplicate(true),
		"party_order": party_order.duplicate(),
		"inventory": inventory.duplicate(true),
		"claimed_rewards": claimed_rewards.duplicate(true),
		"collected_spots": collected_spots.duplicate(true),
		"world_flags": world_flags.duplicate(true)
	}

func from_save_dict(d: Dictionary) -> bool:
	if d.is_empty() or not d.has("party"):
		return false
	schema_version = int(d.get("schema_version", 1))
	current_scene = String(d.get("current_scene", "huaiyin_town"))
	var p = d.get("player_pos", [930, 650])
	if typeof(p) == TYPE_ARRAY and p.size() >= 2:
		player_pos = Vector2(float(p[0]), float(p[1]))
	player_dir = String(d.get("player_dir", "SE"))
	wisdom = int(d.get("wisdom", 10))
	benevolence = int(d.get("benevolence", 10))
	courage = int(d.get("courage", 10))
	gold = int(d.get("gold", 180))
	quest_stage = int(d.get("quest_stage", 0))
	route_choice = String(d.get("route_choice", ""))
	party = Dictionary(d.get("party", {})).duplicate(true)
	# Legacy save compatibility: default player_name from top-level field or protagonist party entry
	var loaded_name := String(d.get("player_name", ""))
	if loaded_name.strip_edges().is_empty() and party.has(PROTAGONIST_ID):
		loaded_name = String(party[PROTAGONIST_ID].get("name", DEFAULT_PLAYER_NAME))
	var v := validate_player_name(loaded_name)
	player_name = String(v["name"]) if bool(v["ok"]) else DEFAULT_PLAYER_NAME
	if party.has(PROTAGONIST_ID):
		party[PROTAGONIST_ID]["name"] = player_name
	party_order.clear()
	for cid in d.get("party_order", []):
		party_order.append(String(cid))
	inventory = Dictionary(d.get("inventory", {})).duplicate(true)
	claimed_rewards = Dictionary(d.get("claimed_rewards", {})).duplicate(true)
	collected_spots = Dictionary(d.get("collected_spots", {})).duplicate(true)
	world_flags = Dictionary(d.get("world_flags", {})).duplicate(true)
	state_changed.emit()
	return true

func save_game(path: String = "") -> bool:
	var target := path if path != "" else active_save_path
	var f := FileAccess.open(target, FileAccess.WRITE)
	if f == null:
		push_error("Failed to open save file: " + target)
		return false
	f.store_string(JSON.stringify(to_save_dict(), "\t"))
	f.close()
	toast_requested.emit("已存盘至行囊纪要。")
	return true

func load_game(path: String = "") -> bool:
	var target := path if path != "" else active_save_path
	if not FileAccess.file_exists(target):
		return false
	var text := FileAccess.get_file_as_string(target)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	return from_save_dict(parsed)

func has_save_file(path: String = "") -> bool:
	var target := path if path != "" else active_save_path
	return FileAccess.file_exists(target)
