extends RefCounted

# A docket belongs to one public register. Neither the other case nor a hero's
# recruitment is proof that this register has reopened.
const BOOKS := {
	"relief": {"name": "救荒口粮", "flag": "xuchang_case_resolved", "route": "xuchang_route",
		"hold": "调粮令未撤，西仓这笔还不能发。",
		"notes": {"wisdom": "伪印已勘破，照原簿发粮。", "benevolence": "乡亲联名作证，救荒粮归还原户。", "courage": "西仓追回的粮已点清，照册放粮。"}},
	"seed": {"name": "屯田籽种", "flag": "xunyu_tuntian_resolved", "route": "xunyu_route",
		"hold": "田界未定，籽种还须留仓。",
		"notes": {"lawful_audit": "鱼鳞簿勘合，照原田数分种。", "compromise": "只按议定的七成田分种，秋后复核。", "defense_battle": "界桩保住了，照护下的田亩分种。"}}
}
const CLERK := "xuchang_clerk_cheng"
const AUNT := "xuchang_refugee"
const QUEST := "xuchang_rations"

static func available(book: String) -> bool:
	return BOOKS.has(book) and bool(GameState.world_flags.get(BOOKS[book].flag, false))

static func note(book: String) -> String:
	var row: Dictionary = BOOKS[book]
	if not available(book):
		return row.hold
	return row.notes.get(GameState.world_flags.get(row.route, ""), "已开册，照册配给。")

static func event(book: String, step: String) -> String:
	return "xuchang.rations.%s_%s" % [book, step]

static func issued(book: String) -> bool:
	return available(book) and BehaviorLedger.npc_knows(CLERK, event(book, "issued"))

static func delivered(book: String) -> bool:
	return issued(book) and BehaviorLedger.npc_knows(AUNT, event(book, "delivered"))

static func loaded(book: String) -> bool:
	return bool(GameState.world_flags.get("xuchang_cart_" + book, book == "relief"))

static func register_line(book: String) -> String:
	var status := ""
	if delivered(book) and BehaviorLedger.npc_knows(CLERK, event(book, "delivered")):
		status = " 茶亭已回单。"
	elif issued(book):
		status = " 凭单在你手上，送茶亭阿婶。"
	return BOOKS[book].name + " · " + note(book) + status

static func register_choices() -> Array:
	var choices := []
	for book in BOOKS:
		if available(book) and not issued(book):
			choices.append({"id": "issue_" + book, "label": "替茶亭领「%s」凭单" % BOOKS[book].name, "style": "jade"})
	choices.append({"id": "xc_leave", "label": "合上配给册"})
	return choices

static func aunt_choices() -> Array:
	var choices := []
	for book in BOOKS:
		if issued(book) and not delivered(book):
			choices.append({"id": "deliver_" + book, "label": "递上「%s」凭单，帮阿婶叫号" % BOOKS[book].name, "style": "jade"})
	return choices

static func record(book: String, handover: bool) -> bool:
	if not available(book) or issued(book) != handover or delivered(book):
		return false
	var step := "delivered" if handover else "issued"
	# The player carries the slip. Only the clerk sees it issued. The returned
	# stub informs the bureau of receipt without making it a witness at the tea stall.
	return BehaviorLedger.record({
		"event_id": event(book, step), "quest_id": QUEST, "outcome": step,
		"actor": AUNT if handover else CLERK, "witnesses": [AUNT if handover else CLERK],
		"spread": ["xuchang_yamen_outer"] if handover else [],
		"summary": ("茶亭按号接收%s，回单送交官署。" if handover else "程简核册签发%s凭单。") % BOOKS[book].name
	})
