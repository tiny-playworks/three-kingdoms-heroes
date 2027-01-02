extends RefCounted

# Single authoritative location state and optional character mini-events for
# the three Cloud Valley hermits (Nanhua, Yuji, Zuoci).
#
# Invariants:
# 1. After the opening ritual ends, each sage is in EXACTLY ONE place ("yard"
#    or "room"), determined purely from persisted GameState flags — never
#    duplicated across yard & room and never teleported by entering a doorway.
# 2. All three mini-events are 100% optional and never block leaving the valley
#    or receiving the one-time starter kit.
# 3. Every mini-event involves real inspection/action, meaningful choices with
#    tradeoffs or fallible judgment, BehaviorLedger recording, furnishing
#    updates, and revisit / post-Huaiyin callbacks (no free stat spam).

const ART := "res://assets/art_han25d/"
const Layout := preload("res://scripts/world/valley_layout.gd")
const Ledger := preload("res://scripts/systems/behavior_ledger.gd")

const KEY_NANHUA := "cv_nanhua"
const KEY_YUJI := "cv_yuji"
const KEY_ZUOCI := "cv_zuoci"
const DRESSING_REWARD := "cv_yuji_dressing"

static func _bag(key: String) -> Dictionary:
	var raw = GameState.world_flags.get(key, {})
	return raw if typeof(raw) == TYPE_DICTIONARY else {}

static func _bag_mut(key: String) -> Dictionary:
	var raw = GameState.world_flags.get(key, null)
	if typeof(raw) != TYPE_DICTIONARY:
		raw = {}
		GameState.world_flags[key] = raw
	return raw

static func nanhua_outcome() -> String:
	return String(_bag(KEY_NANHUA).get("outcome", ""))

static func yuji_outcome() -> String:
	return String(_bag(KEY_YUJI).get("outcome", ""))

static func zuoci_outcome() -> String:
	return String(_bag(KEY_ZUOCI).get("outcome", ""))

static func nanhua_done() -> bool:
	return nanhua_outcome() != ""

static func yuji_done() -> bool:
	return yuji_outcome() != ""

static func zuoci_done() -> bool:
	return zuoci_outcome() != ""

# Single authoritative location for each sage: "terrace" | "yard" | "room".
# Pure function of persisted state + active opening ritual flag.
static func hermit_location(id: String, ritual_active := false) -> String:
	if ritual_active:
		return "terrace"
	match id:
		"nanhua":
			# Post-ritual: waits inside study as promised ("我在路边书房等你").
			# After his star-chart deduction or Huaiyin return (stage >= 4):
			# steps out to his roadside courtyard by the outdoor scroll desk.
			return "yard" if (nanhua_done() or GameState.quest_stage >= 4) else "room"
		"yuji":
			# Post-ritual: outdoors tending the sun-dried herb bed.
			# After his herb-sorting & relief choice or Huaiyin return (stage >= 4):
			# moves indoors to tend the pharmacy stove and stone mill.
			return "room" if (yuji_done() or GameState.quest_stage >= 4) else "yard"
		"zuoci":
			# Post-ritual: outdoors in the training yard by the wooden dummy.
			# After his martial-insight exchange or Huaiyin return (stage >= 4):
			# moves indoors to annotate his step manual (outdoor dummy stays usable).
			return "room" if (zuoci_done() or GameState.quest_stage >= 4) else "yard"
	return "yard"

static func is_present_in(id: String, room: String, ritual_active := false) -> bool:
	var loc := hermit_location(id, ritual_active)
	if room.is_empty():
		return loc == "terrace" or loc == "yard"
	return room == id and loc == "room"

static func _sage_line(id: String, text: String, choices: Array = [], title := "") -> Dictionary:
	var entry := {
		"speaker": Layout.ROOMS[id].name,
		"text": text,
		"portrait": ART + "portraits/" + id + ".webp"
	}
	if title != "":
		entry["title"] = title
	if not choices.is_empty():
		entry["choices"] = choices
	return entry

static func _party_needs_dressing() -> bool:
	for cid in GameState.party_order:
		if not GameState.party.has(cid):
			continue
		var m: Dictionary = GameState.party[cid]
		var eff: Dictionary = GameState.get_effective_stats(cid)
		if int(m.get("hp", 0)) < int(eff.get("max_hp", 1)):
			return true
	return false

# ---------------------------------------------------------------------------
# Dialogue builders for sages & furnishings
# ---------------------------------------------------------------------------

static func talk_nanhua(room: String) -> Array:
	var st := _bag_mut(KEY_NANHUA)
	var out := nanhua_outcome()
	var after_huaiyin := GameState.quest_stage >= 4
	if out != "":
		return _nanhua_revisit(out, after_huaiyin)
	st["heard"] = true
	var lines: Array = []
	if after_huaiyin:
		lines.append(_sage_line("nanhua", "天枢已明。你去过的地方，如今也有人记得你的名字了。不过案上那卷初校星图，贫道仍想听你补上一笔。"))
	else:
		lines.append(_sage_line("nanhua", "贫道守台十载，原以为只管记准星度便够。直到陆衡夺仪那一夜，我才发觉他扯断的不是天星，是山下活生生的人事。"))
	var seen_clues: bool = bool(st.get("shelf", false)) or bool(st.get("chart", false))
	var prompt := "天枢头一道裂痕偏了半度。你若已瞧过书房里的星图与半卷校注，不妨替老道断一断——这第一枚竹签，该落向何处？" if seen_clues else "天枢头一道裂痕偏了半度。书房星图与半卷校注都在案架间，你既带着残盘，不妨替老道断一断——这第一枚竹签，该落向何处？"
	var look_label := "我先翻翻屋里的星图与半卷校注" if room == "nanhua" else "我先去书房看看星图与校注"
	lines.append(_sage_line("nanhua", prompt, [
		{"id": "cv_nh_pin_ford", "label": "按红丝偏线，落在嵩南小渡与集镇", "style": "jade"},
		{"id": "cv_nh_pin_office", "label": "按旧历常度，定在郡城官署"},
		{"id": "cv_close", "label": look_label}
	]))
	return lines

static func _nanhua_revisit(out: String, after_huaiyin: bool) -> Array:
	if after_huaiyin:
		match out:
			"people":
				return [_sage_line("nanhua", "天枢已明。你当初说要把渡口寻常姓名写进校注，如今五个赶车人的名字落下去，这卷星图头一回不像冷碑了。")]
			"order":
				return [_sage_line("nanhua", "贫道按你之言只记偏角，可天枢终究因五个赶车人而明。可见天轨之下，还是人心先动。往后诸州的路，你放手去走。")]
			_:
				return [_sage_line("nanhua", "当初未核半卷便定在郡城，如今那枚竹签依旧黯着，亮起的却是槐荫渡口。算你我一道领了教训——往后断事，宁慢半步，先看实处。")]
	match out:
		"people":
			return [_sage_line("nanhua", "渡口那一栏已替你留出空行。循东南石灯下山，近处便是槐荫。等你把人找齐，那行空白自然会有墨迹。")]
		"order":
			return [_sage_line("nanhua", "星度偏角已记稳，不添多余揣测。循东南石灯下山便是官道，先去哪里，全由你自己定。")]
		_:
			return [_sage_line("nanhua", "郡城官署的竹签已按你的主意压上了。星图仍在书房里，日后你从山下回来，咱们再对照真假。循石灯向东南便可出谷。")]

static func talk_yuji(room: String) -> Array:
	var st := _bag_mut(KEY_YUJI)
	st["asked"] = true
	var out := yuji_outcome()
	var after_huaiyin := GameState.quest_stage >= 4
	if out != "":
		return _yuji_revisit(out, after_huaiyin)
	if bool(st.get("sorted", false)):
		return _yuji_relief_prompt()
	var intro := "早年走过遭涝的村子，有人把沾雨的苦叶误投进退热锅，险些误了病童。打那以后，老道再急也不盲落药碾。"
	var ask := "刚才一场山雨把两盘药苗的竹签冲乱了。院里药畦还留着活株——你瞧瞧，哪一盘才是晒来煎退热汤的那种？" if room.is_empty() else "这两盘药苗被山雨打乱了签子。院外药畦还留着活株，你瞧瞧，哪一盘才该入碾？"
	return [
		_sage_line("yuji", intro),
		_sage_line("yuji", ask, [
			{"id": "cv_leaf_round", "label": "圆叶，叶背光滑"},
			{"id": "cv_leaf_point", "label": "尖叶，叶背有白绒", "style": "jade"},
			{"id": "cv_close", "label": "我先去看看药畦"}
		])
	]

static func _yuji_relief_prompt() -> Array:
	return [_sage_line("yuji", "这盘白背叶分得干净，可惜山雨毁了半数，眼下只够配一碾足量药材。黎明前山脚炭棚捎信说三户流民染了寒热；可你这一趟下山，官道兵荒，外伤金疮散也救命。小友，你说这一碾怎么配？", [
		{"id": "cv_yj_refugees", "label": "全熬成退热汤托樵夫送山脚棚户，路伤我自己小心", "style": "jade"},
		{"id": "cv_yj_travelers", "label": "研成干药留药舍备外伤急用，棚户待天晴再采新叶"},
		{"id": "cv_yj_split", "label": "两处各分一半，稀薄些先应急"},
		{"id": "cv_close", "label": "容我再想想"}
	])]

static func _yuji_revisit(out: String, after_huaiyin: bool) -> Array:
	var lines: Array = []
	var choices: Array = []
	var dressing_ready := out == "travelers" and not GameState.claimed_rewards.has(DRESSING_REWARD)
	if dressing_ready:
		choices.append({"id": "cv_yj_use_dressing", "label": "取用那匣备急外敷散（仅一次）", "style": "jade"})
		choices.append({"id": "cv_close", "label": "先留着，待有伤再来"})
	if after_huaiyin:
		match out:
			"refugees":
				lines.append(_sage_line("yuji", "山下樵夫昨儿带信上来，说那三户炭棚喝了退热汤，夜里都出了汗。你又在槐荫救回五个赶车人——这山风吹进来，都觉暖和些。"))
			"travelers":
				var msg := "山脚棚户多熬了三夜潮气，等天放晴老道才另采新叶送去。你留下的这匣备急外敷散还封在柜旁。" if dressing_ready else "山脚棚户后来等天晴补了新药，你留下的那匣外敷散也算用在了刀刃上。救人总有先后，记着这笔账便好。"
				lines.append(_sage_line("yuji", msg, choices))
			_:
				lines.append(_sage_line("yuji", "昨儿樵夫回来直叹气：半碗淡汤压不住寒热，薄粉也止不住深口。老道当年怕极了这种两头落空，这回又犯了一遭。下回断药，宁选实处。"))
		return lines
	match out:
		"refugees":
			lines.append(_sage_line("yuji", "退热汤正温在炉上，等樵夫来挑下山。你下山行路，包袱里原有的两包草药散省着些用。"))
		"travelers":
			var msg := "那匣干药已封好备在药舍，真在山下挂了彩再回来取用；只苦了山脚棚户，得等这阵山雾散透。" if dressing_ready else "那匣备急外敷散已经开封用尽了。下次再采新叶，得等云谷放晴。"
			lines.append(_sage_line("yuji", msg, choices))
		_:
			lines.append(_sage_line("yuji", "两份薄药都包好了，可分量终究差了火候。行医最忌和稀泥，但愿山脚那几户能挺过去。"))
	return lines

static func talk_zuoci(room: String, via_dummy := false) -> Array:
	var out := zuoci_outcome()
	var won: bool = bool(GameState.world_flags.get("cv_trial_won", false))
	var retreated: bool = bool(GameState.world_flags.get("cv_trial_retreated", false))
	var after_huaiyin := GameState.quest_stage >= 4
	# When Zuoci has moved indoors, clicking the outdoor dummy still lets the
	# player spar without summoning a phantom Zuoci outside.
	if via_dummy and not is_present_in("zuoci", room, false):
		var dummy_choices: Array = [
			{"id": "cv_start_tutorial", "label": "对着木桩再练一场" if GameState.tutorial_completed else "对着木桩试招切磋", "style": "crimson"}
		]
		if not GameState.tutorial_completed:
			dummy_choices.append({"id": "cv_skip_tutorial", "label": "略过试招，先下山", "style": "jade"})
		dummy_choices.append({"id": "cv_close", "label": "收剑罢手"})
		var desc := "木桩上留着新旧剑痕，桩脚两道脚印已被踩实。左慈道长此刻在清修屋内，可木桩随时能借来练手。"
		return [{"speaker": "{player_name}", "title": "演武木桩", "portrait": ART + "portraits/lin_qingyun.webp", "text": desc, "choices": dummy_choices}]

	var choices: Array = [
		{"id": "cv_start_tutorial", "label": "再练一场" if GameState.tutorial_completed else "试招切磋", "style": "crimson"}
	]
	if not GameState.tutorial_completed:
		choices.append({"id": "cv_skip_tutorial", "label": "略过试招，先下山", "style": "jade"})
	if out == "":
		choices.append({"id": "cv_zuoci_insight", "label": "请教桩前步法与习武心得", "style": "jade"})
	choices.append({"id": "cv_close", "label": "稍后再说"})

	var greeting := ""
	if out != "":
		greeting = _zuoci_revisit_text(out, won, retreated, after_huaiyin)
	elif won:
		greeting = "刚才拆木桩那几下，你已经摸着快慢时序的边儿了。想再练一场，还是听老道讲讲桩下那两道脚印？"
	elif retreated:
		greeting = "方才见势不对便先收手退步，倒不傻。老道最怕不知轻重硬冲的愣头青——要再试一回，还是聊聊步法？"
	elif GameState.tutorial_completed:
		greeting = "嫌木桩死板、先记在心里也无妨。山外活人可不按套路站着，手痒随时来练，想聊步法也行。"
	else:
		greeting = "看见桩下那两行脚印了？能抢先一步，也能给自己留一步。想先试招，还是问问老道这步法的来历？"
	return [_sage_line("zuoci", greeting, choices)]

static func _zuoci_revisit_text(out: String, won: bool, retreated: bool, after_huaiyin: bool) -> String:
	if after_huaiyin:
		var peace: bool = bool(GameState.world_flags.get("ford_peace", false)) or GameState.route_choice == "diplomacy"
		match out:
			"tempo":
				return "古渡那一回不急着硬拼、专等对方露怯，倒真把那半步空当用活了。还想活动筋骨，木桩就在院里。" if peace else "古渡硬仗打下来，能全身而退，说明你记住了出重招后的回气空当。手痒随时去院里再练。"
			"force":
				return "你嘴上说着先压步夺势，真到了古渡倒肯先算后路，这可比光靠蛮劲强得多。想再试招随时说话。" if peace else "果然按你的性子抢先压阵了！有许仲康替你兜底固然痛快，下回遇上滑手对手，可别忘了看时序。"
			_:
				return "在山上还说着双脚钉死硬接，到了古渡反倒晓得变通，看来这趟下山没白走！想再演武随时来。" if peace else "古渡虽闯过来了，可老道瞧你袖口还带着磕碰印子。硬接终究吃亏，屋里步谱多看两眼，木桩随时候着。"
	match out:
		"tempo":
			return "步谱末页已经添了你的话。%s想再练一场，老道随时奉陪。" % ("刚才那一仗也印证了快慢之差。" if won else ("肯先退一步看看虚实也不错。" if retreated else ""))
		"force":
			return "抢势压阵不是不行，只是重招耗时偏长，一击不中便要挨打。心里记着这笔账，手痒随时再练。"
		_:
			return "方才那一竹筹你该记住滋味了——双脚钉死，连老道一根竹片都躲不开。想明白怎么挪步，随时来木桩重试。"

static func inspect_prop(id: String, room: String) -> Array:
	var p_lin := ART + "portraits/lin_qingyun.webp"
	var after_huaiyin := GameState.quest_stage >= 4
	match id:
		"star_notes":
			var nh := _bag_mut(KEY_NANHUA)
			var out := nanhua_outcome()
			if room == "nanhua":
				nh["chart"] = true
				if out == "":
					return [DialogueBox.player_line("铜墨星图上九处星位皆空，一道红丝从天枢位往东牵了半寸，越过「郡城官署」的旧标，直指山南一处小渡。案角搁着两枚待落的竹签。")]
				if out == "people":
					return [DialogueBox.player_line("「南麓渡口」的竹签压在第一星旁，底下的空行已经添上五个墨迹未干的小点——那五个赶车人的名字，南华真的写进去了。" if after_huaiyin else "「南麓渡口」的竹签压在第一星旁，底下特意留了一段空白，等着记下山南活人的姓名。")]
				if out == "order":
					return [DialogueBox.player_line("第一星旁工整记着「偏东半度」，边角却另用细笔补了五个极小的点——南华终究没忍心漏掉那五个车夫。" if after_huaiyin else "第一星旁只工整写着「天枢偏东半度」，一丝多余人名也未夹带，仍是老司天官的严整法度。")]
				return [DialogueBox.player_line("「郡城官署」的竹签压在旧位上纹丝未动，旁侧半寸处的槐荫渡口却被朱笔另圈了一道——先前仓促落签，终究偏了半度。" if after_huaiyin else "「郡城官署」的竹签被郑重压在旧星位上，可那根红丝仍微微偏向东南山脚。")]
			# Outdoor scroll desk in Nanhua's yard
			if out == "" and not is_present_in("nanhua", "", false):
				return [DialogueBox.player_line("石案上刚校到一半的星简压着青石镇纸，墨痕未干。南华道长方才已进书房去核对星图；若想直接下山，顺着前头石灯便到谷门。")]
			if after_huaiyin:
				return [DialogueBox.player_line("院外校星简的末尾添了五个小点，风一吹，竹片轻响。南华把山下的回音也抄在了露天的案上。")]
			if out == "hasty":
				return [DialogueBox.player_line("院外校星简按旧历写着郡城方位，只是边角多了一行极轻的批注：「待山下实证。」")]
			return [DialogueBox.player_line("院外校星简记着山南地势，第一道引线越过山脊，正指向嵩山南麓的槐荫小渡。")]
		"shelf":
			var nh := _bag_mut(KEY_NANHUA)
			nh["shelf"] = true
			return [DialogueBox.player_line("半卷校注记着南华早年在汝南遇旱的旧事：同一场雨写了两次，一次记干支时辰，一次记哪几户的井重新有了水。卷尾朱批一行小字：「天枢初裂，偏东半度，不在郡署，而在嵩南小渡。」")]
		"leaves":
			var yj := _bag_mut(KEY_YUJI)
			yj["leaves"] = true
			if yuji_done():
				return [DialogueBox.player_line("尖叶白绒的那畦刚采过一茬，切口齐整，只留了嫩芽等晴天再长。旁边的圆叶苦草仍安安静静守在石边。")]
			return [DialogueBox.player_line("竹签下的叶子尖尖的。翻过一片，叶背沾了层白绒，怎么也拂不掉；邻畦圆叶却叶背光滑，掐断渗出微苦的汁液。")]
		"yuji_rack":
			var out := yuji_outcome()
			if out == "":
				return [DialogueBox.player_line("竹晒架上还留着雨点打湿的痕迹，几枚湿竹签粘在架边——于吉道长方才已把抢收的两盘药苗搬进药舍石碾旁了。")]
			if out == "refugees":
				return [DialogueBox.player_line("竹架已经腾空擦净，只留几片落下的白背艾叶。药舍窗隙飘出淡淡的退热汤气味。")]
			if out == "travelers":
				return [DialogueBox.player_line("竹架上新铺了一层等着天晴再采的空竹筛，风干的碎叶被于吉收进了屋里药柜。")]
			return [DialogueBox.player_line("竹架边散落着挑剩的碎叶，两份药材分得仓促，连晒架都显得空落落的。")]
		"sort":
			var yj := _bag_mut(KEY_YUJI)
			yj["asked"] = true
			var out := yuji_outcome()
			if out != "":
				match out:
					"refugees":
						return [DialogueBox.player_line("石碾槽里细细碾过一层白背艾末，残渣已经扫净，正赶着在药炉上文火熬成退热汤。")]
					"travelers":
						return [DialogueBox.player_line("石碾旁摆着一只封口严实的小瓷盒，里头是细研好的干药散，专备行路外伤急用。")]
					_:
						return [DialogueBox.player_line("石碾边摊着两张分薄了的草纸包，药末浅浅一层，闻起来药气偏淡。")]
			if bool(yj.get("sorted", false)):
				if is_present_in("yuji", room, false):
					return _yuji_relief_prompt()
				return [DialogueBox.player_line("两盘药苗已按尖叶白绒分拣清楚。该去院里告诉于吉道长，商量这一碾好药该怎么配。")]
			if is_present_in("yuji", room, false):
				return talk_yuji(room)
			return [{
				"speaker": "{player_name}",
				"title": "药舍石碾 · 辨药",
				"portrait": p_lin,
				"text": "于吉道长还在院外照看药畦，石碾旁摆着两盘淋了雨、掉了签子的药苗：一盘圆叶光滑，一盘尖叶带白绒。先分哪一盘入碾？",
				"choices": [
					{"id": "cv_leaf_round", "label": "选圆叶、叶背光滑的那盘"},
					{"id": "cv_leaf_point", "label": "选尖叶、叶背有白绒的那盘", "style": "jade"},
					{"id": "cv_close", "label": "先回院里看看药畦再动手"}
				]
			}]
		"yuji_cabinet":
			var out := yuji_outcome()
			if out == "travelers" and not GameState.claimed_rewards.has(DRESSING_REWARD):
				return [DialogueBox.player_line("药柜抽屉上贴着各地乡里的小纸条，大半已发黄。最上层摆着一只新封的素瓷盒，写着「备急外敷」。")]
			return [DialogueBox.player_line("药柜抽屉密密麻麻贴着旧纸签——阳翟、颍川、汝南，全是于吉早年行医记下的水土药性。下层另格写着「圆叶苦草仅宜外洗，不可误服」。")]
		"yuji_stove":
			match yuji_outcome():
				"refugees":
					return [DialogueBox.player_line("陶罐下松炭烧得正稳，滚出浓郁清苦的艾草药香，正等着盛给山脚炭棚的三户人家。")]
				"travelers":
					return [DialogueBox.player_line("药炉炭火压成了微温，罐里只温着半壶清茶；这一碾白背叶都拿去细研成干药散了。")]
				"split":
					return [DialogueBox.player_line("陶罐里只煮着半锅浅青色药汤，热气虽足，药味却淡得几乎被松烟盖过。")]
				_:
					return [DialogueBox.player_line("药炉里还压着一点温炭，陶罐温着清水，正等着辨清药苗再添柴下锅。")]
		"roots":
			var zc := _bag_mut(KEY_ZUOCI)
			zc["roots"] = true
			if zuoci_done():
				return [DialogueBox.player_line("松根两旁那深一浅两道脚印还印在土里——左足定轴、右足轻转，正合与左慈道长聊过的留步之意。")]
			return [DialogueBox.player_line("松根两旁各有一道脚印。左边陷得深，右边只蹭掉一层薄苔——发力全在一足，另一足随时留着挪步的余地。")]
		"steps":
			var zc := _bag_mut(KEY_ZUOCI)
			zc["steps"] = true
			match zuoci_outcome():
				"tempo":
					return [DialogueBox.player_line("步谱最后一招前的空格边新添了一行草字：「后发半拍，客亦知留步。」墨色还亮着。")]
				"force":
					return [DialogueBox.player_line("步谱空格旁新批了一句：「宁抢先势者，须算回气余步，莫贪第二剑。」")]
				"rigid":
					return [DialogueBox.player_line("步谱空格旁多了一道朱圈，批着四个字：「死站必折。」像是左慈顺手留给莽夫的警醒。")]
				_:
					return [DialogueBox.player_line("步谱在最后一招前留了个空格。旁边写着小字：「留给对手先走。」")]
		"zuoci_rack":
			var won: bool = bool(GameState.world_flags.get("cv_trial_won", false))
			if won:
				return [DialogueBox.player_line("兵架上摆的不是名刃，而是磨得发亮的木剑与缠铁短杖。你摸了摸最顺手那柄，柄上旧汗痕与方才演武时的握法分毫不差。")]
			return [DialogueBox.player_line("兵架上尽是钝木剑和加重长杖，柄部磨得发亮，刃口却从未开锋。左慈早年见过太多仗着利刃硬拼的少年，练惯了先把步子站活。")]
		"armillary_sphere":
			return [DialogueBox.player_line("残盘才靠近断环，天枢便亮了。那五个车夫都回家了。" if after_huaiyin else "青铜环的断口正合掌中的残盘。九道刻痕里，连一星微光也没有。")]
	return []

# ---------------------------------------------------------------------------
# Choice handling (returns {lines: Array, toast: String, sync_presence: bool})
# ---------------------------------------------------------------------------

static func handle_choice(choice_id: String, room: String) -> Dictionary:
	var res := {"handled": false, "lines": [], "toast": "", "sync_presence": false}
	match choice_id:
		"cv_nh_pin_ford":
			res.handled = true
			if nanhua_done():
				return res
			var nh := _bag_mut(KEY_NANHUA)
			nh["heard"] = true
			var seen: bool = bool(nh.get("shelf", false)) or bool(nh.get("chart", false))
			var praise := "好眼力，连我写在半卷边角的杂记都瞧见了。这第一道裂痕，确实落在山南那处小渡。" if seen else "不错，正是山南小渡。贫道反复校了三夜，红丝才肯落稳。"
			res.lines = [
				_sage_line("nanhua", praise),
				_sage_line("nanhua", "只是这第一枚竹签落下去，老道有一事拿不定——简上该怎么写？", [
					{"id": "cv_nh_people", "label": "把渡口与寻常乡亲的名字也留出空行写进去", "style": "jade"},
					{"id": "cv_nh_order", "label": "只记星度偏角，守住旧仪规矩，不夹私记"},
					{"id": "cv_close", "label": "容我再想想"}
				])
			]
			return res
		"cv_nh_pin_office":
			res.handled = true
			if nanhua_done():
				return res
			var nh := _bag_mut(KEY_NANHUA)
			nh["heard"] = true
			nh["misread"] = true
			res.lines = [_sage_line("nanhua", "且慢——你瞧案上红丝，它已经越过郡署旧标半寸了。若不翻一翻半卷校注，只怕这一签要落偏。你当真要按旧历定在郡城官署？", [
				{"id": "cv_nh_hasty_confirm", "label": "大势总从官府起，不必顾小渡——就定郡城官署"},
				{"id": "cv_close", "label": "容我先查查星图与半卷校注"}
			])]
			return res
		"cv_nh_people", "cv_nh_order", "cv_nh_hasty_confirm":
			res.handled = true
			if nanhua_done():
				return res
			var outcome := "people" if choice_id == "cv_nh_people" else ("order" if choice_id == "cv_nh_order" else "hasty")
			var nh := _bag_mut(KEY_NANHUA)
			nh["heard"] = true
			nh["outcome"] = outcome
			var polarity := "positive" if outcome == "people" else ("mixed" if outcome == "order" else "negative")
			var summary: String = {
				"people": "勘出天枢偏落嵩南小渡，并请南华在星图校注旁留行记录寻常姓名。",
				"order": "勘出天枢偏落嵩南小渡，仍按旧司天规矩只记星度偏角、不夹私名。",
				"hasty": "未核半卷校注便执意将天枢首签定在郡城官署，错估偏线半度。"
			}[outcome]
			var cost: String = {
				"people": "打破旧司天只记星度不记凡名的成例",
				"order": "星图暂不留寻常人名，仅存星度偏角",
				"hasty": "首签落偏，需待山下实证方能校正"
			}[outcome]
			Ledger.record({
				"event_id": "cloud_valley.nanhua_chart." + outcome,
				"quest_id": "cv_nanhua",
				"actor": "nanhua",
				"place": GameState.current_scene,
				"outcome": outcome,
				"polarity": polarity,
				"cost": cost,
				"witnesses": ["nanhua"],
				"spread": ["cloud_valley_study"],
				"summary": summary,
				"feedback_ref": "journal:cv_nanhua"
			})
			GameState.save_story_checkpoint()
			var closing: String = {
				"people": "好。贫道就照你的意思，在天枢下空出几行。等你从槐荫回来，看那空白里会落进多少活人的名字。",
				"order": "你倒比老道还守旧矩。也好，星图只留偏角，是非留给你到山下去亲眼看。",
				"hasty": "既是你执意如此，这枚竹签便先押在郡城。若山下星光从别处亮起，你我再回来改这一笔。"
			}[outcome]
			res.lines = [_sage_line("nanhua", closing)]
			if room == "nanhua":
				res.lines.append(_sage_line("nanhua", "屋内墨气重，星签既定，贫道这就到院外石案前望望山南云气。书房里的星图与校注你自便细看。"))
				res.sync_presence = true
			return res

		"cv_leaf_round":
			res.handled = true
			var yj := _bag_mut(KEY_YUJI)
			yj["asked"] = true
			yj["wrong_tries"] = int(yj.get("wrong_tries", 0)) + 1
			if is_present_in("yuji", room, false):
				res.lines = [_sage_line("yuji", "慢着，莫急落碾！圆叶那盘折断有苦浆，只能外洗，误入退热汤反而伤胃。去院里药畦翻一翻叶背，再回来分也来得及。")]
			else:
				res.lines = [DialogueBox.player_line("刚捻起一片圆叶，指尖便沾了一点辛苦黏汁——药柜旧签提过圆叶苦草不可内服。还是先去院里药畦翻看活叶，再回来分拣稳妥。")]
			return res
		"cv_leaf_point":
			res.handled = true
			var yj := _bag_mut(KEY_YUJI)
			yj["asked"] = true
			if yuji_done():
				return res
			yj["sorted"] = true
			GameState.save_story_checkpoint()
			if is_present_in("yuji", room, false):
				res.lines = [_sage_line("yuji", "正是。翻过叶背看清楚白绒，再把两盘分开。救人的事，慢这一眼值得。")]
				res.lines.append_array(_yuji_relief_prompt())
			else:
				res.lines = [DialogueBox.player_line("把尖叶带白绒的那盘仔细拣到石碾边，圆叶苦草另搁在柜角。药苗既已分清，回院里问问于吉道长这一碾打算怎么配吧。")]
			return res
		"cv_yj_refugees", "cv_yj_travelers", "cv_yj_split":
			res.handled = true
			var yj := _bag_mut(KEY_YUJI)
			if yuji_done() or not bool(yj.get("sorted", false)):
				return res
			var outcome := choice_id.trim_prefix("cv_yj_")
			yj["outcome"] = outcome
			var polarity := "positive" if outcome == "refugees" else ("mixed" if outcome == "travelers" else "negative")
			var summary: String = {
				"refugees": "辨清白背药苗后，请于吉全数熬成退热汤送往山脚炭棚流民。",
				"travelers": "辨清白背药苗后，请于吉研成干药留舍备外伤急用，山脚棚户待天晴补采。",
				"split": "辨清药苗后执意将仅够一碾的药材对半稀释，两头皆失足量药效。"
			}[outcome]
			var cost: String = {
				"refugees": "药舍不另留个人备急外敷散",
				"travelers": "山脚三户流民须待天晴再补煎退热药",
				"split": "药量减半，煎汤偏淡、外敷散偏薄"
			}[outcome]
			Ledger.record({
				"event_id": "cloud_valley.yuji_herbs." + outcome,
				"quest_id": "cv_yuji",
				"actor": "yuji",
				"place": GameState.current_scene,
				"outcome": outcome,
				"polarity": polarity,
				"cost": cost,
				"witnesses": ["yuji"],
				"spread": ["cloud_valley_pharmacy"],
				"summary": summary,
				"feedback_ref": "journal:cv_yuji"
			})
			GameState.save_story_checkpoint()
			var reply: String = {
				"refugees": "好个不贪备药的性子。这锅退热汤老道亲自看火，赶在午后托樵夫送去山脚。",
				"travelers": "乱世走夜路，手边有救急药才能活到救下一批人。我把干药封成一匣留在药舍，你真挂了彩再回来取——棚户那边，等雾散我另去采新叶。",
				"split": "也罢，照你说的对半分开。只是药性讲君臣分量，水兑薄了、散研浅了，只怕两边都难见全效。"
			}[outcome]
			res.lines = [_sage_line("yuji", reply)]
			if room.is_empty():
				res.lines.append(_sage_line("yuji", "院里晒架已收妥，老道这就端着药盘进药舍起火。回头要说话，进屋找我便是。"))
				res.sync_presence = true
			return res
		"cv_yj_use_dressing":
			res.handled = true
			if yuji_outcome() != "travelers":
				return res
			if GameState.claimed_rewards.has(DRESSING_REWARD):
				res.lines = [_sage_line("yuji", "那匣备急外敷散前番已经用尽了，如今只剩空瓷盒。")]
				return res
			if not _party_needs_dressing():
				res.lines = [_sage_line("yuji", "眼下你与同伴并无外伤，这匣干药先封着，真带伤回谷再来开封。")]
				return res
			if GameState.claim_reward_once(DRESSING_REWARD, {}):
				for cid in GameState.party_order:
					if GameState.party.has(cid):
						GameState.party[cid]["hp"] = GameState.get_effective_stats(cid)["max_hp"]
				GameState.state_changed.emit()
				GameState.save_story_checkpoint()
				AudioManager.play_sfx("fanfare")
				res.toast = "已用去药舍备急外敷散（仅此一次），道长为队伍敷药，气血恢复。"
				res.lines = [_sage_line("yuji", "解开素瓷封口，把这匣白背药散敷上吧。药已用尽，往后再下山，仍要多留三分神。")]
			return res

		"cv_zuoci_insight":
			res.handled = true
			if zuoci_done():
				return res
			var zc := _bag_mut(KEY_ZUOCI)
			zc["heard"] = true
			var won: bool = bool(GameState.world_flags.get("cv_trial_won", false))
			var retreated: bool = bool(GameState.world_flags.get("cv_trial_retreated", false))
			var clue: bool = bool(zc.get("roots", false)) or bool(zc.get("steps", false))
			var story := "老道年轻时见过一位狠剑客，一鼓作气劈碎三面木盾，转头却栽在一个瘸腿老枪手手里——人家啥也没干，只往后滑了半步，等他那口气泄干净才出枪。"
			var bridge := "刚才你拆过木桩，该体会到出重招后回气有多慢。" if won else ("方才你懂得先撤步观势，比闷头硬撞强。" if retreated else ("你既留心过松根脚印或屋里步谱，该明白老道的意思。" if clue else "松根脚印与屋里步谱都在近旁，你不妨想想："))
			res.lines = [
				_sage_line("zuoci", story),
				_sage_line("zuoci", bridge + "前头撞见势大力沉的莽汉，你只剩一口气力，这一步怎么落？", [
					{"id": "cv_zc_tempo", "label": "留半步空当，等对方先出重招露怯再抢间隙", "style": "jade"},
					{"id": "cv_zc_force", "label": "宁可露空，也要抢在他站稳前倾力压步"},
					{"id": "cv_zc_rigid", "label": "双脚钉死硬接，不退半步才算有胆"},
					{"id": "cv_close", "label": "我先去木桩或步谱看看再答"}
				])
			]
			return res
		"cv_zc_tempo", "cv_zc_force", "cv_zc_rigid":
			res.handled = true
			if zuoci_done():
				return res
			var outcome := choice_id.trim_prefix("cv_zc_")
			var zc := _bag_mut(KEY_ZUOCI)
			zc["heard"] = true
			zc["outcome"] = outcome
			var polarity := "positive" if outcome == "tempo" else ("mixed" if outcome == "force" else "negative")
			var summary: String = {
				"tempo": "悟出松根留步与步谱空格之意，以半步余地抢敌回气间隙。",
				"force": "主张抢步先压敌势，左慈提醒须紧盯重招耗时与身后破绽。",
				"rigid": "主张双脚钉死硬接，遭左慈以竹筹轻点破势，记下滞步之戒。"
			}[outcome]
			var cost: String = {
				"tempo": "舍弃盲目先手，须耐住半拍观察敌势",
				"force": "先手抢压易留长时序破绽，一击不中即受制",
				"rigid": "步法僵直当场落于下风，待实战再改"
			}[outcome]
			Ledger.record({
				"event_id": "cloud_valley.zuoci_stance." + outcome,
				"quest_id": "cv_zuoci",
				"actor": "zuoci",
				"place": GameState.current_scene,
				"outcome": outcome,
				"polarity": polarity,
				"cost": cost,
				"witnesses": ["zuoci"],
				"spread": ["cloud_valley_training"],
				"summary": summary,
				"feedback_ref": "journal:cv_zuoci"
			})
			GameState.save_story_checkpoint()
			var reply: String = {
				"tempo": "哈哈，一点就透！左脚定轴、右脚留空，把最后那半拍让给对手犯错。你这身子骨虽嫩，脑子倒活络。",
				"force": "好一股抢先手的辣劲！敢压步不是坏事，可记住了——重招耗时越长，漏给旁人的空当就越大，别把退路全堵死。",
				"rigid": "啪！——瞧见老道手里的竹筹没有？你双脚一钉死，连老道随手一磕都挪不开身。胆气不是站在原地挨打，这笔亏吃在山上，总比丢在山下强。"
			}[outcome]
			res.lines = [_sage_line("zuoci", reply)]
			if room.is_empty():
				res.lines.append(_sage_line("zuoci", "这话有意思，老道回清修屋记在步谱边上。木桩还立在院里，手痒随时接着练！"))
				res.sync_presence = true
			return res
	return res

# ---------------------------------------------------------------------------
# JourneyLog optional entries (only visible once the player engages each sage)
# ---------------------------------------------------------------------------

static func journal_entries() -> Dictionary:
	var out := {}
	var nh := _bag(KEY_NANHUA)
	if not nh.is_empty():
		var oc := nanhua_outcome()
		var target := "查看南华书房里的星图与半卷校注，再与南华商议首签落点。"
		var reward := "影响星图校注、南华去向与槐荫回谷复盘回响（无额外属性或银两）。"
		match oc:
			"people":
				target = "已定嵩南小渡并留行录名；南华已移至院外校星简旁。"
				reward = "已成：星图留行记寻常姓名，回谷及槐荫复盘留记。"
			"order":
				target = "已定嵩南小渡并按旧规只记偏角；南华已移至院外校星简旁。"
				reward = "已成：星图守旧规记星度偏角，回谷及槐荫复盘留记。"
			"hasty":
				target = "未核半卷便将首签定在郡城官署，待山下实证对照。"
				reward = "失策：首签偏落旧位，回谷后南华与星图留此教训。"
		out["cv_nanhua"] = {
			"title": "错简观象",
			"category": "side",
			"category_label": "支线",
			"reason": "天枢初裂偏东半度，南华请我一并核对书房星图与半卷校注。",
			"target": target,
			"reward": reward,
			"state": {"people": "done", "order": "done", "hasty": "failed"}.get(oc, "current"),
			"ledger": Ledger.for_quest("cv_nanhua")
		}

	var yj := _bag(KEY_YUJI)
	if not yj.is_empty():
		var oc := yuji_outcome()
		var target := "到药畦翻看活叶，再在石碾或向于吉分辨两盘雨后药苗。"
		if bool(yj.get("sorted", false)) and oc == "":
			target = "两盘药苗已分清，回报于吉商议这仅够一碾的药材该怎么配。"
		var reward := "按抉择决定煎汤济世或留药舍一次备急外敷散（非无限回复），影响回谷反馈。"
		match oc:
			"refugees":
				target = "全数熬成退热汤托樵夫送往山脚炭棚；于吉已进药舍看火。"
				reward = "已成：山脚棚户获退热汤，药舍不另留个人备药，回谷有樵夫回音。"
			"travelers":
				var used := GameState.claimed_rewards.has(DRESSING_REWARD)
				target = "研成干药留舍备急（已用尽）；山脚棚户待天晴补采。" if used else "研成干药留于吉药舍备外伤急用（尚存一次）；山脚棚户待天晴补采。"
				reward = "已成：于吉药舍备急外敷散（限用一次，已用尽）；棚户缓待晴日。" if used else "已成：于吉药舍备急外敷散（限用一次，带伤回谷可取）；棚户缓待晴日。"
			"split":
				target = "仅够一碾的药材被对半稀释，两头皆未足量；于吉已进药舍。"
				reward = "失策：药效两头落空，无备急药散，回谷留此憾事。"
		out["cv_yuji"] = {
			"title": "雨后辨药",
			"category": "side",
			"category_label": "支线",
			"reason": "山雨冲乱了两盘药苗竹签，净叶又仅够配一碾足量药材。",
			"target": target,
			"reward": reward,
			"state": {"refugees": "done", "travelers": "done", "split": "failed"}.get(oc, "current"),
			"ledger": Ledger.for_quest("cv_yuji")
		}

	var zc := _bag(KEY_ZUOCI)
	if not zc.is_empty():
		var oc := zuoci_outcome()
		var target := "看看院里松根脚印或清修屋步谱，再与左慈谈谈临敌留步之见。"
		var reward := "影响左慈步谱批注、去向与战后/回谷点评（不锁流派，无额外属性）。"
		match oc:
			"tempo":
				target = "以半步空当抢敌回气间隙；左慈已回清修屋批注步谱，木桩仍可随时试招。"
				reward = "已成：步谱留记留步心得，回谷按古渡行径点评。"
			"force":
				target = "以先手压步论武；左慈已回清修屋批注步谱，提醒留心重招耗时。"
				reward = "已成：步谱留记抢势之戒，回谷按古渡行径点评。"
			"rigid":
				target = "主张双脚钉死硬接，被左慈以竹筹点破；可随时在木桩重练印证。"
				reward = "失策：步谱朱圈记下滞步教训，木桩仍随时开放试招。"
		out["cv_zuoci"] = {
			"title": "桩前留步",
			"category": "side",
			"category_label": "支线",
			"reason": "左慈在演武院松根与屋内步谱间留下了关于快慢进退的门道。",
			"target": target,
			"reward": reward,
			"state": {"tempo": "done", "force": "done", "rigid": "failed"}.get(oc, "current"),
			"ledger": Ledger.for_quest("cv_zuoci")
		}
	return out
