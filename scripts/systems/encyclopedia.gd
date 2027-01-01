extends RefCounted

const PATH := "res://data/encyclopedia.json"
const Cargo := preload("res://scripts/world/huaiyin_cargo.gd")
const Ledger := preload("res://scripts/systems/behavior_ledger.gd")
static var library: Dictionary = {}

static func load_catalog() -> Dictionary:
	if not library.is_empty():
		return library
	library = DataRegistry._read_json(PATH)
	var index: Dictionary = library.entries
	for id in DataRegistry.items:
		var item := DataRegistry.get_item(id)
		var key := "item."+String(id)
		var note: Array = library.item_notes.get(id,["","",item.get("description","")])
		var link := "pack"
		match item.get("slot"):
			"weapon","armor","accessory": link = "equip"
			"trade_good": link = "trade"
			"scroll": link = "study"
			"collection": link = "rift"
		var equipment: bool = item.get("slot") in ["weapon","armor","accessory"]
		var links := [link]
		links.append_array(library.item_links.get(id,[]))
		index[key] = {"title":item.name,"volume":6 if equipment else 7,"item":id,"discovery":key,"body":note[2],
			"history":note[0],"source":note[1],"links":links,"version":2 if library.item_notes.has(id) else 1}
	for id in index:
		var article: Dictionary = index[id]
		assert(article.volume >= 0 and article.volume < library.volumes.size() and not article.title.is_empty(),id)
		assert(article.get("history","") == "" or article.get("source","") != "",id)
		for target in article.links:
			assert(index.has(target),id+" → "+target)
	return library

static func known(on_road: bool) -> Dictionary:
	var result := {}
	var catalog: Dictionary = load_catalog().entries
	var seen: Dictionary = GameState.world_flags.get("knowledge",{}) if on_road else {}
	for id in catalog:
		var entry: Dictionary = catalog[id]
		if entry.has("discovery") and not seen.has(entry.discovery):
			continue
		var page := entry.duplicate(true)
		page.keywords = library.keywords.get(id, "")
		if id == "person.lin_qingyun":
			page.title = GameState.get_protagonist_name()
		if id.begins_with("person."):
			var actor: String = id.trim_prefix("person.")
			var template := DataRegistry.get_party_template(actor)
			page.portrait = template.get("portrait","res://assets/art_han25d/portraits/"+actor+".webp")
			if actor in GameState.party and actor != GameState.PROTAGONIST_ID:
				page.body += "\n旅途记载　已结伴同行。"
				page.version = int(page.get("version",1)) + 1
			for flag in library.journey_notes:
				if flag == "bowl_tags" and GameState.quest_stage < 4:
					continue
				var outcome: String = GameState.world_flags.get(flag,"")
				var memory: String = library.journey_notes[flag].get(outcome,{}).get(id,"")
				if not memory.is_empty():
					page.body += "\n旅途记载　" + memory
					page.version = int(page.get("version",1)) + 1
			_append_work_notes(page, actor)
		if id == "person.heer":
			var ledger := preload("res://scripts/systems/behavior_ledger.gd")
			if ledger.has_event("huaiyin.ford_rescue.all_counted"):
				page.body += "\n旅途记载　脱险后一道照看伤员并扣牢车套，五人齐整回到镇里。"
				page.version = int(page.get("version", 1)) + 1
			elif ledger.has_event("huaiyin.ford_rescue.delegated"):
				var f := GameState.world_flags
				var helped := ""
				if f.has("ford_west") and f.has("ford_east"):
					helped = "安顿好满仓、扣牢车套后，"
				elif f.has("ford_west"):
					helped = "安顿好满仓后，"
				elif f.has("ford_east"):
					helped = "扣牢车套后，"
				page.body += "\n旅途记载　%s把点名发车的事托付给禾儿，由他领着大伙回镇。" % helped
				page.version = int(page.get("version", 1)) + 1
		if id == "person.weigher":
			var ledger2 := preload("res://scripts/systems/behavior_ledger.gd")
			if ledger2.has_event("huaiyin.herb_weigh.honest"):
				page.body += "\n旅途记载　向她实秤交付了一批干爽净药，连药肆兰姑都称赞品相利索。"
				page.version = int(page.get("version", 1)) + 1
			elif ledger2.has_event("huaiyin.herb_weigh.atoned"):
				page.body += "\n旅途记载　曾以潮杂草药蒙混过秤被药铺退回，后自掏十八两赔还致歉。"
				page.version = int(page.get("version", 1)) + 2
			elif ledger2.has_event("huaiyin.herb_weigh.cheated"):
				page.body += "\n旅途记载　趁阴天将潮杂草药压底卖与她，百工药肆验出退货后便不再收药。"
				page.version = int(page.get("version", 1)) + 1
		if id == "person.writer":
			var ledger3 := preload("res://scripts/systems/behavior_ledger.gd")
			if ledger3.has_event("huaiyin.ledger_audit.verified"):
				page.body += "\n旅途记载　替他核清了淋湿的南路车脚回单，删去未发船的六两船钱与串行换轴账。"
				page.version = int(page.get("version", 1)) + 1
			elif ledger3.has_event("huaiyin.ledger_audit.mended"):
				page.body += "\n旅途记载　曾草率勾销淋湿回单令车脚背锅，后自出六两补平差额重抄清账。"
				page.version = int(page.get("version", 1)) + 2
			elif ledger3.has_event("huaiyin.ledger_audit.sloppy"):
				page.body += "\n旅途记载　未核实车脚证词便草草勾销回单，令庄七与满斗蒙受错账埋怨。"
				page.version = int(page.get("version", 1)) + 1
		if id == "person.porter":
			var ledger4 := preload("res://scripts/systems/behavior_ledger.gd")
			if ledger4.has_event("huaiyin.ledger_audit.verified"):
				page.body += "\n旅途记载　洗清了六两未发船的虚船钱后，他把南北四城的实价风闻全记给了你。"
				page.version = int(page.get("version", 1)) + 1
			elif ledger4.has_event("huaiyin.ledger_audit.mended"):
				page.body += "\n旅途记载　错勾的六两船钱已经补平，他又肯谈南路行情了。"
				page.version = int(page.get("version", 1)) + 2
			elif ledger4.has_event("huaiyin.ledger_audit.sloppy"):
				page.body += "\n旅途记载　因南路回单被草率按全额勾销，他莫名背了六两船钱口舌。"
				page.version = int(page.get("version", 1)) + 1
		if id == "place.huaiyin_town" and seen.has("ford_memory"):
			page.body += "\n旅途记载　车轮声重新进了镇，街口的五只碗都盛上了饭。"
			page.links.append("ford_memory")
			page.version = 2
		if id == "ford_memory" and GameState.world_flags.get("ford_peace",false):
			page.body += "\n旅途记载　旧船没能离岸。用一坛药酒换回五人，弓手和铁爪熊走了山路。"
		for action in Preferences.keys:
			page.body = page.body.replace("{"+action+"}",Preferences.key_name(action))
		result[id] = page
	for entry in result.values():
		entry.links = entry.links.filter(func(id): return result.has(id))
	return result

static func _note(page: Dictionary, words: String) -> void:
	page.body += "\n旅途记载　" + words
	page.version = int(page.get("version", 1)) + 1

# Called only for a met person. Nothing here grants discovery or a service.
static func _append_work_notes(page: Dictionary, actor: String) -> void:
	var flags := GameState.world_flags
	if actor == "rope" and Ledger.npc_knows(actor, Cargo.LESSON):
		_note(page, "在粮棚跟他练过卸劲。掌根托回半寸，垫片隔开绳和木头，短头能抽，长头能捆。")
	if actor in ["porter", "ferryman"]:
		var boating := actor == "ferryman"
		if Ledger.npc_knows(actor, Cargo.JAM):
			_note(page, "绳头一紧，他先让我当心手。" if boating else "湿结咬死，麻绳勒进了他的药箱。")
		if Ledger.npc_knows(actor, Cargo.BRACE):
			_note(page, "木片垫进去，桩脚的绳圈松了一截。" if boating else "箱沿垫稳，他才松开扶箱的手。")
		if Ledger.npc_knows(actor, Cargo.AIR):
			var porter_air := "留活扣给茯苓透气，可按药铺存货拆卖。" if Cargo.trusted() else "留活扣给茯苓透气，等旧账补清后才肯按药铺的价拆卖。"
			_note(page, "抽了短头留箱晾药，他只好等下一水，没空收货。" if boating else porter_air)
		elif Ledger.npc_knows(actor, Cargo.SHIP):
			_note(page, "十字绳扎牢，赶得上头水。他在东巷按镇价收随身商货。" if boating else "茯苓整箱候船，他不再拆卖，叫人到桩边问收价。")
	var audit_raw = flags.get("huaiyin_ledger_audit", {})
	var audit_clues = audit_raw.get("clues", {}) if typeof(audit_raw) == TYPE_DICTIONARY else {}
	if actor in ["mill", "porter", "axle"] and typeof(audit_clues) == TYPE_DICTIONARY and bool(audit_clues.get(actor, false)):
		_note(page, {"mill":"南路实发三袋粟、两袋黍。","porter":"停渡那天药箱没上船，没付船钱。","axle":"南路货车只补两枚车钉，实收四两。"}[actor])
	var herbs_raw = flags.get("huaiyin_herb_market", {})
	var herbs: Dictionary = herbs_raw if typeof(herbs_raw) == TYPE_DICTIONARY else {}
	if actor == "apprentice" and (bool(herbs.get("inspected", false)) or bool(herbs.get("ever_inspected", false))):
		_note(page, "他验过这袋草药，干湿要看断口，还得抖开查泥。")
	if actor == "herbalist" and GameState.claimed_rewards.has("huaiyin_langu_brew"):
		_note(page, "兰姑拿那批净药代煎过一包草药散，收了十五两药纸火钱。")
	var letter_raw = flags.get("huaiyin_home_letter", {})
	if actor == "loom" and typeof(letter_raw) == TYPE_DICTIONARY and letter_raw.has("thread"):
		_note(page, "她为车棚的家书留了一段红线，叮咛要系个好解的活扣。")

# Search only the already filtered and rendered pages, never hidden targets.
static func search(index: Dictionary, query: String) -> Array:
	var words := query.strip_edges().replace("　"," ").replace("\t"," ").to_lower().split(" ",false)
	if words.is_empty():
		return []
	var buckets := [[], [], [], []]
	var volumes: Array = load_catalog().volumes
	for id in index:
		var page: Dictionary = index[id]
		var title := String(page.title).to_lower()
		var tags := String(page.get("keywords","")).to_lower().split(" ",false)
		var text := "\n".join([title, volumes[int(page.volume)], page.body, page.get("history",""), page.get("source",""), page.get("keywords","")]).to_lower()
		var rank := 0
		for word in words:
			if not text.contains(word):
				rank = -1
				break
			rank = maxi(rank, 0 if word == title else (1 if title.contains(word) else (2 if word in tags else 3)))
		if rank >= 0:
			buckets[rank].append(id)
	return buckets[0] + buckets[1] + buckets[2] + buckets[3]
