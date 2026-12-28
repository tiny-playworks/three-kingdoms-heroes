extends RefCounted

# Chaisang civilian investigation ("柴桑渡的半块船牌").
# Independent of Gan Ning / Lu Su / Lu Meng main quests; discoverable from the
# market charity grain shed, east pier stone railing, or pier grain cart in any order.
const BENEFITS := {
	"shoal_beacon": "东栈桥北石栏引航可避敌 16 步",
	"rope_coop": "船行金疮药减至 35 两、烟雾弹 25 两",
	"ganning_bells": "北石栏铃灯避敌 24 步，金疮药减至 40 两",
	"lusu_fund": "柴桑售卖外地商货每份多赚 6 两"
}

const ROUTE_VIRTUES := {
	"shoal_beacon": {"benevolence": 4},
	"rope_coop": {"benevolence": 3, "wisdom": 2},
	"ganning_bells": {"courage": 4, "benevolence": 3},
	"lusu_fund": {"wisdom": 4, "benevolence": 3}
}

static func route() -> String:
	return String(GameState.world_flags.get("ferry_route", ""))

static func _lines(id: String) -> Array:
	return DataRegistry.chaisang_lines("ferry_" + id)

static func _remember(key: String) -> void:
	if not GameState.world_flags.get(key, false):
		GameState.world_flags[key] = true
		GameState.save_story_checkpoint()

static func has_trade_bonus() -> bool:
	return route() == "lusu_fund"

static func has_beacon_glow() -> bool:
	return route() in ["shoal_beacon", "ganning_bells"]

static func has_supply_discount() -> bool:
	return route() in ["rope_coop", "ganning_bells"]

static func beacon_steps() -> int:
	if route() == "ganning_bells":
		return 24
	if route() == "shoal_beacon":
		return 16
	return 0

static func balm_price() -> int:
	if route() == "rope_coop":
		return 35
	if route() == "ganning_bells":
		return 40
	return 50

static func smoke_price() -> int:
	return 25 if route() == "rope_coop" else 35

static func can_tell_boatman() -> bool:
	return route() in BENEFITS and not GameState.claimed_rewards.has("chaisang_ferry_thanks")

static func shed_hint() -> String:
	match route():
		"shoal_beacon": return "檐下挂了盏小引航灯"
		"rope_coop": return "檐下挂着两卷新麻绳"
		"ganning_bells": return "檐下系着枚响铜铃"
		"lusu_fund": return "柱上钉着义修仓木签"
		_:
			if GameState.world_flags.get("ferry_shed_seen", false):
				return "木缝船牌已记清刻字"
			return "檐缝里卡着半块船牌"

static func railing_hint() -> String:
	match route():
		"shoal_beacon": return "石栏灯亮，可认航避险"
		"ganning_bells": return "锦帆铃灯响，可认航避险"
		"rope_coop": return "铁环换了崭新粗麻索"
		"lusu_fund": return "栏柱贴着义修仓牌记"
		_:
			if GameState.world_flags.get("ferry_matched", false):
				return "两半船牌已合拢"
			if GameState.world_flags.get("ferry_railing_seen", false):
				return "断索下藏着半块木牌"
			return "断索里缠着半块木牌"

static func cart_hint() -> String:
	if route() in BENEFITS:
		return "底匣已空，留了张谢纸"
	if GameState.world_flags.get("ferry_truth", false):
		return "清欠收条正待处置"
	if GameState.world_flags.get("ferry_matched", false):
		return "可合符开启车底暗匣"
	return "车轴下藏着只旧木匣"

static func boatman_revisit_line() -> String:
	match route():
		"shoal_beacon": return "夜里白浪矶那点灯火亮着，渡口弟兄再也不怕起雾偏航啦！"
		"rope_coop": return "船行那口修缆互助箱天天派上用场，大伙儿都记着少侠和阿远的情分。"
		"ganning_bells": return "风一吹，白浪矶那三串锦帆铃声传得老远，夜航听着别提多踏实！"
		"lusu_fund": return "义修仓把阿远的礁图挂出来后，过江行商都爱在咱柴桑停船卸货呢。"
		_: return ""

static func journal() -> String:
	var flags := GameState.world_flags
	if GameState.claimed_rewards.has("chaisang_ferry_thanks"):
		return "柴桑渡半块船牌已结，老船夫心结得释。%s。" % BENEFITS.get(route(), "")
	if route() in BENEFITS:
		return "%s。还未把船牌与清欠票交予集市柴桑老船夫。" % BENEFITS[route()]
	if flags.get("ferry_truth", false):
		return "车底清欠收条与暗礁草图已明，正待决定如何替阿远与船工处置。"
	if flags.get("ferry_matched", false):
		return "两半杉木船牌已合拢，背刻「白浪矶失货三担，清欠凭符开栈桥旧粮车底匣」。"
	if flags.get("ferry_shed_seen", false):
		return "平粜粮棚北檐藏着半块杉木船牌，写着另一半留在东栈桥石栏麻索下。"
	if flags.get("ferry_railing_seen", false):
		return "东栈桥北石栏断索下藏着半块杉木船牌，写着另一半寄在集市平粜粮棚檐下。"
	if flags.get("ferry_cart_early", false):
		return "东栈桥旧粮车底藏着双浪暗扣木匣，须寻齐两半柴桑船牌合符方可开启。"
	return ""

static func shed() -> Array:
	var plan := route()
	if plan in BENEFITS:
		return _lines("shed_after_" + plan)
	if GameState.world_flags.get("ferry_shed_seen", false):
		return _lines("shed_matched") if GameState.world_flags.get("ferry_matched", false) else _lines("shed_again")
	return _lines("shed")

static func railing() -> Array:
	var plan := route()
	match plan:
		"shoal_beacon": return _lines("railing_beacon_shoal")
		"ganning_bells": return _lines("railing_beacon_ganning")
		"rope_coop": return _lines("railing_after_rope_coop")
		"lusu_fund": return _lines("railing_after_lusu_fund")
		_:
			var flags := GameState.world_flags
			if flags.get("ferry_railing_seen", false):
				return _lines("railing_again") if flags.get("ferry_matched", false) else _lines("railing_early")
			_remember("ferry_railing_seen")
			if flags.get("ferry_shed_seen", false):
				_remember("ferry_matched")
				return _lines("railing_matched")
			return _lines("railing_early")

static func cart() -> Array:
	var flags := GameState.world_flags
	if route() in BENEFITS:
		return _lines("cart_after")
	if flags.get("ferry_truth", false):
		return _plans()
	if flags.get("ferry_matched", false):
		return _lines("deduce")
	_remember("ferry_cart_early")
	return _lines("cart_early")

static func _plans() -> Array:
	var squad := GameState.get_battle_squad()
	var has_ganning := squad.has("ganning")
	var has_lusu := squad.has("lusu")
	var intro: Array = []
	if has_ganning:
		intro.append_array(_lines("ganning"))
	if has_lusu:
		intro.append_array(_lines("lusu"))
	var choices := _lines("choose")
	choices[0].choices = choices[0].choices.filter(func(c):
		if c.id == "ferry_ganning_bells": return has_ganning
		if c.id == "ferry_lusu_fund": return has_lusu
		return true
	)
	return intro + choices

static func choose(scene: ExplorationScene, id: String) -> void:
	var flags := GameState.world_flags
	var key := id.trim_prefix("ferry_")
	match key:
		"look_shed":
			_remember("ferry_shed_seen")
			if flags.get("ferry_railing_seen", false):
				_remember("ferry_matched")
				scene.dialogue.start_dialogue(_lines("shed_matched"))
			else:
				scene.dialogue.start_dialogue(_lines("shed_read"))
		"guess_debt":
			scene.dialogue.start_dialogue(_lines("guess_wrong_debt"))
		"guess_sell":
			scene.dialogue.start_dialogue(_lines("guess_wrong_sell"))
		"guess_shoal":
			if flags.get("ferry_matched", false) and not flags.get("ferry_truth", false):
				_remember("ferry_truth")
				scene.dialogue.start_dialogue(_lines("truth_reveal") + _plans())
		"shoal_beacon", "rope_coop", "ganning_bells", "lusu_fund":
			if not flags.get("ferry_truth", false) or route() != "":
				return
			var squad := GameState.get_battle_squad()
			if key == "ganning_bells" and not squad.has("ganning"):
				return
			if key == "lusu_fund" and not squad.has("lusu"):
				return
			if key == "shoal_beacon":
				if GameState.gold < 40:
					scene.hud.show_toast("随身银两不足 40 两。")
					return
				GameState.gold -= 40
				GameState.state_changed.emit()
			flags["ferry_route"] = key
			GameState.save_story_checkpoint()
			scene.dialogue.start_dialogue(_lines("pick_" + key))
		"beacon":
			var steps := beacon_steps()
			if steps > 0:
				var prev := int(GameState.encounter_cooldown)
				GameState.encounter_cooldown = maxi(prev, steps)
				if prev > steps:
					scene.hud.show_toast("已备好避险航路（当前避敌 %d 步，保留更长保护）。" % prev)
				else:
					scene.hud.show_toast("已照灯标认清安全航路，大地图避敌保护补至 %d 步。" % steps)
		"tell_boatman":
			if can_tell_boatman():
				var plan := route()
				var rw: Dictionary = ROUTE_VIRTUES.get(plan, {}).duplicate(true)
				rw["item"] = "jinchuang_balm"
				rw["jp"] = 35
				if GameState.claim_reward_once("chaisang_ferry_thanks", rw):
					AudioManager.play_sfx("fanfare")
					GameState.save_story_checkpoint()
					scene.hud.show_toast("柴桑渡旧债已结，获金疮药一瓶，全队基础 JP +35。")
					scene.dialogue.start_dialogue(_lines("boatman_" + plan))
