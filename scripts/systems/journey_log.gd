extends RefCounted

const Snare := preload("res://scripts/world/ford_snare.gd")
const Stamp := preload("res://scripts/world/potter_stamp.gd")
const Bowl := preload("res://scripts/world/borrowed_bowl.gd")
const Letter := preload("res://scripts/world/huaiyin_letter.gd")

# Project actual journey state, never enumerate the unrevealed roster.
static func entries() -> Dictionary:
	var f := GameState.world_flags
	var rewards := GameState.claimed_rewards
	var result := {}
	if f.has("cv_awakened"):
		var aim := "与观星台上的道长说话，弄清自己为何来到此地。"
		if rewards.has("cv_starter_kit"):
			aim = "收好行囊，从东南石阶下山。"
		if GameState.prologue_completed:
			aim = "带着浑仪残盘离开云谷。"
		_add(result,"valley","云谷初醒","醒来时，展柜和人群都不见了。",aim,GameState.prologue_completed)
	var stage := GameState.quest_stage
	if stage > 0 or f.get("ford_rescue_pending",false):
		var why := "镇南的粮车被截，赶车人还没回来。一只碗等一个人。"
		if stage >= 3:
			why = "五只空碗，等的是五个赶车人。匪众已经散去。"
		if GameState.has_item("salt_ledger"):
			why += "　密账里的画押和领钱的人对不上。"
		if f.get("ford_rescue_pending",false):
			why = "匪众已退。先安顿车上的人，再让禾儿发车。"
			why += "　清点 %d / 5" % (2*int(f.has("ford_west"))+2*int(f.has("ford_east")))
		_add(result,"grain","古渡护粮",why,"五人和粮车平安归镇，周伯已收到了消息。" if stage >= 4 else GameState.grain_lead(),stage >= 4)
	if (f.has("xu_table") or f.has("xu_model")) and not GameState.has_hero("xu_chu") and stage < 3:
		var aim := "在醉月酒肆前桌，试试怎样挪碗才不会敲响酒盏。"
		if f.has("xu_model"):
			aim = "把稳住短筷的办法告诉醉月酒肆抱锤的汉子。"
		_add(result,"model","筷下的机关","长短两根筷子搭在碗沿。",aim,false)
	var snare := Snare.journal()
	if not snare.is_empty():
		result.snare = snare
	if f.has("bowl_tags"):
		var status: String = f.bowl_tags
		var step: String = {"asked":"动手前先查渡头木棚，免得水涨冲走木签。","taken":"五枚木签在身上，等赶车人回镇再交还。","lost":"水漫过渡头木棚，五枚木签被冲走了。","home":"五枚签子对上五只碗，粮行的旧账已销。"}[status]
		if status == "lost" and stage >= 4:
			step += "周伯答应亲自去粮行作证。"
		_add(result,"tags","五碗 · 水边木签","碗底刻着领粮人的记号，木签是他们交粮的凭据。",step,status=="home",status=="lost")
	if f.has("axle_return"):
		var done: bool = f.axle_return == "home"
		var next := "与许褚同行，去鲁记铁铺找师傅看看旧辕上的刻痕。"
		if f.axle_return == "measured":
			next = "带着鲁师傅的拓样回去找阎五。"
		_add(result,"axle","新辕旧痕","阎五舍不得刨掉赶车人留的五道刻痕。","新辕留了印记，旧木做了车楔。" if done else next,done)
	if GameState.has_item("perilla_seed") or rewards.has("huaiyin_perilla"):
		var done := rewards.has("huaiyin_perilla")
		var hint := "带这包种子，请东头路牌边的陶青验验。" if not f.has("seed_checked") else "陶青验过了，带给药肆门前的罗婆婆。"
		_add(result,"seed","一包紫苏子","罗婆婆怕混进陈种，收货前要认清新旧。","罗婆婆收下新种，付了十六两。" if done else hint,done)
	if Stamp.state() != "":
		result.stamp = Stamp.journal()
	if f.has("huaiyin_potter_guest"):
		var seat: String = f.huaiyin_potter_guest
		var placed := seat in ["table","mat"]
		var served := placed and stage >= 3 and not f.has("huaiyin_potter_waiting")
		var aim := "问问缪小满，这只碗是谁用的。" if seat == "noticed" else "去正屋替小客人选个座。"
		if placed:
			aim = "留了座，过阵子再来看看。" if not served else "小雀碗里已盛了热粥。"
		_add(result,"seat","第三只碗","柜上有只小雀碗。" if seat == "noticed" else "小满想请怕生的阿梨进来喝粥。",aim,served)
	if not Bowl.journal().is_empty():
		_add(result,"well","井沿借碗","一只豁口碗，牵出两地的一笔旧账。",Bowl.journal(),rewards.has("bowl_return"))
	if not Letter.state().is_empty():
		_add(result,"letter","红线家书","车棚下有人惦记着一封平安信。",Letter.journal(),Letter.state().has("delivered"))
	if f.has("night_soup_heard"):
		var served := f.has("huaiyin_tavern_knock")
		_add(result,"soup","夜车一碗汤","客堂嘈杂，还有赶夜车的人没吃上饭。","喜子送去了最后一碗汤。" if served else "在前桌敲碗传话，听不清便问喜子。",served)
	var pieces := 0
	for i in range(1,4):
		pieces += int(GameState.has_item("star_rubbing_"+str(i)))
	if pieces:
		_add(result,"rubbing","缺口的星轨","拓片边缘有相接的线。","三片拼合，残盘有了回应。" if pieces == 3 else "已见 %d 片，留意旅途中相似的刻痕。" % pieces,pieces == 3)
	for row in [
		["xunyu_tuntian_started","xunyu_tuntian_resolved","屯田旧册","迁居的乡亲遇到田契纠纷。","核对乡亲留下的底册。"],
		["nanyang_saw_bounty","nanyang_guanyu_resolved","海捕文书","城门的榜文引来议论。","问南阳榜旁的解良老人，或去宛西古驿问河东校尉。"],
		["nanyang_zhaoyun_started","nanyang_zhaoyun_resolved","古驿急报","路上的百姓还在等消息。","回驿边与同行人商量如何护送。"],
		["chaisang_saw_notice","chaisang_ganning_resolved","江口失米","码头失米，告示未能说清来龙去脉。","打听水坞的见闻。"],
		["chaisang_lusu_started","chaisang_lusu_resolved","江口平粜","米船与运费，缺哪一样都接济不了百姓。","问船户能否帮手。"],
		["chaisang_lumeng_rescued","chaisang_lumeng_resolved","沙洲求学","少将已经脱险。","与他再叙，已读 %d 卷。" % GameState.lumeng_delivered_books().size()],
		["xuchang_people_calmed","xuchang_case_resolved","官仓疑云","仓门紧闭，百姓等不到粮。","细查调粮的凭据。"]]:
		if f.get(row[0],false) or f.get(row[1],false):
			var done: bool = f.get(row[1],false)
			_add(result,row[0],row[2],row[3],"事已了结。" if done else row[4],done)
	return result

static func _add(rows: Dictionary, id: String, title: String, reason: String, target: String, done: bool, failed := false) -> void:
	rows[id] = {"title":title,"reason":reason,"target":target,"state":"failed" if failed else ("done" if done else "current")}

static func lead() -> Dictionary:
	var tasks := entries()
	var pinned: String = GameState.world_flags.get("tracked_task","")
	if tasks.has(pinned) and tasks[pinned].state == "current":
		return tasks[pinned]
	for record in tasks.values():
		if record.state == "current":
			return record
	return {}
