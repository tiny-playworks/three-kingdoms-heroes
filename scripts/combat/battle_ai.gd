class_name BattleAI
extends RefCounted

static func manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)

static func choose_action(
	actor: Dictionary,
	units: Array,
	astar: AStarGrid2D,
	grid_size: Vector2i
) -> Dictionary:
	var allies: Array[Dictionary] = []
	var occupied: Dictionary = {}
	for u in units:
		if not bool(u.get("alive", true)):
			continue
		var cell: Vector2i = u["cell"]
		occupied[cell] = String(u["uid"])
		if String(u["team"]) == "ally":
			allies.append(u)

	if allies.is_empty():
		return {"dest": actor["cell"], "steps": 0, "skill_id": "rest_wait", "target_uid": ""}

	# Compute reachable cells via BFS respecting AStarGrid2D solid tiles and other units
	var start_cell: Vector2i = actor["cell"]
	var move_range: int = int(actor.get("move", 3))
	var reachable: Dictionary = {start_cell: 0}
	var frontier: Array[Vector2i] = [start_cell]
	while not frontier.is_empty():
		var cur: Vector2i = frontier.pop_front()
		var dist: int = int(reachable[cur])
		if dist >= move_range:
			continue
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt: Vector2i = cur + d
			if nxt.x < 0 or nxt.y < 0 or nxt.x >= grid_size.x or nxt.y >= grid_size.y:
				continue
			if astar.is_point_solid(nxt):
				continue
			if occupied.has(nxt) and occupied[nxt] != actor["uid"]:
				continue
			if not reachable.has(nxt):
				reachable[nxt] = dist + 1
				frontier.append(nxt)

	# Determine candidate skills
	var skill_ids: Array[String] = []
	for sid in actor.get("skills", []):
		var sk := DataRegistry.get_skill(String(sid))
		if not sk.is_empty() and int(actor.get("mp", 0)) >= int(sk.get("mp_cost", 0)):
			skill_ids.append(String(sid))
	if String(actor.get("ai_role", "melee")) != "ranged":
		skill_ids.append("basic_attack")

	var best_score := -99999.0
	var best_plan := {"dest": start_cell, "steps": 0, "skill_id": "rest_wait", "target_uid": ""}

	# Evaluate attack options from every reachable cell
	for cell in reachable.keys():
		var steps: int = int(reachable[cell])
		for sid in skill_ids:
			var sk := DataRegistry.get_skill(sid)
			var rng: int = int(sk.get("range", 1))
			var power: float = float(sk.get("power_mult", 1.0))
			for t in allies:
				var d := manhattan(cell, t["cell"])
				if d <= rng and d >= 1:
					var score := power * 60.0 - float(steps) * 2.5
					# Prefer low HP targets
					var hp_ratio := float(t["hp"]) / maxf(1.0, float(t["max_hp"]))
					score += (1.0 - hp_ratio) * 35.0
					# Ranged archers prefer distance 2-3
					if String(actor.get("ai_role", "")) == "ranged":
						score += float(d) * 14.0
					if score > best_score:
						best_score = score
						best_plan = {"dest": cell, "steps": steps, "skill_id": sid, "target_uid": String(t["uid"])}

	if best_score > -90000.0:
		return best_plan

	# No target in attack range: move closer to nearest ally using AStarGrid2D
	var nearest_ally: Dictionary = allies[0]
	var min_d := 999
	for t in allies:
		var md := manhattan(start_cell, t["cell"])
		if md < min_d:
			min_d = md
			nearest_ally = t

	var best_move_cell := start_cell
	var best_move_dist := manhattan(start_cell, nearest_ally["cell"])
	for cell in reachable.keys():
		var md := manhattan(cell, nearest_ally["cell"])
		if md < best_move_dist:
			best_move_dist = md
			best_move_cell = cell

	return {
		"dest": best_move_cell,
		"steps": int(reachable.get(best_move_cell, 0)),
		"skill_id": "rest_wait",
		"target_uid": ""
	}
