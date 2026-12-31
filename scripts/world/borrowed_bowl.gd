extends RefCounted

# Clues survive revisits independently of the cart quest. Only the well pays out.
const BENEFITS := {
	"pot": "井边施粥，醉月酒肆免房钱",
	"herbs": "百工药肆草药散每包 25 两",
	"escort": "井边可约脚夫同路"
}

static func route() -> String:
	return String(GameState.world_flags.get("bowl_route", ""))

static func _lines(id: String) -> Array:
	return DataRegistry.huaiyin_lines("bowl_" + id)

static func _remember(key: String) -> void:
	if not GameState.world_flags.get(key, false):
		GameState.world_flags[key] = true
		GameState.save_story_checkpoint()

static func can_ask() -> bool:
	return route() in BENEFITS and not GameState.world_flags.get("bowl_message", false)

static func journal() -> String:
	var flags := GameState.world_flags
	if GameState.claimed_rewards.has("bowl_return"):
		return "借一碗，还两碗。槐荫与宛城都给过路人留了碗。%s。" % BENEFITS.get(route(), "")
	if flags.get("bowl_message", false):
		return "茶肆阿娘托我把后半句话捎回槐荫那口井。"
	if route() in BENEFITS:
		return "%s。旧账上写着「宛城茶摊寄来」，不知谁还记得这笔账。" % BENEFITS[route()]
	if flags.get("bowl_open", false):
		return "药碾下面的旧账没写人名。百工药肆的陈货郎还等着我拿主意。"
	if flags.get("bowl_mark", false):
		return "井边的豁口碗刻着药碾和一点朱红，碗底还沾着茯苓粉。"
	if flags.get("bowl_mill", false):
		return "药碾上烙着一只豁口碗。老掌柜开匣前，总要出门打水。"
	return ""

static func well() -> Array:
	var plan := route()
	if plan in BENEFITS:
		if GameState.world_flags.get("bowl_message", false) and not GameState.claimed_rewards.has("bowl_return"):
			if GameState.claim_reward_once("bowl_return", {"item": "huiqi_pill", "jp": 30}):
				GameState.save_story_checkpoint()
				return _lines("message") + _lines("end_" + plan) + _lines("thanks")
		return _lines("well_" + plan)
	if GameState.world_flags.get("bowl_mark", false):
		return _lines("mark")
	return _lines("well")

static func mill() -> Array:
	if GameState.claimed_rewards.has("bowl_return"):
		return _lines("after")
	if route() in BENEFITS:
		return _lines("ledger")
	if GameState.world_flags.get("bowl_open", false):
		return _plans()
	if GameState.world_flags.get("bowl_mark", false):
		return _lines("align")
	_remember("bowl_mill")
	return _lines("mill")

static func _plans() -> Array:
	var choices := _lines("choose")
	if GameState.get_battle_squad().has("xu_chu"):
		return _lines("xu") + choices
	choices[0].choices = choices[0].choices.filter(func(c): return c.id != "bowl_escort")
	return choices

static func choose(scene: ExplorationScene, id: String) -> void:
	var flags := GameState.world_flags
	var key := id.trim_prefix("bowl_")
	match key:
		"look":
			_remember("bowl_mark")
			scene.dialogue.start_dialogue(_lines("mark"))
		"middle", "sieve":
			scene.dialogue.start_dialogue(_lines("wrong"))
		"handle":
			if flags.get("bowl_mark", false) and not flags.get("bowl_open", false):
				_remember("bowl_open")
				scene.dialogue.start_dialogue(_lines("open") + _plans())
		"pot", "herbs", "escort":
			if not flags.get("bowl_open", false) or route() != "":
				return
			if key == "escort" and not GameState.get_battle_squad().has("xu_chu"):
				return
			flags["bowl_route"] = key
			var wit: Array = ["merchant_chen"]
			if key == "escort":
				wit.append("xu_chu")
			var summary_map := {
				"pot": "决定用旧账善款在井边支锅熬粥，柳二娘感念善举免去宿费。",
				"herbs": "决定用旧账善款添药纸包散药，百工药肆云谷草药散常年减至 25 两。",
				"escort": "请许褚与脚夫结伴照应过路人，井边可约同行避敌 12 步。"
			}
			preload("res://scripts/systems/behavior_ledger.gd").record({
				"event_id": "huaiyin.borrowed_bowl." + key,
				"quest_id": "well",
				"actor": "merchant_chen",
				"place": "huaiyin_shop_interior",
				"outcome": key,
				"polarity": "positive",
				"cost": "三项善款用途仅择其一",
				"witnesses": wit,
				"spread": ["huaiyin_well", "huaiyin_shop_interior", "huaiyin_tavern"],
				"summary": String(summary_map.get(key, "")),
				"feedback_ref": "journal:well"
			})
			GameState.save_story_checkpoint()
			scene.dialogue.start_dialogue(_lines(key))
		"rest":
			if route() == "pot":
				scene.dialogue.start_dialogue([DialogueBox.player_line("喝过热粥，把碗洗净放好。二娘捎话，往后去醉月酒肆住店，房钱都免了。")])
		"join":
			if route() == "escort":
				GameState.encounter_cooldown = maxi(GameState.encounter_cooldown, 12)
				scene.hud.show_toast("脚夫们捎你一程。避敌还剩 %d 步。" % GameState.encounter_cooldown)
		"ask":
			if can_ask():
				_remember("bowl_message")
				scene.dialogue.start_dialogue(_lines("origin"))
