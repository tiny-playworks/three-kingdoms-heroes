class_name BattleAI
extends RefCounted

const Board := preload("res://scripts/combat/battle_board.gd")
const Rules := preload("res://scripts/combat/battle_resolver.gd")

static func manhattan(a: Vector2i, b: Vector2i) -> int:
	return Board.distance(a,b)

static func role(actor: Dictionary) -> String:
	if actor.char_id in Rules.GUARDS:
		return "guard"
	if actor.char_id=="wooden_dummy":
		return "dummy"
	return actor.get("ai_role","melee")

# All candidates go through the player's legality and simulation. A stable
# enumeration wins ties. Only visible units, current stats and terrain matter.
static func choose_action(actor: Dictionary, roster: Array, rules: Rules, barrels: Dictionary, simulate: Callable) -> Dictionary:
	var field := rules.field
	var plan := {"dest":actor.cell,"steps":0,"skill_id":"rest_wait","cell":actor.cell}
	var job := role(actor)
	if job=="dummy":
		return plan
	var reach: Dictionary = field.routes(actor.cell,actor.move,roster).costs
	var skills: Array = actor.skills.duplicate()
	skills.append("basic_attack")
	if job=="guard":
		skills.append("enemy_cover")
	if actor.mp<actor.max_mp and job=="ranged":
		skills.append("combat_rest")
	var best := -INF
	# Reverse distances keep melee pursuers from waiting at a local
	# Manhattan minimum behind walls. Final routes still respect occupants.
	var approach := {}
	for enemy in roster:
		if enemy.alive and enemy.team!=actor.team:
			var costs: Dictionary = field.routes(enemy.cell,99,[]).costs
			for at in costs:
				approach[at] = mini(approach.get(at,999),costs[at])
	var mock := roster.duplicate(true)
	var mover: Dictionary = mock[roster.find(actor)]
	for cell: Vector2i in reach:
		mover.cell = cell
		var cost := int(reach[cell])
		var nearest := 99
		var danger := 0
		var protected := 0
		var cover := 0
		for u in mock:
			if not u.alive or u.uid==actor.uid:
				continue
			var dist := manhattan(cell,u.cell)
			if u.team==actor.team:
				if job=="guard" and dist==1 and u.ai_role in ["ranged","boss"]:
					for enemy in mock:
						if enemy.alive and enemy.team!=u.team and manhattan(enemy.cell,cell)<manhattan(enemy.cell,u.cell):
							protected += 1
							break
				continue
			nearest = mini(nearest,dist)
			danger += int(dist==1)
			cover += int(field.covered(u.cell,cell))
		var retreat: bool = actor.hp*4<actor.max_hp
		var position := float(protected*24+mini(cover,1)*9-cost*2)
		position += field.height(cell)*(13 if job=="ranged" else 4)
		if job=="ranged" or retreat:
			position -= absi(nearest-3)*6+danger*(24 if retreat else 12)
		else:
			position -= int(approach.get(cell,nearest))*6
		if position>best:
			best = position
			plan = {"dest":cell,"steps":cost,"skill_id":"rest_wait","cell":cell}
		for sid in skills:
			var sk := DataRegistry.get_skill(sid)
			if sk.is_empty() or sk.get("mp_cost",0)>actor.mp:
				continue
			var choices: Array = [cell]
			if sk.target_type in ["enemy","ally"]:
				choices.clear()
				for u in mock:
					if u.alive and (u.team==actor.team)==(sk.target_type=="ally"):
						choices.append(u.cell)
				if sk.target_type=="enemy":
					choices.append_array(barrels.keys())
			for point: Vector2i in choices:
				if rules.reason(mock,mover,sk,point,barrels)!="":
					continue
				var sim: Dictionary = simulate.call(mock,mover,sk,point,cost,false)
				var score := position - 0.07*TimelineEngine.compute_time_delta(mover,cost,TimelineEngine.skill_delay(sk)) - float(sk.mp_cost)*0.25
				for i in mock.size():
					var before: Dictionary = mock[i]
					var after: Dictionary = sim.roster[i]
					if not before.alive:
						continue
					var harm := float(before.hp-after.hp) + (60 if not after.alive else 0)
					harm += clampf(after.next_time-before.next_time,-65,65)*0.2
					harm += 8 if after.slow_turns>before.slow_turns else 0
					harm += (int(after.atk_debuff)-int(before.atk_debuff))*1.5
					harm -= int(after.def_buff)-int(before.def_buff)+int(after.atk_buff)-int(before.atk_buff)
					score += harm if before.team!=actor.team else -1.25*harm
				if sid=="enemy_cover":
					score += 12
				if sid=="combat_rest":
					score += mini(14,sim.actor_mp_gain)
				if score>best:
					best = score
					plan = {"dest":cell,"steps":cost,"skill_id":sid,"cell":point}
	return plan
