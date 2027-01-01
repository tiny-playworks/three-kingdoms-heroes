extends RefCounted
# Art identity is deliberately separate from the encounter and person key.
# Existing dialogue speaker spellings are exact, never substring-matched
# against player names, narration, or a different person mentioned in text.
const RESIDENTS := {
	"ferryman": {"direction":"SW", "speaker":"老船户 · 申叔"},
	"brewer": {"direction":"SE", "speaker":"酿酒人 · 顾翁"},
	"weigher": {"direction":"SW", "speaker":"收药的罗婆婆"},
	"tea_runner": {"direction":"SE", "speaker":"跑堂 · 喜子"},
	"forge_helper": {"direction":"SE", "speaker":"磨刀人 · 阿木"},
	"smith": {"direction":"SE", "speaker":"铁铺伙计 · 小石"},
	"basket": {"direction":"SE", "speaker":"送菜的阿绫"},
	"wash": {"direction":"SE", "speaker":"浣衣人 · 杏儿"},
	"herbalist": {"direction":"SE", "speaker":"拣药人 · 兰姑"},
	"apprentice": {"direction":"SE", "speaker":"采药人 · 陶青"},
	"seeds": {"direction":"SE", "speaker":"卖种的荆嫂"}
}

static func has_actor(id: String) -> bool:
	return RESIDENTS.has(id)

static func skin_id(id: String) -> String:
	return "huaiyin_" + id if has_actor(id) else ""

static func native_direction(id: String) -> String:
	return String(RESIDENTS.get(id, {}).get("direction", ""))

static func portrait_for_actor(id: String) -> String:
	return "res://assets/art_han25d/portraits/" + skin_id(id) + ".webp" if has_actor(id) else ""

static func portrait_for_speaker(speaker: String) -> String:
	for id: String in RESIDENTS:
		if speaker == RESIDENTS[id].speaker:
			return portrait_for_actor(id)
	return ""
