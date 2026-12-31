extends RefCounted

const PATH := "res://data/encyclopedia.json"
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
				page.version = int(page.get("version", 1)) + 1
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
				page.version = int(page.get("version", 1)) + 1
			elif ledger3.has_event("huaiyin.ledger_audit.sloppy"):
				page.body += "\n旅途记载　未核实车脚证词便草草勾销回单，令庄七与满斗蒙受错账埋怨。"
				page.version = int(page.get("version", 1)) + 1
		if id == "person.porter":
			var ledger4 := preload("res://scripts/systems/behavior_ledger.gd")
			if ledger4.has_event("huaiyin.ledger_audit.verified"):
				page.body += "\n旅途记载　洗清了六两未发船的虚船钱后，他把南北四城的实价风闻全记给了你。"
				page.version = int(page.get("version", 1)) + 1
			elif ledger4.has_event("huaiyin.ledger_audit.sloppy") and not ledger4.has_event("huaiyin.ledger_audit.mended"):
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
