extends RefCounted

# The stamped sample belongs to the next firing. It never consumes the
# little guest's bowl, or depends on where the grain cart has got to.
const FATHER := "陶匠 · 缪伯"
const GIRL := "缪小满"
const LATER := {"id":"stamp_leave","label":"容我再想想"}
const Ledger := preload("res://scripts/systems/behavior_ledger.gd")

static func state() -> String:
	return GameState.world_flags.get("potter_stamp","")

static func _remember(next: String) -> void:
	GameState.world_flags.potter_stamp = next
	GameState.save_story_checkpoint()

static func _seated() -> bool:
	return GameState.world_flags.get("huaiyin_potter_guest","") in ["table","mat"]

static func daughter() -> Array:
	match state():
		"shared":
			return [{"speaker":GIRL,"text":"第一个客人回来了。我爹忙着掏钱，人家却说，照那小月牙，再来十只！给你留的药罐在修坯案上。"}]
		"single":
			return [{"speaker":GIRL,"text":"爹把工钱搁在我窗下。我把印子削了，钱没拿。那张案子往后只做粗活，不替外客封药了。"}]
		"sample":
			return [{"speaker":GIRL,"text":"样坯没裂。你去门外给爹看，他舍不得当着我的面，讲一窑柴值多少钱。"}]
		"":
			_remember("heard")
	return [
		{"speaker":GIRL,"text":"五只旧碗上的小月牙，都是我按的。头一回按歪了，爹拿袖子遮着，硬不许师兄抹掉。"},
		{"speaker":GIRL,"text":"这回一窑都是我做的，客商却说只收爹的大月牙。爹让把小的刮了。我说，往后裂了，客人凭什么找我赔？"},
		{"speaker":GIRL,"text":"你摸摸修坯案上的泥，替我试一枚双印吧。爹就在院门外，听他怎么说也好。"}]

static func bench() -> Array:
	match state():
		"shared":
			var count := GameState.get_item_count("cloud_valley_herbs")
			return [{"speaker":GIRL,"text":"小罐也是我烧的。两包草药散捣膏封一匣，省得交手时连敷两回。你身上有 %d 包。" % count,
				"choices":[{"id":"stamp_balm","label":"用两包云谷草药散，封一匣金疮药"},LATER]}]
		"single":
			return [DialogueBox.player_line("修坯刀洗得雪亮。一团刮下来的湿泥里，还留着半个月牙。")]
		"sample":
			return [DialogueBox.player_line("沿厚圈足浅浅一捺，大小两弯都在。样坯可以拿去给院外的缪伯看了。")]
		"":
			return [DialogueBox.player_line("案边几粒泥珠穿着细孔。小满把修坯剩下的泥搓成了珠子，正搁在这儿晾。")]
	return [{"speaker":"修坯矮案","text":"大印落在碗底正中。旁边薄得透光，外圈垫脚的泥倒厚实。",
		"choices":[{"id":"stamp_deep","label":"紧挨大印，深按一下"},{"id":"stamp_light","label":"托着碗，在圈足上浅按"},LATER]}]

static func father(extra: String) -> Array:
	var lines := []
	if extra != "":
		lines.append({"speaker":FATHER,"text":extra})
	match state():
		"shared":
			lines.append({"speaker":FATHER,"text":"收碗的问，小月牙是哪一家的？我说，门里那位缪师傅。嘿，我闺女当时手里那团泥啊，转了八圈没停。"})
		"single":
			lines.append({"speaker":FATHER,"text":"钱一文不少。小满从早到晚叫我师傅，一声爹也没叫。那窑已经封火，改不了了。"})
		_:
			if not GameState.world_flags.has("potter_risk"):
				GameState.world_flags.potter_risk = true
				GameState.save_story_checkpoint()
			var options := []
			if state() == "sample":
				if _seated():
					options.append({"id":"stamp_favor","label":"提起给阿梨留的座，请他也给小满留个地方"})
				options.append({"id":"stamp_silver","label":"出十二两担柴钱，让双印上窑（不退）"})
				lines.append({"speaker":FATHER,"text":"这小印落在圈足上，倒稳。可客商真要退货，十二两柴钱谁来担？","choices":options})
			else:
				lines.append({"speaker":FATHER,"text":"我知道她不服。这一窑吃掉十二两柴钱，退回来，娘俩喝西北风？除非让我见见压不裂碗的双印。","choices":options})
			options.append({"id":"stamp_single","label":"答应刮去小满的印（合印失败，不能封药）"})
			options.append(LATER)
	return lines

static func choose(id: String) -> Array:
	if id == "stamp_balm" and state() == "shared":
		if not GameState.remove_item("cloud_valley_herbs",2):
			return [{"speaker":GIRL,"text":"凑足两包再来吧。药少了，糊不住伤口。"}]
		GameState.add_item("jinchuang_balm")
		GameState.save_story_checkpoint()
		return [DialogueBox.player_line("将药末捣匀，压实，泥封上按一道小月牙。草药散少了两包，得金疮药一匣。")]
	if state() not in ["heard","sample"]:
		return []
	match id:
		"stamp_deep":
			return [DialogueBox.player_line("指下一凉，透了。小满把坯揉回一团，轻轻翻出底下一圈厚泥。")] + bench()
		"stamp_light":
			_remember("sample")
			return [DialogueBox.player_line("手心托住碗心，指甲只往圈足里送了半分。小满把双印样坯放进我手里，请我带给门外的爹。")]
		"stamp_single":
			_remember("single")
			Ledger.record({
				"event_id": "huaiyin.potter_stamp.single_sealed",
				"quest_id": "stamp",
				"actor": "potter",
				"place": GameState.current_scene,
				"outcome": "single_sealed",
				"polarity": "negative",
				"cost": "封窑独印，小满撤碗且不再对外封药",
				"witnesses": ["potter", "potter_daughter"],
				"spread": ["huaiyin_west_alley", "huaiyin_potter_yard"],
				"summary": "顺从客商旧规替缪伯答应独印，保住窑钱却关了小满的印与封药工位。",
				"feedback_ref": "journal:stamp"
			})
			GameState.save_story_checkpoint()
			return [{"speaker":FATHER,"text":"行，我去封窑。劳你别进院里说是你劝的。她往后若要怨，怨我一个就够了。"}]
		"stamp_favor","stamp_silver":
			if state() != "sample":
				return []
			var reply := "这十二两我收下。她那道印若真能招来回头客，往后我这道倒该往旁边挪挪。"
			if id == "stamp_silver":
				if GameState.gold < 12:
					return [{"speaker":FATHER,"text":"你身上也不够十二两。别去借，我再等一等。"}]
				GameState.gold -= 12
			else:
				if not _seated():
					return []
				reply = "阿梨……是啊。连个不相干的娃娃，我们都肯挪出个位子。倒容不下亲闺女半枚指印？这柴钱我担。"
			_remember("shared")
			var by_silver := id == "stamp_silver"
			Ledger.record({
				"event_id": "huaiyin.potter_stamp.shared_silver" if by_silver else "huaiyin.potter_stamp.shared_favor",
				"quest_id": "stamp",
				"actor": "potter",
				"place": GameState.current_scene,
				"outcome": "shared_silver" if by_silver else "shared_favor",
				"polarity": "positive",
				"cost": "垫付银 12 两担柴钱" if by_silver else "凭给阿梨留座之约说情",
				"witnesses": ["potter", "potter_daughter"],
				"spread": ["huaiyin_west_alley", "huaiyin_potter_yard", "huaiyin_shop_interior"],
				"summary": "垫付十二两柴钱，保住父女双月牙印并开启修坯案封药。" if by_silver else "以正屋替阿梨留座的旧情说动缪伯，免去柴钱并开启父女双印与封药。",
				"feedback_ref": "journal:stamp"
			})
			GameState.save_story_checkpoint()
			return [{"speaker":FATHER,"text":reply},{"speaker":FATHER,"text":"大小月牙一道烧！再给你搭一排小药罐。带两包云谷草药散到院里修坯案，让小满替你封药。"}]
	return []

static func journal() -> Dictionary:
	var aim := "在缪家陶院的修坯案试印，或出院听听缪伯的难处。"
	var why := "小满想在自己拉的碗上留印。客商只认她爹的月牙。"
	if GameState.world_flags.has("potter_risk"):
		why += " 缪伯怕退货，白赔十二两柴钱。"
	var reward := "成双印可开启陶院修坯案封药（2 包云谷草药散封 1 匣金疮药），并得百工药肆兰姑瓷罐补药每味减 5 两；独印则封窑失此工位。"
	match state():
		"sample": aim = "拿双印样坯，给陶院门外的缪伯看。"
		"shared":
			aim = "父女同印。陶院修坯案能用两包云谷草药散封一匣金疮药。"
			reward = "已开启：修坯案封药（2 包草药散 → 1 匣金疮药）；兰姑补药每味减 5 两。"
		"single":
			aim = "我替缪伯答应独印，小满收了样，不再替我封药。"
			reward = "已关闭：封窑独印，修坯案不再对外封药，无瓷罐补药优惠。"
	return {
		"title": "谁的月牙",
		"category": "side",
		"category_label": "支线",
		"reason": why,
		"target": aim,
		"reward": reward,
		"state": {"shared": "done", "single": "failed"}.get(state(), "current"),
		"ledger": Ledger.for_quest("stamp")
	}
