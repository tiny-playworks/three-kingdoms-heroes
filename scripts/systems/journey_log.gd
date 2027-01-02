extends RefCounted

const Snare := preload("res://scripts/world/ford_snare.gd")
const Stamp := preload("res://scripts/world/potter_stamp.gd")
const Bowl := preload("res://scripts/world/borrowed_bowl.gd")
const Letter := preload("res://scripts/world/huaiyin_letter.gd")
const HerbMarket := preload("res://scripts/world/huaiyin_herb_market.gd")
const LedgerAudit := preload("res://scripts/world/huaiyin_ledger_audit.gd")
const Cargo := preload("res://scripts/world/huaiyin_cargo.gd")
const XuchangForge := preload("res://scripts/world/xuchang_forge_queue.gd")
const ValleyEvents := preload("res://scripts/world/valley_events.gd")
const Ledger := preload("res://scripts/systems/behavior_ledger.gd")

# Project actual journey state with explicit main/side classification and
# truthful, non-spoiler reward statements. Never enumerate unrevealed quests.
static func entries() -> Dictionary:
	var f := GameState.world_flags
	var rewards := GameState.claimed_rewards
	var result := {}
	if f.has("cv_awakened"):
		var aim := "沿东南石灯下山，或到院前向南华问路。"
		var rw := "道长嘱托与出谷行囊（兵器、盘缠、伤药与浑仪残盘）"
		if rewards.has("cv_starter_kit"):
			aim = "循东南石灯出谷。西北可试招，东北可辨药。"
			rw = "已得：青锋游侠剑、纹银 180 两、伤药与浑仪残盘"
		if GameState.prologue_completed:
			aim = "已带着浑仪残盘下山，随时可回云谷。"
		_add(result, "valley", "云谷初醒", "main", "醒来时，展柜和人群都不见了。", aim, rw, GameState.prologue_completed)

	var valley_side := ValleyEvents.journal_entries()
	for vk in valley_side:
		result[vk] = valley_side[vk]

	var stage := GameState.quest_stage
	if stage > 0 or f.get("ford_rescue_pending", false):
		var why := "镇南的粮车被截，赶车人还没回来。一只碗等一个人。"
		if stage >= 3:
			why = "五只空碗，等的是五个赶车人。匪众已经散去。"
		if GameState.has_item("salt_ledger"):
			why += "　密账里的画押和领钱的人对不上。"
		if f.get("ford_rescue_pending", false):
			why = "匪众已退。先安顿车上的人，再让禾儿发车。"
			why += "　清点 %d / 5" % (2 * int(f.has("ford_west")) + 2 * int(f.has("ford_east")))
		var grain_rw := "救回五人并向周伯复命：乡亲筹谢盘缠（220 两）与行路信物；交锋另结算经验、JP 与饰品。"
		if stage >= 4:
			var mode_note := "议和未取战利与战斗成长。" if f.get("ford_peace", false) else "古渡交锋经验、JP 与饰品已另结算。"
			grain_rw = "已得：纹银 220 两、仁 +8、轻身竹符 ×1；" + mode_note
		_add(result, "grain", "古渡护粮", "main", why, "五人和粮车平安归镇，周伯已收到了消息。" if stage >= 4 else GameState.grain_lead(), grain_rw, stage >= 4)

	if (f.has("xu_table") or f.has("xu_model")) and not GameState.has_hero("xu_chu") and stage < 3:
		var aim := "在醉月酒肆前桌，试试怎样挪碗才不会敲响酒盏。"
		if f.has("xu_model"):
			aim = "把稳住短筷的办法告诉醉月酒肆抱锤的汉子。"
		_add(result, "model", "筷下的机关", "side", "长短两根筷子搭在碗沿。", aim, "摸清稳铃之法，可邀许褚按智计赴渡同行。", false)

	var snare := Snare.journal()
	if not snare.is_empty():
		result.snare = snare

	if f.has("bowl_tags"):
		var status: String = f.bowl_tags
		var step: String = {
			"asked": "动手前先查渡头木棚，免得水涨冲走木签。",
			"taken": "五枚木签在身上，等赶车人回镇再交还。",
			"lost": "水漫过渡头木棚，五枚木签被冲走了。",
			"home": "五枚签子对上五只碗，粮行的旧账已销。"
		}[status]
		if status == "lost" and stage >= 4:
			step += "周伯答应亲自去粮行作证。"
		var tag_rw := "核销五位赶车人的粮行旧账（无额外银两，影响周伯与车队回访）。"
		if status == "home":
			tag_rw = "已成：五枚木签核销粮行旧账，车队名声与周伯回访留证。"
		elif status == "lost":
			tag_rw = "木签失落，周伯改以亲赴粮行作证善后。"
		_add(result, "tags", "五碗 · 水边木签", "side", "碗底刻着领粮人的记号，木签是他们交粮的凭据。", step, tag_rw, status == "home", status == "lost")

	if f.has("axle_return"):
		var done: bool = f.axle_return == "home"
		var next := "与许褚同行，去鲁记铁铺找师傅看看旧辕上的刻痕。"
		if f.axle_return == "measured":
			next = "带着鲁师傅的拓样回去找阎五。"
		var axle_rw := "已成：新辕留五道刻痕，旧木截成车楔；全队基础 JP +25，鲁师傅与小石回访留记。" if done else "成楔留痕后获全队基础 JP +25，并留下铁铺与修车行回访变化。"
		_add(result, "axle", "新辕旧痕", "side", "阎五舍不得刨掉赶车人留的五道刻痕。", "新辕留了印记，旧木做了车楔。" if done else next, axle_rw, done)

	if GameState.has_item("perilla_seed") or rewards.has("huaiyin_perilla"):
		var done := rewards.has("huaiyin_perilla")
		var paid := int(f.get("perilla_cost", 6))
		var net := 16 - paid
		var hint := "带这包种子，请东头路牌边的陶青验验。" if not f.has("seed_checked") else "陶青验过了，带给药肆门前的罗婆婆。"
		var seed_rw := "已得：纹银 16 两（本金 %d 两，净利 %d 两），百工药肆兰姑认可辨药眼力。" % [paid, net] if done else "验货交罗婆婆实付纹银 16 两（本金 %d 两，净利 %d 两）。" % [paid, net]
		_add(result, "seed", "一包紫苏子", "side", "罗婆婆怕混进陈种，收货前要认清新旧。", "罗婆婆收下新种，付了十六两。" if done else hint, seed_rw, done)

	var cargo := Cargo.journal()
	if not cargo.is_empty():
		result.cargo = cargo

	var herb_j := HerbMarket.journal()
	if not herb_j.is_empty():
		result.herb_weigh = herb_j

	var audit_j := LedgerAudit.journal()
	if not audit_j.is_empty():
		result.ledger_audit = audit_j

	var xc_forge_j := XuchangForge.journal()
	if not xc_forge_j.is_empty():
		result.xuchang_forge = xc_forge_j

	if Stamp.state() != "":
		result.stamp = Stamp.journal()

	if f.has("huaiyin_potter_guest"):
		var seat: String = f.huaiyin_potter_guest
		var placed := seat in ["table", "mat"]
		var served := placed and stage >= 3 and not f.has("huaiyin_potter_waiting")
		var aim := "问问缪小满，这只碗是谁用的。" if seat == "noticed" else "去正屋替小客人选个座。"
		if placed:
			aim = "留了座，过阵子再来看看。" if not served else "小雀碗里已盛了热粥。"
		var seat_rw := "邻里人情与回访陈设变化（无直接银两）。"
		if Ledger.has_event("huaiyin.potter_stamp.shared_favor"):
			seat_rw = "已成：阿梨喝上热粥，且这份人情已替小满免去十二两柴钱。"
		elif served:
			seat_rw = "已成：小雀碗盛上热粥，缪家父女留记这份心意（无直接银两）。"
		_add(result, "seat", "第三只碗", "side", "柜上有只小雀碗。" if seat == "noticed" else "小满想请怕生的阿梨进来喝粥。", aim, seat_rw, served)

	if not Bowl.journal().is_empty():
		var br := Bowl.route()
		var well_rw := "查明旧账后可从三项镇内长期便利中择一，捎回远方口信另留谢礼。"
		if rewards.has("bowl_return"):
			well_rw = "已得：回气丸 ×1、全队基础 JP +30；长期生效：%s。" % String(Bowl.BENEFITS.get(br, ""))
		elif br in Bowl.BENEFITS:
			well_rw = "当前生效：%s；若捎回宛城茶摊口信，井边另留回气丸 ×1 与全队基础 JP +30。" % String(Bowl.BENEFITS[br])
		_add(result, "well", "井沿借碗", "side", "一只豁口碗，牵出两地的一笔旧账。", Bowl.journal(), well_rw, rewards.has("bowl_return"))

	if not Letter.state().is_empty():
		var ldone := Letter.state().has("delivered")
		var lrw := "已成：母子双向留字，赵翁、桑娘与阿婆按所选送法回应（无物品数值奖励）。" if ldone else "邻里托付，按替送或陪送改变母子与街坊回访（无物品数值奖励）。"
		_add(result, "letter", "红线家书", "side", "车棚下有人惦记着一封平安信。", Letter.journal(), lrw, ldone)

	if f.has("night_soup_heard"):
		var served := f.has("huaiyin_tavern_knock")
		var srw := "已成：喜子送去最后一碗热汤，酒肆与阿绫回访留记（无银两奖励）。" if served else "帮喜子向前厨报出夜汤暗号（酒肆人情与回访见闻，无银两奖励）。"
		_add(result, "soup", "夜车一碗汤", "side", "客堂嘈杂，还有赶夜车的人没吃上饭。", "喜子送去了最后一碗汤。" if served else "在前桌敲碗传话，听不清便问喜子。", srw, served)

	var pieces := 0
	for i in range(1, 4):
		pieces += int(GameState.has_item("star_rubbing_" + str(i)))
	if pieces:
		var rub_rw := "已解锁：秘技「九曜星落斩」研习资格（可在武学星图消耗 JP 研习）。" if pieces == 3 else "集齐三片星碑拓片后，可参悟秘技研习资格。"
		_add(result, "rubbing", "缺口的星轨", "main", "拓片边缘有相接的线。", "三片拼合，残盘有了回应。" if pieces == 3 else "已见 %d 片，留意旅途中相似的刻痕。" % pieces, rub_rw, pieces == 3)

	for row in [
		["xunyu_tuntian_started", "xunyu_tuntian_resolved", "屯田旧册", "迁居的乡亲遇到田契纠纷。", "核对乡亲留下的底册。", "平定田契纠纷可结交名士并获行旅谢礼。"],
		["nanyang_saw_bounty", "nanyang_guanyu_resolved", "海捕文书", "城门的榜文引来议论。", "问南阳榜旁的解良老人，或去宛西古驿问河东校尉。", "助解冤屈可结交义士并获对应谢礼。"],
		["nanyang_zhaoyun_started", "nanyang_zhaoyun_resolved", "古驿急报", "路上的百姓还在等消息。", "回驿边与同行人商量如何护送。", "护民脱险可结交同行名将并获战后成长。"],
		["chaisang_saw_notice", "chaisang_ganning_resolved", "江口失米", "码头失米，告示未能说清来龙去脉。", "打听水坞的见闻。", "查清失米真相可结交江东侠士并获谢礼。"],
		["chaisang_lusu_started", "chaisang_lusu_resolved", "江口平粜", "米船与运费，缺哪一样都接济不了百姓。", "问船户能否帮手。", "化解筹粮困局可结交东吴贤才并获谢礼。"],
		["chaisang_lumeng_rescued", "chaisang_lumeng_resolved", "沙洲求学", "少将已经脱险。", "与他再叙，已读 %d 卷。" % GameState.lumeng_delivered_books().size(), "每赠一卷兵书皆有研习成长，读齐三卷可结伴同行。"],
		["xuchang_people_calmed", "xuchang_case_resolved", "官仓疑云", "仓门紧闭，百姓等不到粮。", "细查调粮的凭据。", "查明假军令可安抚灾民并结交谋士。"]
	]:
		if f.get(row[0], false) or f.get(row[1], false):
			var done: bool = f.get(row[1], false)
			_add(result, row[0], row[2], "main", row[3], "事已了结。" if done else row[4], row[5], done)
	return result

static func _add(rows: Dictionary, id: String, title: String, category: String, reason: String, target: String, reward: String, done: bool, failed := false) -> void:
	rows[id] = {
		"title": title,
		"category": category,
		"category_label": "主线" if category == "main" else "支线",
		"reason": reason,
		"target": target,
		"reward": reward,
		"state": "failed" if failed else ("done" if done else "current"),
		"ledger": Ledger.for_quest(id)
	}

static func lead() -> Dictionary:
	var tasks := entries()
	var pinned: String = GameState.world_flags.get("tracked_task", "")
	if tasks.has(pinned) and tasks[pinned].state == "current":
		return tasks[pinned]
	for record in tasks.values():
		if record.state == "current" and record.get("category", "side") == "main":
			return record
	for record in tasks.values():
		if record.state == "current":
			return record
	return {}
