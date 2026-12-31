extends RefCounted

# The paper, thread and permission may be found in any order. Only folding,
# handing over the letter and the mother's reply need a particular sequence.
const KEY := "huaiyin_home_letter"
const WEAVER := "织户 · 桑娘"

static func state() -> Dictionary:
	return GameState.world_flags.get(KEY, {})

static func on_desk() -> bool:
	return state().get("folded", false) and not state().has("route")

static func _ready_to_fold(s: Dictionary) -> bool:
	return s.has("paper") and s.has("thread") and s.has("asked")

static func journal() -> String:
	var s := state()
	if s.is_empty():
		return ""
	if s.has("delivered"):
		return "禾儿把「归」字亲手交给了娘。她也回了一个字。" if s.route == "own" else "替禾儿送了信。阿婆在纸背上给他回了一个字。"
	if s.has("route"):
		return "禾儿已到车棚东边石栏尽头。去和他娘搭句话，陪他念信。" if s.route == "own" else "禾儿托我把红线系的信送给他娘。她在车棚东边石栏尽头的屋檐下。"
	if s.has("folded"):
		return "信已系好，回车棚下的粮车旁问禾儿打算怎么送。"
	if not s.has("asked"):
		return "写「归」字的禾儿在车棚的粮车旁。先问他想怎么处置那张纸。"
	if not s.has("paper"):
		return "禾儿怕墨迹一折就花。去西巷找代笔的赵翁问问。"
	if not s.has("thread"):
		return "五封信里还缺一根好解的线。去晾衣处问桑娘。"
	return "回赵翁书案前折信，给阿婆留个好解的活扣。"

static func _offer(line: Dictionary, id: String, label: String) -> void:
	if not line.has("choices"):
		line.choices = [{"id": "letter_leave", "label": "待会儿再说"}]
	line.choices.push_front({"id": id, "label": label})

static func talk(id: String) -> Array:
	var s := state()
	var done := s.has("delivered")
	var own: bool = s.get("route", "") == "own"
	match id:
		"letters":
			if s.has("route"):
				return [DialogueBox.player_line("薄纸下垫过一张旧账，翻到背面还能摸出一个「归」字。")]
			if s.has("folded"):
				return [DialogueBox.player_line("纸边露着一个红圈，轻轻一扯就能开。该问问禾儿，想怎么把信送到娘手里。")]
			var page: Dictionary = DataRegistry.huaiyin_lines("street_letters_home")[0]
			if _ready_to_fold(s):
				_offer(page, "letter_tie", "沿空白处折起，用红线打活扣")
			elif not s.is_empty():
				page.text += " " + journal()
			return [page]
		"loom":
			var spool := {"speaker": WEAVER, "text": "赵翁拿走四段线，还差一段。禾儿他娘的手叫车绳磨得弯不下去，我得给她搓根粗的。"}
			if not s.has("thread"):
				_offer(spool, "letter_thread", "替桑娘绷住线头")
			elif done:
				spool.text = "她来还我线，我没收。你猜怎么着？她给我那把总也摸不着的剪子拴了个红圈。"
			elif s.has("folded"):
				spool.text = "有人肯替她想这半寸线，她准知道是谁。禾儿每回捆柴也都留个圈。"
			else:
				spool.text = "把粗线绕两匝，别打死结。赵翁知道纸的哪头该朝外。"
			return [spool]
		"writer":
			var lines := DataRegistry.huaiyin_lines("street_writer_home")
			var line: Dictionary = lines[0]
			if done:
				line.text = "一个字的信，回信也只一个字。算我白磨了半砚墨！" if own else "你这趟差使，脚程最短，回信最快。我这墨还没干呢。"
				line.choices[0] = {"id": "reply", "label": "那张纸还够写么？", "ask": "回信写在哪儿？", "reply": "写在背面。两人怕墨透过去，落笔都轻了。"}
			elif not s.has("paper"):
				_offer(line, "letter_paper", "看看禾儿那张纸，墨干了么？")
			elif s.has("route"):
				line.text = "信取走了。那孩子留下一枚铜钱，压在砚底下，真当我看不见？"
			elif s.has("folded"):
				line.text = "留这么大个活扣，她使一根指头就解得开。快去问问禾儿吧。"
			else:
				line.text = "字边那道白，特地空给你下折。别把这一捺折断了。"
			return lines
		"heer":
			var lines := DataRegistry.huaiyin_lines("street_heer_home")
			var line: Dictionary = lines[0]
			if done:
				line.text = "我还没念完，她就说听见了。一个字都不让我念完！" if own else "你把信递过去时，我在车旁直攥拳。她翻过纸来喊我磨墨，我才敢探头。"
				line.choices[0] = {"id": "reply", "label": "娘的回信呢？", "ask": "那个字，舍得收起来么？", "reply": "折进车把的皮套里了。下回走到渡口，伸手就能摸着。"}
			elif s.has("route"):
				line.text = "娘就在跟前。你先开口，我自己念，念慢些。" if own else "替我交给娘吧。你先别告诉她是谁写的，看她认不认得。"
			elif s.has("folded"):
				line.text = "我娘就站在那儿。可走到跟前，我就只会喊一声娘。"
				line.choices.back().label = "先让你想想，晚些再来"
				_offer(line, "letter_own", "你亲手给她吧，我陪你")
				_offer(line, "letter_carry", "我替你送过去")
			elif not s.has("asked"):
				_offer(line, "letter_ask", "这封信，可要我帮你收拾？")
			else:
				line.text = "我在这儿挡着娘的眼。那一捺是我写得最得意的，可别折着了。"
			return lines
	return []

static func mother(lines: Array) -> Array:
	var s := state()
	if s.has("delivered"):
		lines.append_array(DataRegistry.huaiyin_lines("letter_mother_" + String(s.route)))
		return lines
	if s.has("route"):
		_offer(lines.back(), "letter_deliver", "陪禾儿过来念信" if s.route == "own" else "递上那封系红线的信")
	return lines

static func choose(id: String) -> Array:
	if GameState.quest_stage < 3:
		return []
	var s := state()
	var reply := id
	match id:
		"letter_ask", "letter_paper", "letter_thread":
			var key := "asked" if id == "letter_ask" else id.trim_prefix("letter_")
			if s.has(key):
				return []
			s[key] = true
		"letter_tie":
			if not _ready_to_fold(s) or s.has("folded"):
				return []
			s.folded = true
		"letter_carry", "letter_own":
			if not s.has("folded") or s.has("route"):
				return []
			s.route = id.trim_prefix("letter_")
		"letter_deliver":
			if not s.has("route") or s.has("delivered"):
				return []
			s.delivered = true
			reply += "_" + String(s.route)
		_:
			return []
	GameState.world_flags[KEY] = s
	GameState.save_story_checkpoint()
	return DataRegistry.huaiyin_lines(reply)
