extends Node

signal state_changed
signal toast_requested(message: String)

const SAVE_PATH := "user://save_slot_1.json"
const AUTOSAVE_PATH := "user://save_auto.json"
const MAX_MANUAL_SLOTS := 3
const MAX_ACTIVE_SKILL_SLOTS := 3
const MAX_BATTLE_SQUAD := 4
const PROTAGONIST_ID := "lin_qingyun"
const DEFAULT_PLAYER_NAME := "林青云"
const STRATEGIST_THRESHOLD := 3
const WEI_HERO_IDS := ["xu_chu", "guojia", "xunyu"]
const SHU_HERO_IDS := ["guanyu", "zhaoyun"]
const WU_HERO_IDS := ["ganning", "lusu", "lumeng"]

const SAVE_SCHEMA := 5
const STAR_TRIAL_GEAR := {1: "xuantie_chainmail", 2: "qingshuang_sword", 3: "jiangdong_scale_armor"}

var active_save_path: String = SAVE_PATH
var save_dir_override: String = ""
var schema_version: int = SAVE_SCHEMA
var player_name: String = DEFAULT_PLAYER_NAME
var current_scene: String = "huaiyin_town"
var player_pos: Vector2 = Vector2(930, 650)
var player_dir: String = "SE"
var overworld_pos: Vector2 = Vector2(6855, 3575)
var encounter_cooldown: int = 0
var pre_battle_snapshot: Dictionary = {}
var scene_return_stack: Array = []
var prologue_completed: bool = false
var tutorial_completed: bool = false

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
var active_squad: Array[String] = [] # Up to MAX_BATTLE_SQUAD (4) active battle fighters; protagonist always anchored in slot 0!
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

func reset_new_game(custom_name: String = DEFAULT_PLAYER_NAME, start_in_prologue: bool = false) -> void:
	var v := validate_player_name(custom_name)
	player_name = String(v["name"]) if bool(v["ok"]) else DEFAULT_PLAYER_NAME
	current_scene = "cloud_valley_observatory" if start_in_prologue else "huaiyin_town"
	player_pos = Vector2(780, 560) if start_in_prologue else Vector2(930, 650)
	player_dir = "SE"
	overworld_pos = Vector2(5790, 2935) if start_in_prologue else Vector2(6855, 3575)
	encounter_cooldown = 0
	pre_battle_snapshot.clear()
	scene_return_stack.clear()
	prologue_completed = not start_in_prologue
	tutorial_completed = false
	wisdom = 10
	benevolence = 10
	courage = 10
	gold = 0 if start_in_prologue else 180
	quest_stage = 0
	route_choice = ""
	party.clear()
	party_order.clear()
	active_squad.clear()
	inventory = {} if start_in_prologue else {"jinchuang_balm": 2}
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
		"jp": int(tpl.get("jp", 60)),
		"base_stats": stats,
		"hp": int(stats.get("max_hp", 100)),
		"mp": int(stats.get("max_mp", 50)),
		"learned_skills": Array(tpl.get("learned_skills", [])).duplicate(),
		"learnable_skills": Array(tpl.get("learnable_skills", [])).duplicate(),
		"equipped_active": Array(tpl.get("equipped_active", [])).duplicate(),
		"equipped_passive": String(tpl.get("equipped_passive", "")),
		"equipped_movement": String(tpl.get("equipped_movement", "")),
		"weapon": String(tpl.get("weapon", "")),
		"armor": String(tpl.get("armor", "")),
		"accessory": String(tpl.get("accessory", "")),
		"bio": String(tpl.get("bio", ""))
	}
	party[char_id] = member
	if not party_order.has(char_id):
		party_order.append(char_id)
	if not active_squad.has(char_id) and (char_id == PROTAGONIST_ID or active_squad.size() < MAX_BATTLE_SQUAD):
		active_squad.append(char_id)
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
	if active_squad.has(char_id):
		toast_requested.emit("【名将归心】%s 加入出战阵容！" % m["name"])
	else:
		toast_requested.emit("【名将归心】%s 入队待命（出战已满 4 人，可在「队伍」页随时轮换）！" % m["name"])
	check_faction_milestones()
	state_changed.emit()
	return true

func get_faction_hero_ids(faction_key: String) -> Array:
	match faction_key:
		"wei": return WEI_HERO_IDS
		"shu": return SHU_HERO_IDS
		"wu": return WU_HERO_IDS
		_: return []

func get_faction_hero_count(faction_key: String) -> int:
	var c := 0
	for hid in get_faction_hero_ids(faction_key):
		if has_hero(String(hid)):
			c += 1
	return c

func check_faction_milestones() -> void:
	# Strictly genuine hero count checks across all 3 independent factions (NO fake counts, NO auto-recruit!)
	if get_faction_hero_count("wei") >= STRATEGIST_THRESHOLD and not bool(world_flags.get("sima_yi_lead_unlocked", false)):
		world_flags["sima_yi_lead_unlocked"] = true
		toast_requested.emit("【曹魏三英归位 · 司马懿线索开启】许昌驿亭传来河内司马氏密札风声！")
	if get_faction_hero_count("shu") >= STRATEGIST_THRESHOLD and not bool(world_flags.get("zhuge_liang_lead_unlocked", false)):
		world_flags["zhuge_liang_lead_unlocked"] = true
	if get_faction_hero_count("wu") >= STRATEGIST_THRESHOLD and not bool(world_flags.get("zhou_yu_lead_unlocked", false)):
		world_flags["zhou_yu_lead_unlocked"] = true
		toast_requested.emit("【东吴三英归位 · 周瑜线索开启】柴桑江口传来建业急使呈递公瑾琴笺的风声！")

func is_in_battle_squad(char_id: String) -> bool:
	return active_squad.has(char_id)

func get_battle_squad() -> Array[String]:
	var out: Array[String] = []
	if party.has(PROTAGONIST_ID):
		out.append(PROTAGONIST_ID)
	for cid in active_squad:
		if cid != PROTAGONIST_ID and party.has(cid) and not out.has(cid) and out.size() < MAX_BATTLE_SQUAD:
			out.append(cid)
	return out

func toggle_squad_member(char_id: String) -> Dictionary:
	if not party.has(char_id):
		return {"ok": false, "reason": "角色尚未入队"}
	if char_id == PROTAGONIST_ID:
		return {"ok": false, "reason": "主角须亲自领队出战，不可设为待命"}
	if active_squad.has(char_id):
		active_squad.erase(char_id)
		var nm := String(party[char_id]["name"])
		toast_requested.emit("%s 已转为休整待命（等级、JP、技能与装具完整保留）。" % nm)
		state_changed.emit()
		return {"ok": true, "active": false, "reason": "ok"}
	if active_squad.size() >= MAX_BATTLE_SQUAD:
		var msg := "出战阵容已满（上限 %d 人），请先令一名同袍转为待命再轮换。" % MAX_BATTLE_SQUAD
		toast_requested.emit(msg)
		return {"ok": false, "active": false, "reason": msg}
	active_squad.append(char_id)
	var nm2 := String(party[char_id]["name"])
	toast_requested.emit("%s 已调入四人出战阵容！" % nm2)
	state_changed.emit()
	return {"ok": true, "active": true, "reason": "ok"}

func has_hero(char_id: String) -> bool:
	return party.has(char_id)

func has_active_passive(char_id: String, passive_id: String) -> bool:
	if not party.has(char_id):
		return false
	return String(party[char_id].get("equipped_passive", "")) == passive_id

func get_party_silver_bonus_pct() -> int:
	var pct := 0
	for cid in party_order:
		var m: Dictionary = party.get(cid, {})
		var pid := String(m.get("equipped_passive", ""))
		if pid != "":
			var sk := DataRegistry.get_skill(pid)
			var b: Dictionary = sk.get("bonuses", {})
			pct += int(b.get("silver_bonus_pct", 0))
	return pct

func get_effective_stats(char_id: String) -> Dictionary:
	return stats_for_member(party.get(char_id, {}))

func guamu_stacks(m: Dictionary) -> int:
	return clampi(Array(m.get("learned_skills", [])).size() - 3, 0, 6)

func stats_for_member(m: Dictionary, include_growth := true) -> Dictionary:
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
	# Passive & Movement skill bonuses
	for sk_slot in ["equipped_passive", "equipped_movement"]:
		var slot_sid := String(m.get(sk_slot, ""))
		if slot_sid != "":
			var sk := DataRegistry.get_skill(slot_sid)
			var b: Dictionary = sk.get("bonuses", {})
			for k in ["max_hp", "max_mp", "atk", "def", "spd", "move"]:
				if b.has(k):
					out[k] += int(b[k])
	# Lu Meng signature growth passive 「刮目相看」: every extra learned skill beyond initial 3 permanently grows all stats (cap 6 stacks)!
	if include_growth and String(m.get("equipped_passive", "")) == "guamu_xiangkan":
		var extra_skills := guamu_stacks(m)
		if extra_skills > 0:
			out["atk"] += extra_skills * 2
			out["def"] += extra_skills * 2
			out["spd"] += extra_skills * 4
			out["max_hp"] += extra_skills * 8
	# Equipment bonuses (Weapon + Armor + Accessory)
	for slot_key in ["weapon", "armor", "accessory"]:
		var item_id := String(m.get(slot_key, ""))
		if item_id != "":
			var item := DataRegistry.get_item(item_id)
			var ib: Dictionary = item.get("bonuses", {})
			for k in ["max_hp", "max_mp", "atk", "def", "spd", "move"]:
				if ib.has(k):
					out[k] += int(ib[k])
	out["spd"] = clampi(out["spd"], 50, 165)
	return out

# Only the one-shot shrine event can bypass study requirements, and only for Lin.
const SHRINE_SKILLS := ["jifeng_combo", "passive_jifeng"]

func claim_huaiyin_scroll() -> bool:
	if not party.has(PROTAGONIST_ID) or collected_spots.has("huaiyin_shrine_scroll"):
		return false
	collected_spots["huaiyin_shrine_scroll"] = true
	var m: Dictionary = party[PROTAGONIST_ID]
	var taught: Array = []
	for sid in SHRINE_SKILLS:
		if sid not in m.learned_skills:
			m.learned_skills.append(sid)
			taught.append(sid)
	m["shrine_taught"] = taught
	if not has_item("jixing_scroll"):
		add_item("jixing_scroll", 1)
	state_changed.emit()
	return true

func learn_skill(char_id: String, skill_id: String) -> bool:
	return bool(learn_skill_with_jp(char_id, skill_id).ok)

func learn_skill_with_jp(char_id: String, skill_id: String) -> Dictionary:
	if not party.has(char_id):
		return {"ok": false, "reason": "角色不在队中"}
	var m: Dictionary = party[char_id]
	if m.get("id", "") != char_id:
		return {"ok": false, "reason": "人物资料不符"}
	var ev := SkillTree.evaluate_node(m, skill_id, world_flags, inventory)
	if not bool(ev.get("ok", false)):
		return ev
	var cost := int(ev["jp_cost"])
	m["jp"] = maxi(0, int(m.get("jp", 0)) - cost)
	var sk := DataRegistry.get_skill(skill_id)
	m["learned_skills"].append(skill_id)
	var rep_id := String(sk.get("replaces", ""))
	var auto_replaced := false
	if rep_id != "" and m["equipped_active"].has(rep_id):
		var idx: int = m["equipped_active"].find(rep_id)
		m["equipped_active"][idx] = skill_id
		auto_replaced = true
	var msg := "%s 耗 %d JP 习得「%s」（余 %d JP）" % [m["name"], cost, sk.get("name", skill_id), int(m["jp"])]
	if auto_replaced:
		msg += "·已替换低阶"
	toast_requested.emit(msg)
	state_changed.emit()
	return {"ok": true, "cost": cost, "remaining_jp": int(m["jp"]), "auto_replaced": auto_replaced, "reason": "ok"}

func unlock_qualification(qual_id: String, label: String = "") -> bool:
	var fk := "qual_" + qual_id
	if bool(world_flags.get(fk, false)):
		return false
	world_flags[fk] = true
	if label != "":
		toast_requested.emit("【秘技参悟】解锁「%s」学习资格！" % label)
	state_changed.emit()
	return true

func has_star_trial(index: int) -> bool:
	return claimed_rewards.has("star_trial_%d" % index)

func complete_star_trial(index: int, bonuses: Dictionary) -> bool:
	if not STAR_TRIAL_GEAR.has(index) or has_star_trial(index):
		return false
	var reward := bonuses.duplicate(true)
	var gear: String = STAR_TRIAL_GEAR[index]
	var rubbing := "star_rubbing_%d" % index
	var items := {gear: 1}
	if not has_item(rubbing):
		items[rubbing] = 1
	# Preserve the old collection key for alternate sources and their revisit text.
	claimed_rewards["collect_" + rubbing] = true
	reward["items"] = items
	reward["jp"] = 30
	return claim_reward_once("star_trial_%d" % index, reward)

func _migrate_star_trials() -> void:
	# Through v4 a rubbing alone could come from either source. Only the
	# city awarded the matching gear, which might already be on a reserve hero.
	for index in STAR_TRIAL_GEAR:
		var gear: String = STAR_TRIAL_GEAR[index]
		var owned := has_item(gear)
		for member in party.values():
			if member.get("weapon") == gear or member.get("armor") == gear:
				owned = true
		if has_item("star_rubbing_%d" % index):
			claimed_rewards["collect_star_rubbing_%d" % index] = true
		if owned and claimed_rewards.has("collect_star_rubbing_%d" % index):
			claimed_rewards["star_trial_%d" % index] = true

func check_secret_art_unlocks() -> bool:
	if has_item("star_rubbing_1") and has_item("star_rubbing_2") and has_item("star_rubbing_3"):
		return unlock_qualification("tri_star_rubbings", "九曜星落斩（三碑集齐）")
	return false

func toggle_equip_skill(char_id: String, skill_id: String, replace_id := "") -> String:
	if not party.has(char_id):
		return "角色不在队中"
	var m: Dictionary = party[char_id]
	if not m["learned_skills"].has(skill_id):
		return "尚未习得此技"
	var sk := DataRegistry.get_skill(skill_id)
	if sk.is_empty() or m.id != char_id or sk.get("owner","any") not in ["any", char_id]:
		return "此人不能装配这门武学"
	var kind := String(sk.get("kind", "active"))
	if not replace_id.is_empty():
		# One confirmed exchange, no intermediate empty slot or second JP charge.
		var slots: Array = m["equipped_active"]
		var source := slots.find(replace_id)
		if kind != "active" or source < 0 or slots.has(skill_id) or sk.is_empty():
			return "招式栏已变，请重新选择"
		var family := SkillTree.has_same_family_equipped(slots, skill_id)
		if not family.is_empty() and family != replace_id:
			return "已有同系招式，请替换同系招式"
		slots[source] = skill_id
		state_changed.emit()
		return "ok"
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
	elif kind == "movement":
		if String(m.get("equipped_movement", "")) == skill_id:
			m["equipped_movement"] = ""
		else:
			m["equipped_movement"] = skill_id
		state_changed.emit()
		return "ok"
	else:
		var active: Array = m["equipped_active"]
		if active.has(skill_id):
			active.erase(skill_id)
		else:
			var same_fam := SkillTree.has_same_family_equipped(active, skill_id)
			if same_fam != "":
				var idx: int = active.find(same_fam)
				active[idx] = skill_id
				state_changed.emit()
				return "ok"
			if active.size() >= MAX_ACTIVE_SKILL_SLOTS:
				return "主动技能装备格已满（上限 %d 格），请先卸下一招" % MAX_ACTIVE_SKILL_SLOTS
			active.append(skill_id)
		state_changed.emit()
		return "ok"

func _sync_vitals_after_equip(char_id: String, old_eff: Dictionary) -> void:
	var m: Dictionary = party[char_id]
	var new_eff := get_effective_stats(char_id)
	# Preserve the fraction of each gauge. Unequipping then putting a bonus
	# back on must not heal an injured party or replenish spent MP.
	for key in ["hp", "mp"]:
		var cap: String = "max_" + key
		var prev := maxi(1, int(old_eff[cap]))
		var current := int(new_eff[cap])
		m[key] = clampi(floori(float(m[key]) * current / prev), 1 if key == "hp" else 0, current)

func can_equip_item(char_id: String, item_id: String) -> bool:
	var item := DataRegistry.get_item(item_id)
	if item.is_empty():
		return false
	var owner_id := String(item.get("owner", ""))
	return owner_id == "" or owner_id == "any" or owner_id == char_id

func equip_weapon(char_id: String, item_id: String) -> bool:
	if not party.has(char_id) or item_id == "":
		return false
	if get_item_count(item_id) <= 0:
		return false
	var item := DataRegistry.get_item(item_id)
	if String(item.get("slot", "")) != "weapon" or not can_equip_item(char_id, item_id):
		return false
	var old_eff := get_effective_stats(char_id)
	var m: Dictionary = party[char_id]
	var old_w := String(m.get("weapon", ""))
	if old_w != "":
		add_item(old_w, 1)
	remove_item(item_id, 1)
	m["weapon"] = item_id
	_sync_vitals_after_equip(char_id, old_eff)
	toast_requested.emit("%s 换装兵器【%s】！" % [m["name"], String(item.get("name", item_id))])
	state_changed.emit()
	return true

func equip_armor(char_id: String, item_id: String) -> bool:
	if not party.has(char_id):
		return false
	if item_id != "":
		if get_item_count(item_id) <= 0:
			return false
		var item := DataRegistry.get_item(item_id)
		if String(item.get("slot", "")) != "armor" or not can_equip_item(char_id, item_id):
			return false
	var old_eff := get_effective_stats(char_id)
	var m: Dictionary = party[char_id]
	var old_a := String(m.get("armor", ""))
	if old_a != "":
		add_item(old_a, 1)
	if item_id != "":
		remove_item(item_id, 1)
	m["armor"] = item_id
	_sync_vitals_after_equip(char_id, old_eff)
	if item_id != "":
		var nm := String(DataRegistry.get_item(item_id).get("name", item_id))
		toast_requested.emit("%s 穿戴护甲【%s】！" % [m["name"], nm])
	state_changed.emit()
	return true

func equip_accessory(char_id: String, item_id: String) -> bool:
	if not party.has(char_id):
		return false
	var m: Dictionary = party[char_id]
	if item_id != "" and get_item_count(item_id) <= 0:
		return false
	var old_eff := get_effective_stats(char_id)
	# Unequip old accessory back to bag
	if item_id != "" and (DataRegistry.get_item(item_id).get("slot", "") != "accessory" or not can_equip_item(char_id, item_id)):
		return false
	var old_acc := String(m.get("accessory", ""))
	if old_acc != "":
		add_item(old_acc, 1)
	if item_id != "":
		remove_item(item_id, 1)
	m["accessory"] = item_id
	_sync_vitals_after_equip(char_id, old_eff)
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
	check_secret_art_unlocks()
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
	if reward_data.has("items") and typeof(reward_data["items"]) == TYPE_DICTIONARY:
		var items_dict: Dictionary = reward_data["items"]
		for iid in items_dict.keys():
			add_item(String(iid), int(items_dict[iid]))
	if reward_data.has("exp"):
		grant_party_exp(int(reward_data["exp"]))
	if reward_data.has("jp"):
		grant_party_jp(int(reward_data["jp"]))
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

func grant_party_jp(base_amount: int) -> Dictionary:
	var gained_map: Dictionary = {}
	for cid in party_order:
		var m: Dictionary = party[cid]
		var bonus_pct := SkillTree.get_jp_bonus_pct(m)
		var actual := int(round(float(base_amount) * (1.0 + float(bonus_pct) / 100.0)))
		m["jp"] = int(m.get("jp", 0)) + actual
		gained_map[cid] = actual
	state_changed.emit()
	return gained_map

func heal_party_full() -> void:
	for cid in party_order:
		var eff := get_effective_stats(cid)
		party[cid]["hp"] = eff["max_hp"]
		party[cid]["mp"] = eff["max_mp"]
	state_changed.emit()

func use_consumable_on_hero(char_id: String, item_id: String) -> Dictionary:
	if not party.has(char_id):
		return {"ok": false, "reason": "角色不在队中"}
	if get_item_count(item_id) <= 0:
		return {"ok": false, "reason": "行囊中暂无此物品"}
	var item := DataRegistry.get_item(item_id)
	if String(item.get("slot", "")) != "consumable":
		return {"ok": false, "reason": "该物品不可直接服用"}
	var heal_hp := int(item.get("heal_hp", 0))
	var heal_mp := int(item.get("heal_mp", 0))
	if heal_hp <= 0 and heal_mp <= 0:
		return {"ok": false, "reason": "该道具仅限大地图或特定场合使用"}
	var m: Dictionary = party[char_id]
	var eff := get_effective_stats(char_id)
	var cur_hp := int(m["hp"])
	var cur_mp := int(m["mp"])
	var need_hp := heal_hp > 0 and cur_hp < int(eff["max_hp"])
	var need_mp := heal_mp > 0 and cur_mp < int(eff["max_mp"])
	if not need_hp and not need_mp:
		var msg := "%s 气血与内力已满，无需服用【%s】。" % [String(m["name"]), String(item.get("name", item_id))]
		toast_requested.emit(msg)
		return {"ok": false, "reason": msg}
	remove_item(item_id, 1)
	if heal_hp > 0:
		m["hp"] = mini(int(eff["max_hp"]), cur_hp + heal_hp)
	if heal_mp > 0:
		m["mp"] = mini(int(eff["max_mp"]), cur_mp + heal_mp)
	var gained_hp := int(m["hp"]) - cur_hp
	var gained_mp := int(m["mp"]) - cur_mp
	var parts: Array[String] = []
	if gained_hp > 0: parts.append("气血 +%d" % gained_hp)
	if gained_mp > 0: parts.append("内力 +%d" % gained_mp)
	var ok_msg := "%s 服用【%s】（%s）" % [String(m["name"]), String(item.get("name", item_id)), " · ".join(parts)]
	toast_requested.emit(ok_msg)
	state_changed.emit()
	return {"ok": true, "gained_hp": gained_hp, "gained_mp": gained_mp, "message": ok_msg}

# One record per book for the market dialogue, journal and local guidance.
const LUMENG_BOOKS := {
	"book_sunzi_scroll": {"where": "许昌文渊书肆找周文答题或购卷", "scenes": ["xuchang_main_street", "xuchang_bookshop_interior"]},
	"book_river_tides": {"where": "柴桑水坞查潮信木桩", "scenes": ["chaisang_main_street", "chaisang_dock_pier"]},
	"book_liutao_notes": {"where": "南阳宛城向茶肆阿娘打听遗书", "scenes": ["nanyang_main_street"]}
}

func lumeng_delivered_books() -> Array[String]:
	var raw = world_flags.get("lumeng_delivered_books", [])
	var done: Array[String] = []
	for id in LUMENG_BOOKS:
		if (raw is Array and raw.has(id)) or claimed_rewards.has("lumeng_book_study_" + id):
			done.append(id)
	return done

func lumeng_clue() -> String:
	if has_hero("lumeng"):
		return "三卷读毕，吕蒙已入队。可在技能研习中查看「刮目相看」成长。"
	if not world_flags.get("chaisang_lumeng_rescued", false):
		return "柴桑水坞东侧沙洲可助吕蒙破围。智达18、熟悉水路的同伴或信物均可助他脱险。"
	var done := lumeng_delivered_books()
	var lines: Array[String] = ["已读 %d/3 卷，回柴桑江口集市赠书给吕蒙。" % done.size()]
	for id in LUMENG_BOOKS:
		var status := "已读" if done.has(id) else ("在行囊" if has_item(id) else "待寻 · " + String(LUMENG_BOOKS[id].where))
		lines.append("　《%s》%s" % [DataRegistry.get_item(id).name, status])
	return "\n".join(lines)

func ganning_clue() -> String:
	if world_flags.get("chaisang_ganning_resolved", false):
		return "已平定 · " + ("商契保释" if world_flags.get("chaisang_ganning_method") == "bail" else "水坞夜袭")
	if not has_item("lusu_cargo_manifest"):
		return "往柴桑江口找鲁肃取米船货单，或至水坞与甘宁突袭伪商。"
	if not has_item("fake_oil_seal"):
		return "已得米船货单，往东面水坞查可疑火油货箱。"
	return "两证齐备，往水坞找甘宁保释（智或仁达12），也可突袭。"

func _local_lead() -> String:
	var market := current_scene == "chaisang_main_street"
	var pier := current_scene == "chaisang_dock_pier"
	if current_scene == "xuchang_main_street" and get_faction_hero_count("wei") >= STRATEGIST_THRESHOLD and not world_flags.get("sima_yi_note_received", false):
		return "曹魏三英归位，向朱雀大街的许昌驿使查收河内密札。"
	if market and get_faction_hero_count("wu") >= STRATEGIST_THRESHOLD and not world_flags.get("zhou_yu_letter_received", false):
		return "东吴三英归位，向建业水师急使查收周瑜琴笺。"
	if world_flags.get("chaisang_lumeng_rescued", false) and not has_hero("lumeng"):
		var done := lumeng_delivered_books()
		var carried := 0
		var local := ""
		for id in LUMENG_BOOKS:
			if done.has(id):
				continue
			if has_item(id):
				carried += 1
			elif current_scene in LUMENG_BOOKS[id].scenes:
				local = LUMENG_BOOKS[id].where
		if market and (carried > 0 or done.size() == 3):
			return "吕蒙已读 %d/3 卷，去集市西侧找他%s。" % [done.size(), "赠书" if carried else "会合"]
		if local != "":
			return "吕蒙求书 · %s。按 J 查三卷下落。" % local
		if current_scene in ["overworld_map", "xuchang_main_street", "xuchang_bookshop_interior", "nanyang_main_street"] and carried + done.size() == 3:
			return "三卷已齐，回柴桑江口集市找吕蒙。"
		if market or pier or current_scene in ["xuchang_main_street", "xuchang_bookshop_interior", "nanyang_main_street"]:
			return "吕蒙已读 %d/3 卷，行囊另有 %d 卷。按 J 查各卷下落。" % [done.size(), carried]
	if market or pier:
		if market and world_flags.get("chaisang_lusu_started", false) and not has_hero("lusu"):
			if has_item("chaisang_freight_pact"):
				return "鲁肃平粜 · 已签水运义约，向鲁肃复命。"
			if world_flags.get("chaisang_boatman_pledged", false):
				return "鲁肃平粜 · 赴水坞找船行掌柜签水运义约。"
			return "鲁肃平粜 · 可找老船夫商议水运，或向鲁肃交北货、出资160两。"
		if not world_flags.get("chaisang_ganning_resolved", false):
			return ganning_clue()
		if not has_hero("lumeng"):
			return "水坞东侧沙洲有人被围，去寻吕蒙。"
		if not has_hero("lusu"):
			return "回江口集市找鲁肃，打听义仓平粜之困。"
		return "柴桑商航已通，可在集市交易或出北门游历。"
	return ""

func grain_lead() -> String:
	if current_scene == "gudu_ford":
		return "西北小路回槐荫，找周伯复命。" if quest_stage >= 3 else "沿车辙往东北水边，找铁爪熊救人。"
	match quest_stage:
		1: return "找红酒幌，进醉月酒肆见许褚。"
		2: return "沿主街往东南，到古渡枯林救五名车夫。"
		3: return "沿主街往西北，找五只碗旁的周伯复命。"
		_: return ""

func get_quest_objective() -> String:
	if quest_stage in [1, 2, 3] and (current_scene.begins_with("huaiyin_") or current_scene in ["zuiyue_tavern", "zuiyue_guestroom", "gudu_ford"]):
		return "槐荫古渡护粮记 · " + grain_lead()
	if not prologue_completed:
		if not claimed_rewards.has("cv_starter_kit"):
			return "云谷初醒：与南华、于吉、左慈道长叙话并领受随身剑囊。"
		return "云谷观星台：可向西侧演武木桩试招（可跳过），或沿东南石阶出谷入中原大地图。"
	var local := _local_lead()
	if local != "":
		return local
	if quest_stage == 0 and current_scene == "overworld_map":
		return "初入中原大地图：自由探索四方（按 M 观九州总图），东南近邻「槐荫镇」正传出粮车风波。"
	if quest_stage >= 4:
		var w_cnt := get_faction_hero_count("wei")
		var s_cnt := get_faction_hero_count("shu")
		var u_cnt := get_faction_hero_count("wu")
		if w_cnt >= STRATEGIST_THRESHOLD and not bool(world_flags.get("sima_yi_note_received", false)):
			return "曹魏三英归位！速赴许昌驿亭查收河内司马氏密札（魏%d/3 · 蜀%d/3 · 吴%d/3）。" % [w_cnt, s_cnt, u_cnt]
		if u_cnt >= STRATEGIST_THRESHOLD and not bool(world_flags.get("zhou_yu_letter_received", false)):
			return "东吴三英归位！速赴柴桑江口集市查收建业周瑜琴笺（魏%d/3 · 蜀%d/3 · 吴%d/3）。" % [w_cnt, s_cnt, u_cnt]
		if not has_hero("xu_chu") and current_scene in ["huaiyin_town", "zuiyue_tavern"]:
			return "古渡事了，许褚仍在醉月酒肆等你。可邀他同行，也可先去别处游历。"
		return "自由游历九州（魏%d/3 · 蜀%d/3 · 吴%d/3）：可访槐荫、许昌、南阳、柴桑，按 J 查纪事。" % [w_cnt, s_cnt, u_cnt]
	var stages: Dictionary = DataRegistry.quests.get("main_quest", {}).get("stages", {})
	return String(stages.get(str(quest_stage), "自由游历九州。"))

func get_faction_progress() -> Dictionary:
	var wei_heroes: Array[String] = []
	for hid in WEI_HERO_IDS:
		if has_hero(String(hid)):
			wei_heroes.append(String(party[hid].get("name", hid)))
	var shu_heroes: Array[String] = []
	for hid in SHU_HERO_IDS:
		if has_hero(String(hid)):
			shu_heroes.append(String(party[hid].get("name", hid)))
	var wu_heroes: Array[String] = []
	for hid in WU_HERO_IDS:
		if has_hero(String(hid)):
			wu_heroes.append(String(party[hid].get("name", hid)))

	var wei_unlocked := wei_heroes.size() >= STRATEGIST_THRESHOLD
	var sima_label := "司马懿（需 %d 名曹魏英杰归位触发）" % STRATEGIST_THRESHOLD
	if wei_unlocked:
		if bool(world_flags.get("sima_yi_note_received", false)) or has_item("sima_yi_sealed_note"):
			sima_label = "司马懿【已获河内密札】→ 约于北道贯通后在邺城或洛阳废墟深谈"
		else:
			sima_label = "司马懿【线索已开启】→ 三英归位，可赴许昌驿亭查收河内密札"

	var xunyu_ev := "许昌·屯田黄册错籍案："
	if bool(world_flags.get("xunyu_tuntian_resolved", false)):
		var xr := String(world_flags.get("xunyu_route", "lawful_audit"))
		var rname := "法度清查" if xr == "lawful_audit" else ("折中安民" if xr == "compromise" else "雷霆护田")
		xunyu_ev += "已平定（%s解法 · 许昌官署与槐荫流民常安）" % rname
	elif bool(world_flags.get("xunyu_tuntian_started", false)):
		var has_rf := has_item("runan_land_counterfoil")
		var has_df := has_item("cui_forged_deed_note")
		if has_rf and has_df:
			xunyu_ev += "鱼鳞簿与私契破绽俱全！速回许昌官署前与荀彧对质"
		elif has_rf:
			xunyu_ev += "已自槐荫周伯处取得【鱼鳞簿】，待在许昌查勘崔氏私契"
		elif has_df:
			xunyu_ev += "已勘破崔氏私契破绽，待赴槐荫镇向周伯核取【鱼鳞簿】"
		else:
			xunyu_ev += "受荀彧所托查证屯田错籍（可赴槐荫核取鱼鳞簿 / 查勘崔氏私契 / 护田驱奴）"
	else:
		xunyu_ev += "可于许昌朱雀大街官署前拜会尚书郎荀彧"

	var wei_events: Array[String] = [
		"槐荫古渡护粮案：" + ("已平定（镇中常开回访）" if quest_stage >= 3 else "进行中/待探访"),
		"许昌假军令囤粮案：" + ("已破案（%s解法 · 许昌常开）" % ("智查对质" if String(world_flags.get("xuchang_route", "")) == "wisdom" else ("仁安民心" if String(world_flags.get("xuchang_route", "")) == "benevolence" else "勇捣暗仓")) if bool(world_flags.get("xuchang_case_resolved", false)) else "可自由前往许昌调查"),
		xunyu_ev
	]
	if wei_unlocked:
		wei_events.append("【河内密札】司马懿之约：" + ("已查收【河内司马氏封缄密札】，仲达静候他日北道贯通相见" if bool(world_flags.get("sima_yi_note_received", false)) else "请赴许昌朱雀大街向许昌驿使查收密札"))

	var wu_unlocked := wu_heroes.size() >= STRATEGIST_THRESHOLD
	var zhouyu_label := "周瑜（需 %d 名东吴英杰归位触发）" % STRATEGIST_THRESHOLD
	if wu_unlocked:
		if bool(world_flags.get("zhou_yu_letter_received", false)) or has_item("zhou_yu_qin_letter"):
			zhouyu_label = "周瑜【已获建业琴笺】→ 约于水路东通后在建业水师大营深谈"
		else:
			zhouyu_label = "周瑜【线索已开启】→ 三英归位，可赴柴桑江口查收建业琴笺"

	var wu_events: Array[String] = [
		"柴桑·锦帆失米冤狱案（甘宁）：" + ganning_clue(),
		"柴桑·指囷平粜商路困局（鲁肃）：" + ("已化解（%s解法 · 鲁肃归心同行）" % ("北药通商破垄断" if String(world_flags.get("chaisang_lusu_method", "")) == "trade" else ("水运平粜义约" if String(world_flags.get("chaisang_lusu_method", "")) == "pact" else "指囷解囊稳市")) if bool(world_flags.get("chaisang_lusu_resolved", false)) else ("已持【柴桑水运平粜义约】，速回集市向鲁肃复命" if has_item("chaisang_freight_pact") else ("已接鲁肃商路之托（可北药通商 / 结水运义约 / 慷慨解囊）" if bool(world_flags.get("chaisang_lusu_started", false)) else "可于柴桑江口集市问起鲁肃筹粮近况"))),
		"柴桑·沙洲脱险与三卷兵书（吕蒙）：" + lumeng_clue()
	]
	if wu_unlocked:
		wu_events.append("【建业琴笺】周瑜之约：" + ("已查收【建业焦尾琴笺】，周公瑾静候水路东通建业相见" if bool(world_flags.get("zhou_yu_letter_received", false)) else "请赴柴桑江口集市向「建业水师急使」查收琴笺"))

	return {
		"wei": {
			"name": "曹魏线（豫州 · 槐荫/许昌）",
			"heroes": wei_heroes,
			"count": wei_heroes.size(),
			"strategist_target": STRATEGIST_THRESHOLD,
			"strategist_name": sima_label,
			"strategist_unlocked": wei_unlocked,
			"events": wei_events
		},
		"shu": {
			"name": "蜀汉线（荆北 · 南阳/宛西古驿/博望道）",
			"heroes": shu_heroes,
			"count": shu_heroes.size(),
			"strategist_target": STRATEGIST_THRESHOLD,
			"strategist_name": "诸葛亮（现可结交关羽、赵云，其余英杰尚隐于荆襄）",
			"strategist_unlocked": shu_heroes.size() >= STRATEGIST_THRESHOLD,
			"events": [
				"南阳·解良亡命义护案（关羽）：" + ("已平定（%s解法 · 宛城与古驿常开）" % ("冤状昭雪" if String(world_flags.get("nanyang_guanyu_method", "")) == "petition" else "义护破围") if bool(world_flags.get("nanyang_guanyu_resolved", false)) else ("已持【解良苦主冤状】，往宛西古驿会关羽" if has_item("xieliang_petition") else "可自由前往南阳宛城打听解良海捕风声")),
				"南阳博望·难民与密函两难局（赵云）：" + ("已平定（%s解法 · 博望坡安稳常开）" % ("声东击西全救" if String(world_flags.get("nanyang_zhaoyun_method", "")) == "decoy" else ("分兵护民突围" if String(world_flags.get("nanyang_zhaoyun_method", "")) == "assault_benevolence" else "单骑直捣破围")) if bool(world_flags.get("nanyang_zhaoyun_resolved", false)) else ("已备【干艾烟束】，往宛西博望坡口会赵云" if has_item("bowang_smoke_bundle") else ("已接博望两难局（可筹烟声东击西或分兵突围）" if bool(world_flags.get("nanyang_zhaoyun_started", false)) else "可自由前往宛西古驿西北博望坡口寻访赵云")))
			]
		},
		"wu": {
			"name": "东吴线（扬州 · 柴桑江口/水坞）",
			"heroes": wu_heroes,
			"count": wu_heroes.size(),
			"strategist_target": STRATEGIST_THRESHOLD,
			"strategist_name": zhouyu_label,
			"strategist_unlocked": wu_unlocked,
			"events": wu_events
		}
	}

func to_save_dict() -> Dictionary:
	return {
		"schema_version": schema_version,
		"saved_at": Time.get_datetime_string_from_system(),
		"player_name": player_name,
		"current_scene": current_scene,
		"player_pos": [player_pos.x, player_pos.y],
		"player_dir": player_dir,
		"overworld_pos": [overworld_pos.x, overworld_pos.y],
		"world_layout": WorldRegistry.LAYOUT_VERSION,
		"encounter_cooldown": encounter_cooldown,
		"pre_battle_snapshot": pre_battle_snapshot.duplicate(true),
		"scene_return_stack": scene_return_stack.duplicate(true),
		"prologue_completed": prologue_completed,
		"tutorial_completed": tutorial_completed,
		"wisdom": wisdom,
		"benevolence": benevolence,
		"courage": courage,
		"gold": gold,
		"quest_stage": quest_stage,
		"route_choice": route_choice,
		"party": party.duplicate(true),
		"party_order": party_order.duplicate(),
		"active_squad": get_battle_squad(),
		"inventory": inventory.duplicate(true),
		"claimed_rewards": claimed_rewards.duplicate(true),
		"collected_spots": collected_spots.duplicate(true),
		"world_flags": world_flags.duplicate(true)
	}

func from_save_dict(d: Dictionary) -> bool:
	if d.is_empty() or not d.has("party"):
		return false
	var source_version := int(d.get("schema_version", 1))
	schema_version = maxi(SAVE_SCHEMA, source_version)
	current_scene = String(d.get("current_scene", "huaiyin_town"))
	var p = d.get("player_pos", [930, 650])
	if typeof(p) == TYPE_ARRAY and p.size() >= 2:
		player_pos = Vector2(float(p[0]), float(p[1]))
	player_dir = String(d.get("player_dir", "SE"))
	var owp = d.get("overworld_pos", [6855, 3575])
	if typeof(owp) == TYPE_ARRAY and owp.size() >= 2:
		overworld_pos = Vector2(float(owp[0]), float(owp[1]))
	else:
		overworld_pos = Vector2(6855, 3575)
	encounter_cooldown = int(d.get("encounter_cooldown", 0))
	pre_battle_snapshot = Dictionary(d.get("pre_battle_snapshot", {})).duplicate(true)
	scene_return_stack = Array(d.get("scene_return_stack", [])).duplicate(true)
	if int(d.get("world_layout", 1)) < 2:
		overworld_pos = WorldRegistry.migrate_gate_position(overworld_pos)
		for point in scene_return_stack + [pre_battle_snapshot]:
			if point is Dictionary and point.get("scene") == "overworld_map":
				var coords = point.get("pos")
				if coords is Array and coords.size() >= 2:
					var moved := WorldRegistry.migrate_gate_position(Vector2(coords[0], coords[1]))
					point["pos"] = [moved.x, moved.y]
	# Legacy v1/v2 saves started directly in huaiyin_town -> treat prologue as already passed
	prologue_completed = bool(d.get("prologue_completed", current_scene != "cloud_valley_observatory"))
	tutorial_completed = bool(d.get("tutorial_completed", false))
	wisdom = int(d.get("wisdom", 10))
	benevolence = int(d.get("benevolence", 10))
	courage = int(d.get("courage", 10))
	gold = int(d.get("gold", 180))
	quest_stage = int(d.get("quest_stage", 0))
	route_choice = String(d.get("route_choice", ""))
	party = Dictionary(d.get("party", {})).duplicate(true)
	# Backward compatibility for legacy saves missing jp / equipped_movement / updated DAG learnable_skills
	for cid in party.keys():
		var m: Dictionary = party[cid]
		m["id"] = String(cid)
		var tpl := DataRegistry.get_party_template(String(cid))
		if not m.has("jp"):
			m["jp"] = int(tpl.get("jp", 60))
		if not m.has("equipped_movement"):
			m["equipped_movement"] = ""
		if not m.has("armor"):
			m["armor"] = ""
		if not tpl.is_empty():
			# Visual assets follow current templates; preserve all saved gameplay state.
			for visual_key in ["portrait", "sprite"]:
				if tpl.has(visual_key):
					m[visual_key] = tpl[visual_key]
			var ls: Array = Array(m.get("learnable_skills", []))
			for tid in tpl.get("learnable_skills", []):
				if not ls.has(tid):
					ls.append(tid)
			m["learnable_skills"] = ls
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
	active_squad.clear()
	if d.has("active_squad") and typeof(d["active_squad"]) == TYPE_ARRAY:
		for cid in d["active_squad"]:
			var s := String(cid)
			if party.has(s) and not active_squad.has(s) and active_squad.size() < MAX_BATTLE_SQUAD:
				active_squad.append(s)
	if party.has(PROTAGONIST_ID) and not active_squad.has(PROTAGONIST_ID):
		active_squad.push_front(PROTAGONIST_ID)
	if active_squad.size() <= 1 and not d.has("active_squad"):
		for cid in party_order:
			if not active_squad.has(cid) and active_squad.size() < MAX_BATTLE_SQUAD:
				active_squad.append(cid)
	inventory = Dictionary(d.get("inventory", {})).duplicate(true)
	claimed_rewards = Dictionary(d.get("claimed_rewards", {})).duplicate(true)
	collected_spots = Dictionary(d.get("collected_spots", {})).duplicate(true)
	world_flags = Dictionary(d.get("world_flags", {})).duplicate(true)
	if source_version < 5:
		_migrate_star_trials()
		if has_item("star_rubbing_1") and has_item("star_rubbing_2") and has_item("star_rubbing_3"):
			world_flags["qual_tri_star_rubbings"] = true
	state_changed.emit()
	return true

static func get_slot_path(slot_idx: int) -> String:
	if slot_idx <= 0:
		return AUTOSAVE_PATH
	var clamped := clampi(slot_idx, 1, MAX_MANUAL_SLOTS)
	return "user://save_slot_%d.json" % clamped

func resolve_slot_path(slot_idx: int) -> String:
	var base := save_dir_override
	if base != "":
		if not base.ends_with("/"):
			base += "/"
		if slot_idx <= 0:
			return base + "save_auto.json"
		return base + "save_slot_%d.json" % clampi(slot_idx, 1, MAX_MANUAL_SLOTS)
	return get_slot_path(slot_idx)

static func get_slot_label(slot_idx: int) -> String:
	if slot_idx <= 0:
		return "自动存档（关键节点隔离）"
	var cn := ["一", "二", "三"]
	var idx := clampi(slot_idx, 1, MAX_MANUAL_SLOTS) - 1
	return "手动档位 %s" % cn[idx]

static func get_scene_display_name(scene_id: String) -> String:
	match scene_id:
		"cloud_valley_observatory": return "云谷 · 观星台"
		"overworld_map": return "中原大地图 · 自由探索"
		"huaiyin_town": return "汝南 · 槐荫镇"
		"gudu_ford": return "南郊 · 古渡枯林"
		"zuiyue_tavern": return "槐荫 · 醉月酒肆"
		"zuiyue_guestroom": return "槐荫 · 醉月客房"
		"huaiyin_shop_interior": return "槐荫 · 百工药肆"
		"huaiyin_forge_interior": return "槐荫 · 鲁记铁铺"
		"huaiyin_potter_yard": return "槐荫 · 缪家陶院"
		"huaiyin_potter_house": return "槐荫 · 缪家正屋"
		"xuchang_main_street": return "豫州 · 许昌朱雀大街"
		"xuchang_bookshop_interior": return "许昌 · 文渊书肆"
		"xuchang_granary_yard": return "许昌 · 城西官仓暗院"
		"nanyang_main_street": return "荆州 · 南阳宛城街市"
		"nanyang_west_post": return "南阳 · 宛西古驿"
		"chaisang_main_street": return "扬州 · 柴桑江口集市"
		"chaisang_dock_pier": return "柴桑 · 水坞栈桥"
		_: return "九州旅途"

func can_manual_save() -> bool:
	return not SceneRouter.is_in_battle

func _ensure_parent_dir(file_path: String) -> void:
	var dir_path := file_path.get_base_dir()
	if dir_path != "" and dir_path != "user:/":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))

func save_game(path: String = "") -> bool:
	if not can_manual_save() and path == "":
		toast_requested.emit("战斗中不可手动存盘，请待战后或安全节点存盘。")
		return false
	var target := path if path != "" else active_save_path
	_ensure_parent_dir(target)
	var f := FileAccess.open(target, FileAccess.WRITE)
	if f == null:
		push_error("Failed to open save file: " + target)
		return false
	f.store_string(JSON.stringify(to_save_dict(), "\t"))
	f.close()
	toast_requested.emit("已存盘至行囊纪要。")
	return true

func save_to_slot(slot_idx: int, override_path: String = "") -> bool:
	if slot_idx <= 0:
		toast_requested.emit("自动档位受隔离保护，请选择手动档位 一/二/三 存盘。")
		return false
	if not can_manual_save() and override_path == "":
		toast_requested.emit("战斗中不可手动存盘，请待战后或安全节点存盘。")
		return false
	var target := override_path if override_path != "" else resolve_slot_path(slot_idx)
	_ensure_parent_dir(target)
	var f := FileAccess.open(target, FileAccess.WRITE)
	if f == null:
		push_error("Failed to open save slot: " + target)
		return false
	f.store_string(JSON.stringify(to_save_dict(), "\t"))
	f.close()
	toast_requested.emit("已存盘至【%s】。" % get_slot_label(slot_idx))
	return true

func save_story_checkpoint() -> void:
	# Legacy single-file tests have no isolated autosave slot.
	if active_save_path != SAVE_PATH and save_dir_override.is_empty():
		return
	if not SceneRouter.is_in_battle and not save_autosave():
		toast_requested.emit("自动存档未成功，请在系统菜单中手动存盘。")

func save_autosave(override_path: String = "") -> bool:
	var target := override_path if override_path != "" else resolve_slot_path(0)
	_ensure_parent_dir(target)
	var f := FileAccess.open(target, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_save_dict(), "\t"))
	f.close()
	return true

func load_from_slot(slot_idx: int, override_path: String = "") -> bool:
	var target := override_path if override_path != "" else resolve_slot_path(slot_idx)
	return load_game(target)

func get_slot_metadata(slot_idx: int, override_path: String = "") -> Dictionary:
	var target := override_path if override_path != "" else resolve_slot_path(slot_idx)
	var base_meta := {
		"exists": false,
		"slot": slot_idx,
		"is_autosave": slot_idx <= 0,
		"label": get_slot_label(slot_idx),
		"path": target
	}
	if not FileAccess.file_exists(target):
		return base_meta
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(target))
	if typeof(parsed) != TYPE_DICTIONARY:
		return base_meta
	var p_dict: Dictionary = Dictionary(parsed.get("party", {}))
	var p_ord: Array = Array(parsed.get("party_order", []))
	var p_names: Array[String] = []
	for cid in p_ord:
		var m: Dictionary = Dictionary(p_dict.get(String(cid), {}))
		if not m.is_empty():
			p_names.append(String(m.get("name", cid)))
	var protag_lv := int(Dictionary(p_dict.get(PROTAGONIST_ID, {})).get("level", 1))
	var wei_cnt := 0
	for hid in WEI_HERO_IDS:
		if p_dict.has(String(hid)): wei_cnt += 1
	var shu_cnt := 0
	for hid in SHU_HERO_IDS:
		if p_dict.has(String(hid)): shu_cnt += 1
	var wu_cnt := 0
	for hid in WU_HERO_IDS:
		if p_dict.has(String(hid)): wu_cnt += 1
	var sc_id := String(parsed.get("current_scene", "huaiyin_town"))
	return {
		"exists": true,
		"slot": slot_idx,
		"is_autosave": slot_idx <= 0,
		"label": get_slot_label(slot_idx),
		"path": target,
		"player_name": String(parsed.get("player_name", DEFAULT_PLAYER_NAME)),
		"current_scene": sc_id,
		"scene_title": get_scene_display_name(sc_id),
		"protagonist_level": protag_lv,
		"party_names": p_names,
		"gold": int(parsed.get("gold", 0)),
		"faction_summary": "魏 %d · 蜀 %d · 吴 %d" % [wei_cnt, shu_cnt, wu_cnt],
		"quest_stage": int(parsed.get("quest_stage", 0)),
		"saved_at": String(parsed.get("saved_at", "")).replace("T", " "),
		"mtime": FileAccess.get_modified_time(target)
	}

func get_all_slots_metadata() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for idx in [0, 1, 2, 3]:
		list.append(get_slot_metadata(idx))
	return list

func get_most_recent_slot() -> Dictionary:
	var best: Dictionary = {}
	for meta in get_all_slots_metadata():
		if not bool(meta.get("exists", false)):
			continue
		if best.is_empty():
			best = meta
			continue
		var a_time := String(meta.get("saved_at", ""))
		var b_time := String(best.get("saved_at", ""))
		if a_time > b_time or (a_time == b_time and int(meta.get("mtime", 0)) > int(best.get("mtime", 0))):
			best = meta
	return best

func has_any_save() -> bool:
	return not get_most_recent_slot().is_empty() or has_save_file()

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
