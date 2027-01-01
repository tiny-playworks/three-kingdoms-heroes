extends RefCounted

# Huaiyin Living Profession Loop A: 「草木入秤 · 槐荫收药」
# - Real in-world herb foraging across 3 natural terrain patches (no glowing arrows)
# - Active quality choice (careful clean harvest vs rushed damp/mixed harvest vs leave)
# - Non-linear / reverse-order discovery: picking herbs before talking to Luo Po works cleanly
# - Apprentice Tao Qing inspects & dries/sorts damp herbs (4 silver, or free hands-on check at <4 silver -> no dead end)
# - Weigher Luo Po buys clean bundles (24/36 silver + bonus herbs, anti-repeat), rejects damp bundles with clear retry,
#   or allows a deliberate negative deception (18 silver -> Apothecary Lan Gu catches moldy stems -> negative BehaviorLedger)
# - 4-person causal ripple (weigher / seeds / apprentice / herbalist / merchant_chen) with strict anti-omniscience

const KEY := "huaiyin_herb_market"
const PAY_REWARD_ID := "huaiyin_herb_weigh_pay"
const BREW_REWARD_ID := "huaiyin_langu_brew"
const SORT_FEE := 4
const ATONE_FEE := 18
const BREW_FEE := 15

const Ledger := preload("res://scripts/systems/behavior_ledger.gd")

const SPOTS := {
	"herb_spot_well": {
		"title": "井畔湿荫草丛",
		"herb": "鲜艾叶",
		"look": "古槐与村井之间的阴凉地里长着一丛肥厚的艾草，叶背还挂着井边溅来的露水，根脚沾着湿泥。",
		"clean_label": "只掐叶背带霜的顶部嫩叶，甩净露水再包",
		"damp_label": "图省事连根带泥整把扯下凑足份量",
		"clean_text": "挑着叶背霜白的嫩艾掐了一把，顺手甩去水珠，拿素帕包好。",
		"damp_text": "图省事连根带泥全扯了下来，份量沉甸甸的，帕子很快浸出一片湿印。"
	},
	"herb_spot_south": {
		"title": "南墙根草丛",
		"herb": "土茯苓片",
		"look": "南巷老墙脚的干松土里露着几块截断的茯苓根，旁侧缠着些发灰受潮的枯蔓。",
		"clean_label": "逐块掰验断面，只收雪白紧实的茯苓片",
		"damp_label": "不细验断面，连发灰偏软的几块一道装袋",
		"clean_text": "削去外皮验过断面，只捡紧实雪白的茯苓片收进袋中。",
		"damp_text": "没细看断面，把发灰偏软的几块也一道塞进药袋里。"
	},
	"herb_spot_east": {
		"title": "东坡老槐脚",
		"herb": "紫苏穗",
		"look": "东路老槐树脚的向阳坡长着一簇紫苏，半数结满褐穗，另有些被虫蛀发霉的碎枝。",
		"clean_label": "指尖轻捻辨香，细剪饱满油润的紫苏穗",
		"damp_label": "顺着枝干整把往下捋，连潮烂碎枝一块收",
		"clean_text": "指尖一捻果真油润清香，仔细剪下饱满的紫苏穗收妥。",
		"damp_text": "整把顺着枝干往下捋，连潮烂碎叶也混在袋底。"
	}
}

static func _raw() -> Dictionary:
	var st = GameState.world_flags.get(KEY, {})
	return st if typeof(st) == TYPE_DICTIONARY else {}

static func _mutable() -> Dictionary:
	var st := _raw()
	if st.is_empty():
		st = {"known": false, "spots": {}, "inspected": false, "rejected": false, "status": "", "delivered_clean": 0, "was_retried": false}
		GameState.world_flags[KEY] = st
	if not st.has("spots") or typeof(st["spots"]) != TYPE_DICTIONARY:
		st["spots"] = {}
	return st

static func status() -> String:
	return String(_raw().get("status", ""))

static func is_active() -> bool:
	var st := _raw()
	return not st.is_empty() and (bool(st.get("known", false)) or not Dictionary(st.get("spots", {})).is_empty() or status() != "")

static func counts() -> Dictionary:
	var spots: Dictionary = _raw().get("spots", {})
	var clean := 0
	var damp := 0
	for k in SPOTS:
		var q := String(spots.get(k, ""))
		if q == "clean":
			clean += 1
		elif q == "damp":
			damp += 1
	return {"clean": clean, "damp": damp, "total": clean + damp}

static func bundle_summary() -> String:
	var c := counts()
	if c.total == 0:
		return "未采草药"
	if c.damp == 0:
		return "净药 %d 份" % c.clean
	if c.clean == 0:
		return "潮杂草药 %d 份" % c.damp
	return "净药 %d 份、潮杂草药 %d 份" % [c.clean, c.damp]

static func spot_harvested(spot_id: String) -> String:
	return String(_raw().get("spots", {}).get(spot_id, ""))

static func spot_hint(spot_id: String) -> String:
	var info: Dictionary = SPOTS.get(spot_id, {})
	var base := String(info.get("title", "草丛"))
	var q := spot_harvested(spot_id)
	if q == "clean":
		return base + " · 已采净"
	if q == "damp":
		return base + " · 已采"
	return base

static func examine_spot(spot_id: String) -> Array:
	if not SPOTS.has(spot_id):
		return []
	var info: Dictionary = SPOTS[spot_id]
	var cur_status := status()
	var q := spot_harvested(spot_id)
	if cur_status != "":
		return [DialogueBox.player_line("%s还留着半截嫩芽。这茬药草已经交割过，留着让它们再长些日子。" % info.title)]
	if q != "":
		var note := "挑剩的枯枝还在风里晃着。" if q == "clean" else "泥脚被翻得有些乱，先前那把潮草还在包袱里。"
		return [DialogueBox.player_line("%s已经采过一茬了。%s" % [info.title, note])]
	return [{
		"speaker": "{player_name}",
		"title": info.title,
		"portrait": "res://assets/art_han25d/portraits/lin_qingyun.webp",
		"text": info.look,
		"choices": [
			{"id": "herb_pick_clean_" + spot_id, "label": info.clean_label},
			{"id": "herb_pick_damp_" + spot_id, "label": info.damp_label},
			{"id": "herb_leave", "label": "暂不采摘，先看看别处"}
		]
	}]

static func seed_price() -> int:
	if Ledger.npc_knows("seeds", "huaiyin.herb_weigh.honest") and not Ledger.npc_knows("seeds", "huaiyin.herb_weigh.cheated"):
		return 4
	return 6

static func talk_seeds() -> Array:
	var has_seed := GameState.has_item("perilla_seed")
	var perilla_done := GameState.claimed_rewards.has("huaiyin_perilla")
	var price := seed_price()
	var text := ""
	if Ledger.npc_knows("seeds", "huaiyin.herb_weigh.cheated"):
		text = "前头罗婆婆收的那包潮药被百工药肆退回来了，老太太抹了一晌眼泪。集市上做买卖，最忌讳哄看不清的人。"
		if Ledger.npc_knows("seeds", "huaiyin.herb_weigh.atoned"):
			text = "听罗婆婆说你回头把药钱赔清了。知错肯认总归还像个走江湖的，往后采药可得实打实挑净。"
	elif Ledger.npc_knows("seeds", "huaiyin.herb_weigh.honest"):
		text = "罗婆婆直夸你送去的药草干爽利落，兰姑省了半日拣末的工夫。"
		if not perilla_done and not has_seed:
			text += " 你既是实在人，这最后一包紫苏子算你熟客价 %d 两。" % price
		elif perilla_done:
			text += " 剩下的种留着自家播种，下回赶集再聊。"
	elif perilla_done:
		text = "紫苏。你捎去的那包已经卖完，剩下这些留着自家播种。"
	elif has_seed:
		text = "这是罗婆婆要的那包苏子。她怕掺了陈货，拿去让东边路牌旁的陶青验验。"
	else:
		text = "最后一包紫苏子，%d 两。药肆门前罗婆婆正收，得先让东边路牌旁的陶青验一验。" % price

	var choices: Array = []
	if not perilla_done and not has_seed:
		choices.append({"id": "seed_buy", "label": "【支线】买下这包紫苏子 · %d 两（验货交罗婆婆得 16 两）" % price, "style": "jade"})
	choices.append({
		"id": "herb_ask_seeds",
		"label": "打听镇上哪里能采到新药草",
		"ask": "除了苏子，罗婆婆还收镇上自己采的草药吗？",
		"reply": "收啊。古槐井畔背阴处长艾叶，南巷墙根能刨到茯苓断片，东坡老槐脚下还有紫苏穗。千万别连泥带露胡乱扯，罗婆婆眼神不好全靠手摸鼻闻，掺了潮草药铺是会退货的。"
	})
	choices.append({"id": "herb_leave", "label": "告辞"})
	return [{"speaker": "卖种的荆嫂", "text": text, "choices": choices}]

static func talk_apprentice() -> Array:
	var has_seed := GameState.has_item("perilla_seed")
	var seed_done := GameState.claimed_rewards.has("huaiyin_perilla")
	var seed_checked := bool(GameState.world_flags.get("seed_checked", false))
	var c := counts()
	var st_val := status()
	var text := "采苏子要趁穗子发褐，回来摊在阴凉处。指尖一捻，油润带香才是新货。"
	if Ledger.npc_knows("apprentice", "huaiyin.herb_weigh.honest"):
		text = "罗婆婆直夸你这批净药品相稳当。大的交铺里，小的我留着给我娘泡脚，这日子就踏实。"
	elif Ledger.npc_knows("apprentice", "huaiyin.herb_weigh.atoned"):
		text = "听说你把药钱退给罗婆婆了。山里采药急不得，露水重的时候先晾再装袋，下回记牢。"
	elif Ledger.npc_knows("apprentice", "huaiyin.herb_weigh.cheated"):
		text = "那批潮药被药肆退给罗婆婆了……唉，你要是早拿来我这儿摊一摊，哪至于让老人家白挨一顿委屈。"
	elif c.total > 0:
		text = "你袋里装着药草吧（%s）？拿过来我替你看看成色，免得白跑一趟药秤。" % bundle_summary()

	var choices: Array = []
	if has_seed and not seed_done and not seed_checked:
		choices.append({"id": "seed_test", "label": "请帮忙验一验荆嫂的紫苏子", "style": "jade"})
	if st_val == "" and c.total > 0:
		if c.damp > 0:
			choices.append({"id": "herb_inspect", "label": "请陶青验看袋里的草药成色"})
			choices.append({"id": "herb_sort_pay", "label": "【晒匾分拣】付 %d 两借筛烘摊，把潮杂草药拣净（现有 %d 两）" % [SORT_FEE, GameState.gold], "style": "jade"})
			if GameState.gold < SORT_FEE:
				choices.append({"id": "herb_sort_self_ask", "label": "手头不便，请教如何自己阴晾去潮（免费试手）"})
		elif not bool(_raw().get("inspected", false)):
			choices.append({"id": "herb_inspect", "label": "请陶青验看这批净药并系上验货草结", "style": "jade"})
	choices.append({
		"id": "herb_ask_tao",
		"label": "打听采药辨干湿的门道",
		"ask": "挑净药和混采的，罗婆婆摸得出来吗？",
		"reply": "摸得准着呢。井畔艾叶最易沾露，南墙茯苓常混发灰潮块，东坡苏穗怕掺虫蛀碎枝。采满两三份净药再送去，罗婆婆给价公道；要是手忙采潮了，拿来我这儿摊晒重拣也来得及。"
	})
	choices.append({"id": "herb_leave", "label": "告辞"})
	return [{"speaker": "采药人 · 陶青", "text": text, "choices": choices}]

static func talk_weigher() -> Array:
	var st := _raw()
	var cur := status()
	var c := counts()
	var has_seed := GameState.has_item("perilla_seed")
	var seed_checked := bool(GameState.world_flags.get("seed_checked", false))
	var perilla_done := GameState.claimed_rewards.has("huaiyin_perilla")
	var choices: Array = []
	var text := ""

	# Preserve existing Perilla seed turn-in seamlessly alongside the Herb Weighing station.
	if not perilla_done and has_seed and seed_checked:
		text = "陶青验过了？那就考考你。两包苏子倒在案头，怎么挑出新货？"
		choices.append({"id": "seed_old", "label": "挑颜色最深、捻开干涩的那包"})
		choices.append({"id": "seed_sell", "label": "选捻开油润带香的，交货 · 得 16 两", "style": "jade"})
		if cur == "" and c.total >= 2:
			choices.append({"id": "herb_weigh_try", "label": "另称这批刚采的药草（%s）" % bundle_summary()})
		choices.append({"id": "seed_leave", "label": "暂且告辞"})
		return [{"speaker": "收药的罗婆婆", "text": text, "choices": choices}]

	if cur == "honest":
		var n := int(st.get("delivered_clean", 2))
		text = "你送来的那 %d 份净药，干爽得连药袋疙瘩都不用多摸，百工药肆的兰姑头一回夸我收得利索。今儿秤已收足，留着嫩芽等下茬吧。" % n
		if not perilla_done:
			text += " 对了，荆嫂那包新紫苏子我仍收着，十六两。"
	elif cur == "cheated":
		text = "那包压在袋底的潮药，兰姑一倒出来全粘成团了，退回我手里白忙一晌。老太婆眼神不济，往后不敢再收你的草药了。"
		choices.append({"id": "herb_atone", "label": "【认错补救】赔还 %d 两潮药款，向罗婆婆致歉（现有 %d 两）" % [ATONE_FEE, GameState.gold], "style": "crimson"})
	elif cur == "atoned":
		text = "银子收下了，心里那口气也就顺了。老太婆今儿不急着开秤，走江湖多留一份实在，比多赚几两强。"
	else:
		if not st.has("known") or not bool(st.get("known", false)):
			var m := _mutable()
			m["known"] = true
			GameState.save_story_checkpoint()
		text = "孙儿在药袋口缝了小疙瘩，阴天眼神不好，我全凭手摸鼻闻收药。你若在镇上采到两三份干爽净药（井畔艾叶、南墙茯苓、东坡苏穗），我按实秤收：两份二十四两，三份满秤三十六两还添一包草药散。"
		if not perilla_done:
			text += " 街心荆嫂若有新紫苏子，请东头陶青验过我也按十六两收。"
		if c.total > 0:
			text += "\n你袋里现有：%s。" % bundle_summary()
		if c.total >= 2:
			if c.damp == 0:
				var pay := 36 if c.clean >= 3 else 24
				var extra := "、云谷草药散 ×1" if c.clean >= 3 else ""
				choices.append({"id": "herb_deliver_honest", "label": "【实秤交药】递上 %d 份净药（实付 %d 两%s）" % [c.clean, pay, extra], "style": "jade"})
				if c.clean < 3:
					choices.append({"id": "herb_leave", "label": "先留着，凑齐三份满秤再来"})
			elif c.clean >= 2:
				if not bool(_raw().get("rejected", false)):
					choices.append({"id": "herb_deliver_clean_only", "label": "【挑净交药】剔出潮草，仅实秤交这 %d 份净药（实付 24 两）" % c.clean, "style": "jade"})
					choices.append({"id": "herb_weigh_try", "label": "连潮草一道上秤请罗婆婆摸验（%s）" % bundle_summary()})
				else:
					text = "先前摸出袋里夹着潮泥湿草，湿的不能进药铺。你袋里倒有 %d 份干爽净叶：要么剔出潮草只交这 %d 份净药（实付 24 两），要么去东头请陶青晒拣凑满三份再来。" % [c.clean, c.clean]
					choices.append({"id": "herb_deliver_clean_only", "label": "【挑净交药】剔出潮草，仅实秤交这 %d 份净药（实付 24 两）" % c.clean, "style": "jade"})
					choices.append({"id": "herb_cheat", "label": "【失信】趁阴天洒干灰压底蒙混交货（先得 18 两 · 药铺查出将退货失信）", "style": "crimson"})
			else:
				if not bool(_raw().get("rejected", false)):
					choices.append({"id": "herb_weigh_try", "label": "把袋里草药放上秤请罗婆婆摸验（%s）" % bundle_summary()})
				else:
					text = "先前摸出这包里夹着潮泥湿草，药铺见了要退货的。先去东头请陶青帮着晒拣，或另采够两份净叶挑开潮草再来。"
					choices.append({"id": "herb_cheat", "label": "【失信】趁阴天洒干灰压底蒙混交货（先得 18 两 · 药铺查出将退货失信）", "style": "crimson"})
		elif c.total == 1:
			text += " 一份不够开秤，再去别处采满两份净药再来吧。"

	choices.append({"id": "herb_leave", "label": "先收着，晚些再来" if cur == "" else "告辞"})
	return [{"speaker": "收药的罗婆婆", "text": text, "choices": choices}]

static func can_langu_brew() -> bool:
	return Ledger.npc_knows("herbalist", "huaiyin.herb_weigh.honest") \
		and not Ledger.npc_knows("herbalist", "huaiyin.herb_weigh.cheated") \
		and not GameState.claimed_rewards.has(BREW_REWARD_ID)

static func langu_note() -> String:
	if Ledger.npc_knows("herbalist", "huaiyin.herb_weigh.cheated"):
		if Ledger.npc_knows("herbalist", "huaiyin.herb_weigh.atoned"):
			return "前日退给罗婆婆的那包潮药虽已赔清，铺里一时还不敢代煎散药。"
		return "前日罗婆婆送来一包潮得粘团的草药，退回去把老人家急坏了。这回铺里可不替你代煎草药散。"
	if Ledger.npc_knows("herbalist", "huaiyin.herb_weigh.honest"):
		if not GameState.claimed_rewards.has(BREW_REWARD_ID):
			return "罗婆婆刚转进来的那批净药干爽利落，省了我半日拣末工夫。念你手艺实在，十五两可替你代煎一包云谷草药散（原价三十五两）。"
		return "你采的那批净药都归进药斗了，药香正足。"
	if Ledger.npc_knows("herbalist", "huaiyin.perilla_seed.verified"):
		return "听罗婆婆夸你认得新紫苏子，是个懂药的行家。"
	return ""

static func chen_note() -> String:
	if Ledger.npc_knows("merchant_chen", "huaiyin.herb_weigh.atoned"):
		return " 罗婆婆捎来话，退货的药钱已经还清。下回装袋之前，记得摊开再看一遍。"
	if Ledger.npc_knows("merchant_chen", "huaiyin.herb_weigh.cheated"):
		return " 前日罗婆婆收进一包压底的潮草，铺里收不得只好退了，老人家白忙半日。"
	if Ledger.npc_knows("merchant_chen", "huaiyin.herb_weigh.honest"):
		return " 罗婆婆转来那批你采的净药成色极正，连兰姑都省心不少。"
	return ""

static func choose(choice_id: String, hud: Node = null) -> Array:
	if choice_id == "herb_leave":
		return []
	if choice_id.begins_with("herb_pick_clean_") or choice_id.begins_with("herb_pick_damp_"):
		var is_clean := choice_id.begins_with("herb_pick_clean_")
		var spot_id := choice_id.trim_prefix("herb_pick_clean_" if is_clean else "herb_pick_damp_")
		if not SPOTS.has(spot_id) or status() != "" or spot_harvested(spot_id) != "":
			return []
		var st := _mutable()
		st.spots[spot_id] = "clean" if is_clean else "damp"
		st.ever_inspected = st.get("ever_inspected", false) or st.get("inspected", false)
		st.inspected = false
		AudioManager.play_sfx("item")
		GameState.save_story_checkpoint()
		var info: Dictionary = SPOTS[spot_id]
		var line := String(info.clean_text if is_clean else info.damp_text)
		line += "（当前药包：%s）" % bundle_summary()
		if hud != null:
			hud.show_toast("采得%s（%s）" % [info.herb, "净药" if is_clean else "含潮杂草"])
		return [DialogueBox.player_line(line)]

	match choice_id:
		"herb_inspect":
			var c := counts()
			if c.total == 0 or status() != "":
				return []
			var st := _mutable()
			st.inspected = true
			st.ever_inspected = true
			GameState.save_story_checkpoint()
			if c.damp > 0:
				if c.clean >= 2:
					return [{"speaker": "采药人 · 陶青", "text": "我一摸就沾手——你这袋里混了 %d 份潮泥杂草，另 %d 份倒算干爽。直接全袋上秤，罗婆婆准拒收；你要么付 %d 两借我的晒匾分拣凑满三份，要么回罗婆婆那儿挑出潮草只交这两份净叶。" % [c.damp, c.clean, SORT_FEE]}]
				return [{"speaker": "采药人 · 陶青", "text": "我一摸就沾手——你这袋里混了 %d 份潮泥杂草，还有 %d 份倒算干爽。直接拎去秤摊，罗婆婆一摸准拒收。付 %d 两借我的晒匾分拣一遍，或者去别处另采够两份净叶挑开潮草再交吧。" % [c.damp, c.clean, SORT_FEE]}]
			return [{"speaker": "采药人 · 陶青", "text": "这 %d 份都是干爽净货，断面和香气都正。我替你系个草结，罗婆婆摸着结就知道验过了。" % c.clean}]

		"herb_sort_pay":
			var c := counts()
			if c.damp == 0 or status() != "":
				return []
			if GameState.gold < SORT_FEE:
				var msg := "晒匾炭火工料需 %d 两，还差 %d 两，未扣款。可先去另采净叶，或请陶青教你阴晾。" % [SORT_FEE, SORT_FEE - GameState.gold]
				if hud != null:
					hud.show_toast(msg)
				return [{"speaker": "采药人 · 陶青", "text": msg}]
			GameState.gold -= SORT_FEE
			var st := _mutable()
			for sid in st.spots.keys():
				if st.spots[sid] == "damp":
					st.spots[sid] = "clean"
			st.inspected = true
			st.was_retried = true
			AudioManager.play_sfx("item")
			GameState.save_story_checkpoint()
			if hud != null:
				hud.show_toast("花 %d 两晾晒分拣，潮草已全部拣净（余 %d 两）。" % [SORT_FEE, GameState.gold])
			return [{"speaker": "采药人 · 陶青", "text": "抖掉泥沙、挑去发灰烂叶，在竹匾上摊散吹透了。这回全是净药（%s），放心拿去给罗婆婆过秤吧。" % bundle_summary()}]

		"herb_sort_self_ask":
			var c := counts()
			if c.damp == 0 or status() != "":
				return []
			return [{
				"speaker": "采药人 · 陶青",
				"text": "手头紧不要紧，匾借你用。潮药最怕糟蹋药性，你说该怎么去潮？",
				"choices": [
					{"id": "herb_sort_self_ok", "label": "抖净泥水，薄摊在通风阴凉处慢晾去杂", "style": "jade"},
					{"id": "herb_sort_self_bad", "label": "架到炭火上猛烤烘干再压紧"},
					{"id": "herb_leave", "label": "晚些再弄"}
				]
			}]

		"herb_sort_self_bad":
			return [{"speaker": "采药人 · 陶青", "text": "炭火一烤，苏油和艾香全焦了，药性就没了！再想想该怎么晾。"}]

		"herb_sort_self_ok":
			var c := counts()
			if c.damp == 0 or status() != "":
				return []
			var st := _mutable()
			for sid in st.spots.keys():
				if st.spots[sid] == "damp":
					st.spots[sid] = "clean"
			st.inspected = true
			st.was_retried = true
			AudioManager.play_sfx("item")
			GameState.save_story_checkpoint()
			if hud != null:
				hud.show_toast("亲手阴晾拣净了潮杂草药（未花银两）。")
			return [{"speaker": "采药人 · 陶青", "text": "对路！阴风吹透又不散油香。潮叶杂泥都挑干净了，如今全成了净药（%s），拿去给罗婆婆称吧。" % bundle_summary()}]

		"herb_weigh_try":
			var c := counts()
			if status() != "" or c.total < 2:
				return []
			if c.damp == 0:
				return choose("herb_deliver_honest", hud)
			var st := _mutable()
			st.known = true
			st.rejected = true
			st.was_retried = true
			GameState.save_story_checkpoint()
			var rej_choices: Array = []
			var rej_text := "慢着——我虽眼神不好，可这手一攥就发潮，还带着生泥味！湿草进了药铺一捂准发霉，我不能收。先拿去东头请陶青帮着晒拣，或另采够两份净叶挑开潮草再来吧。"
			if c.clean >= 2:
				rej_text = "慢着——我虽眼神不好，可这手一攥就发潮，还带着生泥味！湿草进了药铺一捂准发霉，我不能收。你袋里倒有 %d 份净叶，若不想跑腿可当场剔出潮草只交这 %d 份净药（24 两），或拿去东头请陶青晒拣凑满三份再来。" % [c.clean, c.clean]
				rej_choices.append({"id": "herb_deliver_clean_only", "label": "【挑净交药】当场剔出潮草，仅交这 %d 份净药（实付 24 两）" % c.clean, "style": "jade"})
				rej_choices.append({"id": "herb_leave", "label": "先拿去东头请陶青晒拣，凑齐三份再来"})
			else:
				rej_choices.append({"id": "herb_leave", "label": "是我疏忽了，先拿去重拣再来", "style": "jade"})
			rej_choices.append({"id": "herb_cheat", "label": "【失信】撒把干灰把潮草压在袋底蒙混交货（先得 18 两 · 药铺验出将退货失信）", "style": "crimson"})
			return [{
				"speaker": "收药的罗婆婆",
				"text": rej_text,
				"choices": rej_choices
			}]

		"herb_deliver_clean_only":
			var c := counts()
			if status() != "" or c.clean < 2 or c.damp <= 0:
				return []
			if GameState.claimed_rewards.has(PAY_REWARD_ID):
				return []
			if not GameState.claim_reward_once(PAY_REWARD_ID, {"gold": 24}):
				return []
			var st := _mutable()
			st.known = true
			st.status = "honest"
			st.delivered_clean = c.clean
			var wit: Array = ["weigher"]
			if bool(st.get("inspected", false)):
				wit.append("apprentice")
			var cost_note := "先经退货并剔除潮杂，只交净药" if bool(st.get("was_retried", false)) else "当场剔除潮杂，只交净药"
			Ledger.record({
				"event_id": "huaiyin.herb_weigh.honest",
				"quest_id": "herb_weigh",
				"actor": "weigher",
				"place": "huaiyin_town",
				"outcome": "honest",
				"polarity": "positive",
				"cost": cost_note,
				"witnesses": wit,
				"spread": ["huaiyin_market", "huaiyin_shop_interior"],
				"summary": "当场剔去潮杂草药，向罗婆婆实秤交付 %d 份干爽净药，得银 24 两；百工药肆兰姑与集市荆嫂均记下这份实在。" % c.clean,
				"feedback_ref": "journal:herb_weigh"
			})
			AudioManager.play_sfx("loot")
			GameState.save_story_checkpoint()
			if hud != null:
				hud.show_toast("剔去潮草、净药过秤得 24 两（现余 %d 两）。" % GameState.gold)
			return [{"speaker": "收药的罗婆婆", "text": "挑出那把潮草就干爽多了！这 %d 份净叶实付 24 两现银，拿好。回头我送进百工药肆，兰姑准高兴。" % c.clean}]

		"herb_deliver_honest":
			var c := counts()
			if status() != "" or c.clean < 2 or c.damp > 0:
				return []
			if GameState.claimed_rewards.has(PAY_REWARD_ID):
				return []
			var full := int(c.clean) >= 3
			var pay := 36 if full else 24
			var reward := {"gold": pay}
			if full:
				reward["item"] = "cloud_valley_herbs"
				reward["item_count"] = 1
			if not GameState.claim_reward_once(PAY_REWARD_ID, reward):
				return []
			var st := _mutable()
			st.known = true
			st.status = "honest"
			st.delivered_clean = c.clean
			var wit: Array = ["weigher"]
			if bool(st.get("inspected", false)):
				wit.append("apprentice")
			var cost_note := "先经退货重拣补救" if bool(st.get("was_retried", false)) else "细心采拣净药"
			Ledger.record({
				"event_id": "huaiyin.herb_weigh.honest",
				"quest_id": "herb_weigh",
				"actor": "weigher",
				"place": "huaiyin_town",
				"outcome": "honest",
				"polarity": "positive",
				"cost": cost_note,
				"witnesses": wit,
				"spread": ["huaiyin_market", "huaiyin_shop_interior"],
				"summary": "向罗婆婆实秤交付 %d 份干爽净药，得银 %d 两%s；百工药肆兰姑与集市荆嫂均记下这份实在。" % [c.clean, pay, "并赠云谷草药散一包" if full else ""],
				"feedback_ref": "journal:herb_weigh"
			})
			AudioManager.play_sfx("loot")
			GameState.save_story_checkpoint()
			var knot_note := "袋口还系着陶青的验货草结，叫人放心。" if bool(st.get("inspected", false)) else ""
			var bonus_note := "三份满秤，再塞你一包我自配的云谷草药散路上防身。" if full else ""
			if hud != null:
				hud.show_toast("净药过秤得 %d 两%s（现余 %d 两）。" % [pay, "、云谷草药散 ×1" if full else "", GameState.gold])
			return [{"speaker": "收药的罗婆婆", "text": "叶干根实，一股清香！%s这是 %d 两现银，拿好。%s回头我把这批好药送进百工药肆，兰姑准高兴。" % [knot_note, pay, bonus_note]}]

		"herb_cheat":
			var c := counts()
			if status() != "" or c.total < 2 or c.damp <= 0:
				return []
			if GameState.claimed_rewards.has(PAY_REWARD_ID):
				return []
			if not GameState.claim_reward_once(PAY_REWARD_ID, {"gold": ATONE_FEE}):
				return []
			var st := _mutable()
			st.known = true
			st.status = "cheated"
			Ledger.record({
				"event_id": "huaiyin.herb_weigh.cheated",
				"quest_id": "herb_weigh",
				"actor": "weigher",
				"place": "huaiyin_town",
				"outcome": "cheated",
				"polarity": "negative",
				"cost": "以湿草掺次蒙混罗婆婆，百工药肆退货失信",
				"witnesses": ["weigher", "herbalist"],
				"spread": ["huaiyin_market", "huaiyin_shop_interior"],
				"summary": "趁阴天将潮杂草药压底卖给罗婆婆得十八两，旋即被百工药肆兰姑查出潮霉退回。",
				"feedback_ref": "journal:herb_weigh"
			})
			AudioManager.play_sfx("step_wood_3")
			GameState.save_story_checkpoint()
			if hud != null:
				hud.show_toast("蒙混交货得 18 两，但潮药恐难过药铺关口。")
			return [
				DialogueBox.player_line("把干叶盖在袋口，罗婆婆摸了摸上层便收进了篓里，付了十八两。"),
				{"speaker": "收药的罗婆婆", "text": "多谢小友。我这就抱去给兰姑入柜，阴天湿气重，可别真捂坏了……"}
			]

		"herb_atone":
			if status() != "cheated":
				return []
			if GameState.gold < ATONE_FEE:
				var msg := "赔还药钱需 %d 两，还差 %d 两，未扣款。" % [ATONE_FEE, ATONE_FEE - GameState.gold]
				if hud != null:
					hud.show_toast(msg)
				return [{"speaker": "收药的罗婆婆", "text": msg}]
			GameState.gold -= ATONE_FEE
			var st := _mutable()
			st.status = "atoned"
			Ledger.record({
				"event_id": "huaiyin.herb_weigh.atoned",
				"quest_id": "herb_weigh",
				"actor": "weigher",
				"place": "huaiyin_town",
				"outcome": "atoned",
				"polarity": "mixed",
				"cost": "自掏 18 两赔还潮药损失",
				"witnesses": ["weigher"],
				"spread": ["huaiyin_market", "huaiyin_shop_interior"],
				"summary": "向罗婆婆赔还十八两潮药款并当面致歉，挽回些许颜面但旧事仍在账中。",
				"feedback_ref": "journal:herb_weigh"
			})
			AudioManager.play_sfx("item")
			GameState.save_story_checkpoint()
			if hud != null:
				hud.show_toast("赔还罗婆婆 %d 两致歉（余 %d 两）。" % [ATONE_FEE, GameState.gold])
			return [{"speaker": "收药的罗婆婆", "text": "肯回头把这十八两还上，算你还有点良心。这茬药铺已退了，往后切记莫再拿潮货哄人。"}]

		"herb_langu_brew":
			if not can_langu_brew():
				return []
			if GameState.gold < BREW_FEE:
				var msg := "代煎药材工费需 %d 两，还差 %d 两，未扣款。" % [BREW_FEE, BREW_FEE - GameState.gold]
				if hud != null:
					hud.show_toast(msg)
				return [{"speaker": "拣药人 · 兰姑", "text": msg}]
			if not GameState.claim_reward_once(BREW_REWARD_ID, {"item": "cloud_valley_herbs", "item_count": 1}):
				return []
			GameState.gold -= BREW_FEE
			AudioManager.play_sfx("loot")
			GameState.save_story_checkpoint()
			if hud != null:
				hud.show_toast("兰姑代煎【云谷草药散】×1（实付 %d 两，余 %d 两）。" % [BREW_FEE, GameState.gold])
			return [{"speaker": "拣药人 · 兰姑", "text": "拿你送来的那批净药煎了一包云谷草药散，只收 %d 两药纸火钱。留着救急用吧。" % BREW_FEE}]
	return []

static func journal() -> Dictionary:
	if not is_active():
		return {}
	var st := _raw()
	var cur := status()
	var c := counts()
	var reason := "罗婆婆在药肆前收镇上新采的干爽净药（井畔艾叶、南墙茯苓、东坡苏穗）。"
	var target := ""
	var reward := "交付 2 份净药得 24 两，3 份满秤得 36 两与云谷草药散 ×1，并影响集市与药肆回访。"
	var jstate := "current"
	match cur:
		"honest":
			jstate = "done"
			var n := int(st.get("delivered_clean", 2))
			target = "已向罗婆婆交付 %d 份净药，荆嫂与百工药肆兰姑均记下这份实在。" % n
			reward = "已得：%d 两%s；集市与药肆记得这批净药。" % [36 if n >= 3 else 24, "与云谷草药散 ×1" if n >= 3 else ""]
			if GameState.claimed_rewards.has(BREW_REWARD_ID):
				reward += " 兰姑已代煎一包，实付 15 两。"
		"cheated":
			jstate = "failed"
			target = "以潮杂草药蒙混过秤，被百工药肆退回。罗婆婆不再收药，仍可携 18 两前去赔款致歉。"
			reward = "已得 18 两但失信于集市与药肆（可赔还 18 两补救，原失策记录保留）。"
		"atoned":
			jstate = "done"
			target = "已向罗婆婆赔还十八两致歉，此事了结，但集市与药肆仍留有前事之鉴。"
			reward = "已赔还 18 两挽回基本往来，无净药代煎优惠。"
		_:
			if not st.get("known", false):
				reason = "在槐荫街巷采了些草药。"
				target = "袋中现有%s。打听镇上哪儿收药。" % bundle_summary()
				reward = "还没问到收价。"
			elif bool(st.get("rejected", false)) and c.damp > 0:
				if c.clean >= 2:
					target = "暂缓重拣：袋中含 %d 份潮杂草药被罗婆婆退回，可直接挑净交付 %d 份净药（24 两），或请东头陶青晾拣凑齐 3 份满秤（36 两）。" % [c.damp, c.clean]
				else:
					target = "暂缓重拣：袋中含 %d 份潮杂草药被罗婆婆退回，可请东头陶青晾拣（4 两或免费阴晾试手）或另采净叶凑满两份，也可暂放。" % c.damp
			elif c.total >= 2 and c.damp == 0:
				target = "已备 %d 份净药，可赴药肆门前交给罗婆婆过秤%s。" % [c.clean, "（凑齐 3 份可满秤）" if c.clean < 3 else ""]
			elif c.clean >= 2 and c.damp > 0:
				target = "袋中现有 %s；可直接找罗婆婆挑出潮草交 %d 份净药（24 两），或先请东头陶青晒拣凑满 3 份。" % [bundle_summary(), c.clean]
			elif c.damp > 0:
				target = "袋中现有 %s；怕被秤摊退货可先找东头陶青验看晾拣。" % bundle_summary()
			else:
				target = "目前已采 %s；需备齐至少两份净药带往药肆门前过秤。" % bundle_summary()
	return {
		"title": "草木入秤",
		"category": "side",
		"category_label": "支线",
		"reason": reason,
		"target": target,
		"reward": reward,
		"state": jstate,
		"ledger": Ledger.for_quest("herb_weigh")
	}
