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
		var links := [link]
		links.append_array(library.item_links.get(id,[]))
		index[key] = {"title":item.name,"volume":6,"item":id,"discovery":key,"body":note[2],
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
		if id == "place.huaiyin_town" and seen.has("ford_memory"):
			page.body += "\n旅途记载　车轮声重新进了镇，街口的五只碗都盛上了饭。"
			page.links.append("ford_memory")
			page.version = 2
		for action in Preferences.keys:
			page.body = page.body.replace("{"+action+"}",Preferences.key_name(action))
		result[id] = page
	for entry in result.values():
		entry.links = entry.links.filter(func(id): return result.has(id))
	return result
