extends RefCounted
class_name BehaviorLedger

# Unified Behavior Ledger (v1) — Approved via Issue #25 (2026-12-31)
# Persisted inside GameState.world_flags["behavior_ledger"] so manual/auto saves
# carry it automatically, and older saves without the key read cleanly as empty
# without fabricating history.
#
# Naming contract: "<region>.<event>.<outcome>" (e.g. "huaiyin.potter_stamp.shared_silver").
# Negative / costly outcomes live in the SAME ledger (polarity = "negative" | "mixed")
# and are deduplicated by stable event_id (optional instance_id for repeatable events).
# NPC references MUST pass witness/spread checks via npc_knows() / known_by()
# to prevent omniscient towns.

const FLAG_KEY := "behavior_ledger"
const SCHEMA_VERSION := 1

const ACTOR_NAMES := {
	"elder_zhou": "周伯",
	"potter": "缪伯",
	"potter_daughter": "缪小满",
	"merchant_chen": "陈货郎",
	"herbalist": "兰姑",
	"drug_porter": "陆九",
	"liu_erniang": "柳二娘",
	"tea_runner": "喜子",
	"forge_master": "鲁师傅",
	"smith": "小石",
	"axle": "阎五",
	"basket": "阿绫",
	"loom": "桑娘",
	"rope": "阿榆",
	"writer": "赵翁",
	"seeds": "荆嫂",
	"apprentice": "陶青",
	"weigher": "罗婆婆",
	"mill": "满斗",
	"watch_east": "何定",
	"watch_west": "杜衡",
	"ferryman": "申叔",
	"porter": "庄七",
	"refugee_woman": "流民阿婆",
	"heer": "禾儿",
	"xu_chu": "许褚",
	"tiezhua_xiong": "铁爪熊",
	"cartman_shisheng": "石生",
	"cartman_mancang": "满仓",
	"cartman_tianqi": "田七",
	"cartman_alu": "阿禄",
	"xuchang_smith_xing": "老邢",
	"xuchang_clerk_cheng": "程简",
	"xuchang_refugee": "许昌灾民阿婶",
	"xuchang_farmer_aman": "阿满",
	"xuchang_charcoal_hauler": "炭脚赵三",
	"xuchang_gate_guard": "南门军吏",
	"bookseller_zhou": "周文",
	"xuchang_courier": "许昌驿使",
	"nanhua": "南华",
	"yuji": "于吉",
	"zuoci": "左慈"
}

# Plausible local gossip / channel memberships for Huaiyin & Xuchang NPCs.
# Unrelated districts intentionally do NOT share private channels.
const NPC_CHANNELS := {
	"elder_zhou": ["huaiyin_grain_depot", "huaiyin_town_square"],
	"mill": ["huaiyin_grain_depot"],
	"heer": ["huaiyin_grain_depot", "huaiyin_cart_shed", "gudu_ford"],
	"refugee_woman": ["huaiyin_cart_shed"],
	"potter": ["huaiyin_west_alley", "huaiyin_potter_yard", "huaiyin_potter_house"],
	"potter_daughter": ["huaiyin_potter_yard", "huaiyin_potter_house"],
	"basket": ["huaiyin_west_alley", "huaiyin_tavern"],
	"writer": ["huaiyin_west_alley", "huaiyin_cart_shed"],
	"loom": ["huaiyin_cart_shed"],
	"rope": ["huaiyin_grain_depot"],
	"wash": ["huaiyin_well"],
	"merchant_chen": ["huaiyin_shop_interior", "huaiyin_market", "huaiyin_well"],
	"herbalist": ["huaiyin_shop_interior", "huaiyin_market"],
	"drug_porter": ["huaiyin_shop_interior", "huaiyin_market"],
	"seeds": ["huaiyin_market"],
	"apprentice": ["huaiyin_market"],
	"weigher": ["huaiyin_market"],
	"liu_erniang": ["huaiyin_tavern", "huaiyin_west_alley"],
	"tea_runner": ["huaiyin_tavern"],
	"brewer": ["huaiyin_tavern"],
	"forge_master": ["huaiyin_forge_interior", "huaiyin_east_road"],
	"forge_helper": ["huaiyin_forge_interior"],
	"smith": ["huaiyin_forge_interior", "huaiyin_east_road"],
	"axle": ["huaiyin_cart_shed", "huaiyin_forge_interior"],
	"watch_east": ["huaiyin_east_gate"],
	"ferryman": ["huaiyin_east_gate"],
	"watch_west": ["huaiyin_west_gate"],
	"porter": ["huaiyin_east_road"],
	"courier_ashun": ["huaiyin_east_road"],
	"xuchang_smith_xing": ["xuchang_smithy"],
	"xuchang_charcoal_hauler": ["xuchang_smithy"],
	"xuchang_clerk_cheng": ["xuchang_yamen_outer"],
	"xuchang_farmer_aman": ["xuchang_south_tea", "xuchang_smithy"],
	"xuchang_gate_guard": ["xuchang_south_gate", "xuchang_avenue"],
	"xuchang_courier": ["xuchang_avenue"],
	"bookseller_zhou": ["xuchang_bookshop"],
	"nanhua": ["cloud_valley_study", "cloud_valley_observatory"],
	"yuji": ["cloud_valley_pharmacy", "cloud_valley_observatory"],
	"zuoci": ["cloud_valley_training", "cloud_valley_observatory"]
}

static func _store_readonly() -> Dictionary:
	var raw = GameState.world_flags.get(FLAG_KEY, {})
	if typeof(raw) == TYPE_DICTIONARY:
		return raw
	return {}

static func _store_mutable() -> Dictionary:
	var raw = GameState.world_flags.get(FLAG_KEY, null)
	if typeof(raw) != TYPE_DICTIONARY:
		raw = {"version": SCHEMA_VERSION, "seq": 0, "entries": {}}
		GameState.world_flags[FLAG_KEY] = raw
	if not raw.has("version"):
		raw["version"] = SCHEMA_VERSION
	if not raw.has("seq"):
		raw["seq"] = 0
	if not raw.has("entries") or typeof(raw["entries"]) != TYPE_DICTIONARY:
		raw["entries"] = {}
	return raw

static func _entries_readonly() -> Dictionary:
	var st := _store_readonly()
	var entries = st.get("entries", {})
	return entries if typeof(entries) == TYPE_DICTIONARY else {}

static func _clean_string_list(raw) -> Array[String]:
	var out: Array[String] = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for item in raw:
		var s := String(item).strip_edges()
		if not s.is_empty() and not out.has(s):
			out.append(s)
	return out

# Record a real player action into the behavior ledger.
# Returns true on first write, false if this event_id was already recorded (idempotent dedup).
static func record(spec: Dictionary) -> bool:
	var base_id := String(spec.get("event_id", "")).strip_edges()
	if base_id.is_empty():
		return false
	var instance_id := String(spec.get("instance_id", "")).strip_edges()
	var key := base_id if instance_id.is_empty() else "%s#%s" % [base_id, instance_id]
	var store := _store_mutable()
	var entries: Dictionary = store["entries"]
	if entries.has(key):
		return false
	var next_seq := int(store.get("seq", 0)) + 1
	store["seq"] = next_seq
	var polarity := String(spec.get("polarity", "neutral"))
	if polarity not in ["positive", "negative", "mixed", "neutral"]:
		polarity = "neutral"
	entries[key] = {
		"event_id": key,
		"quest_id": String(spec.get("quest_id", "")),
		"actor": String(spec.get("actor", "")),
		"place": String(spec.get("place", GameState.current_scene)),
		"outcome": String(spec.get("outcome", "")),
		"polarity": polarity,
		"cost": String(spec.get("cost", "")),
		"witnesses": _clean_string_list(spec.get("witnesses", [])),
		"spread": _clean_string_list(spec.get("spread", [])),
		"summary": String(spec.get("summary", "")),
		"feedback_ref": String(spec.get("feedback_ref", "")),
		"seq": next_seq
	}
	return true

# Expand witnesses/spread on an existing event when news plausibly travels later
# (e.g., Zhou reporting a rescue to Huaiyin town square / east gate).
static func propagate(event_id: String, extra_witnesses: Array = [], extra_spread: Array = []) -> bool:
	var store := _store_readonly()
	var entries = store.get("entries", {})
	if typeof(entries) != TYPE_DICTIONARY or not entries.has(event_id):
		return false
	var rec: Dictionary = entries[event_id]
	var w := _clean_string_list(rec.get("witnesses", []))
	for who in extra_witnesses:
		var s := String(who).strip_edges()
		if not s.is_empty() and not w.has(s):
			w.append(s)
	var sp := _clean_string_list(rec.get("spread", []))
	for ch in extra_spread:
		var s := String(ch).strip_edges()
		if not s.is_empty() and not sp.has(s):
			sp.append(s)
	rec["witnesses"] = w
	rec["spread"] = sp
	return true

static func has_event(event_id: String) -> bool:
	return _entries_readonly().has(event_id)

static func get_event(event_id: String) -> Dictionary:
	var entries := _entries_readonly()
	if not entries.has(event_id):
		return {}
	return Dictionary(entries[event_id]).duplicate(true)

static func all_entries() -> Array[Dictionary]:
	var entries := _entries_readonly()
	var list: Array[Dictionary] = []
	for key in entries:
		var rec = entries[key]
		if typeof(rec) == TYPE_DICTIONARY:
			list.append(Dictionary(rec).duplicate(true))
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("seq", 0)) < int(b.get("seq", 0))
	)
	return list

static func for_quest(quest_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for rec in all_entries():
		if String(rec.get("quest_id", "")) == quest_id:
			out.append(rec)
	return out

static func negative_entries(quest_id: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for rec in all_entries():
		if String(rec.get("polarity", "")) != "negative":
			continue
		if quest_id != "" and String(rec.get("quest_id", "")) != quest_id:
			continue
		out.append(rec)
	return out

static func has_negative(quest_id: String = "") -> bool:
	return not negative_entries(quest_id).is_empty()

static func channels_for(npc_id: String, extra_channels: Array = []) -> Array[String]:
	var out := _clean_string_list(NPC_CHANNELS.get(npc_id, []))
	for c in extra_channels:
		var s := String(c).strip_edges()
		if not s.is_empty() and not out.has(s):
			out.append(s)
	return out

static func _entry_known_by(rec: Dictionary, npc_id: String, channels: Array[String]) -> bool:
	var witnesses := _clean_string_list(rec.get("witnesses", []))
	if npc_id in witnesses:
		return true
	var spread := _clean_string_list(rec.get("spread", []))
	for ch in channels:
		if ch in spread:
			return true
	return false

static func npc_knows(npc_id: String, event_id: String, extra_channels: Array = []) -> bool:
	var rec := get_event(event_id)
	if rec.is_empty():
		return false
	return _entry_known_by(rec, npc_id, channels_for(npc_id, extra_channels))

static func npc_knows_any(npc_id: String, event_ids: Array, extra_channels: Array = []) -> bool:
	var chs := channels_for(npc_id, extra_channels)
	var entries := _entries_readonly()
	for eid in event_ids:
		if entries.has(eid) and _entry_known_by(entries[eid], npc_id, chs):
			return true
	return false

static func known_by(npc_id: String, extra_channels: Array = []) -> Array[Dictionary]:
	var chs := channels_for(npc_id, extra_channels)
	var out: Array[Dictionary] = []
	for rec in all_entries():
		if _entry_known_by(rec, npc_id, chs):
			out.append(rec)
	return out

static func witness_names(rec: Dictionary) -> String:
	var names: Array[String] = []
	for wid in _clean_string_list(rec.get("witnesses", [])):
		names.append(String(ACTOR_NAMES.get(wid, wid)))
	return "、".join(names)

static func polarity_tag(polarity: String) -> String:
	match polarity:
		"positive": return "善果"
		"negative": return "失策／代价"
		"mixed": return "取舍"
		_: return "记事"

static func format_entry_line(rec: Dictionary) -> String:
	var parts: Array[String] = ["[%s] %s" % [polarity_tag(String(rec.get("polarity", "neutral"))), String(rec.get("summary", ""))]]
	var cost := String(rec.get("cost", ""))
	if not cost.is_empty():
		parts.append("代价：%s" % cost)
	var wit := witness_names(rec)
	if not wit.is_empty():
		parts.append("见证：%s" % wit)
	return "　".join(parts)
