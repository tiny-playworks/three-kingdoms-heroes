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
		chosen["next_time"] += float(BASE_SIM_DELAY) * (100.0 / get_effective_speed(chosen))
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
		delta_t = compute_time_delta(acting_clone, move_steps, action_delay)
		acting_clone["next_time"] += delta_t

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
