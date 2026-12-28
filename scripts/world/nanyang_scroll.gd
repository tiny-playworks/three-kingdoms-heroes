extends RefCounted

# Nanyang cross-city honor story ("宛西驿的半卷左氏").
# Links Wan West Post (Guan Yu & Zhao Yun's shared frontier benefactor Elder Han)
# with Xuchang Wenyuan Bookshop (Zhou Wen). Rewards heirloom accessories,
# protagonist secret art qualification ("san_she_counter"), and cross-city human-favor echoes.
const ENDING_REWARDS := {
	"guanyu": {"item": "chunqiu_yijie_seal", "jp": 40, "benevolence": 4, "courage": 3},
	"zhaoyun": {"item": "changshan_xinma_fu", "jp": 40, "benevolence": 4, "wisdom": 3},
	"keeper": {"item": "wanxi_courier_knot", "jp": 40, "benevolence": 5, "wisdom": 2}
}

static func ending() -> String:
	return String(GameState.world_flags.get("ny_scroll_ending", ""))

static func is_found() -> bool:
	return bool(GameState.world_flags.get("ny_scroll_found", false))

static func is_reunited() -> bool:
	return bool(GameState.world_flags.get("ny_scroll_reunited", false))

static func has_secret_art() -> bool:
	return bool(GameState.world_flags.get("qual_wanxi_zuozhuan", false))

static func can_ask_zhouwen() -> bool:
	return is_found() and not is_reunited()

static func _lines(id: String) -> Array:
	return DataRegistry.nanyang_lines("zuo_" + id)

static func _remember(key: String) -> void:
	if not GameState.world_flags.get(key, false):
		GameState.world_flags[key] = true
		GameState.save_story_checkpoint()

static func desk_hint() -> String:
	match ending():
		"guanyu": return "案上供着关羽抄录的义卷"
		"zhaoyun": return "廊柱悬着赵云驿路避险图"
		"keeper":
			return "油布全卷（剑理已悟）" if has_secret_art() else "油布全卷 · 剑意待参"
		_:
			if is_reunited():
				return "可合璧《左氏》与旧印"
			if is_found():
				return "半卷《左氏》待合许昌印"
			return "案角压着半卷旧书"

static func zhouwen_echo() -> String:
	match ending():
		"guanyu": return " 听说关云长把韩老丈的《左氏》誊抄留驿了，老友一生重信，终究没有白费。"
		"zhaoyun": return " 闻说赵子龙将老丈的驿路图悬在宛西廊前护着流民，小店听来也觉心里踏实。"
		"keeper": return " 宛西古驿已将韩老丈的全卷好生供着，日后河东与常山故人经过，总能得个念想。"
		_: return ""

static func keeper_echo() -> String:
	match ending():
		"guanyu": return " 关壮士手书的那份《左氏》抄本，过路的河东乡亲见了无不红着眼眶道谢呢。"
		"zhaoyun": return " 赵将军挂在廊下的避险图真是救了急，这几日北来挑夫再没走错过岔口。"
		"keeper": return " 韩老丈那卷书我天天掸灰收着，等河东或常山的老相识路过，准能一眼认出来。"
		_: return ""

static func elder_echo() -> String:
	match ending():
		"guanyu": return "对了，听说西驿那份韩老丈的《左氏》已经由关壮士亲笔誊好了！当年老丈冒着掉脑袋的干系开锁救义，解良人世世代代都记着呢！"
		"zhaoyun": return "听说西驿挂出了韩老丈遗下的驿路避险图！俺虽没赶上见过赵将军本人，可他替乡亲铺平的道儿，咱河东逃难人打心里念他的好！"
		"keeper": return "西驿老掌柜托人捎话说，韩老丈留下的全卷终于合璧收好了。若少侠日后携关壮士或常山故人同去翻看，说不定还能再悟出点门道！"
		_: return ""

static func tea_echo() -> String:
	match ending():
		"guanyu": return " 近来客商都念叨宛西古驿那卷关壮士重抄的《左氏》，说韩老丈当年没看错人！"
		"zhaoyun": return " 听说宛西古驿廊下挂了赵将军手绘的北道避险图，过路信使个个赞不绝口呢！"
		"keeper": return " 听说宛西古驿供着一卷故人遗下的全本《左氏》，好些河东老客专程绕去拜了一回。"
		_: return ""

static func refugee_echo() -> String:
	match ending():
		"zhaoyun": return "廊下那幅驿路避险图是赵将军替咱们悬的，北边来的乡亲顺着图再也不怕迷路啦。"
		"guanyu": return "古驿案头摆着关壮士抄的义卷，大家伙儿瞧见那手好字，心里都亮堂得很。"
		"keeper": return "老掌柜说那卷旧书是一位老驿官留下的念想，咱路过总忍不住多看两眼。"
		_: return ""

static func journal() -> String:
	if not is_found():
		return ""
	match ending():
		"guanyu":
			return "宛西《左氏》已由关羽誊清留驿，获【春秋义节印】，已解锁【三舍蓄锋斩】。"
		"zhaoyun":
			return "宛西《左氏》已由赵云悬图护民，获【常山信马符】，已解锁【三舍蓄锋斩】。"
		"keeper":
			if has_secret_art():
				return "宛西《左氏》已交古驿妥存，并参透卷末剑意，已解锁【三舍蓄锋斩】。"
			return "宛西《左氏》已交古驿代存；卷末剑意尚待携关羽或赵云同访参悟。"
		_:
			if is_reunited():
				return "已自许昌文渊书肆取回后半卷《左氏》与旧印，待返南阳宛西古驿合璧安顿。"
			return "在宛西古驿拾得半卷《左氏》与旧驿残符，待赴许昌文渊书肆寻访周掌柜。"

static func desk() -> Array:
	var end := ending()
	if end != "":
		if end == "keeper" and not has_secret_art():
			var squad := GameState.get_battle_squad()
			if squad.has("guanyu"):
				GameState.unlock_qualification("wanxi_zuozhuan", "三舍蓄锋斩（宛西《左氏》）")
				GameState.save_story_checkpoint()
				return _lines("revisit_enlighten_guanyu")
			if squad.has("zhaoyun"):
				GameState.unlock_qualification("wanxi_zuozhuan", "三舍蓄锋斩（宛西《左氏》）")
				GameState.save_story_checkpoint()
				return _lines("revisit_enlighten_zhaoyun")
			return _lines("after_keeper_hint")
		if end == "keeper":
			return _lines("after_keeper_done")
		return _lines("after_" + end)
	if is_reunited():
		return _endings()
	if is_found():
		return _lines("desk_waiting")
	return _lines("desk")

static func _endings() -> Array:
	var squad := GameState.get_battle_squad()
	var has_gy := squad.has("guanyu")
	var has_zy := squad.has("zhaoyun")
	var intro: Array = []
	if has_gy:
		intro.append_array(_lines("return_guanyu"))
	if has_zy:
		intro.append_array(_lines("return_zhaoyun"))
	var choices := _lines("resolve_choose")
	choices[0].choices = choices[0].choices.filter(func(c):
		if c.id == "ny_scroll_end_guanyu": return has_gy
		if c.id == "ny_scroll_end_zhaoyun": return has_zy
		return true
	)
	return intro + choices

static func _grant_reunited(scene: ExplorationScene, dialogue_lines: Array) -> void:
	_remember("ny_scroll_reunited")
	GameState.add_virtues(3, 0, 0)
	AudioManager.play_sfx("fanfare")
	scene.hud.show_toast("取回后半卷《左氏》与旧驿铜印（智 +3），可返南阳宛西古驿合卷！")
	scene.dialogue.start_dialogue(dialogue_lines)

static func choose(scene: ExplorationScene, id: String) -> void:
	var key := id.trim_prefix("ny_scroll_")
	var squad := GameState.get_battle_squad()
	match key:
		"open":
			_remember("ny_scroll_found")
			var out: Array = _lines("desk_found")
			if squad.has("guanyu"):
				out.append_array(_lines("desk_guanyu"))
			if squad.has("zhaoyun"):
				out.append_array(_lines("desk_zhaoyun"))
			scene.dialogue.start_dialogue(out)
		"ask_zhou":
			if not can_ask_zhouwen():
				return
			var has_gy := squad.has("guanyu")
			var has_zy := squad.has("zhaoyun")
			if has_gy and has_zy:
				_grant_reunited(scene, _lines("xuchang_both"))
			elif has_gy:
				_grant_reunited(scene, _lines("xuchang_guanyu"))
			elif has_zy:
				_grant_reunited(scene, _lines("xuchang_zhaoyun"))
			else:
				scene.dialogue.start_dialogue(_lines("xuchang_quiz"))
		"quiz_wrong1":
			scene.dialogue.start_dialogue(_lines("xuchang_wrong1"))
		"quiz_wrong2":
			scene.dialogue.start_dialogue(_lines("xuchang_wrong2"))
		"quiz_right":
			if can_ask_zhouwen():
				_grant_reunited(scene, _lines("xuchang_quiz_pass"))
		"end_guanyu", "end_zhaoyun", "end_keeper":
			if not is_reunited() or ending() != "":
				return
			var end_key := key.trim_prefix("end_")
			if end_key == "guanyu" and not squad.has("guanyu"):
				return
			if end_key == "zhaoyun" and not squad.has("zhaoyun"):
				return
			var rw: Dictionary = ENDING_REWARDS[end_key].duplicate(true)
			if GameState.claim_reward_once("nanyang_zuozhuan_done", rw):
				GameState.world_flags["ny_scroll_ending"] = end_key
				if end_key in ["guanyu", "zhaoyun"]:
					GameState.unlock_qualification("wanxi_zuozhuan", "三舍蓄锋斩（宛西《左氏》）")
				AudioManager.play_sfx("fanfare")
				GameState.save_story_checkpoint()
				var item_name := String(DataRegistry.get_item(String(rw["item"])).get("name", ""))
				scene.hud.show_toast("宛西《左氏》已安顿！获【%s】，全队基础 JP +40。" % item_name)
				scene.dialogue.start_dialogue(_lines("end_" + end_key))
