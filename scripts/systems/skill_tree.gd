class_name SkillTree
extends RefCounted

# Data-driven DAG Skill Tree & JP Progression Engine (docs/SKILL_PROGRESS_JP.md)
# - Per-character independent JP balance (separate from EXP/level)
# - Supports multi-prerequisite combo nodes, rank upgrade chains (I -> II -> III),
#   level requirements, and external qualification gates (scrolls, item sets, hidden events)
# - Prevents double-equipping multiple ranks of the same skill family
# - Automatically upgrades an equipped lower rank when learning its higher rank

const MAX_JP_BONUS_PCT := 35

static func evaluate_node(member: Dictionary, skill_id: String, world_flags: Dictionary, _inventory: Dictionary = {}) -> Dictionary:
	var sk: Dictionary = DataRegistry.get_skill(skill_id)
	if sk.is_empty():
		return {"ok": false, "status": "invalid", "reason": "未知技能节点"}

	var cid := String(member.get("id", ""))
	var owner := String(sk.get("owner", "any"))
	var template := DataRegistry.get_party_template(cid)
	if template.is_empty() or owner not in ["any", cid]:
		return {"ok": false, "status": "invalid", "reason": "此人不能研习这门武学"}
	var learned: Array = member.get("learned_skills", [])
	if skill_id not in learned and (skill_id not in template.get("learnable_skills", []) or skill_id not in member.get("learnable_skills", [])):
		return {"ok": false, "status": "invalid", "reason": "不在此人的研习谱内"}
	var jp_cost: int = int(sk.get("jp_cost", 100))
	var min_lv: int = int(sk.get("min_level", 1))
	var prereqs: Array = Array(sk.get("prereqs", []))
	var req_qual: String = String(sk.get("requires_qualification", ""))
	var req_qual_label: String = String(sk.get("qualification_hint", req_qual))

	if learned.has(skill_id):
		return {
			"ok": false,
			"status": "learned",
			"jp_cost": jp_cost,
			"prereqs": prereqs,
			"missing_prereqs": [],
			"missing_qualification": "",
			"qualification_hint": req_qual_label,
			"min_level": min_lv,
			"reason": "已习得"
		}

	var missing_prereqs: Array[String] = []
	for p in prereqs:
		var ps := String(p)
		if not learned.has(ps):
			missing_prereqs.append(ps)

	var qual_ok := true
	if req_qual != "":
		qual_ok = bool(world_flags.get("qual_" + req_qual, false))

	var cur_lv: int = int(member.get("level", 1))
	var cur_jp: int = int(member.get("jp", 0))
	var level_ok := cur_lv >= min_lv
	var jp_ok := cur_jp >= jp_cost

	var reasons: Array[String] = []
	if not qual_ok:
		reasons.append("未解锁资格：%s" % req_qual_label)
	if not missing_prereqs.is_empty():
		var pnames: Array[String] = []
		for mp in missing_prereqs:
			pnames.append(String(DataRegistry.get_skill(mp).get("name", mp)))
		reasons.append("需前置：%s" % " + ".join(pnames))
	if not level_ok:
		reasons.append("需等级 Lv.%d" % min_lv)
	if not jp_ok:
		reasons.append("JP 不足（需 %d / 当前 %d）" % [jp_cost, cur_jp])

	var can_learn := qual_ok and missing_prereqs.is_empty() and level_ok and jp_ok
	return {
		"ok": can_learn,
		"status": "learnable" if can_learn else "locked",
		"jp_cost": jp_cost,
		"prereqs": prereqs,
		"missing_prereqs": missing_prereqs,
		"missing_qualification": "" if qual_ok else req_qual,
		"qualification_hint": req_qual_label,
		"min_level": min_lv,
		"level_ok": level_ok,
		"jp_ok": jp_ok,
		"reason": "可耗 %d JP 习得" % jp_cost if can_learn else "；".join(reasons)
	}

# Both the victory slip and the study list start with the same affordable
# skills. Show the next affordable step only if JP is its sole missing gate.
static func study_order(member: Dictionary, flags: Dictionary, inventory: Dictionary) -> Array[String]:
	var available: Array[String] = []
	var saving: Array[String] = []
	var locked: Array[String] = []
	var learned: Array[String] = []
	for sid in member.get("learnable_skills", []):
		var node := evaluate_node(member, sid, flags, inventory)
		match node.status:
			"learnable":
				available.append(sid)
			"learned":
				learned.append(sid)
			"locked":
				if node.level_ok and node.missing_qualification == "" and node.missing_prereqs.is_empty():
					saving.append(sid)
				else:
					locked.append(sid)
	saving.sort_custom(func(a: String, b: String):
		return int(DataRegistry.get_skill(a).get("jp_cost", 100)) < int(DataRegistry.get_skill(b).get("jp_cost", 100)))
	available.append_array(saving)
	available.append_array(locked)
	available.append_array(learned)
	return available

static func get_jp_bonus_pct(member: Dictionary) -> int:
	var pct := 0
	for slot_key in ["weapon", "armor", "accessory"]:
		var iid := String(member.get(slot_key, ""))
		if iid != "":
			var item: Dictionary = DataRegistry.get_item(iid)
			pct += int(item.get("bonuses", {}).get("jp_bonus_pct", 0))
	var passive_id := String(member.get("equipped_passive", ""))
	if passive_id != "":
		var psk: Dictionary = DataRegistry.get_skill(passive_id)
		pct += int(psk.get("bonuses", {}).get("jp_bonus_pct", 0))
	return clampi(pct, 0, MAX_JP_BONUS_PCT)

static func has_same_family_equipped(equipped_list: Array, skill_id: String) -> String:
	var sk: Dictionary = DataRegistry.get_skill(skill_id)
	var fam := String(sk.get("family", ""))
	if fam == "":
		return ""
	for eid in equipped_list:
		var es := String(eid)
		if es == skill_id:
			continue
		if String(DataRegistry.get_skill(es).get("family", "")) == fam:
			return es
	return ""
