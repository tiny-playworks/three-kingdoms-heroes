class_name PartyBanter
extends RefCounted

# Dynamic Companion Banter & Cross-Faction Philosophical Dialogue Engine (Round 11)
# Selects context-aware dialogues based on:
#   1. Current party composition (Xu Chu / Guo Jia / Guan Yu — solo, pair, or cross-faction trio!)
#   2. Current city/scene location
#   3. Actual world/event resolution history (diplomacy vs assault, wisdom/benevolence/courage, petition vs fight)
# Never locks any faction route; cross-faction friction is natural and mediated cleanly by the player!

const DATA_PATH := "res://data/dialogue/party_banter_and_revisits.json"
static var _cached_data: Dictionary = {}

static func load_data() -> Dictionary:
	if not _cached_data.is_empty():
		return _cached_data
	if not FileAccess.file_exists(DATA_PATH):
		return {"banters": []}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if typeof(parsed) == TYPE_DICTIONARY:
		_cached_data = parsed
	else:
		_cached_data = {"banters": []}
	return _cached_data

static func get_seen_banters(gs: Node) -> Dictionary:
	var seen = gs.world_flags.get("seen_banters", {})
	if typeof(seen) == TYPE_DICTIONARY:
		return seen
	return {}

static func mark_banter_seen(gs: Node, banter_id: String) -> void:
	if banter_id == "":
		return
	var seen: Dictionary = get_seen_banters(gs).duplicate(true)
	seen[banter_id] = true
	gs.world_flags["seen_banters"] = seen
	gs.state_changed.emit()

static func get_available_banters(gs: Node, scene_id: String) -> Array[Dictionary]:
	var data := load_data()
	var out: Array[Dictionary] = []
	for raw in data.get("banters", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var b: Dictionary = raw
		var req_heroes: Array = b.get("required_heroes", [])
		var all_present := true
		for hid in req_heroes:
			if not gs.has_hero(String(hid)) or (b.get("requires_presence", false) and not gs.is_in_battle_squad(String(hid))):
				all_present = false
				break
		if not all_present:
			continue
		var scenes: Array = b.get("scenes", ["any"])
		if not scenes.has("any") and not scenes.has(scene_id):
			continue
		out.append(b)
	return out

static func has_unseen_banter(gs: Node, scene_id: String) -> bool:
	var seen := get_seen_banters(gs)
	for b in get_available_banters(gs, scene_id):
		if not seen.has(String(b.get("id", ""))):
			return true
	return false

static func pick_next_banter(gs: Node, scene_id: String) -> Dictionary:
	var avail := get_available_banters(gs, scene_id)
	if avail.is_empty():
		return {}
	var seen := get_seen_banters(gs)
	var best_unseen: Dictionary = {}
	var best_unseen_score := -1
	var best_any: Dictionary = {}
	var best_any_score := -1
	for b in avail:
		var bid := String(b.get("id", ""))
		var score := int(b.get("priority", 10))
		if not Array(b.get("scenes", [])).has("any"):
			score += 20
		if not seen.has(bid):
			if score > best_unseen_score:
				best_unseen_score = score
				best_unseen = b
		if score > best_any_score:
			best_any_score = score
			best_any = b
	if not best_unseen.is_empty():
		return best_unseen
	return best_any

# Both exploration entries use the same existing per-conversation receipt.
# Never award a choice absent from this conversation, including an empty/stale ID.
static func resolve_mediation(gs: Node, scene_id: String, bid: String, choice: String) -> String:
	var stats := {"banter_med_wisdom":"wisdom", "banter_med_benevolence":"benevolence", "banter_med_courage":"courage"}
	if bid.is_empty() or not stats.has(choice) or not get_seen_banters(gs).has(bid):
		return ""
	for b in get_available_banters(gs, scene_id):
		if b.id != bid:
			continue
		for line in b.lines:
			for option in line.get("choices", []):
				if option.get("id") != choice:
					continue
				var stat: String = stats[choice]
				var reward := {}
				var actual := clampi(99 - int(gs.get(stat)), 0, 2)
				reward[stat] = actual
				if not gs.claim_reward_once("banter_reward_" + bid, reward):
					return "旧话重提，彼此多懂了一分。"
				var names := {"wisdom":"智", "benevolence":"仁", "courage":"勇"}
				return "同袍论道 · %s +%d" % [names[stat], actual] if actual > 0 else "同袍论道 · %s已满" % names[stat]
	return ""

static func finish_choice(gs: Node, scene_id: String, bid: String, choice: String, hud: Node) -> bool:
	if not choice.begins_with("banter_med_"):
		return false
	var repeated: bool = gs.claimed_rewards.has("banter_reward_" + bid)
	var message := resolve_mediation(gs, scene_id, bid, choice)
	if not message.is_empty():
		if not repeated:
			AudioManager.play_sfx("fanfare")
		hud.show_toast(message)
	return true

static func _memory_substitutions(gs: Node) -> Dictionary:
	var huaiyin_mem := ""
	var flags: Dictionary = gs.world_flags
	var deed := "若有人守住车轮，旁人才能腾出手来救人。"
	if flags.get("ford_east", "") == "lift":
		deed = "古渡那回，你托住车辕，旁人才腾得出手来扣套。"
	elif flags.get("ford_peace", false):
		if flags.get("ford_xu_witness", false):
			deed = "你在渡口也看见了，一坛酒能换下五条性命。"
		else:
			deed = "听说古渡那回，一坛酒就换下了五条性命。"
	elif flags.get("gudu_xu_fought", false):
		deed = "古渡那回，你与{player_name}君并肩挡住了贼人。"
	var xu_intro := "俺和{player_name}兄弟初见结伴的地方"
	if flags.get("gudu_xu_fought", false):
		xu_intro = "俺和{player_name}兄弟头一回并肩干架的地方"
	elif flags.get("ford_peace", false) and flags.get("ford_xu_witness", false):
		xu_intro = "俺和{player_name}兄弟一道护粮的地方"
	if flags.get("ford_rescue_pending", false):
		huaiyin_mem = "听说渡口已解围，五个车夫还得有人照应。"
	elif gs.quest_stage >= 3:
		if gs.world_flags.get("ford_peace",false):
			huaiyin_mem = "听说古渡一声弦响也没有，五个车夫就这样回了家。"
		elif gs.route_choice == "diplomacy":
			if gs.has_item("salt_ledger"):
				huaiyin_mem = "听闻当日古渡一战巧以盐铁密账瓦解伏兵、未令无辜流血，颇合兵法仁心。"
			else:
				huaiyin_mem = "听闻当日古渡一战巧施智计惊散伏兵、护全乡亲，颇合兵法仁心。"
		else:
			huaiyin_mem = "听闻当日古渡一战直捣黑风匪巢、硬撼满编悍匪，好一番血性豪气！"
	else:
		huaiyin_mem = "听闻镇南古渡黑风寨尚未肃清，乡亲正盼着侠士出手相助。"

	var xuchang_mem := ""
	if bool(gs.world_flags.get("xuchang_case_resolved", false)):
		var xr := String(gs.world_flags.get("xuchang_route", "wisdom"))
		if xr == "wisdom":
			xuchang_mem = "幸亏{player_name}兄查实伪印底簿，当街叫囤粮小吏无从狡辩。"
		elif xr == "benevolence":
			xuchang_mem = "幸亏{player_name}兄先济灾民、以众口公论逼退奸吏，真乃不战而胜。"
		else:
			xuchang_mem = "幸亏{player_name}兄亲闯城西暗仓痛击私兵，直接把真账粮车夺了回来。"
	else:
		xuchang_mem = "城中司仓囤粮案尚在胶着，值得留心文渊书肆与城西暗巷动静。"

	var nanyang_mem := ""
	if bool(gs.world_flags.get("nanyang_guanyu_resolved", false)):
		if String(gs.world_flags.get("nanyang_guanyu_method", "")) == "petition":
			nanyang_mem = "宛西古驿一役以解良苦主血书服众退兵，既护义士又不伤南阳差役，堪称妙笔！"
		else:
			nanyang_mem = "宛西古驿一役并肩杀退河东追捕骑卒，那股肝胆相照之气真是痛快！"
	else:
		nanyang_mem = "城中正贴着河东海捕文书，宛西古驿恐怕还有好戏将至。"

	var chaisang_mem := ""
	if bool(gs.world_flags.get("chaisang_ganning_resolved", false)):
		if String(gs.world_flags.get("chaisang_ganning_method", "")) == "bail":
			chaisang_mem = "柴桑江口那桩失米案凭两纸商契与鲁子敬具保平反，既保船夫又未损水寨和气，确是高招！"
		else:
			chaisang_mem = "柴桑水坞栈桥那一夜借火油桶痛炸伪商走私贼，打得长江浪头都跟着响，痛快极了！"
	else:
		chaisang_mem = "柴桑江口新贴了宵禁告示。几船米去了哪儿，谁也说不准。"

	var xunyu_mem := ""
	if bool(gs.world_flags.get("xunyu_tuntian_resolved", false)):
		var xyr := String(gs.world_flags.get("xunyu_route", "lawful_audit"))
		if xyr == "lawful_audit":
			xunyu_mem = "许昌屯田一案凭汝南鱼鳞原簿与私契年代铁证当堂破局，令豪强心服口服，实乃王佐法度典范。"
		elif xyr == "compromise":
			xunyu_mem = "许昌屯田一案虽暂以折中契约安顿流民，所幸立下秋后官府严核之规，终未令乡亲失所。"
		else:
			xunyu_mem = "许昌城郊那一战并肩驱散崔氏豪奴、守住四十户流民青苗，既见锋芒又护法度。"
	else:
		xunyu_mem = "许昌官署前有个管事拿着田契赶人。听说四十户人家的口粮都押在那张纸上了。"

	var lusu_mem := ""
	if bool(gs.world_flags.get("chaisang_lusu_resolved", false)):
		var lsr := String(gs.world_flags.get("chaisang_lusu_method", "trade"))
		if lsr == "trade":
			lusu_mem = "柴桑平粜一役亲运北地商货当场击穿囤商垄断，令江东船工与商旅齐声叫好。"
		elif lsr == "pact":
			lusu_mem = "柴桑平粜一役居中撮合老船夫与水坞船行签下联营义约，不费刀兵便令米价回稳。"
		else:
			lusu_mem = "柴桑平粜一役慷慨解囊稳住米市并立下通商长规，真有古之长者风度。"
	else:
		lusu_mem = "柴桑江口的粮行又要涨价。有人正替船工们四处筹米。"

	var zhaoyun_mem := ""
	if bool(gs.world_flags.get("nanyang_zhaoyun_resolved", false)):
		var zm := String(gs.world_flags.get("nanyang_zhaoyun_method", "decoy"))
		if zm == "decoy":
			zhaoyun_mem = "博望坡道那一回借艾草浓烟声东击西、不伤百姓而全救老幼与密使，真乃仁智兼得。"
		elif zm == "assault_courage":
			zhaoyun_mem = "博望坡道那一战随子龙单骑直捣截道游骑将、一战夺回急报密函，当真锐不可当！"
		else:
			zhaoyun_mem = "博望坡道那一战先护西谷难民撤入古驿再回身击退游骑，仁义与胆魄并重！"
	else:
		zhaoyun_mem = "博望道上有游骑追着百姓跑。宛西古驿西边有个逃出来的嫂子，问问她吧。"

	var lumeng_mem := ""
	if bool(gs.world_flags.get("chaisang_lumeng_resolved", false)):
		lumeng_mem = "柴桑沙洲脱险后读毕《孙子》《潮志》《六韬》三卷兵书，吕子明如今确已非昔日吴下阿蒙。"
	elif bool(gs.world_flags.get("chaisang_lumeng_rescued", false)):
		var lbc := Array(gs.world_flags.get("lumeng_delivered_books", [])).size()
		lumeng_mem = "柴桑沙洲救出的吕子明正于集市发奋攻读兵书（已读 %d/3 卷）。" % lbc
	else:
		lumeng_mem = "听闻柴桑水坞东侧沙洲有位江东少将孤军受困。"

	return {
		"{ford_deed}": deed,
		"{xu_huaiyin_intro}": xu_intro,
		"{huaiyin_memory}": huaiyin_mem,
		"{xuchang_memory}": xuchang_mem,
		"{xunyu_memory}": xunyu_mem,
		"{nanyang_memory}": nanyang_mem,
		"{zhaoyun_memory}": zhaoyun_mem,
		"{chaisang_memory}": chaisang_mem,
		"{lusu_memory}": lusu_mem,
		"{lumeng_memory}": lumeng_mem
	}

static func build_banter_lines(gs: Node, banter: Dictionary) -> Array:
	var mem := _memory_substitutions(gs)
	var out: Array = []
	for raw in banter.get("lines", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var line: Dictionary = Dictionary(raw).duplicate(true)
		var txt := String(line.get("text", ""))
		for k in mem.keys():
			txt = txt.replace(k, String(mem[k]))
		line["text"] = txt
		out.append(line)
	return out
