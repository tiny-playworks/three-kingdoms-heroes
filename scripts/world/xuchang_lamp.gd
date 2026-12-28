extends RefCounted

# Xuchang civilian investigation ("朱雀街的旧灯签").
# Independent of Guo Jia / Xun Yu main quests; discoverable from street lantern,
# west granary sacks, or bookshop ink-trough in any order.
const BENEFITS := {
	"bright_lamp": "朱雀街东石灯可免费歇脚",
	"apprentice": "文渊书肆回气丸减至 35 两、烟雾弹 25 两",
	"xunyu_school": "东石灯可歇脚，书肆回气丸减至 35 两",
	"guojia_ledger": "许昌售卖外地商货每份多赚 6 两"
}

const ROUTE_VIRTUES := {
	"bright_lamp": {"benevolence": 4},
	"apprentice": {"wisdom": 2, "benevolence": 2},
	"xunyu_school": {"benevolence": 4, "wisdom": 3},
	"guojia_ledger": {"wisdom": 5, "benevolence": 2}
}

static func route() -> String:
	return String(GameState.world_flags.get("lamp_route", ""))

static func _lines(id: String) -> Array:
	return DataRegistry.xuchang_lines("lamp_" + id)

static func _remember(key: String) -> void:
	if not GameState.world_flags.get(key, false):
		GameState.world_flags[key] = true
		GameState.save_story_checkpoint()

static func has_trade_bonus() -> bool:
	return route() == "guojia_ledger"

static func huiqi_price() -> int:
	return 35 if route() in ["apprentice", "xunyu_school"] else 45

static func smoke_price() -> int:
	return 25 if route() == "apprentice" else 35

static func can_tell_auntie() -> bool:
	return route() in BENEFITS and not GameState.claimed_rewards.has("xuchang_lamp_thanks")

static func lantern_hint() -> String:
	match route():
		"bright_lamp": return "东石灯亮着，灯下留了茶"
		"xunyu_school": return "义塾夜灯亮着，灯下留了茶"
		"apprentice": return "灯座压着一张工整竹签"
		"guojia_ledger": return "灯旁贴着四城商情便签"
		_:
			if GameState.world_flags.get("lamp_lantern_seen", false):
				return "灯壁擦得格外干净"
			return "灯座下压着半截竹签"

static func sacks_hint() -> String:
	if route() in BENEFITS:
		return "粮袋缝里留了张方胜纸"
	if GameState.world_flags.get("lamp_parcel_open", false):
		return "粮袋缝里藏着三卷《急就篇》"
	return "粮袋缝里露出半截红绳"

static func inkstone_hint() -> String:
	if route() in BENEFITS:
		return "石槽边码着新刮平的竹简"
	if GameState.world_flags.get("lamp_truth", false):
		return "周掌柜还等着拿主意"
	if GameState.world_flags.get("lamp_parcel_open", false):
		return "石槽边搁着废简与松烟墨"
	return "石槽旁堆着捆旧简"

static func journal() -> String:
	var flags := GameState.world_flags
	if GameState.claimed_rewards.has("xuchang_lamp_thanks"):
		return "朱雀街旧灯签已结，大娃有了着落。%s。" % BENEFITS.get(route(), "")
	if route() in BENEFITS:
		return "%s。还未把这桩好消息告知城南许昌灾民阿婶。" % BENEFITS[route()]
	if flags.get("lamp_truth", false):
		return "周掌柜已明白是大娃夜借街灯抄卷，正等我拿个妥帖主意。"
	if flags.get("lamp_parcel_open", false):
		return "西仓粮袋里藏着大娃借街灯抄的三卷《急就篇》，简尾烙着「文渊废简」。"
	if flags.get("lamp_lantern_seen", false):
		return "朱雀街东石灯下的竹签沾着松烟墨与粟糠，写着往西仓粮袋缝里看红绳。"
	if flags.get("lamp_sack_seen", false):
		return "西仓粮袋缝里藏着红绳纸包，写着「灯下借光」，似与朱雀街石灯有关。"
	if flags.get("lamp_ink_early", false):
		return "文渊书肆石槽边的平简与松烟墨总齐整少了些，不知落到了街上何处。"
	return ""

static func auntie_revisit_line() -> String:
	match route():
		"bright_lamp": return "自打东石灯每晚都亮着，大娃也不用挤着眼睛抄书了，昨儿还替灯座擦得亮堂堂的。"
		"apprentice": return "大娃如今白天在文渊书肆刮简抄签，回家还教街坊几个小娃娃认字呢。"
		"xunyu_school": return "大娃进了官署义塾后精气神全变了，连带着从汝南迁来的几家孩子也都捧起书本啦。"
		"guojia_ledger": return "大娃帮周掌柜理着四城货账，昨儿还念叨少侠若带外地商货来许昌，准能卖个好价钱！"
		_: return ""

static func lantern() -> Array:
	match route():
		"bright_lamp": return _lines("lantern_rest_bright")
		"xunyu_school": return _lines("lantern_rest_xunyu")
		"apprentice": return _lines("lantern_after_apprentice")
		"guojia_ledger": return _lines("lantern_after_guojia")
		_:
			if GameState.world_flags.get("lamp_lantern_seen", false):
				if GameState.world_flags.get("lamp_parcel_open", false):
					return _lines("tally_linked")
				if GameState.world_flags.get("lamp_sack_seen", false):
					return _lines("tally_to_sack")
				return _lines("tally")
			return _lines("lantern")

static func sacks() -> Array:
	if route() in BENEFITS:
		return _lines("sack_after")
	if GameState.world_flags.get("lamp_parcel_open", false):
		return _lines("sack_again")
	if GameState.world_flags.get("lamp_lantern_seen", false):
		_remember("lamp_sack_seen")
		_remember("lamp_parcel_open")
		return _lines("sack_open")
	_remember("lamp_sack_seen")
	return _lines("sack_early")

static func inkstone() -> Array:
	var plan := route()
	if plan in BENEFITS:
		return _lines("ink_after_" + plan)
	if GameState.world_flags.get("lamp_truth", false):
		return _plans()
	if GameState.world_flags.get("lamp_parcel_open", false):
		return _lines("deduce")
	_remember("lamp_ink_early")
	return _lines("ink_early")

static func _plans() -> Array:
	var squad := GameState.get_battle_squad()
	var has_xunyu := squad.has("xunyu")
	var has_guojia := squad.has("guojia")
	var intro: Array = []
	if has_xunyu:
		intro.append_array(_lines("xunyu"))
	if has_guojia:
		intro.append_array(_lines("guojia"))
	var choices := _lines("choose")
	choices[0].choices = choices[0].choices.filter(func(c):
		if c.id == "lamp_xunyu_school": return has_xunyu
		if c.id == "lamp_guojia_ledger": return has_guojia
		return true
	)
	return intro + choices

static func choose(scene: ExplorationScene, id: String) -> void:
	var flags := GameState.world_flags
	var key := id.trim_prefix("lamp_")
	match key:
		"look":
			_remember("lamp_lantern_seen")
			if flags.get("lamp_parcel_open", false):
				scene.dialogue.start_dialogue(_lines("tally_linked"))
			elif flags.get("lamp_sack_seen", false):
				scene.dialogue.start_dialogue(_lines("tally_to_sack"))
			else:
				scene.dialogue.start_dialogue(_lines("tally"))
		"guess_fire":
			scene.dialogue.start_dialogue(_lines("guess_wrong_fire"))
		"guess_sell":
			scene.dialogue.start_dialogue(_lines("guess_wrong_sell"))
		"guess_study":
			if flags.get("lamp_parcel_open", false) and not flags.get("lamp_truth", false):
				_remember("lamp_truth")
				scene.dialogue.start_dialogue(_lines("truth_reveal") + _plans())
		"bright_lamp", "apprentice", "xunyu_school", "guojia_ledger":
			if not flags.get("lamp_truth", false) or route() != "":
				return
			var squad := GameState.get_battle_squad()
			if key == "xunyu_school" and not squad.has("xunyu"):
				return
			if key == "guojia_ledger" and not squad.has("guojia"):
				return
			if key == "bright_lamp":
				if GameState.gold < 40:
					scene.hud.show_toast("随身银两不足 40 两。")
					return
				GameState.gold -= 40
				GameState.state_changed.emit()
			flags["lamp_route"] = key
			GameState.save_story_checkpoint()
			scene.dialogue.start_dialogue(_lines("pick_" + key))
		"rest":
			if route() in ["bright_lamp", "xunyu_school"]:
				GameState.heal_party_full()
				scene.hud.show_toast("灯暖茶热，全队气血与内力已回满。")
		"tell_auntie":
			if can_tell_auntie():
				var plan := route()
				var rw: Dictionary = ROUTE_VIRTUES.get(plan, {}).duplicate(true)
				rw["item"] = "huiqi_pill"
				rw["jp"] = 35
				if GameState.claim_reward_once("xuchang_lamp_thanks", rw):
					AudioManager.play_sfx("fanfare")
					GameState.save_story_checkpoint()
					scene.hud.show_toast("朱雀街旧灯签已结，获回气丸一颗，全队基础 JP +35。")
					scene.dialogue.start_dialogue(_lines("auntie_" + plan))
