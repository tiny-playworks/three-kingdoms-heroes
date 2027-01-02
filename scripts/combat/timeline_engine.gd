class_name TimelineEngine
extends RefCounted

const MOVE_STEP_COST: int = 12
const MIN_ACTION_COST: int = 45
const BASE_SIM_DELAY: int = 100

static func get_effective_speed(unit: Dictionary) -> float:
	var spd := float(unit.get("spd", 100))
	if int(unit.get("slow_turns", 0)) > 0:
		spd *= 0.78
	if bool(unit.get("shaken", false)):
		spd *= 0.82
	return clampf(spd, 40.0, 170.0)

static func init_unit_clock(unit: Dictionary) -> float:
	return 1000.0 / get_effective_speed(unit)

static func compute_action_cost(move_steps: int, action_delay: int) -> int:
	return maxi(MIN_ACTION_COST, maxi(0, move_steps) * MOVE_STEP_COST + maxi(0, action_delay))

static func compute_time_delta(unit: Dictionary, move_steps: int, action_delay: int) -> float:
	var cost := float(compute_action_cost(move_steps, action_delay))
	return cost * (100.0 / get_effective_speed(unit))

static func compute_push_delta(target_unit: Dictionary, push_delay: int) -> float:
	if push_delay <= 0:
		return 0.0
	return float(push_delay) * (100.0 / get_effective_speed(target_unit))

static func skill_delay(skill: Dictionary) -> int:
	var delay := int(skill.get("delay", 95))
	if skill.get("effect") in ["timeline_steal", "star_reversal"]:
		return maxi(42, delay - int(skill.get("steal_pull", 20)))
	return delay

static func advance_clock(actor: Dictionary, steps: int, delay: int) -> float:
	var delta := compute_time_delta(actor, steps, delay)
	actor["next_time"] += delta
	if int(actor.get("slow_turns", 0)) > 0:
		actor["slow_turns"] -= 1
	return delta

# Called both on the preview copies and on real units. Respect the order of
# cleansing, speed-scaled pulls and damage before the actor pays the action.
static func support_clock(ally: Dictionary, sk: Dictionary) -> void:
	var effect := String(sk.get("effect", ""))
	if effect == "team_order" or effect == "cleanse_ward":
		ally["slow_turns"] = 0
	var pull := 0
	match effect:
		"haste_pull": pull = int(sk.get("effect_value", 45))
		"wangzuo_tactic": pull = int(sk.get("effect_value", 32))
		"team_order": pull = int(sk.get("effect_value", 26))
		"zhiqun_sustain": pull = int(sk.get("pull_value", 0))
		"logistics_overdrive": pull = int(sk.get("pull_value", 38))
	if pull > 0:
		ally["next_time"] = maxf(0.0, float(ally["next_time"]) - compute_push_delta(ally, pull))
	if effect == "wangzuo_tactic":
		ally["slow_turns"] = 0

# The caster has already paid MP. Use the same order on the preview copy and live target.
static func resolve_support(unit: Dictionary, sk: Dictionary) -> Dictionary:
	var hp := int(unit.hp)
	var mp := int(unit.mp)
	var clock := float(unit.next_time)
	var slow := int(unit.get("slow_turns", 0))
	var weak := int(unit.get("atk_debuff", 0))
	var prev_atk := int(unit.get("atk_buff", 0))
	var prev_def := int(unit.get("def_buff", 0))
	var effect := String(sk.get("effect", "heal"))
	var healing := 0
	var mana := 0
	var attack := 0
	var defense := 0
	support_clock(unit, sk)
	if effect in ["cleanse_ward", "team_order", "wangzuo_tactic"]:
		unit.atk_debuff = 0
	match effect:
		"haste_pull":
			healing = int(sk.get("heal_value", 24 if sk.get("id") == "binggui_shensu" else 0))
		"wangzuo_tactic":
			attack = int(sk.get("atk_bonus", 7))
			defense = int(sk.get("def_bonus", 0))
		"cleanse_ward":
			healing = int(sk.get("effect_value", 34))
			mana = int(sk.get("mp_restore", 12))
			defense = int(sk.get("def_bonus", 6))
		"team_order", "shield_cover":
			defense = int(sk.get("def_bonus", 6))
		"zhiqun_sustain":
			healing = int(sk.get("effect_value", 42))
			mana = int(sk.get("mp_restore", 22))
		"logistics_overdrive":
			healing = int(sk.get("effect_value", 55))
			mana = int(sk.get("mp_restore", 35))
			attack = int(sk.get("atk_bonus", 6))
			defense = int(sk.get("def_bonus", 6))
		"rest_recover":
			healing = maxi(12, roundi(float(unit.max_hp) * 0.12))
			mana = int(sk.get("effect_value", 18))
		"heal":
			healing = int(sk.get("effect_value", 50))
	if healing > 0:
		unit.hp = mini(int(unit.max_hp), hp + healing)
	if mana > 0:
		unit.mp = mini(int(unit.max_mp), mp + mana)
	if attack > 0:
		unit.atk_buff = maxi(prev_atk, attack)
		unit.atk_buff_turns = 2
	if defense > 0:
		unit.def_buff = maxi(prev_def, defense)
		unit.def_buff_turns = 2
	return {
		"hp": int(unit.hp) - hp, "mp": int(unit.mp) - mp,
		"pull": clock - float(unit.next_time),
		"cleared_slow": slow > 0 and int(unit.get("slow_turns", 0)) == 0,
		"cleared_weak": weak > 0 and int(unit.get("atk_debuff", 0)) == 0,
		"attack": int(unit.get("atk_buff", 0)) if attack > 0 else 0,
		"defense": int(unit.get("def_buff", 0)) if defense > 0 else 0,
		"attack_kept": attack > 0 and prev_atk >= attack,
		"defense_kept": defense > 0 and prev_def >= defense,
	}

static func apply_hit(actor: Dictionary, target: Dictionary, sk: Dictionary, damage: int, immune: bool) -> int:
	var effect := String(sk.get("effect", ""))
	var push := 0
	match effect:
		"stagger_push":
			push = int(sk.get("effect_value", 60))
			if sk.has("reach_push_bonus") and BattleAI.manhattan(actor.cell, target.cell) == int(sk.range):
				push += int(sk.reach_push_bonus)
		"star_reversal": push = int(sk.get("effect_value", 54))
		"timeline_steal": push = int(sk.get("effect_value", 44))
		"slow_and_push": push = int(sk.get("effect_value", 38))
		"diplomatic_pacify": push = int(sk.get("effect_value", 40))
		"shibie_burst": push = int(sk.get("effect_value", 42))
	target["hp"] = maxi(0, int(target["hp"]) - damage)
	target["alive"] = target["hp"] > 0
	target["next_time"] += compute_push_delta(target, push)
	if effect == "slow_and_push" and not immune:
		target["slow_turns"] = 2
	if effect == "shibie_burst":
		actor["slow_turns"] = 0
		actor["atk_debuff"] = 0
	return push

static func apply_barrel_hit(unit: Dictionary) -> void:
	unit["hp"] = maxi(0, int(unit["hp"]) - 36)
	unit["alive"] = unit["hp"] > 0
	unit["next_time"] += compute_push_delta(unit, 38)

static func pick_next_actor(units: Array) -> Dictionary:
	var best: Dictionary = {}
	for u in units:
		if not bool(u.get("alive", true)):
			continue
		if best.is_empty():
			best = u
		else:
			var t_u := float(u.get("next_time", 999999.0))
			var t_b := float(best.get("next_time", 999999.0))
			if t_u < t_b - 0.001:
				best = u
			elif absf(t_u - t_b) <= 0.001:
				var s_u := get_effective_speed(u)
				var s_b := get_effective_speed(best)
				if s_u > s_b or (absf(s_u - s_b) <= 0.001 and String(u.get("uid", "")) < String(best.get("uid", ""))):
					best = u
	return best

static func build_upcoming_queue(units: Array, slots: int = 8) -> Array[Dictionary]:
	var sim: Array[Dictionary] = []
	for u in units:
		if bool(u.get("alive", true)):
			sim.append({
				"uid": String(u.get("uid", "")),
				"name": String(u.get("name", "")),
				"team": String(u.get("team", "ally")),
				"portrait": String(u.get("portrait", "")),
				"spd": float(u.get("spd", 100)),
				"slow_turns": int(u.get("slow_turns", 0)),
				"shaken": bool(u.get("shaken", false)),
				"next_time": float(u.get("next_time", 0.0)),
				"alive": true
			})
	var result: Array[Dictionary] = []
	if sim.is_empty():
		return result
	for _i in range(slots):
		var chosen := pick_next_actor(sim)
		if chosen.is_empty():
			break
		result.append({
			"uid": chosen["uid"],
			"name": chosen["name"],
			"team": chosen["team"],
			"portrait": chosen["portrait"],
			"eff_spd": int(round(get_effective_speed(chosen))),
			"time": chosen["next_time"]
		})
		advance_clock(chosen, 0, BASE_SIM_DELAY)
	return result

static func preview_after_action(
	units: Array,
	acting_uid: String,
	move_steps: int,
	action_delay: int,
	pushed_targets: Dictionary = {},
	slots: int = 8
) -> Dictionary:
	var cloned: Array[Dictionary] = []
	var acting_clone: Dictionary = {}
	for u in units:
		if not bool(u.get("alive", true)):
			continue
		var c := {
			"uid": String(u.get("uid", "")),
			"name": String(u.get("name", "")),
			"team": String(u.get("team", "ally")),
			"portrait": String(u.get("portrait", "")),
			"spd": float(u.get("spd", 100)),
			"slow_turns": int(u.get("slow_turns", 0)),
			"shaken": bool(u.get("shaken", false)),
			"next_time": float(u.get("next_time", 0.0)),
			"alive": true
		}
		if c["uid"] == acting_uid:
			acting_clone = c
		cloned.append(c)

	var total_cost := compute_action_cost(move_steps, action_delay)
	var delta_t := 0.0
	if not acting_clone.is_empty():
		delta_t = advance_clock(acting_clone, move_steps, action_delay)

	for c in cloned:
		var uid := String(c["uid"])
		if pushed_targets.has(uid):
			c["next_time"] += compute_push_delta(c, int(pushed_targets[uid]))

	var q := build_upcoming_queue(cloned, slots)
	var next_rank := slots + 1
	for idx in range(q.size()):
		if String(q[idx]["uid"]) == acting_uid:
			next_rank = idx + 1
			break

	return {
		"total_cost": total_cost,
		"delta_time": delta_t,
		"next_rank": next_rank,
		"queue": q
	}
