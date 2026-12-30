extends RefCounted

const LATER := {"id":"snare_leave","label":"先退开"}
const BEAR := "铁爪熊"

static func available() -> bool:
	var f := GameState.world_flags
	return GameState.quest_stage < 3 and f.has("ford_lock") and f.get("ford_bell","") == "quiet"

static func examine(id: String) -> Array:
	var f := GameState.world_flags
	if id == "pier":
		f.ford_lock = true
		GameState.save_story_checkpoint()
		return [DialogueBox.player_line("锁头在岸桩上。钥匙孔里，半截断钥匙锈死了。就算抢得粮，一时半会儿这船也开不了。")]
	if id.begins_with("cartman_"):
		f.ford_whisper = true
		GameState.save_story_checkpoint()
		return [{"speaker":"赶车人","text":"嘘。他答应弓手，拿到粮就一起坐船走。可船一直没动静。那人手心烂了，昨夜还在讨药酒。"}]
	if id == "tracks":
		if f.has("ford_bell"):
			return [DialogueBox.player_line("铃已经被我塞住，树上听不见了。" if f.ford_bell == "quiet" else "弓手已把线收上树，正盯着粮车。再没法悄悄绕过去了。")]
		f.ford_track = true
		GameState.save_story_checkpoint()
		var lead := "车辙下绊着一长一短两股麻绳。长头绷紧，压着短头。短头连着铜铃，另有细线通到树梢。铃一响，就别想谈了。"
		if f.has("xu_model"):
			lead += "我记得酒盏是怎么没响的。"
		return [{"speaker":"绕坡的车辙","text":lead,"choices":[
			{"id":"snare_long","label":"一刀斩断绷紧的长绳"},
			{"id":"snare_short","label":"按住短头，拿泥塞住铃口"},LATER]}]
	return []

static func respond(id: String) -> Array:
	var f := GameState.world_flags
	if GameState.quest_stage >= 3:
		return []
	if id in ["snare_long","snare_short"] and f.has("ford_track") and not f.has("ford_bell"):
		f.ford_bell = "quiet" if id == "snare_short" else "rang"
		GameState.save_story_checkpoint()
		if f.ford_bell == "rang":
			AudioManager.play_sfx("step_wood_3")
			return [DialogueBox.player_line("长绳一断，短绳弹起。叮的一声，树上收了铃，箭尖转向车夫。没法绕到弓手身后谈条件了。")]
		var lines := [DialogueBox.player_line("短头弹了两下。泥把铃舌吃住了。现在能绕到树后，听见弓手冲铁爪熊喊：『说好的船呢？』")]
		if GameState.is_in_battle_squad("xu_chu"):
			lines.append({"speaker":"许褚","text":"我昨夜要是肯低头看这一眼……好。你往树后去，这回我等你。"})
		return lines
	if id != "snare_talk" or not available():
		return []
	f.ford_terms = true
	GameState.save_story_checkpoint()
	var options := [LATER]
	var ask := "那就把船留给你们。树上那只手快废了，给他一坛陈年药酒，我领人走山路。"
	if GameState.has_item("aged_herbal_wine"):
		options.push_front({"id":"snare_terms","label":"交一坛药酒，放人走（无战利品、经验及 JP）"})
		if f.get("bowl_tags","") == "asked":
			ask += " 快些！水都漫到木棚脚下了。再等，那几块木签就没了。"
	else:
		ask += " 没带？镇上醉月酒肆就有。"
	return [DialogueBox.player_line("树上那位，别等船了。半截断钥匙还在岸桩上。你替他守着车，他打算自己走山路。"),
		{"speaker":"林中弓手","text":"……熊哥，你说钥匙在你腰上。扔上来，叫我瞧瞧。"},
		{"speaker":BEAR,"text":ask,"choices":options}]

static func release() -> bool:
	if not available() or not GameState.remove_item("aged_herbal_wine"):
		return false
	var f := GameState.world_flags
	f.ford_peace = true
	f.ford_xu_witness = GameState.is_in_battle_squad("xu_chu")
	f.ford_rescue_pending = true
	if f.get("bowl_tags","") == "asked":
		f.bowl_tags = "lost"
	GameState.quest_stage = 3
	return true

static func journal() -> Dictionary:
	var f := GameState.world_flags
	if not (f.has("ford_lock") or f.has("ford_track") or f.has("ford_whisper")):
		return {}
	var facts := PackedStringArray()
	if f.has("ford_whisper"):
		facts.append("车夫说，弓手伤了手，等药酒，也等船。")
	if f.has("ford_track"):
		facts.append("坡下长绳压着短绳，短头连铃。")
	if f.has("ford_lock"):
		facts.append("旧渡的钥匙断在锁里，船走不了。")
	var status := "current"
	var next := "古渡粮车旁的弓手在等船。去东北旧渡看看。"
	if f.has("ford_track") and not f.has("ford_bell"):
		next = "回到古渡粮车西边的车辙。先想好怎样让铜铃不响。"
	elif f.has("ford_lock") and not f.has("ford_bell"):
		next = "绕到粮车西边，查查坡下的车辙。"
	if f.get("ford_bell","") == "quiet":
		facts.append("铃已塞住。弓手喊：『说好的船呢？』")
	if f.has("ford_peace"):
		status = "done"
		next = "弓手收下药酒，铁爪熊弃粮步行。五人脱险，双方都没动刀。"
	elif f.get("ford_bell","") == "rang" or GameState.quest_stage >= 3:
		status = "failed"
		next = "铃响惊动了弓手，无法再议和。" if f.get("ford_bell","") == "rang" else "已经交手，没能让弓手放下弓。"
		if GameState.quest_stage < 3:
			next += "去粮车边应战，或先回镇整备。"
	elif available():
		next = "到粮车边向铁爪熊揭破退路。"
		if f.has("ford_terms") and not GameState.has_item("aged_herbal_wine"):
			next = "去槐荫醉月酒肆问柳二娘要陈年药酒，再回古渡找铁爪熊。"
	return {"title":"第二根绳","reason":"".join(facts),"target":next,"state":status}
