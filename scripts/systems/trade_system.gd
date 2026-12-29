class_name TradeSystem
extends RefCounted

# Lightweight Cross-City Regional Trade Loop (Round 16)
# - 4 historically grounded regional specialties across Huaiyin / Xuchang / Nanyang / Chaisang
# - Clear geographic supply & demand (dry northern herbs -> damp Yangtze Chaisang;
#   Xuchang scholarly treatises -> frontier Nanyang; Nanyang tea -> Xuchang literati;
#   Chaisang dried river fish -> inland Huaiyin/Xuchang)
# - Strict anti-arbitrage invariant: in EVERY city, sell_price < buy_price for its local export!
# - Finite stock per origin city persisted in GameState.world_flags["trade_state"],
#   replenishing naturally via real overworld travel (25 logical steps) or wild encounter victories!

const GOODS := {
	"trade_runan_herbs": {
		"name": "汝南茯苓药材",
		"origin": "huaiyin",
		"buy_price": 42,
		"sell_prices": {
			"huaiyin": 30,
			"xuchang": 56,
			"nanyang": 60,
			"chaisang": 76
		},
		"best_dest": "柴桑江口",
		"clue": "江东水乡柴桑湿气重，极缺北方干制茯苓药材。"
	},
	"trade_xuchang_scrolls": {
		"name": "许昌精刻兵书",
		"origin": "xuchang",
		"buy_price": 68,
		"sell_prices": {
			"xuchang": 48,
			"huaiyin": 80,
			"chaisang": 96,
			"nanyang": 110
		},
		"best_dest": "南阳宛城",
		"clue": "荆北要冲南阳军市求书若渴，许昌精刻兵书运抵宛城最值钱。"
	},
	"trade_nanyang_tea": {
		"name": "南阳毛尖新茶",
		"origin": "nanyang",
		"buy_price": 52,
		"sell_prices": {
			"nanyang": 36,
			"huaiyin": 68,
			"chaisang": 72,
			"xuchang": 90
		},
		"best_dest": "许昌城",
		"clue": "许昌文士与茶楼最喜南阳新焙毛尖，北运许昌市价甚高。"
	},
	"trade_chaisang_saltfish": {
		"name": "柴桑江干银鱼",
		"origin": "chaisang",
		"buy_price": 58,
		"sell_prices": {
			"chaisang": 40,
			"nanyang": 76,
			"xuchang": 94,
			"huaiyin": 98
		},
		"best_dest": "槐荫镇 / 许昌",
		"clue": "中原内陆难见江鲜干货，柴桑银鱼北运槐荫或许昌销路极旺。"
	}
}

const CITY_EXPORT := {
	"huaiyin": "trade_runan_herbs",
	"xuchang": "trade_xuchang_scrolls",
	"nanyang": "trade_nanyang_tea",
	"chaisang": "trade_chaisang_saltfish"
}

const CITY_NAMES := {
	"huaiyin": "槐荫镇",
	"xuchang": "许昌城",
	"nanyang": "南阳宛城",
	"chaisang": "柴桑江口"
}

const RESTOCK_STEPS_REQUIRED := 25.0

static func is_city_prosperous(gs: Node, city_id: String) -> bool:
	match city_id:
		"huaiyin": return gs.quest_stage >= 3
		"xuchang": return bool(gs.world_flags.get("xuchang_case_resolved", false))
		"nanyang": return bool(gs.world_flags.get("nanyang_guanyu_resolved", false))
		"chaisang": return bool(gs.world_flags.get("chaisang_ganning_resolved", false))
		_: return false

static func get_stock_cap(gs: Node, city_id: String) -> int:
	return 4 if is_city_prosperous(gs, city_id) else 3

static func _ensure_state(gs: Node) -> Dictionary:
	var st = gs.world_flags.get("trade_state", {})
	if typeof(st) != TYPE_DICTIONARY or st.is_empty():
		st = {
			"stock": {"huaiyin": 3, "xuchang": 3, "nanyang": 3, "chaisang": 3},
			"restock_steps": 0.0,
			"total_profit": 0,
			"trades_completed": 0
		}
		gs.world_flags["trade_state"] = st
	if not st.has("stock") or typeof(st["stock"]) != TYPE_DICTIONARY:
		st["stock"] = {"huaiyin": 3, "xuchang": 3, "nanyang": 3, "chaisang": 3}
	return st

static func get_city_export_id(city_id: String) -> String:
	return String(CITY_EXPORT.get(city_id, ""))

static func get_city_stock(gs: Node, city_id: String) -> int:
	var st := _ensure_state(gs)
	return int(st["stock"].get(city_id, 3))

static func get_buy_price(city_id: String) -> int:
	var gid := get_city_export_id(city_id)
	if gid == "":
		return 0
	return int(GOODS[gid]["buy_price"])

static func get_sell_price(gs: Node, city_id: String, good_id: String) -> int:
	if not GOODS.has(good_id):
		return 0
	var g: Dictionary = GOODS[good_id]
	var base := int(g["sell_prices"].get(city_id, 30))
	# Resolved cities enjoy modest +6 silver prosperity premium ONLY on imported non-origin goods!
	if String(g["origin"]) != city_id and is_city_prosperous(gs, city_id):
		base += 6
	if String(g["origin"]) != city_id and gs != null:
		base += gs.get_import_bonus()
	# Xuchang "朱雀街的旧灯签" Guo Jia route ("活账房") adds +6 silver per imported crate sold in Xuchang!
	if city_id == "xuchang" and String(g["origin"]) != "xuchang" and gs != null and String(gs.world_flags.get("lamp_route", "")) == "guojia_ledger":
		base += 6
	# Chaisang "柴桑渡的半块船牌" Lu Su route ("江渡义修仓") adds +6 silver per imported crate sold in Chaisang!
	if city_id == "chaisang" and String(g["origin"]) != "chaisang" and gs != null and String(gs.world_flags.get("ferry_route", "")) == "lusu_fund":
		base += 6
	# Absolute anti-arbitrage safety guard: local sell price is ALWAYS strictly below local buy price!
	if String(g["origin"]) == city_id:
		base = mini(base, int(g["buy_price"]) - 10)
	return base

static func buy_local_good(gs: Node, city_id: String) -> Dictionary:
	var gid := get_city_export_id(city_id)
	if gid == "":
		return {"ok": false, "reason": "此地无特产商货"}
	var st := _ensure_state(gs)
	var cur_stock := int(st["stock"].get(city_id, 0))
	if cur_stock <= 0:
		return {"ok": false, "reason": "本地特产已售罄，请游历官道或历练后再来补货！"}
	var price := get_buy_price(city_id)
	if int(gs.gold) < price:
		return {"ok": false, "reason": "银两不足（单价 %d 两/份，当前 %d 两）。" % [price, int(gs.gold)]}
	gs.gold -= price
	st["stock"][city_id] = cur_stock - 1
	gs.world_flags["trade_state"] = st
	gs.add_item(gid, 1)
	var gname := String(GOODS[gid]["name"])
	return {
		"ok": true,
		"good_id": gid,
		"name": gname,
		"price": price,
		"remaining_stock": cur_stock - 1,
		"toast": "购入【%s】×1（单价 %d两 · 实付 %d两，货栈余 %d 份；运往%s最俏！）" % [gname, price, price, cur_stock - 1, String(GOODS[gid]["best_dest"])]
	}

static func sell_good(gs: Node, city_id: String, good_id: String) -> Dictionary:
	if not GOODS.has(good_id):
		return {"ok": false, "reason": "非可交易商货"}
	if int(gs.get_item_count(good_id)) <= 0:
		return {"ok": false, "reason": "行囊中暂无此商货"}
	var price := get_sell_price(gs, city_id, good_id)
	var buy_cost := int(GOODS[good_id]["buy_price"])
	var profit := price - buy_cost
	gs.remove_item(good_id, 1)
	gs.gold += price
	var st := _ensure_state(gs)
	st["total_profit"] = int(st.get("total_profit", 0)) + profit
	st["trades_completed"] = int(st.get("trades_completed", 0)) + 1
	gs.world_flags["trade_state"] = st
	gs.state_changed.emit()
	var gname := String(GOODS[good_id]["name"])
	var ptxt := "净赚 +%d 两！" % profit if profit > 0 else "原地折价 %d 两" % profit
	if GOODS[good_id].origin != city_id and gs.get_import_bonus() > 0:
		ptxt += "　含敦厚长者 +%d 两" % gs.get_import_bonus()
	return {
		"ok": true,
		"good_id": good_id,
		"qty": 1,
		"unit_price": price,
		"price": price,
		"total_price": price,
		"profit": profit,
		"toast": "售出【%s】×1（单价 %d两 · 总计 %d两 · %s）" % [gname, price, price, ptxt]
	}

static func sell_all_good(gs: Node, city_id: String, good_id: String) -> Dictionary:
	if not GOODS.has(good_id):
		return {"ok": false, "reason": "非可交易商货"}
	var qty := int(gs.get_item_count(good_id))
	if qty <= 0:
		return {"ok": false, "reason": "行囊中暂无此商货"}
	var unit_price := get_sell_price(gs, city_id, good_id)
	var buy_cost := int(GOODS[good_id]["buy_price"])
	var total_price := unit_price * qty
	var unit_profit := unit_price - buy_cost
	var total_profit := unit_profit * qty
	gs.remove_item(good_id, qty)
	gs.gold += total_price
	var st := _ensure_state(gs)
	st["total_profit"] = int(st.get("total_profit", 0)) + total_profit
	st["trades_completed"] = int(st.get("trades_completed", 0)) + qty
	gs.world_flags["trade_state"] = st
	gs.state_changed.emit()
	var gname := String(GOODS[good_id]["name"])
	var ptxt := "总净赚 +%d 两！" % total_profit if total_profit > 0 else "总折价 %d 两" % total_profit
	if GOODS[good_id].origin != city_id and gs.get_import_bonus() > 0:
		ptxt += "　含敦厚长者 +%d 两" % (gs.get_import_bonus()*qty)
	return {
		"ok": true,
		"good_id": good_id,
		"qty": qty,
		"unit_price": unit_price,
		"total_price": total_price,
		"profit": total_profit,
		"toast": "全售【%s】×%d（单价 %d两 · 总计 %d两 · %s）" % [gname, qty, unit_price, total_price, ptxt]
	}

static func restock_all_cities(gs: Node, amount: int = 1) -> void:
	var st := _ensure_state(gs)
	for cid in CITY_EXPORT.keys():
		var cap := get_stock_cap(gs, String(cid))
		var cur := int(st["stock"].get(cid, 0))
		st["stock"][cid] = mini(cap, cur + amount)
	gs.world_flags["trade_state"] = st

static func on_world_travel_steps(gs: Node, steps_delta: float) -> bool:
	if gs == null or steps_delta <= 0.0:
		return false
	var st := _ensure_state(gs)
	var acc := float(st.get("restock_steps", 0.0)) + steps_delta
	if acc >= RESTOCK_STEPS_REQUIRED:
		st["restock_steps"] = fmod(acc, RESTOCK_STEPS_REQUIRED)
		restock_all_cities(gs, 1)
		return true
	st["restock_steps"] = acc
	gs.world_flags["trade_state"] = st
	return false

static func remember_quote(gs: Node, city_id: String, gid: String, buying: bool) -> void:
	var town: String = {"huaiyin":"槐荫","xuchang":"许昌","nanyang":"南阳","chaisang":"柴桑"}[city_id]
	var value := get_buy_price(city_id) if buying else get_sell_price(gs,city_id,gid)
	var key := town+" · "+String(GOODS[gid].name)+("　买入" if buying else "　卖出")
	if not gs.world_flags.has("quotes"):
		gs.world_flags.quotes = {}
	gs.world_flags.quotes[key] = value

static func build_trade_choices(gs: Node, city_id: String) -> Array:
	var choices: Array = []
	var gid := get_city_export_id(city_id)
	if gid != "":
		var g: Dictionary = GOODS[gid]
		var stock := get_city_stock(gs, city_id)
		var bprice := get_buy_price(city_id)
		if stock > 0:
			remember_quote(gs,city_id,gid,true)
		if stock > 0:
			choices.append({
				"id": "trade_buy_" + city_id,
				"label": "【购1份】%s（单价 %d两/份 · 余%d份 · 运往%s俏销）" % [String(g["name"]), bprice, stock, String(g["best_dest"])],
				"style": "jade"
			})
		else:
			choices.append({
				"id": "trade_soldout_" + city_id,
				"label": "（%s 今日已售罄，游历官道或历练后自动补货）" % String(g["name"])
			})
	for carry_id in GOODS.keys():
		var cnt := int(gs.get_item_count(String(carry_id)))
		if cnt > 0:
			var g2: Dictionary = GOODS[carry_id]
			remember_quote(gs,city_id,carry_id,false)
			var sprice := get_sell_price(gs, city_id, String(carry_id))
			var diff := sprice - int(g2["buy_price"])
			var unit_tag := "净赚+%d两" % diff if diff > 0 else "原地折价%d两" % diff
			if cnt == 1:
				choices.append({
					"id": "trade_sell_" + city_id + "__" + String(carry_id),
					"label": "【售1份】%s（持1份 · 单价 %d两 · %s）" % [String(g2["name"]), sprice, unit_tag],
					"style": "crimson" if diff > 0 else ""
				})
			else:
				var tot_price := sprice * cnt
				var tot_diff := diff * cnt
				var tot_tag := "总净赚+%d两" % tot_diff if tot_diff > 0 else "总折价%d两" % tot_diff
				choices.append({
					"id": "trade_sell_" + city_id + "__" + String(carry_id),
					"label": "【售1份】%s（持%d份 · 单价 %d两 · 单份%s）" % [String(g2["name"]), cnt, sprice, unit_tag],
					"style": "jade" if diff > 0 else ""
				})
				choices.append({
					"id": "trade_sell_all_" + city_id + "__" + String(carry_id),
					"label": "【全售×%d】%s（单价 %d两 · 总计 %d两 · %s）" % [cnt, String(g2["name"]), sprice, tot_price, tot_tag],
					"style": "crimson" if diff > 0 else ""
				})
	choices.append({"id": "trade_rumor_" + city_id, "label": "【听商情】打听四城稀缺物价与商旅风闻"})
	choices.append({"id": "trade_close", "label": "多谢掌柜，告辞"})
	return choices

static func get_city_rumor_text(gs: Node, city_id: String) -> String:
	match city_id:
		"huaiyin":
			remember_quote(gs,"huaiyin","trade_runan_herbs",true)
			remember_quote(gs,"chaisang","trade_runan_herbs",false)
			remember_quote(gs,"huaiyin","trade_chaisang_saltfish",false)
			return "槐荫药肆的茯苓每份 %d 两，眼下柴桑肯出 %d 两。回程若带江干银鱼来，药肆每份收 %d 两。" % [
				get_buy_price("huaiyin"), get_sell_price(gs, "chaisang", "trade_runan_herbs"),
				get_sell_price(gs, "huaiyin", "trade_chaisang_saltfish")]
		"xuchang","nanyang":
			remember_quote(gs,"xuchang","trade_xuchang_scrolls",true)
			remember_quote(gs,"nanyang","trade_nanyang_tea",true)
			remember_quote(gs,"xuchang","trade_nanyang_tea",false)
			remember_quote(gs,"nanyang","trade_xuchang_scrolls",false)
			return "南阳新茶一篓 %d 两，许昌收 %d 两。许昌精刻的兵书一份 %d 两，宛城军市给 %d 两。" % [
				get_buy_price("nanyang"),get_sell_price(gs,"xuchang","trade_nanyang_tea"),
				get_buy_price("xuchang"),get_sell_price(gs,"nanyang","trade_xuchang_scrolls")]
		"chaisang":
			remember_quote(gs,"chaisang","trade_chaisang_saltfish",true)
			remember_quote(gs,"huaiyin","trade_chaisang_saltfish",false)
			remember_quote(gs,"chaisang","trade_runan_herbs",false)
			return "江口银鱼干一筐 %d 两，北上运回槐荫能卖 %d 两。船工急缺北方干药，带来茯苓每份收 %d 两。" % [
				get_buy_price("chaisang"),get_sell_price(gs,"huaiyin","trade_chaisang_saltfish"),
				get_sell_price(gs,"chaisang","trade_runan_herbs")]
		_:
			return "四城商路互通，低买高卖可助行囊充盈。"

static func handle_trade_choice(gs: Node, choice_id: String) -> Dictionary:
	if not choice_id.begins_with("trade_"):
		return {"handled": false}
	if choice_id == "trade_close":
		return {"handled": true, "kind": "close"}
	if choice_id.begins_with("trade_soldout_"):
		return {"handled": true, "kind": "toast", "toast": "本地特产已售罄，在大地图游历 25 步或经历野外战后将自然补货。"}
	if choice_id.begins_with("trade_rumor_"):
		var cid := choice_id.substr("trade_rumor_".length())
		return {"handled": true, "kind": "rumor", "text": get_city_rumor_text(gs, cid)}
	if choice_id.begins_with("trade_buy_"):
		var cid := choice_id.substr("trade_buy_".length())
		var res := buy_local_good(gs, cid)
		return {"handled": true, "kind": "toast", "ok": bool(res["ok"]), "toast": String(res.get("toast", res.get("reason", "")))}
	if choice_id.begins_with("trade_sell_all_"):
		var rest_all := choice_id.substr("trade_sell_all_".length())
		var parts_all := rest_all.split("__")
		if parts_all.size() == 2:
			var res_all := sell_all_good(gs, parts_all[0], parts_all[1])
			return {"handled": true, "kind": "toast", "ok": bool(res_all["ok"]), "toast": String(res_all.get("toast", res_all.get("reason", "")))}
	if choice_id.begins_with("trade_sell_"):
		var rest := choice_id.substr("trade_sell_".length())
		var parts := rest.split("__")
		if parts.size() == 2:
			var res := sell_good(gs, parts[0], parts[1])
			return {"handled": true, "kind": "toast", "ok": bool(res["ok"]), "toast": String(res.get("toast", res.get("reason", "")))}
	return {"handled": true, "kind": "close"}

static func get_journal_summary(gs: Node) -> String:
	var st := _ensure_state(gs)
	var carried: Array[String] = []
	for gid in GOODS.keys():
		var cnt := int(gs.get_item_count(String(gid)))
		if cnt > 0:
			var g: Dictionary = GOODS[gid]
			carried.append("%s×%d" % [String(g["name"]), cnt])
	var cstr := "、".join(carried) if not carried.is_empty() else "暂未载货"
	return "・跨城行商货情：已成交 %d 笔 · 累计商利 %+d 两 ｜ 随身商货：%s" % [
		int(st.get("trades_completed", 0)),
		int(st.get("total_profit", 0)),
		cstr
	]
