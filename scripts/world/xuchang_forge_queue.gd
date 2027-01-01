extends RefCounted

# Xuchang Civic Life Quest (R65): 「炉火不等人」
# Approved via Issue #10 Muse revision (comment 8272125328) & Director review (8272073380).
# - Two competing orders share one furnace: Prefectural Army Weapons vs Spring Plowshares.
# - Real physical actions: inspect & sort charcoal at the side-lane cart (lowers cost 60->45 &
#   enables residual-heat workflow), request official charcoal voucher from Clerk Cheng Jian at
#   Yamen outer desk, or rearrange forging sequence at the Armory interior workbench.
# - 4 mutually exclusive outcomes with distinct costs/consequences, persisted in BehaviorLedger:
#     1. charcoal_paid (mixed)   : Advance silver (45 checked / 60 unchecked), both orders done,
#                                  earns priority furnace slot (NOT universal discount), Cheng notes
#                                  bypassing official voucher.
#     2. reordered (positive)    : Verify charcoal + reorder sequence at workbench + 15 silver fuel
#                                  gap; both orders delivered on time within regulations; earns
#                                  priority slot & clean official sign-off.
#     3. army_first (mixed)      : Push official voucher through Cheng (0 silver cost); army order
#                                  on time (+30 silver fee), Aman's spring plowshares delayed.
#     4. tools_first (negative)  : Rush plowshares first; Aman on time, army order late -> public
#                                  reprimand posted on Zhuque Avenue notice board + 30 silver fine
#                                  (player may cover 30 silver or use real Xuchang case evidence to
#                                  petition Cheng to halve fine to 15 -> records fine_borne mixed
#                                  while preserving original tools_first record).
# - Non-participation stays strictly neutral (0 ledger entries, no locks, no penalties).
# - All one-time rewards guarded by GameState.claim_reward_once("xuchang_forge_queue_reward").

const Ledger := preload("res://scripts/systems/behavior_ledger.gd")

const FLAG_KEY := "xuchang_forge_queue"
const REWARD_ID := "xuchang_forge_queue_reward"

const EV_CHARCOAL_VERIFIED := "xuchang.forge_queue.charcoal_checked"
const EV_VOUCHER_STAMPED := "xuchang.forge_queue.voucher_stamped"
const EV_PLAN_REORDERED := "xuchang.forge_queue.plan_reordered"

const EV_PAID := "xuchang.forge_queue.charcoal_paid"
const EV_REORDERED := "xuchang.forge_queue.reordered"
const EV_ARMY_FIRST := "xuchang.forge_queue.army_first"
const EV_TOOLS_FIRST := "xuchang.forge_queue.tools_first"
const EV_FINE_BORNE := "xuchang.forge_queue.fine_borne"

const COST_CHARCOAL_UNCHECKED := 60
const COST_CHARCOAL_CHECKED := 45
const COST_REORDER_FUEL := 15
const COST_ARMY_FEE := 30
const COST_FINE_FULL := 30
const COST_FINE_PETITION := 15
const COST_PRIORITY_HONE := 25

const P_XING := "res://assets/art_han25d/portraits/xuchang_smith_xing.webp"
const P_CHENG := "res://assets/art_han25d/portraits/xuchang_clerk_cheng.webp"
const P_AMAN := "res://assets/art_han25d/portraits/xuchang_farmer_aman.webp"
const P_HAULER := "res://assets/art_han25d/portraits/xuchang_charcoal_hauler.webp"
const P_GUARD := "res://assets/art_han25d/portraits/xuchang_gate_guard.webp"
const P_LIN := "res://assets/art_han25d/portraits/lin_qingyun.webp"

static func _state_ro() -> Dictionary:
	var raw = GameState.world_flags.get(FLAG_KEY, {})
	return raw if typeof(raw) == TYPE_DICTIONARY else {}

static func _state_mut() -> Dictionary:
	var raw = GameState.world_flags.get(FLAG_KEY, null)
	if typeof(raw) != TYPE_DICTIONARY:
		raw = {}
		GameState.world_flags[FLAG_KEY] = raw
	return raw

static func is_known() -> bool:
	return bool(_state_ro().get("known", false)) or outcome() != ""

static func mark_known() -> void:
	var st := _state_mut()
	if not bool(st.get("known", false)):
		st["known"] = true
		GameState.save_story_checkpoint()

static func charcoal_checked() -> bool:
	return bool(_state_ro().get("charcoal_checked", false)) or Ledger.has_event(EV_CHARCOAL_VERIFIED)

static func has_xing_tally() -> bool:
	return bool(_state_ro().get("xing_tally", false))

static func voucher_stamped() -> bool:
	return bool(_state_ro().get("voucher_stamped", false)) or Ledger.has_event(EV_VOUCHER_STAMPED)

static func plan_reordered() -> bool:
	return bool(_state_ro().get("plan_reordered", false)) or Ledger.has_event(EV_PLAN_REORDERED)

static func outcome() -> String:
	var st := _state_ro()
	var res := String(st.get("outcome", ""))
	if res in ["charcoal_paid", "reordered", "army_first", "tools_first"]:
		return res
	if Ledger.has_event(EV_PAID): return "charcoal_paid"
	if Ledger.has_event(EV_REORDERED): return "reordered"
	if Ledger.has_event(EV_ARMY_FIRST): return "army_first"
	if Ledger.has_event(EV_TOOLS_FIRST): return "tools_first"
	return ""

static func is_finished() -> bool:
	return outcome() != ""

static func fine_settled() -> bool:
	return bool(_state_ro().get("fine_settled", false)) or Ledger.has_event(EV_FINE_BORNE)

static func has_priority_slot() -> bool:
	return outcome() in ["charcoal_paid", "reordered"]

static func has_public_reprimand() -> bool:
	return outcome() == "tools_first"

static func charcoal_price() -> int:
	return COST_CHARCOAL_CHECKED if charcoal_checked() else COST_CHARCOAL_UNCHECKED

# Real civic evidence (never raw Virtue stats!) that lets the player petition Cheng Jian
# to halve Xing's late-delivery fine from 30 to 15 silver.
static func has_official_merit_evidence() -> bool:
	return bool(GameState.world_flags.get("xuchang_case_resolved", false)) \
		or bool(GameState.world_flags.get("xunyu_tuntian_resolved", false))

static func _party_comment_on_forge() -> String:
	var squad := GameState.get_battle_squad()
	if squad.has("xu_chu"):
		return "\n（许褚在旁掂了掂铁钳，低声道：「打铁俺虽不懂算账，可误了开春犁地，秋后乡亲拿啥吃饭？」）"
	if squad.has("xunyu"):
		return "\n（荀彧扫了一眼官署火印木签，淡然道：「官坊批文虽严，然春耕乃屯田之本，若能兼顾程序与农时方为上策。」）"
	if squad.has("guojia"):
		return "\n（郭嘉轻敲折扇笑道：「一炉半炭抢两张单，死等官署批文太慢，硬砸银子又惹吏怨——何不去瞧瞧炭车的底色？」）"
	return ""

# --- 1. Schedule Board on Zhuque Avenue (Visible world feedback!) ---
static func schedule_board_badge() -> Dictionary:
	match outcome():
		"charcoal_paid":
			return {"title": "炉期牌：军农两单并排", "army": "军械 · 按期交付", "tools": "犁铧 · 按期交付", "col": Color("6cc28e")}
		"reordered":
			return {"title": "炉期牌：旺锻余淬双清", "army": "军械 · 官验销号", "tools": "犁铧 · 如期领讫", "col": Color("7ed6a5")}
		"army_first":
			return {"title": "炉期牌：军械先 · 农具展期", "army": "军械 · 批文先交", "tools": "犁铧 · 展期半月", "col": Color("d8a956")}
		"tools_first":
			if fine_settled():
				return {"title": "炉期牌：农具先 · 迟交已结罚", "army": "军械 · 补交结罚", "tools": "犁铧 · 准期领讫", "col": Color("c9845b")}
			return {"title": "炉期牌：农具先 · 军械申饬", "army": "军械 · 迟交待罚", "tools": "犁铧 · 准期领讫", "col": Color("d96b52")}
		_:
			return {"title": "炉期牌：军械 / 农具撞期", "army": "甲字单 · 屯田军械（催）", "tools": "乙字单 · 春耕犁铧（急）", "col": Color("ebd29b")}

static func inspect_schedule_board() -> Array:
	mark_known()
	var out := outcome()
	var txt := ""
	match out:
		"charcoal_paid":
			txt = "木牌两枚红签都已翻作「讫」字：甲字屯田军械二十件与乙字春耕犁铧十二具同日交付。牌角另钉了一小块竹筹，刻着「{player_name} · 留炉期」。\n（老邢备注：炭钱由游侠自垫现结，未候官署批文。）"
		"reordered":
			txt = "木牌写得工整清朗：「青冈硬炭验实，旺火先锻甲字军械、余火连淬乙字犁铧，双单均于限内验讫销号。」牌角钉着一块竹筹，刻着「{player_name} · 留炉期」。"
		"army_first":
			txt = "甲字官署军械单盖着司仓朱印「准期验讫」；底下乙字春耕犁铧单却斜插着一块灰木签——「炭料仅足军需，民具展期十五日」。"
		"tools_first":
			if fine_settled():
				txt = "乙字春耕犁铧单已标注「准期领讫」；甲字军械单旁贴着司署抄单：「延误一日，已按议结清罚金销案，后不为例。」"
			else:
				txt = "乙字春耕犁铧单已标注「准期领讫」；甲字军械单却被朱笔圈红：「延误一日，已报司仓官署张榜申饬并拟罚工银三十两。」"
		_:
			var charcoal_line := "侧巷炭车已验清潮炭，实价 45 两。" if charcoal_checked() else "侧巷炭商候结现钱（喊价 60 两，尚未查验炭色）。"
			var voucher_line := "司仓官署已盖《军械炭料拨付令》（只保军械单）。" if voucher_stamped() else "官署炭钱批文仍压在司仓书吏程简案头。"
			var plan_line := "铺内工序台已排好「旺锻余淬」两全法。" if plan_reordered() else "铺内炉炭仅够一炉半，进百工甲兵铺找炉头老邢可问清细节。"
			txt = "百工甲兵铺门前立着一块官制黑漆排期牌，两张急单并列撞期：\n・甲字单：屯田营军械修缮（限三日，逾期申饬扣银）\n・乙字单：城南屯田户春耕犁铧（限三日，误时减收）\n现状：%s %s %s" % [charcoal_line, voucher_line, plan_line]
	return [{"speaker": "{player_name}", "title": "百工甲兵铺 · 炉火排期牌", "portrait": P_LIN, "text": txt}]

# --- 2. Side-lane Charcoal Cart & Hauler (Physical Inspection / Action Path) ---
static func inspect_charcoal_cart() -> Array:
	mark_known()
	var out := outcome()
	if out == "charcoal_paid":
		return [{"speaker": "{player_name}", "title": "后巷炭车", "portrait": P_LIN,
			"text": "炭车已经卸空，一摞干硬青冈炭整整齐齐码在百工甲兵铺外棚下，炉烟稳稳升着。"}]
	if out == "reordered":
		return [{"speaker": "{player_name}", "title": "后巷炭车", "portrait": P_LIN,
			"text": "分拣后留下的硬青冈炭已悉数入棚，潮碎炭末被炭脚装回筐里拉走了。"}]
	if out in ["army_first", "tools_first"]:
		return [{"speaker": "{player_name}", "title": "后巷炭车", "portrait": P_LIN,
			"text": "炭车只卸了半车便套骡准备回窑，地上还散着几块未烧的黑炭屑。"}]
	if charcoal_checked():
		return [{"speaker": "炭脚赵三", "title": "百工铺侧巷 · 炭车", "portrait": P_HAULER,
			"text": "客官眼毒！那半筐受潮碎末俺已经全筛出去了，这一车全是干硬青冈炭，实价 45 两绝不虚报。要垫钱卸车还是进铺跟老邢商量炉期，都随客官。"}]
	return [
		{"speaker": "{player_name}", "title": "百工铺侧巷 · 炭车", "portrait": P_LIN,
		 "text": "炭车上堆着十来筐黑炭，炭脚赵三喊价 60 两现钱才肯卸货。凑近一瞧，顶上几筐乌黑发亮，车厢底层的几只竹筐却沉得出奇、筐底渗着暗潮水渍。"},
		{"speaker": "{player_name}", "title": "实地验炭", "portrait": P_LIN,
		 "text": "官坊烧锻刀枪最忌水汽闷炉。该如何当场验明这车炭的成色？",
		 "choices": [
			{"id": "xfq_check_good", "label": "【敲听断面】挑底层炭块相击——好青冈炭声脆断面亮，发闷掉渣便是掺潮次炭！", "style": "jade"},
			{"id": "xfq_check_wrong", "label": "【掂量轻重】越沉的炭越耐烧，底层沉筐必是上等硬炭"},
			{"id": "xfq_leave", "label": "暂不动手，先回铺里看看"}
		 ]}
	]

static func talk_hauler() -> Array:
	mark_known()
	var out := outcome()
	if out == "charcoal_paid":
		return [{"speaker": "炭脚赵三", "title": "炭商脚夫", "portrait": P_HAULER,
			"text": "多亏客官爽快现结！这趟青冈炭卸进老邢棚里，官署那边的慢批文俺可算不用干等啦。"}]
	if out == "reordered":
		return [{"speaker": "炭脚赵三", "title": "炭商脚夫", "portrait": P_HAULER,
			"text": "客官既懂验炭又帮老邢排开了火候，那点炭差钱结得明明白白，下回进许昌俺再不敢往筐底塞潮末了！"}]
	if out == "army_first":
		return [{"speaker": "炭脚赵三", "title": "炭商脚夫", "portrait": P_HAULER,
			"text": "官署批文只够卸半车军械炭。剩下这半车俺拉去南市散卖了，城南那帮等犁铧的农户怕是要白跑一趟。"}]
	if out == "tools_first":
		return [{"speaker": "炭脚赵三", "title": "炭商脚夫", "portrait": P_HAULER,
			"text": "老邢咬牙用棚里剩炭先打了犁铧，俺这车炭没卸成，倒是听说司仓官署在布告栏上贴了申饬条子。"}]
	if charcoal_checked():
		return [{"speaker": "炭脚赵三", "title": "炭商脚夫", "portrait": P_HAULER,
			"text": "潮末全换掉了，干硬青冈炭实价 45 两。官署批文没盖章前，要么进铺让老邢拿主意，要么找官署那位程书吏催催。"}]
	return [{"speaker": "炭脚赵三", "title": "炭商脚夫", "portrait": P_HAULER,
		"text": "俺拉了一车山炭在巷口耗大半天了！官署批文迟迟不落印，现钱 60 两立刻卸车；若不放心成色，客官只管去车边自己验炭！"}]

# --- 3. Armory Interior Workbench (Independent Station for Sequence Reordering) ---
static func inspect_workbench() -> Array:
	mark_known()
	var out := outcome()
	match out:
		"charcoal_paid":
			return [{"speaker": "{player_name}", "title": "百工甲兵铺 · 工序台", "portrait": P_LIN,
				"text": "案左整排新修好的官制环刀寒光凛冽，案右十二具春耕犁铧已刷上防锈清油，两单俱齐。"}]
		"reordered":
			return [{"speaker": "{player_name}", "title": "百工甲兵铺 · 工序台", "portrait": P_LIN,
				"text": "工序木板上仍留着「头轮旺火锻刀坯 → 压风余火淬犁铧 → 文火装柄」的粉笔划痕。刀刃与犁铧分列两侧，一件不误。"}]
		"army_first":
			return [{"speaker": "{player_name}", "title": "百工甲兵铺 · 工序台", "portrait": P_LIN,
				"text": "军械架已擦拭齐整待入官库，角落里那堆春耕犁铧毛坯却蒙了层薄灰，挂着一块「展期」木牌。"}]
		"tools_first":
			return [{"speaker": "{player_name}", "title": "百工甲兵铺 · 工序台", "portrait": P_LIN,
				"text": "犁铧木架已经空了，全数交到了城南农户手里；官制环刀架上却还差最后几口未开刃，边上压着一张官署催办符。"}]
		_:
			if plan_reordered():
				return [{"speaker": "{player_name}", "title": "百工甲兵铺 · 工序台", "portrait": P_LIN,
					"text": "工序图已经排妥：先用硬青冈炭旺火锻军械刃胚，再借压风余火连淬犁铧。去炉台跟老邢拍板，贴补 %d 两炭差夜工钱即可按新工序双单同赶！" % COST_REORDER_FUEL}]
			var choices: Array = []
			if charcoal_checked():
				choices.append({"id": "xfq_reorder_plan", "label": "【重排火候工序】硬炭头轮旺火锻军械坯，压风余火连淬犁铧（省出半炉炭）", "style": "jade"})
				choices.append({"id": "xfq_reorder_wrong", "label": "【盲目并炉】把环刀与犁铧同时塞进同一膛猛火硬烧"})
			choices.append({"id": "xfq_leave", "label": "先记住工序，暂且退开"})
			var note := "方才已验实侧巷是耐烧硬青冈炭，借着高火与余火温差，或许能在工序台上重新排程！" if charcoal_checked() else "案上摊着军械与农具两份工图。炉炭只够一炉半，若连外头炭车是否耐烧都不清楚，贸然改工序只怕半途熄火（可先去铺外侧巷验炭）。"
			return [{"speaker": "{player_name}", "title": "百工甲兵铺 · 工序台", "portrait": P_LIN, "text": note, "choices": choices}]

static func inspect_order_ledger() -> Array:
	mark_known()
	var st_txt := "两单均已交讫。" if outcome() in ["charcoal_paid", "reordered"] else (
		"军械已交，农具展期。" if outcome() == "army_first" else (
		"农具已交，军械迟交留案。" if outcome() == "tools_first" else "两单并压，炭料缺口半炉。"))
	return [{"speaker": "{player_name}", "title": "百工甲兵铺 · 官坊炉册", "portrait": P_LIN,
		"text": "炉册逐笔登记着官坊用炭与交期：\n・甲字军械单：屯田营环刀矛头二十件，批文归司仓书吏程简核印。\n・乙字农具单：城南屯田户阿满等十二户春耕犁铧，自筹工料。\n当前状态：%s" % st_txt}]

# --- 4. Master Smith Lao Xing (Armory Main NPC) ---
static func talk_xing() -> Array:
	mark_known()
	var out := outcome()
	var choices: Array = []
	var intro := ""
	match out:
		"charcoal_paid":
			intro = "客官来啦！这回全仗你垫钱把硬炭卸进棚里，军械农具一天没耽误。规矩我懂——官坊兵甲不乱打折，但给你留着「头号炉期」，随来随上炉！"
		"reordered":
			intro = "哈哈，客官那套「旺火锻刃、余火淬犁」的排程法子真绝！既没绕过官署批文，又没误着阿满他们春耕。我这炉子往后常给你留着头号炉期，不教外头干等！"
		"army_first":
			intro = "军械按期交进官库，程简那边算是销了号……可昨儿阿满来铺口张望了半晌没说话就走了，我心里头真不是滋味。客官要看官坊兵甲，照常挑便是。"
		"tools_first":
			if fine_settled():
				intro = "唉，多亏客官替我把军械迟交那笔罚金周全下来，申饬虽记在册上，好歹保住了这口炉子，城南十二户的春耕也没耽误！"
			else:
				intro = "犁铧是准时交到城南乡亲手里了，可军械晚交一日，司仓官署已在朱雀街布告栏贴了申饬通报，还要罚我 30 两工银……客官若去官署见着程简，不知能不能帮着周旋一二？"
		_:
			var price := charcoal_price()
			intro = "呼……风箱都快拉冒烟了！司仓官署催着交二十件屯田军械，城南阿满他们又急等开春犁铧。棚里炭只够一炉半，官署炭钱批文压在程简那儿没落印，炭脚赵三在铺外巷口非现钱不卸车——你说我先打哪一单？" + _party_comment_on_forge()
			if not has_xing_tally():
				choices.append({"id": "xfq_take_tally", "label": "【取炉单明细】拿上老邢签押的用炭回执，去司仓官署找程简催批文", "style": "jade"})
			choices.append({"id": "xfq_pay_charcoal", "label": "【垫钱买炭·两炉并开】自掏 %d 两现结炭车（当前 %d 两）" % [price, GameState.gold], "style": "jade"})
			if plan_reordered():
				choices.append({"id": "xfq_exec_reorder", "label": "【按新工序赶工·两全合规】贴补 %d 两炭差夜工钱，旺火锻刃余火淬犁（当前 %d 两）" % [COST_REORDER_FUEL, GameState.gold], "style": "jade"})
			if voucher_stamped():
				choices.append({"id": "xfq_exec_army_first", "label": "【凭批文先赶军械】按司署拨付令先交军械单（农具展期半月，不花银两）", "style": "crimson"})
			choices.append({"id": "xfq_exec_tools_first", "label": "【先赶春耕犁铧】不等批文，用剩炭先保农时（军械将迟交挨官署申饬）", "style": "crimson"})

	if has_priority_slot():
		var honed := int(GameState.world_flags.get("forge_honed_charges", 0)) > 0
		var hone_lbl := "【留炉期 · 官炉精淬】已开锋（下场战斗兵刃招式攻 +5，可兼整备回复）" if honed else "【留炉期 · 官炉精淬】照正价 %d 两先上炉（下场战兵刃攻 +5 且全队回满）" % COST_PRIORITY_HONE
		choices.append({"id": "xfq_priority_hone", "label": hone_lbl, "style": "jade"})

	choices.append({"id": "armory_goods", "label": "看看许昌百工坊兵甲"})
	choices.append({"id": "xfq_leave", "label": "不耽误师傅看火了"})
	return [{"speaker": "炉头老邢", "title": "许昌 · 百工甲兵铺", "portrait": P_XING, "text": intro, "choices": choices}]

# --- 5. Clerk Cheng Jian (Yamen Outer Desk — Strictly separate from Wang Kui & Xun Yu cases!) ---
static func talk_cheng() -> Array:
	var out := outcome()
	var choices: Array = []
	var resolved_case := bool(GameState.world_flags.get("xuchang_case_resolved", false))
	var resolved_xy := bool(GameState.world_flags.get("xunyu_tuntian_resolved", false))
	var post_case_note := ""
	if resolved_case and resolved_xy:
		post_case_note = " 前些日子司仓与屯田两桩大案既已了结，本署如今一应常例配给皆按新册复核，凡有凭据便无积压。"
	elif resolved_case:
		post_case_note = " 前些日子司仓假军令案既已了结，调粮与常例配给账目正按案复核。"
	elif resolved_xy:
		post_case_note = " 前些日子屯田田契纠纷既已了结，屯田户名籍与常例配给账目正按案复核。"

	var text := ""
	if out == "charcoal_paid":
		text = "你便是替百工坊垫现钱买炭的那位游侠？军械虽按期入了库，可私垫官炭、绕过司署签批终究坏了章程。此事本吏已在公簿记下一笔，下回官坊采买还请循册而行。" + post_case_note
	elif out == "reordered":
		text = "百工坊这回验清了山炭成色、又借余火如期交讫军械与农具，账目分毫不差，本署已当堂核验销号。许昌城办事便贵在一个「章法清白」。" + post_case_note
	elif out == "army_first":
		text = "百工坊按《军械炭料拨付令》先保住了屯田营军械，本署已按章结清助办工钱并销号。至于民具展期，待下旬新炭拨到自然续打，规矩如此。" + post_case_note
	elif out == "tools_first":
		if fine_settled():
			text = "百工坊延误军械一日之案，罚金既已交讫，便按官例销了催办符。不过申饬抄件仍存底档，望炉头与阁下往后谨记军需限期。" + post_case_note
		else:
			text = "百工坊擅自挪用炉炭先打民具，致使屯田营军械迟交一日，司仓官署已在朱雀街布告栏张贴《申饬通报》，照章拟罚老邢工银 30 两。" + post_case_note
			choices.append({"id": "xfq_pay_fine_full", "label": "【代缴罚金】替老邢照章交纳 30 两罚银销案（当前 %d 两）" % GameState.gold, "style": "crimson"})
			if has_official_merit_evidence():
				choices.append({"id": "xfq_petition_fine", "label": "【凭实事陈情减半】援引许昌安民定案实绩，请酌减罚金至 15 两并留案（当前 %d 两）" % GameState.gold, "style": "jade"})
	else:
		text = "在下屯田司书吏程简，专司许昌官坊炭料批文与常例配给核册。许昌与乡野集镇不同，凡出入公库皆须见册见印，不凭口说。" + post_case_note
		if has_xing_tally() and not voucher_stamped():
			choices.append({"id": "xfq_submit_tally", "label": "【递交炉单回执】呈上老邢签押的用炭明细，核催军械炭钱批文", "style": "jade"})
		elif voucher_stamped():
			text += " 老邢那份《军械炭料拨付令》本吏已经盖印了，只保官署军械单，拿回百工甲兵铺便可使用。"
		elif is_known():
			text += " 若问百工甲兵铺的炭钱批文——老邢连用炭明细回执都没递来，本吏凭何落印？"

	choices.append({"id": "xfq_cheng_order", "label": "打听许昌官城规矩与迁都旧事"})
	choices.append({"id": "xfq_leave", "label": "明白规矩了，告辞"})
	return [{"speaker": "书吏程简", "title": "屯田司外院 · 核册书吏", "portrait": P_CHENG, "text": text, "choices": choices}]

# --- 6. Farmer Aman (South Tea Forecourt — Plowshare Order & Revisit Feedback) ---
static func talk_aman() -> Array:
	mark_known()
	var out := outcome()
	var text := ""
	match out:
		"charcoal_paid":
			text = "哎呀，真是谢过{player_name}少侠！老邢师傅说你自掏银子结了炭车，咱城南十二户的春耕犁铧全按时领到手啦！眼下地墒正好，今年秋粮稳了！"
		"reordered":
			text = "{player_name}少侠！老邢师傅夸你既帮着查出了潮炭，又在铺里排出了余火淬犁的巧法子——这回既没得罪官府，咱们的犁铧又一口没耽误，真是不简单！"
		"army_first":
			text = "……方才去排期牌底下看了，咱们的春耕犁铧往后展了半个月。少侠按官署批文办，俺也晓得许昌城里军令大过天……只是错过了这茬春墒，今年地里怕要少收两成。"
		"tools_first":
			if fine_settled():
				text = "少侠大恩俺们记在心里！犁铧准时发下来，大伙儿已经下地翻土了；听说你还替老邢把官署的罚金周全了下来，城南街坊都念着你的好！"
			else:
				text = "犁铧是全领回来了，大伙儿赶着春墒已经下地啦！可俺瞧见布告栏上官署贴了老邢的申饬条子，还要罚工银……真是连累老师傅了。"
		_:
			var squad := GameState.get_battle_squad()
			var xu_note := " 这位扛大锤的壮士看着面熟，俺娘家就在汝南那边！" if squad.has("xu_chu") else ""
			text = "俺是城南屯田户阿满。开了春就等百工甲兵铺那十二具犁铧下地，可铺里炭不够，官署又催着修军械，排期牌上两张单子挤在一块儿，俺都在这儿等了两天了……" + xu_note
	return [{"speaker": "屯田户阿满", "title": "城南屯田农户", "portrait": P_AMAN, "text": text}]

# --- 7. South Gate Guard (Order Identity + Xu Chu Exemption + Strict Non-Omniscience) ---
static func talk_gate_guard() -> Array:
	var has_xu := GameState.has_hero("xu_chu")
	var xu_active := GameState.is_in_battle_squad("xu_chu")
	var resolved_case := bool(GameState.world_flags.get("xuchang_case_resolved", false))
	var resolved_xy := bool(GameState.world_flags.get("xunyu_tuntian_resolved", false))
	var text := ""
	if xu_active:
		text = "哟，这不是谯郡许仲康壮士么！许昌南门凡外客入城照例须验过所、登名籍，既与虎痴壮士同行，便免去盘查直接进朱雀大街罢！城中事事讲册凭，莫在官署前喧哗。"
	else:
		text = "站住，入许昌南门先报来历、登过所名籍！"
		if has_xu:
			text += " 名籍里虽有许仲康壮士，今日却不见他同行，仍请照例验凭。"
		text += "……嗯，游侠{player_name}，文牒齐备，放行！往前笔直便是朱雀大街，西通官仓暗巷、东连文渊书肆与百工甲兵铺，城内诸事皆按册而行，切莫坏了官城秩序。"
	if Ledger.npc_knows("xuchang_gate_guard", EV_TOOLS_FIRST):
		text += "\n对了，官府布告栏刚张了申饬条子，说东边百工甲兵铺军械延误了一日，军需司那边脸色可不好看。"
	elif resolved_case and resolved_xy:
		text += "\n如今假军令与屯田两案皆已平息，南门出入商旅也顺畅多了。"
	return [{"speaker": "南门军吏", "title": "许昌南门验凭口", "portrait": P_GUARD, "text": text}]

# --- 8. Notice Board Addendum (Visible Reprimand on Tools-First Route) ---
static func notice_board_extra_line() -> String:
	if outcome() != "tools_first":
		return ""
	if fine_settled():
		return "\n\n【司仓官署补告】百工甲兵铺甲字军械延误一日案，已照议收讫罚银销符，特此备查。"
	return "\n\n【司仓官署申饬通报】百工甲兵铺炉头邢某擅挪炉炭先造民具，致屯田营军械迟交一日，照官坊律记过一次、拟罚工银三十两，限三日内赴司署书吏程简处缴结！"

# --- 9. Choice Dispatcher (Called by both Zhuque Avenue & Armory Interior) ---
static func handle_choice(scene: Object, choice_id: String) -> bool:
	if not choice_id.begins_with("xfq_"):
		return false
	match choice_id:
		"xfq_leave":
			return true
		"xfq_check_wrong":
			scene.dialogue.start_dialogue([
				{"speaker": "炭脚赵三", "title": "炭商脚夫", "portrait": P_HAULER,
				 "text": "嘿嘿，客官只掂分量可不对路——淋了水的炭当然沉！真要验好炭，还得敲声看断面。"}
			])
			return true
		"xfq_check_good":
			if not charcoal_checked():
				var st := _state_mut()
				st["charcoal_checked"] = true
				Ledger.record({
					"event_id": EV_CHARCOAL_VERIFIED, "quest_id": "xuchang_forge",
					"actor": "xuchang_charcoal_hauler", "place": "xuchang_main_street",
					"outcome": "charcoal_checked", "polarity": "positive",
					"cost": "实地分拣验炭",
					"witnesses": ["xuchang_charcoal_hauler"], "spread": ["xuchang_smithy"],
					"summary": "在百工铺侧巷敲辨断面，揪出炭车底层半筐潮碎末，迫使炭脚换足干硬青冈炭并压回实价 45 两。",
					"feedback_ref": "charcoal_cart"
				})
				AudioManager.play_sfx("item")
				GameState.save_story_checkpoint()
			scene.dialogue.start_dialogue([
				{"speaker": "炭脚赵三", "title": "炭商脚夫", "portrait": P_HAULER,
				 "text": "哎哟，客官竟是行家！底层这两筐确实淋了点夜露……行行行，俺立刻把潮末全筛出来换足干硬青冈炭，实价 45 两，一文不多要！"},
				{"speaker": "{player_name}", "title": "验炭有成", "portrait": P_LIN,
				 "text": "潮炭既已换清，这车青冈硬炭耐烧起旺火——垫炭只需 45 两；进百工甲兵铺的「工序台」，或许还能借硬炭旺火与余火重排两单工序！"}
			])
			return true
		"xfq_take_tally":
			var st := _state_mut()
			st["xing_tally"] = true
			GameState.save_story_checkpoint()
			scene.hud.show_toast("已收下老邢签押的【百工坊用炭明细】，可前往司仓官署找程简催批文。")
			scene.dialogue.start_dialogue([
				{"speaker": "炉头老邢", "title": "许昌 · 百工甲兵铺", "portrait": P_XING,
				 "text": "这是我按官坊格目写的用炭明细与军械交期回执。司仓官署就在朱雀大街北头，把这份单子交给书吏程简，看他肯不肯放行炭钱批文。"}
			])
			return true
		"xfq_submit_tally":
			if not has_xing_tally() or voucher_stamped() or is_finished():
				return true
			var st := _state_mut()
			st["voucher_stamped"] = true
			Ledger.record({
				"event_id": EV_VOUCHER_STAMPED, "quest_id": "xuchang_forge",
				"actor": "xuchang_clerk_cheng", "place": "xuchang_main_street",
				"outcome": "voucher_stamped", "polarity": "neutral",
				"cost": "按官册递交明细回执",
				"witnesses": ["xuchang_clerk_cheng"], "spread": ["xuchang_yamen_outer"],
				"summary": "向司仓书吏程简呈交百工坊用炭明细，核印《军械炭料拨付令》（仅保军械单）。",
				"feedback_ref": "xuchang_clerk_cheng"
			})
			AudioManager.play_sfx("item")
			GameState.save_story_checkpoint()
			scene.hud.show_toast("已取得司仓官署核印的【军械炭料拨付令】，可回百工甲兵铺交付老邢。")
			scene.dialogue.start_dialogue([
				{"speaker": "书吏程简", "title": "屯田司外院 · 核册书吏", "portrait": P_CHENG,
				 "text": "明细斤两与军械件数俱合，本吏这就盖印放行《军械炭料拨付令》。但丑话说在前头：官银只拨军械半车炭，民户犁铧不在官账之列，拿回百工铺交与老邢罢。"}
			])
			return true
		"xfq_reorder_wrong":
			scene.dialogue.start_dialogue([
				{"speaker": "炉头老邢", "title": "许昌 · 百工甲兵铺", "portrait": P_XING,
				 "text": "使不得！刀刃要高火快锻，犁铧厚铁混进同一膛猛火，非但烧过头脆裂，还会拖垮炉温。得错开高火与余火才成！"}
			])
			return true
		"xfq_reorder_plan":
			if not charcoal_checked() or is_finished():
				return true
			if not plan_reordered():
				var st := _state_mut()
				st["plan_reordered"] = true
				Ledger.record({
					"event_id": EV_PLAN_REORDERED, "quest_id": "xuchang_forge",
					"actor": "xuchang_smith_xing", "place": "xuchang_forge_interior",
					"outcome": "plan_reordered", "polarity": "positive",
					"cost": "工位重排火候工序",
					"witnesses": ["xuchang_smith_xing"], "spread": ["xuchang_smithy"],
					"summary": "在百工甲兵铺工序台排定「头轮旺火锻刀坯、压风余火淬犁铧」工序，以一炉半硬炭兼容双单。",
					"feedback_ref": "xuchang_work_bench"
				})
				AudioManager.play_sfx("blade")
				GameState.save_story_checkpoint()
			scene.dialogue.start_dialogue([
				{"speaker": "炉头老邢", "title": "许昌 · 百工甲兵铺", "portrait": P_XING,
				 "text": "妙啊！青冈硬炭耐烧，头轮旺火先把二十件军械刀坯锻透，压下风门借余火正够给十二具犁铧退火淬刃！只要补上 %d 两炭差与夜工灯油钱，两单都能按期交差，还不坏官署规矩！" % COST_REORDER_FUEL}
			])
			return true
		"xfq_pay_charcoal":
			if is_finished():
				return true
			var price := charcoal_price()
			if GameState.gold < price:
				scene.hud.show_toast("银两不足（现结炭车需 %d 两，当前 %d 两；可先验炭降价至 %d 两，或另寻催批文/调工序之法）。" % [price, GameState.gold, COST_CHARCOAL_CHECKED])
				return true
			GameState.gold -= price
			var st := _state_mut()
			st["outcome"] = "charcoal_paid"
			st["paid_amount"] = price
			Ledger.record({
				"event_id": EV_PAID, "quest_id": "xuchang_forge",
				"actor": "xuchang_smith_xing", "place": "xuchang_forge_interior",
				"outcome": "charcoal_paid", "polarity": "mixed",
				"cost": "实付纹银 %d 两现结炭车；绕过官署批文" % price,
				"witnesses": ["xuchang_smith_xing"],
				"spread": ["xuchang_smithy", "xuchang_yamen_outer"],
				"summary": "自垫 %d 两现结炭车，令百工甲兵铺两炉并开，军械与春耕犁铧如期交付，获老邢留炉期；程简记下私垫绕批文一事。" % price,
				"feedback_ref": "forge_schedule_board"
			})
			if GameState.claim_reward_once(REWARD_ID, {"jp": 35, "benevolence": 4}):
				AudioManager.play_sfx("fanfare")
			GameState.save_story_checkpoint()
			scene.hud.show_toast("已垫付 %d 两结清炭车！两单如期交付（全队基础 JP +35 · 仁 +4 · 获老邢留炉期）。" % price)
			scene.dialogue.start_dialogue([
				{"speaker": "炉头老邢", "title": "许昌 · 百工甲兵铺", "portrait": P_XING,
				 "text": "多谢客官仗义垫炭！两炉一齐开火，屯田军械与阿满他们的春耕犁铧今夜就能齐活！官坊兵甲按例不乱打折，但这炉子往后常给你留着「头号炉期」，随时先上炉淬刃！"}
			])
			return true
		"xfq_exec_reorder":
			if is_finished() or not plan_reordered():
				return true
			if GameState.gold < COST_REORDER_FUEL:
				scene.hud.show_toast("银两不足（贴补炭差与夜工火耗需 %d 两，当前 %d 两）。" % [COST_REORDER_FUEL, GameState.gold])
				return true
			GameState.gold -= COST_REORDER_FUEL
			var st := _state_mut()
			st["outcome"] = "reordered"
			st["paid_amount"] = COST_REORDER_FUEL
			Ledger.record({
				"event_id": EV_REORDERED, "quest_id": "xuchang_forge",
				"actor": "xuchang_smith_xing", "place": "xuchang_forge_interior",
				"outcome": "reordered", "polarity": "positive",
				"cost": "验炭改序并贴补 %d 两炭差夜工钱" % COST_REORDER_FUEL,
				"witnesses": ["xuchang_smith_xing"],
				"spread": ["xuchang_smithy", "xuchang_yamen_outer", "xuchang_south_tea"],
				"summary": "验实青冈硬炭并在工序台重排旺火锻刃、余火淬犁，仅补 %d 两炭差便令军械与农具双单按官规准期交付，获老邢留炉期与程简核验销号。" % COST_REORDER_FUEL,
				"feedback_ref": "forge_schedule_board"
			})
			if GameState.claim_reward_once(REWARD_ID, {"jp": 45, "wisdom": 5}):
				AudioManager.play_sfx("fanfare")
			GameState.save_story_checkpoint()
			scene.hud.show_toast("旺火锻刃、余火淬犁双单齐成！获全队基础 JP +45、智 +5 与老邢留炉期。")
			scene.dialogue.start_dialogue([
				{"speaker": "炉头老邢", "title": "许昌 · 百工甲兵铺", "portrait": P_XING,
				 "text": "高火锻刃不亏钢、余火淬犁不断火，一炉半硬炭竟真把两张单子全赶出来啦！既没绕过官署章程，又保住了城南十二户春耕，这头号炉期你当之无愧！"}
			])
			return true
		"xfq_exec_army_first":
			if is_finished() or not voucher_stamped():
				return true
			var st := _state_mut()
			st["outcome"] = "army_first"
			Ledger.record({
				"event_id": EV_ARMY_FIRST, "quest_id": "xuchang_forge",
				"actor": "xuchang_smith_xing", "place": "xuchang_forge_interior",
				"outcome": "army_first", "polarity": "mixed",
				"cost": "城南春耕犁铧展期半月，误了头茬农时；老邢未留优先炉期",
				"witnesses": ["xuchang_smith_xing"],
				"spread": ["xuchang_smithy", "xuchang_yamen_outer", "xuchang_south_tea"],
				"summary": "持司仓官署拨付令先保屯田军械准期入库，获助办工钱 30 两；城南十二户春耕犁铧被迫展期半月。",
				"feedback_ref": "forge_schedule_board"
			})
			if GameState.claim_reward_once(REWARD_ID, {"gold": COST_ARMY_FEE, "jp": 30}):
				AudioManager.play_sfx("fanfare")
			GameState.save_story_checkpoint()
			scene.hud.show_toast("军械按批文准期交付，领助办工钱 30 两、全队基础 JP +30；农具单展期半月。")
			scene.dialogue.start_dialogue([
				{"speaker": "炉头老邢", "title": "许昌 · 百工甲兵铺", "portrait": P_XING,
				 "text": "官署批文既下，便按军需先打。这二十件军械准期交库，司署照例给了你 30 两跑腿助办钱……只是牌上农具单得挂「展期」木签，回头我去跟阿满赔个不是罢。"}
			])
			return true
		"xfq_exec_tools_first":
			if is_finished():
				return true
			var st := _state_mut()
			st["outcome"] = "tools_first"
			Ledger.record({
				"event_id": EV_TOOLS_FIRST, "quest_id": "xuchang_forge",
				"actor": "xuchang_smith_xing", "place": "xuchang_forge_interior",
				"outcome": "tools_first", "polarity": "negative",
				"cost": "屯田军械迟交一日；司仓官署在布告栏张榜申饬并拟罚工银 30 两",
				"witnesses": ["xuchang_smith_xing"],
				"spread": ["xuchang_smithy", "xuchang_yamen_outer", "xuchang_south_tea", "xuchang_avenue"],
				"summary": "不等官署批文先赶春耕犁铧保住农时；屯田军械晚交一日，司仓官署在朱雀街布告栏张贴申饬通报并拟罚老邢 30 两。",
				"feedback_ref": "notice_board"
			})
			if GameState.claim_reward_once(REWARD_ID, {"jp": 30, "benevolence": 6}):
				AudioManager.play_sfx("fanfare")
			GameState.save_story_checkpoint()
			scene.hud.show_toast("春耕犁铧准期交付（全队基础 JP +30 · 仁 +6）；军械迟交一日，官府布告栏已贴申饬通报！")
			scene.dialogue.start_dialogue([
				{"speaker": "炉头老邢", "title": "许昌 · 百工甲兵铺", "portrait": P_XING,
				 "text": "豁出去了！十二具犁铧全数赶完交给了阿满他们，地里的春墒总算没耽误。可军械晚交一日，司仓官署已经把申饬通报贴上朱雀街布告栏，还要罚我 30 两工银……"}
			])
			return true
		"xfq_pay_fine_full":
			if outcome() != "tools_first" or fine_settled():
				return true
			if GameState.gold < COST_FINE_FULL:
				scene.hud.show_toast("银两不足（代缴罚金需 %d 两，当前 %d 两）。" % [COST_FINE_FULL, GameState.gold])
				return true
			GameState.gold -= COST_FINE_FULL
			var st := _state_mut()
			st["fine_settled"] = true
			Ledger.record({
				"event_id": EV_FINE_BORNE, "quest_id": "xuchang_forge",
				"actor": "xuchang_clerk_cheng", "place": "xuchang_main_street",
				"outcome": "fine_borne", "polarity": "mixed",
				"cost": "代缴纹银 %d 两罚金；原申饬留案不抹" % COST_FINE_FULL,
				"witnesses": ["xuchang_clerk_cheng"], "spread": ["xuchang_yamen_outer", "xuchang_smithy"],
				"summary": "替老邢向司仓官署照章缴纳 30 两军械迟交罚金销符，原申饬记录仍存官簿。",
				"feedback_ref": "notice_board"
			})
			AudioManager.play_sfx("item")
			GameState.save_story_checkpoint()
			scene.hud.show_toast("已替老邢代缴 30 两罚金销符（原申饬记录仍存于行迹账）。")
			scene.dialogue.start_dialogue([
				{"speaker": "书吏程简", "title": "屯田司外院 · 核册书吏", "portrait": P_CHENG,
				 "text": "三十两罚银点收无误，催办符本吏这就勾销。不过迟交军械的申饬案底照律不抹，还望下回守时。"}
			])
			return true
		"xfq_petition_fine":
			if outcome() != "tools_first" or fine_settled() or not has_official_merit_evidence():
				return true
			if GameState.gold < COST_FINE_PETITION:
				scene.hud.show_toast("银两不足（酌减后罚金需 %d 两，当前 %d 两）。" % [COST_FINE_PETITION, GameState.gold])
				return true
			GameState.gold -= COST_FINE_PETITION
			var st := _state_mut()
			st["fine_settled"] = true
			Ledger.record({
				"event_id": EV_FINE_BORNE, "quest_id": "xuchang_forge",
				"actor": "xuchang_clerk_cheng", "place": "xuchang_main_street",
				"outcome": "fine_borne", "polarity": "mixed",
				"cost": "凭许昌定案实绩陈情减半，实缴罚银 %d 两；原申饬留案" % COST_FINE_PETITION,
				"witnesses": ["xuchang_clerk_cheng"], "spread": ["xuchang_yamen_outer", "xuchang_smithy"],
				"summary": "凭许昌安民定案实绩向程简陈情，依屯田农时例将老邢迟交罚金酌减至 15 两并当场缴清，原申饬留案。",
				"feedback_ref": "notice_board"
			})
			AudioManager.play_sfx("item")
			GameState.save_story_checkpoint()
			scene.hud.show_toast("凭许昌定案实绩陈情获准，实缴 15 两罚金销符（原申饬留案）。")
			var resolved_case := bool(GameState.world_flags.get("xuchang_case_resolved", false))
			var resolved_xy := bool(GameState.world_flags.get("xunyu_tuntian_resolved", false))
			var merit := "平息司仓假军令案、救回荒粮" if resolved_case else "平息屯田田契纠纷、保全乡亲耕地"
			if resolved_case and resolved_xy:
				merit = "平息司仓假军令案、救回荒粮，又平息屯田田契纠纷、保全乡亲耕地"
			scene.dialogue.start_dialogue([
				{"speaker": "书吏程简", "title": "屯田司外院 · 核册书吏", "portrait": P_CHENG,
				 "text": "你此前%s，官署档册有据；此次确因春耕犁铧抢时，非故意怠工。依例酌减罚银一半——收你 15 两销符，原案仍留册备查。" % merit}
			])
			return true
		"xfq_priority_hone":
			if not has_priority_slot():
				return true
			if int(GameState.world_flags.get("forge_honed_charges", 0)) > 0:
				scene.dialogue.start_dialogue([
					{"speaker": "炉头老邢", "title": "许昌 · 百工甲兵铺", "portrait": P_XING,
					 "text": "刃口还亮着锋气呢，不让你白花 25 两！等打完一仗锋口钝了，随时来我这头号炉期上炉。"}
				])
				return true
			if GameState.gold < COST_PRIORITY_HONE:
				scene.hud.show_toast("官炉精淬照官坊正价收 %d 两，还差 %d 两。" % [COST_PRIORITY_HONE, COST_PRIORITY_HONE - GameState.gold])
				return true
			GameState.gold -= COST_PRIORITY_HONE
			GameState.world_flags["forge_honed_charges"] = 1
			GameState.heal_party_full()
			AudioManager.play_sfx("blade")
			GameState.save_story_checkpoint()
			var w_name := String(DataRegistry.get_item(String(GameState.party.get(GameState.PROTAGONIST_ID, {}).get("weapon", ""))).get("name", "随身兵器"))
			scene.hud.show_toast("【留炉期 · 官炉精淬】%s已开锋（-%d 两 · 下场战兵刃攻 +5 · 全队休整回满）" % [w_name, COST_PRIORITY_HONE])
			scene.dialogue.start_dialogue([
				{"speaker": "炉头老邢", "title": "许昌 · 百工甲兵铺", "portrait": P_XING,
				 "text": "别的客商排队要等三日，你的活当下先上炉！正价 %d 两收齐——【%s】淬过清油压过细石，顺道趁热炉水给诸位歇脚整备，下场交手头一回见刃便有准头！" % [COST_PRIORITY_HONE, w_name]}
			])
			return true
		"xfq_cheng_order":
			GameState.discover("xuchang_capital")
			GameState.save_story_checkpoint()
			scene.dialogue.start_dialogue([
				{"speaker": "书吏程简", "title": "屯田司外院 · 核册书吏", "portrait": P_CHENG,
				 "text": "自天子迁都许县、兴办许下屯田以来，流民日众、军需日繁。若无严明册籍、过所与批文，百官与十万军民靠什么维系？乡野集镇凭熟面孔说话，许昌城只认册子与红印。"}
			])
			return true
	return false

# --- 10. JourneyLog Projection (Non-spoiler, truthful rewards & live status) ---
static func journal() -> Dictionary:
	if not is_known():
		return {}
	var out := outcome()
	var reason := "许昌百工甲兵铺的军械单与春耕犁铧单撞了炉期，棚里炉炭只够一炉半。"
	var target := "在百工甲兵铺与炉头老邢商议，可去侧巷炭车验炭、赴司仓官署找程简催批文，或在铺内工序台重排火候。"
	var rw := "依所选解法结算炉期后果、全队基础 JP 及排期牌／官署／街坊回访变化（一次性结算）。"
	var done := out != ""
	var failed := false
	match out:
		"charcoal_paid":
			var paid := int(_state_ro().get("paid_amount", COST_CHARCOAL_CHECKED))
			target = "已垫付 %d 两结清炭车，军械与农具双单如期交付。" % paid
			rw = "已成：全队基础 JP +35、仁 +4，百工甲兵铺留优先炉期；程简记下私垫绕批文。"
		"reordered":
			target = "已验实青冈硬炭并重排旺锻余淬工序，双单合规如期交付。"
			rw = "已成：全队基础 JP +45、智 +5，百工甲兵铺留优先炉期，司仓官署核验销号。"
		"army_first":
			target = "持司仓官署拨付令先保军械准期交付，城南春耕犁铧展期半月。"
			rw = "已成：助办工钱 30 两、全队基础 JP +30；阿满等农户春耕受误，无优先炉期。"
		"tools_first":
			if fine_settled():
				target = "先保春耕犁铧如期交付，军械迟交一日的官署罚金已结清销符。"
				rw = "已成：全队基础 JP +30、仁 +6；原官署申饬留案备查。"
			else:
				target = "春耕犁铧已准期交付；军械迟交一日致官府布告栏贴出申饬通报，可去司仓官署找程简商议老邢的 30 两罚金。"
				rw = "已得：全队基础 JP +30、仁 +6；老邢尚背 30 两军械迟交罚金。"
				done = false
		_:
			var steps: Array[String] = []
			if charcoal_checked(): steps.append("已验实青冈硬炭（45两）")
			if has_xing_tally() and not voucher_stamped(): steps.append("持用炭明细待找程简核批")
			if voucher_stamped(): steps.append("已领《军械炭料拨付令》")
			if plan_reordered(): steps.append("工序台已排定旺锻余淬")
			if not steps.is_empty():
				target = "进度：%s。回百工甲兵铺找老邢拍板即可结算。" % "；".join(steps)
	return {
		"title": "炉火不等人",
		"category": "side",
		"category_label": "支线",
		"reason": reason,
		"target": target,
		"reward": rw,
		"state": "failed" if failed else ("done" if done else "current"),
		"ledger": Ledger.for_quest("xuchang_forge")
	}
