extends RefCounted

# Huaiyin Living Profession Loop B: 「残账对单 · 车脚核票」
# - Clues & document cross-examination anchored on Scribe Zhao Weng + 3 freight workers
#   (grain clerk Man Dou, east-road porter Zhuang Qi, wheelwright Yan Wu)
# - Distinct from herb foraging, potter stamp, ford snare, red-thread letter, night soup, and forge honing
# - Supports reverse-order testimony collection, wrong-guess logical feedback + retry, postpone,
#   deliberate sloppy sign-off (negative BehaviorLedger), and silver mending without erasing the ledger
# - Coexists cleanly with post-rescue Red-Thread Letter (huaiyin_letter.gd) at Zhao Weng's desk

const KEY := "huaiyin_ledger_audit"
const REWARD_ID := "huaiyin_ledger_audit_pay"
const PAYOUT := 20
const MEND_FEE := 6

const Ledger := preload("res://scripts/systems/behavior_ledger.gd")

static func _raw() -> Dictionary:
	var st = GameState.world_flags.get(KEY, {})
	return st if typeof(st) == TYPE_DICTIONARY else {}

static func _mutable() -> Dictionary:
	var st := _raw()
	if st.is_empty():
		st = {"started": false, "clues": {}, "step": 0, "mistakes": 0, "status": ""}
		GameState.world_flags[KEY] = st
	if not st.has("clues") or typeof(st["clues"]) != TYPE_DICTIONARY:
		st["clues"] = {}
	return st

static func status() -> String:
	return String(_raw().get("status", ""))

static func is_started() -> bool:
	return bool(_raw().get("started", false))

static func has_clue(who: String) -> bool:
	return bool(_raw().get("clues", {}).get(who, false))

static func clue_count() -> int:
	var c := 0
	for who in ["mill", "porter", "axle"]:
		if has_clue(who):
			c += 1
	return c

static func is_visible_in_journal() -> bool:
	var st := _raw()
	return not st.is_empty() and (is_started() or status() != "")

static func note_testimony(who: String) -> void:
	if who not in ["mill", "porter", "axle"] or status() != "":
		return
	var st := _mutable()
	if not bool(st.clues.get(who, false)):
		st.clues[who] = true
		GameState.save_story_checkpoint()

static func testimony_choice(who: String) -> Dictionary:
	if status() != "":
		return {}
	match who:
		"mill":
			var tag := "【核单】" if is_started() else ""
			var mark := "（已核实）" if has_clue("mill") else ""
			return {"id": "audit_ask_mill", "label": "%s问南路药车实发了几袋粮%s" % [tag, mark]}
		"porter":
			var tag := "【核单】" if is_started() else ""
			var mark := "（已核实）" if has_clue("porter") else ""
			return {"id": "audit_ask_porter", "label": "%s问东路这批柴桑货可付过船钱%s" % [tag, mark]}
		"axle":
			var tag := "【核单】" if is_started() else ""
			var mark := "（已核实）" if has_clue("axle") else ""
			return {"id": "audit_ask_axle", "label": "%s问前日修南路货车实收了几两%s" % [tag, mark]}
	return {}

static func append_writer_choices(choices: Array) -> void:
	var cur := status()
	if cur == "":
		if not is_started():
			choices.push_front({"id": "audit_open", "label": "【支线】看案头那页淋湿的南路车脚回单（核账得 20 两与商情）", "style": "jade"})
		else:
			choices.push_front({"id": "audit_review", "label": "【对账勘误】对照核来的证词指认晕墨回单（已核 %d/3 处）" % clue_count(), "style": "jade"})
	elif cur == "sloppy":
		choices.push_front({"id": "audit_mend", "label": "【补平错账】自出 %d 两替庄七补清错记的船钱致歉（现有 %d 两）" % [MEND_FEE, GameState.gold], "style": "crimson"})
	elif cur == "verified":
		choices.insert(maxi(0, choices.size() - 1), {"id": "audit_revisit", "label": "问起前日核清的那页车脚回单"})
	elif cur == "mended":
		choices.insert(maxi(0, choices.size() - 1), {"id": "audit_revisit", "label": "问起补平错账后的动静"})

static func porter_feedback() -> String:
	if Ledger.npc_knows("porter", "huaiyin.ledger_audit.verified"):
		return "多亏你替我在赵翁案前核清那六两虚船钱，货主爽快结清了脚钱，连北路许昌兵书、南阳新茶同南路四城实价我都托赵翁替你抄齐了。"
	if Ledger.npc_knows("porter", "huaiyin.ledger_audit.mended"):
		return "你自掏六两把那笔虚船钱补平了，货主也没再念叨。下回对账可别嫌跑腿烦。"
	if Ledger.npc_knows("porter", "huaiyin.ledger_audit.sloppy"):
		return "赵翁那边草草按全额勾了单，货主反倒怪我们多报了六两没开船的船钱。唉，眼下真没心思聊行情。"
	return ""

static func mill_feedback() -> String:
	if Ledger.npc_knows("mill", "huaiyin.ledger_audit.verified"):
		return "赵翁把新抄的清白回单送来粮行了，三袋粟、两袋黍一数不差，往后查账还找你。"
	if Ledger.npc_knows("mill", "huaiyin.ledger_audit.mended"):
		return "听庄七说你补清了那六两错账。肯认账就好，不过往后我还是自己多摸两遍绳结稳妥。"
	if Ledger.npc_knows("mill", "huaiyin.ledger_audit.sloppy"):
		return "那张淋湿的回单没核清就勾了销，害得我和庄七平白挨了货主一顿查问。往后不敢再托外人代核单子了。"
	return ""

static func axle_feedback() -> String:
	if Ledger.npc_knows("axle", "huaiyin.ledger_audit.verified"):
		return "听赵翁说你查出那十两换轴账是串行了——我就说嘛，前日只补了两枚车钉收四两，哪敢多要一文钱。"
	return ""

static func _bill_overview() -> String:
	var lines: Array[String] = [
		"晕墨回单上列着四笔垫款：①「五袋粟黍押脚 2 两」；②「过渡船钱 6 两」；③「车钉修补 4 两」；④「换整根车轴 10 两」。",
		"已实地核实（%d/3）：" % clue_count()
	]
	if has_clue("mill"):
		lines.append("· 满斗：确发单扣粟 3 袋、双扣黍 2 袋（共 5 袋），押脚 2 两无误。")
	else:
		lines.append("· 满斗（粮行）：尚未核对袋数。")
	if has_clue("porter"):
		lines.append("· 庄七（东路）：回单那天停渡，药箱未装船过河。")
	else:
		lines.append("· 庄七（东路货堆）：尚未核对装船与船钱。")
	if has_clue("axle"):
		lines.append("· 阎五（车棚）：只替南路货车补了两枚车钉收 4 两，并未换整轴。")
	else:
		lines.append("· 阎五（车棚）：尚未核对修车工钱。")
	return "\n".join(lines)

static func _step1_dialogue() -> Array:
	var choices: Array = [
		{"id": "audit_step1_grain", "label": "指出「五袋粟黍押脚 2 两」是虚账"},
		{"id": "audit_step1_boat", "label": "指出「过渡船钱 6 两」是虚账"},
		{"id": "audit_step1_pins", "label": "指出「车钉修补 4 两」是虚账"},
		{"id": "audit_sloppy", "label": "【草率结单】不必细查，照原单全额勾销结账（有失信风险）", "style": "crimson"},
		{"id": "audit_leave", "label": "先暂缓，再去街上找人核实"}
	]
	return [{
		"speaker": "代笔人 · 赵翁",
		"text": _bill_overview() + "\n先看第一处：对照核来的实情，哪一笔垫款压根还没发生过？",
		"choices": choices
	}]

static func _step2_dialogue() -> Array:
	var choices: Array = [
		{"id": "audit_step2_pins", "label": "指出「车钉修补 4 两」系串行错抄"},
		{"id": "audit_step2_axle", "label": "指出「换整根车轴 10 两」系串行错抄"},
		{"id": "audit_sloppy", "label": "【草率结单】后半页算了，其余照单勾销（有失信风险）", "style": "crimson"},
		{"id": "audit_leave", "label": "先暂缓，回头再定"}
	]
	return [{
		"speaker": "代笔人 · 赵翁",
		"text": _bill_overview() + "\n第一处「过渡船钱 6 两」已凭庄七证词划去。再看修车那两行：哪一笔是把别车旧账串抄进来的？",
		"choices": choices
	}]

static func _record_four_city_quotes() -> void:
	# Record genuine 4-city master freight quotes (Huaiyin, Chaisang, Xuchang, Nanyang)
	# covering all 4 regional specialties' buy & prime-destination sell prices.
	TradeSystem.remember_quote(GameState, "huaiyin", "trade_runan_herbs", true)
	TradeSystem.remember_quote(GameState, "chaisang", "trade_runan_herbs", false)
	TradeSystem.remember_quote(GameState, "chaisang", "trade_chaisang_saltfish", true)
	TradeSystem.remember_quote(GameState, "huaiyin", "trade_chaisang_saltfish", false)
	TradeSystem.remember_quote(GameState, "xuchang", "trade_xuchang_scrolls", true)
	TradeSystem.remember_quote(GameState, "nanyang", "trade_xuchang_scrolls", false)
	TradeSystem.remember_quote(GameState, "nanyang", "trade_nanyang_tea", true)
	TradeSystem.remember_quote(GameState, "xuchang", "trade_nanyang_tea", false)

static func choose(choice_id: String, hud: Node = null) -> Array:
	if choice_id == "audit_leave":
		return []
	match choice_id:
		"audit_ask_mill":
			note_testimony("mill")
			return [
				DialogueBox.player_line("满斗，前几日发往南路那车，实打实装了几袋粮？"),
				{"speaker": "粮行伙计 · 满斗", "text": "我摸着绳结装的，错不了：三袋单扣粟，两袋双扣黍，一共五袋。押脚钱照规矩收了两两，多的一个子也没加。"}
			]
		"audit_ask_porter":
			note_testimony("porter")
			return [
				DialogueBox.player_line("庄七，你东路那批往柴桑的药箱，账上可付过过渡船钱？"),
				{"speaker": "脚夫 · 庄七", "text": "你问回单上那天？那天还停着渡，药箱在东路晾了一整天，连船板都没沾过。谁写六两过渡钱，那就是没发船先瞎抄！"}
			]
		"audit_ask_axle":
			note_testimony("axle")
			return [
				DialogueBox.player_line("阎五，前日南路那辆货车在你这儿修的什么，收了多少工钱？"),
				{"speaker": "修车的阎五", "text": "就车辕松了两枚车钉，我替他砸紧补了两枚新钉，实收四两。换整根车轴要十两那是另一辆老粮车的旧账，可别串到这单子上头！"}
			]
		"audit_open":
			if status() != "":
				return []
			var st := _mutable()
			st.started = true
			GameState.save_story_checkpoint()
			var intro := "昨夜一场急雨，把南路发往柴桑的一页车脚垫款回单洇花了。货主催着结账，可我瞅着总账多了不少。老朽走不开书案，烦请少侠去向粮行满斗、东路脚夫庄七和车棚阎五核清实数，再回来指认错账。"
			if clue_count() > 0:
				intro += "（你先前在街上打听到的 %d 处车脚实情，正好派上用场。）" % clue_count()
			return [{
				"speaker": "代笔人 · 赵翁",
				"text": intro,
				"choices": [
					{"id": "audit_review", "label": "现在就摊开晕墨回单细看", "style": "jade"},
					{"id": "audit_leave", "label": "我先去街上找他们核对再来"}
				]
			}]
		"audit_review":
			if status() != "":
				return []
			var st := _mutable()
			st.started = true
			if int(st.get("step", 0)) >= 1:
				return _step2_dialogue()
			return _step1_dialogue()
		"audit_step1_pins", "audit_step1_grain":
			if status() != "":
				return []
			var st := _mutable()
			st.mistakes = int(st.get("mistakes", 0)) + 1
			GameState.save_story_checkpoint()
			var hint := "车钉这笔账须先去车棚向阎五核清实收工钱，也别忘了去东路货堆问问庄七到底发没发船，莫凭空猜。" if choice_id == "audit_step1_pins" else "粮袋押脚这笔须先去粮行找满斗对清绳结袋数，再去东路货堆问问庄七，核明哪笔压根没花出去再回来指。"
			return [{"speaker": "代笔人 · 赵翁", "text": hint, "choices": [
				{"id": "audit_review", "label": "再看一遍回单重指"},
				{"id": "audit_leave", "label": "先去街上核实再回来"}
			]}]
		"audit_step1_boat":
			if status() != "":
				return []
			if not has_clue("porter"):
				var st_un := _mutable()
				st_un.started = true
				GameState.save_story_checkpoint()
				return [{"speaker": "代笔人 · 赵翁", "text": "你疑心「过渡船钱 6 两」是虚账，可咱们还没去东路货堆找庄七当面核过这批药箱装没装船。口说无凭，货主断不会认这笔划账——先去东路问清庄七再回来画押吧。", "choices": [
					{"id": "audit_leave", "label": "有道理，先去东路找庄七核实"},
					{"id": "audit_review", "label": "再看看回单"}
				]}]
			var st := _mutable()
			st.started = true
			st.step = 1
			GameState.save_story_checkpoint()
			return _step2_dialogue()
		"audit_step2_pins":
			if status() != "":
				return []
			var st := _mutable()
			st.mistakes = int(st.get("mistakes", 0)) + 1
			GameState.save_story_checkpoint()
			return [{"speaker": "代笔人 · 赵翁", "text": "修车这两行一真一串，先去车棚问清阎五前日究竟补了什么、收了多少工钱，再来指认错账。", "choices": [
				{"id": "audit_review", "label": "重指修车那笔错账"},
				{"id": "audit_leave", "label": "先去问问阎五"}
			]}]
		"audit_step2_axle":
			if status() != "" or int(_raw().get("step", 0)) < 1:
				return []
			if not has_clue("axle"):
				return [{"speaker": "代笔人 · 赵翁", "text": "你疑心「换整根车轴 10 两」是串行错抄，可车棚阎五还没亲口对过前日究竟修的什么、实收几两。没车匠亲口作证，老朽不敢落笔划去这十两——先去车棚问清阎五吧。", "choices": [
					{"id": "audit_leave", "label": "好，先去车棚找阎五核实"},
					{"id": "audit_review", "label": "再看看回单"}
				]}]
			if not has_clue("mill"):
				return [{"speaker": "代笔人 · 赵翁", "text": "船钱与换轴两处错账虽有庄七、阎五作证，可头一行「五袋粟黍押脚 2 两」还没向粮行满斗核对实发袋数。重抄清白回单得替三家作保，三处证词齐备才能结单领礼——问过满斗再来画押吧。", "choices": [
					{"id": "audit_leave", "label": "好，去粮行找满斗核完袋数就回"},
					{"id": "audit_review", "label": "再看看回单"}
				]}]
			if not has_clue("porter"):
				return [{"speaker": "代笔人 · 赵翁", "text": "还缺东路脚夫庄七关于船钱的实证，核齐后再来结单。", "choices": [
					{"id": "audit_leave", "label": "先去东路找庄七"}
				]}]
			if GameState.claimed_rewards.has(REWARD_ID):
				return []
			if not GameState.claim_reward_once(REWARD_ID, {"gold": PAYOUT}):
				return []
			var st := _mutable()
			st.step = 2
			st.status = "verified"
			_record_four_city_quotes()
			Ledger.record({
				"event_id": "huaiyin.ledger_audit.verified",
				"quest_id": "ledger_audit",
				"actor": "writer",
				"place": "huaiyin_town",
				"outcome": "verified",
				"polarity": "positive",
				"cost": "",
				"witnesses": ["writer", "porter", "mill", "axle"],
				"spread": ["huaiyin_east_road", "huaiyin_grain_depot", "huaiyin_cart_shed"],
				"summary": "核清南路车脚回单：删去未发船的六两船钱与串行十两换轴账，替赵翁、庄七、满斗与阎五洗清错账。",
				"feedback_ref": "journal:ledger_audit"
			})
			AudioManager.play_sfx("loot")
			GameState.save_story_checkpoint()
			if hud != null:
				hud.show_toast("核清南路回单！得车脚谢礼 %d 两，槐荫/柴桑/许昌/南阳四城实价已记入行商志。" % PAYOUT)
			return [
				{"speaker": "代笔人 · 赵翁", "text": "三处证词严丝合缝！划去未发船的六两船钱与串行的十两换轴账，实付只余押脚二两、车钉四两，账面干干净净。"},
				{"speaker": "代笔人 · 赵翁", "text": "货主与庄七、满斗凑了 %d 两脚程谢礼托我转交，还把南北货栈的完整四城实价（槐荫茯苓、柴桑银鱼、许昌兵书、南阳毛尖）全抄给了你（已记入「任务 → 行商志」）。回头路过东路货堆和粮行，他们定还惦记着致谢。" % PAYOUT}
			]
		"audit_sloppy":
			if status() != "":
				return []
			var st := _mutable()
			st.started = true
			st.status = "sloppy"
			Ledger.record({
				"event_id": "huaiyin.ledger_audit.sloppy",
				"quest_id": "ledger_audit",
				"actor": "writer",
				"place": "huaiyin_town",
				"outcome": "sloppy",
				"polarity": "negative",
				"cost": "草率勾销虚账，令庄七与满斗背上六两错账埋怨",
				"witnesses": ["writer", "porter", "mill"],
				"spread": ["huaiyin_east_road", "huaiyin_grain_depot"],
				"summary": "未核清晕墨回单便草草按全额勾销，害得脚夫庄七与满斗被货主追问六两虚船钱。",
				"feedback_ref": "journal:ledger_audit"
			})
			AudioManager.play_sfx("step_wood_3")
			GameState.save_story_checkpoint()
			if hud != null:
				hud.show_toast("草草勾销了回单，错账牵连了东路庄七与粮行满斗。")
			return [{"speaker": "代笔人 · 赵翁", "text": "唉……照全额画押虽省事，可货主回头见着货箱还晾在东路，少不得怪庄七和满斗虚报船钱。老朽这支笔，今天算写愧了。"}]
		"audit_mend":
			if status() != "sloppy":
				return []
			if GameState.gold < MEND_FEE:
				var msg := "补平六两错账还差 %d 两，未扣款。" % (MEND_FEE - GameState.gold)
				if hud != null:
					hud.show_toast(msg)
				return [{"speaker": "代笔人 · 赵翁", "text": msg}]
			GameState.gold -= MEND_FEE
			var st := _mutable()
			st.status = "mended"
			Ledger.record({
				"event_id": "huaiyin.ledger_audit.mended",
				"quest_id": "ledger_audit",
				"actor": "writer",
				"place": "huaiyin_town",
				"outcome": "mended",
				"polarity": "mixed",
				"cost": "自出 6 两替庄七补平虚记船钱",
				"witnesses": ["writer", "porter"],
				"spread": ["huaiyin_east_road", "huaiyin_grain_depot"],
				"summary": "自出六两替脚夫庄七补平草率结单留下的船钱差额，平息货主误会。",
				"feedback_ref": "journal:ledger_audit"
			})
			AudioManager.play_sfx("item")
			GameState.save_story_checkpoint()
			if hud != null:
				hud.show_toast("自出 %d 两补平错账（余 %d 两）。" % [MEND_FEE, GameState.gold])
			return [{"speaker": "代笔人 · 赵翁", "text": "肯替庄七把这六两虚账补平，算是有担当。我去把重写的回单送给货主，前事虽留账，大伙儿心里能舒坦些。"}]
		"audit_revisit":
			if status() == "verified":
				return [{"speaker": "代笔人 · 赵翁", "text": "那页重抄的回单货主已画押收讫。庄七、满斗和阎五见着你，怕是要多夸两句。"}]
			if status() == "mended":
				return [{"speaker": "代笔人 · 赵翁", "text": "六两差额已补给货主，庄七也消了气。往后提笔签字，总要先看清墨迹。"}]
	return []

static func journal() -> Dictionary:
	if not is_visible_in_journal():
		return {}
	var st := _raw()
	var cur := status()
	var reason := "赵翁案头一页南路车脚回单被雨洇花，须向粮行满斗、东路庄七、车棚阎五核清实数。"
	var target := ""
	var reward := "查清车脚垫款的实数，给货主一个交代。"
	var jstate := "current"
	match cur:
		"verified":
			jstate = "done"
			target = "已核去未发船的六两船钱与串行十两换轴账，四家账目两清。"
			reward = "已得：纹银 20 两、四城实价已录行商志，赵翁与三位车脚回访留记。"
		"sloppy":
			jstate = "failed"
			target = "未核清便草率勾销，令庄七与满斗背上六两虚船钱埋怨。可携 6 两回找赵翁补平差额致歉。"
			reward = "草率结单无谢礼且损车脚信任（可出 6 两补平，原失策记录保留）。"
		"mended":
			jstate = "done"
			target = "已自出六两补平错账并向庄七、赵翁致歉，前事仍留行迹账。"
			reward = "已补平 6 两恢复庄七商情问答，无额外谢礼。"
		_:
			var missing: Array[String] = []
			if not has_clue("mill"): missing.append("粮行满斗")
			if not has_clue("porter"): missing.append("东路庄七")
			if not has_clue("axle"): missing.append("车棚阎五")
			var retry_note := "（此前指错 %d 次，可继续核查重指）" % int(st.get("mistakes", 0)) if int(st.get("mistakes", 0)) > 0 else ""
			if int(st.get("step", 0)) >= 1:
				target = "已划去六两虚船钱，余下修车两笔待核。%s" % retry_note
			elif missing.is_empty():
				target = "三处车脚证词俱全，回西巷书案找赵翁对账指疑。%s" % retry_note
			else:
				target = "已核 %d/3 处（尚可去问：%s），随时可回赵翁书案核单或暂缓。%s" % [clue_count(), "、".join(missing), retry_note]
			if has_clue("mill"): target += " 满斗说三粟两黍。"
			if has_clue("porter"): target += " 庄七说当日停渡。"
			if has_clue("axle"): target += " 阎五说只补车钉，收四两。"
	return {
		"title": "残账对单",
		"category": "side",
		"category_label": "支线",
		"reason": reason,
		"target": target,
		"reward": reward,
		"state": jstate,
		"ledger": Ledger.for_quest("ledger_audit")
	}
