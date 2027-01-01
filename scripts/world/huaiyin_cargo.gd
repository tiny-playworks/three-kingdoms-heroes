extends RefCounted

# Only actual work goes in the ledger. Reading the two hotspots is free.
const Ledger := preload("res://scripts/systems/behavior_ledger.gd")
const LESSON := "huaiyin.cargo.lesson"
const JAM := "huaiyin.cargo.jammed"
const BRACE := "huaiyin.cargo.braced"
const AIR := "huaiyin.cargo.vented"
const SHIP := "huaiyin.cargo.lashed"
const LATER := {"id":"cargo_leave", "label":"先放着，回头再说"}
const PORTER := "脚夫 · 庄七"
const BOATMAN := "老船户 · 申叔"

static func finished() -> bool:
	return Ledger.has_event(AIR) or Ledger.has_event(SHIP)

static func trusted() -> bool:
	return not Ledger.npc_knows("porter", "huaiyin.ledger_audit.sloppy") or Ledger.npc_knows("porter", "huaiyin.ledger_audit.mended")

static func _record(id: String, note: String, cost := "") -> void:
	var lesson := id == LESSON
	var actor := "rope" if lesson else ("ferryman" if id == SHIP else "porter")
	Ledger.record({
		"event_id":id, "quest_id":"cargo", "actor":actor, "place":"huaiyin_town",
		"outcome":id.get_slice(".", 2), "summary":note, "cost":cost,
		"polarity":"negative" if id == JAM else ("mixed" if id in [AIR, SHIP] else "neutral"),
		"witnesses":["rope"] if lesson else ["porter", "ferryman"], "spread":[],
		"feedback_ref":"cargo_coil" if not lesson else "rope"
	})
	GameState.save_story_checkpoint()

static func teach() -> Array:
	var learned := Ledger.npc_knows("rope", LESSON)
	var words := "你那一下已经会了。绳子湿了，记得先卸劲，再找短头。" if learned else "你要解结，我偏要你先按住箱子。来，拿我手边这捆货试试？"
	if GameState.quest_stage >= 3:
		words = "禾儿托我补旧绳，正好还剩一截。" + words
	if learned:
		return [{"speaker":"结绳人 · 阿榆","text":words}]
	var choices := [{"id":"cargo_lesson","label":"跟着阿榆试一回，掌根压住绳圈"}, LATER]
	return [{"speaker":"结绳人 · 阿榆","text":words,"choices":choices}]

static func inspect(coil: bool) -> Array:
	if GameState.quest_stage < 4:
		var why := "船还停着，箱沿洇了一线湿痕。" if GameState.quest_stage < 3 else "粮车刚回，装货的人还在等街口点名。"
		return [DialogueBox.player_line(why + "一端绷在箱盖上，另一端盘在桩脚。")]
	if finished():
		return [DialogueBox.player_line("箱边留了活扣，短头垂下来，药香从缝里透出来。" if Ledger.has_event(AIR) else "十字绳紧紧箍住箱盖，等着起运。")]
	if Ledger.has_event(BRACE):
		if not coil:
			return [DialogueBox.player_line("小木片撑住了盖沿。桩脚的绳圈已经松了，去那边收尾。")]
		var warning := "" if trusted() else "庄七还在等旧账补平，暂不肯拆卖。"
		return [{"speaker":"{player_name}","text":"短头一抽，庄七就能留箱拆卖。长头收紧，申叔赶得上头水，腾手收货。只能帮一头。" + warning,
			"choices":[{"id":"cargo_air","label":"抽短头留活扣，庄七在此卖茯苓"},
				{"id":"cargo_ship","label":"收长头打十字，申叔在此收商货"}, LATER]}]
	if not coil:
		return [{"speaker":"{player_name}","text":"盖边夹着一片小木头。箱子一晃，绳子也跟着一松。庄七想给药透气，老船户却催着捆货。",
			"choices":[{"id":"cargo_brace","label":"按低箱盖，把木片垫进绳下"}, LATER]}]
	var choices := []
	if Ledger.has_event(LESSON):
		choices.append({"id":"cargo_palm","label":"照阿榆的手法，掌根卸劲再塞垫片"})
	if not Ledger.has_event(JAM):
		choices.append({"id":"cargo_pull","label":"握住绳头，用力往外拽"})
	choices.append(LATER)
	var line := "庄七想晾药，老船户想赶水。桩脚这圈绳绷得直响，左边箱沿的木片一颤一颤。" if not Ledger.has_event(JAM) else "越扯越死。得从左手边的箱盖卸劲。"
	return [{"speaker":"{player_name}","text":line,"choices":choices}]

static func porter_line() -> String:
	if Ledger.npc_knows("porter", AIR):
		return "你留的活扣真好使。药铺托我在这儿拆卖茯苓，跟铺里算同一批。" if trusted() else "箱子虽松了口，旧账没补清，我可不敢给你拆货。"
	if Ledger.npc_knows("porter", SHIP):
		return "这口箱扎紧了，就不拆了。带了货？申叔在桩边收。"
	if Ledger.npc_knows("porter", BRACE):
		return "木片顶住了，桩下的短绳头留给我，我好拆零。"
	if Ledger.npc_knows("porter", JAM):
		return "别拽！先压住箱盖，给它腾一指宽。"
	return "箱里那层茯苓快闷坏啦。你瞧瞧箱盖，能不能给我松个口？"

static func boatman(news: String) -> Array:
	var words := "庄七怕闷药，我怕误了水。你看桩脚那盘绳，得留长头给我收紧。"
	var choices := []
	if Ledger.npc_knows("ferryman", SHIP):
		words = "好个十字扣！赶得上头水，回头船的生意我也接。随身商货照镇上的价收。"
		choices.append({"id":"cargo_offer","label":"摊开行囊，问随身商货的收价"})
	elif Ledger.npc_knows("ferryman", AIR):
		words = "这趟先让庄七散散药气，我得等下一水。收货的事还得进铺去。"
	elif Ledger.npc_knows("ferryman", BRACE):
		words = "绳圈松了。替我把长头绕过箱底，头水还来得及。"
	elif Ledger.npc_knows("ferryman", JAM):
		words = "停手，绷着劲硬扯可要勒伤手。听庄七的，先去箱边看看。"
	choices.append({"id":"cargo_leave","label":"不耽误你了"})
	return [{"speaker":BOATMAN,"text":news + words,"choices":choices}]

static func _offers() -> Array:
	var choices := []
	for id in TradeSystem.GOODS:
		if GameState.get_item_count(id) <= 0:
			continue
		var price := TradeSystem.get_sell_price(GameState, "huaiyin", id)
		TradeSystem.remember_quote(GameState,"huaiyin",id,false)
		var good: Dictionary = TradeSystem.GOODS[id]
		var diff := price - int(good.buy_price)
		choices.append({"id":"cargo_sell_" + id, "label":"售%s ×1 · %d 两（%s%d 两）" % [good.name, price, "赚" if diff >= 0 else "亏", absi(diff)]})
	var words := "只收商货。你包里没有，下回带了再来。" if choices.is_empty() else "一份一份收。先听清价，再交货。"
	choices.append(LATER)
	return [{"speaker":BOATMAN,"text":words,"choices":choices}]

static func choose(id: String) -> Array:
	if id == "cargo_lesson" and GameState.has_met("rope") and not Ledger.has_event(LESSON):
		_record(LESSON, "跟粮棚的阿榆试过压绳卸劲，松结前先托住分量。")
		return [{"speaker":"结绳人 · 阿榆","text":"对喽！掌根顶回半寸，木片一垫，手就空出来了。短头一抽能解，长头绕回来还能捆。"}]
	if GameState.quest_stage < 4 or id == "cargo_leave":
		return []
	if finished():
		var deal := {}
		if id == "cargo_buy" and Ledger.npc_knows("porter", AIR) and trusted():
			deal = TradeSystem.buy_local_good(GameState, "huaiyin")
			if deal.ok:
				TradeSystem.remember_quote(GameState,"huaiyin","trade_runan_herbs",true)
		elif Ledger.npc_knows("ferryman", SHIP):
			if id == "cargo_offer":
				return _offers()
			if id.begins_with("cargo_sell_"):
				deal = TradeSystem.sell_good(GameState, "huaiyin", id.trim_prefix("cargo_sell_"))
		if deal.is_empty():
			return []
		if deal.ok:
			AudioManager.play_sfx("item")
			GameState.save_story_checkpoint()
		return [{"speaker":PORTER if id == "cargo_buy" else BOATMAN,"text":deal.toast if deal.ok else deal.reason}]
	if not Ledger.has_event(BRACE):
		if id == "cargo_pull" and not Ledger.has_event(JAM):
			_record(JAM, "在东巷硬拽药箱绳，湿结咬得更死。")
			return [DialogueBox.player_line("麻绳勒进了木头。再拽就要断了。试试从左边的箱盖卸力。")]
		if id == "cargo_brace" or (id == "cargo_palm" and Ledger.has_event(LESSON)):
			_record(BRACE, "照阿榆教的手法在桩脚卸劲垫绳。" if id == "cargo_palm" else "在东巷按下箱盖，垫住了捆药箱的麻绳。")
			return [DialogueBox.player_line("木片卡稳了。右边桩脚的绳圈松了一截，现在可以动它了。")]
	elif id == "cargo_air":
		_record(AIR, "抽出短头，庄七留着活扣给茯苓透气。", "申叔赶不上头水，东巷不收货。")
		return inspect(true)
	elif id == "cargo_ship":
		_record(SHIP, "绕长头扎牢药箱，申叔能赶头水，东巷可收商货。", "整箱候船，庄七不在街上拆卖。")
		return inspect(true)
	return []

static func journal() -> Dictionary:
	if not finished() and not Ledger.has_event(JAM) and not Ledger.has_event(BRACE):
		return {}
	var target := "东巷桩脚的绳结咬死了。看看旁边的箱盖。"
	var service := "庄七要晾药，老船户赶着装船。"
	if Ledger.has_event(AIR):
		target = "留活扣，药箱留在东巷透气。"
		service = "庄七按药铺库存拆卖茯苓，申叔赶不上头水。" if trusted() else "庄七等旧账补平才肯拆卖，申叔赶不上头水。"
	elif Ledger.has_event(SHIP):
		target = "扎紧药箱，赶上头水。"
		service = "申叔按镇价收商货，庄七不拆卖。"
	elif Ledger.has_event(BRACE):
		target = "木片已垫稳，试试箱右边桩脚的绳盘。"
	return {"title":"东巷一绳","category":"side","category_label":"支线","reason":"复渡后，东巷的药箱要重新捆扎。",
		"target":target,"reward":service,"state":"done" if finished() else "current","ledger":Ledger.for_quest("cargo")}
