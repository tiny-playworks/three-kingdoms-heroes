class_name SkillTree
extends RefCounted

# Data-driven DAG Skill Tree & JP Progression Engine (docs/SKILL_PROGRESS_JP.md)
# - Per-character independent JP balance (separate from EXP/level)
# - Supports multi-prerequisite combo nodes, rank upgrade chains (I -> II -> III),
#   level requirements, and external qualification gates (scrolls, item sets, hidden events)
# - Prevents double-equipping multiple ranks of the same skill family
# - Automatically upgrades an equipped lower rank when learning its higher rank

const MAX_JP_BONUS_PCT := 35

# Ring order is visual. Only prereqs in skills.json are actual dependencies.
const BRANCHES := {
	"剑术":[["chuanyun_sword"],["chuanyun_sword_2","jifeng_combo"],["chuanyun_sword_3","san_she_counter","star_reversal_blade"]],
	"身法":[["yunbu_step"],["passive_jifeng","changshan_dragon_step"],["jinfan_flank","jinfan_bells"]],
	"弓术":[["willow_shot"],["willow_shot_2","snare_shot"]],
	"枪术":[["point_spear"],["swift_spear","qitan_spear"],["mentor_zhaoyun_spear","qitan_spear_2","qijin_qichu"],["longdan_breakthrough","yishen_shidan"]],
	"刀法":[["river_cut"],["qinglong_sweep","river_cut_2","jinfan_raid"],["qinglong_sweep_2","danqi_pojun","jinfan_raid_2"],["yibo_yuntian","mentor_guanyu_blade","mentor_ganning_raider","jiangdong_wave_slash"]],
	"锤法":[["anvil_blow"],["anvil_blow_2","huchi_smash"],["mentor_xuchu_strike","huchi_smash_2","zhenshan_roar"]],
	"守御":[["passive_gangqi"],["passive_ironwall","liejia_strike"],["rooted","read_forms"]],
	"心法":[["steady_breath","strong_back"],["passive_luoyi","wusheng_awe","guamu_xiangkan"],["passive_yisheng","qingyi_mingbian","dunhou_zhangzhe"]],
	"兵略":[["baiyi_dujiang","wu_xia_ce"],["baiyi_dujiang_2","shibie_sanri"],["mentor_lumeng_blade","hezhong_mediate","zhiqun_supply"],["tongshang_ce","zhiqun_supply_2","mentor_lusu_supply"]],
	"阵法":[["huichun_heal"],["wangzuo_ce","qingyi_cleanse"],["wangzuo_ce_2","ruya_cefeng","juding_qiankun"],["mentor_xunyu_ward"]],
	"术法":[["qimen_slow"],["yihuo_ce","binggui_shensu"],["yihuo_ce_2","shisheng_shibai","mentor_guojia_tempo"]]
}
const ARMS := {"sword":"剑", "saber":"刀", "bow":"弓", "spear":"枪", "hammer":"锤"}
const HERO_ARMS := {"xu_chu":"hammer","guanyu":"saber","zhaoyun":"spear","ganning":"saber","lumeng":"saber"}
const COMMON := ["yunbu_step","passive_jifeng","passive_gangqi","passive_ironwall","steady_breath","strong_back","rooted","read_forms","huichun_heal"]

static func allowed(cid: String, sk: Dictionary) -> bool:
	var tpl := DataRegistry.get_party_template(cid)
	if tpl.is_empty() or sk.get("kind","") not in ["active","movement","passive"]:
		return false
	if cid == GameState.PROTAGONIST_ID or sk.id in COMMON:
		return true
	if sk.has("weapon") and sk.get("owner","any") == "any":
		return HERO_ARMS.get(cid,"") == sk.weapon
	return sk.get("owner") == cid or sk.id in tpl.learnable_skills or sk.id in tpl.learned_skills

static func weapon_family(member: Dictionary) -> String:
	return DataRegistry.get_item(member.get("weapon","")).get("audio_family","")

static func weapon_reason(member: Dictionary, sk: Dictionary) -> String:
	var need: String = sk.get("weapon","")
	if need != "" and need != weapon_family(member):
		return "需持" + ARMS[need]
	return ""

static func evaluate_node(member: Dictionary, skill_id: String, world_flags: Dictionary, inventory: Dictionary = {}) -> Dictionary:
	var sk: Dictionary = DataRegistry.get_skill(skill_id)
	if sk.is_empty():
		return {"ok": false, "status": "invalid", "reason": "未知技能节点"}

	var cid := String(member.get("id", ""))
	var owner := String(sk.get("owner", "any"))
	if not allowed(cid,sk):
		return {"ok":false,"status":"restricted","reason":"此人不修此路","jp_cost":int(sk.get("jp_cost",0))}
	var learned: Array = member.get("learned_skills", [])
	var jp_cost := int(sk.get("jp_cost", 100))
	var discount := 0
	var scroll := DataRegistry.get_item("jixing_scroll")
	if cid == GameState.PROTAGONIST_ID and inventory.get("jixing_scroll",0) > 0 and skill_id in scroll.discount_skills:
		discount = int(scroll.discount_jp)
		jp_cost = maxi(0,jp_cost-discount)
	var weapon := weapon_reason(member,sk)
	var min_lv: int = int(sk.get("min_level", 1))
	var prereqs: Array = Array(sk.get("prereqs", []))
	var req_qual: String = String(sk.get("requires_qualification", ""))
	if cid == GameState.PROTAGONIST_ID and owner not in ["any",cid]:
		# Starting techniques are free only for their original practitioner.
		req_qual = MentorSystem.get_mentor_info(owner).get("qual_id","")
		if jp_cost == 0:
			jp_cost = 90
	var req_qual_label := "师承考验" if req_qual.begins_with("mentor_") else "游历所得"
	if req_qual != "" and world_flags.get("qual_"+req_qual,false):
		req_qual_label = sk.get("qualification_hint","已获师承")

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
	if weapon != "":
		reasons.append(weapon)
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

	var can_learn := weapon.is_empty() and qual_ok and missing_prereqs.is_empty() and level_ok and jp_ok
	return {
		"ok": can_learn,
		"status": "learnable" if can_learn else "locked",
		"jp_cost": jp_cost,
		"prereqs": prereqs,
		"missing_prereqs": missing_prereqs,
		"missing_qualification": "" if qual_ok else req_qual,
		"qualification_hint": req_qual_label,
		"min_level": min_lv,
		"weapon":weapon, "discount":discount,
		"level_ok": level_ok,
		"jp_ok": jp_ok,
		"reason": "可耗 %d JP 习得" % jp_cost if can_learn else "；".join(reasons)
	}

static func is_only_jp_short(ev: Dictionary) -> bool:
	return String(ev.get("status", "")) == "locked" \
		and String(ev.get("weapon", "")).is_empty() \
		and bool(ev.get("level_ok", false)) \
		and String(ev.get("missing_qualification", "")) == "" \
		and Array(ev.get("missing_prereqs", [])).is_empty() \
		and not bool(ev.get("jp_ok", true))

# Both the victory slip and the study list start with the same affordable
# skills. Show the next affordable step only if JP is its sole missing gate.
static func study_order(member: Dictionary, flags: Dictionary, inventory: Dictionary) -> Array[String]:
	var available: Array[String] = []
	var saving: Array[String] = []
	var locked: Array[String] = []
	var learned: Array[String] = []
	for sid in DataRegistry.skills:
		var node := evaluate_node(member, sid, flags, inventory)
		match node.status:
			"learnable":
				available.append(sid)
			"learned":
				learned.append(sid)
			"locked":
				if is_only_jp_short(node):
					saving.append(sid)
				else:
					locked.append(sid)
	saving.sort_custom(func(a: String, b: String):
		return evaluate_node(member,a,flags,inventory).jp_cost < evaluate_node(member,b,flags,inventory).jp_cost)
	available.append_array(saving)
	available.append_array(locked)
	available.append_array(learned)
	return available

# Personal bonuses apply to each wearer. A party benefit counts once per discipline.
static func party_bonus(party: Dictionary, key: String) -> int:
	var counted := {}
	var total := 0
	for member in party.values():
		var pid: String = member.get("equipped_passive", "")
		if not pid.is_empty() and not counted.has(pid):
			counted[pid] = true
			total += int(DataRegistry.get_skill(pid).get("bonuses", {}).get(key, 0))
	return total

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
