extends RefCounted

const Board := preload("res://scripts/combat/battle_board.gd")
const GUARDS := ["shield_bandit","cui_shield_guard"]
var field: Board

func _init(terrain: Board) -> void:
	field = terrain

func targets(roster: Array, actor: Dictionary, sk: Dictionary, cell: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var kind := String(sk.get("target_type","enemy"))
	var area := kind in ["self_aoe","ally_aoe"]
	var friendly := kind in ["ally","ally_aoe"]
	var radius := int(sk.get("aoe_radius",2)) if area else int(sk.get("range",1))
	for u in roster:
		if not u.alive or (u.team==actor.team)!=friendly:
			continue
		if not area and cell!=u.cell:
			continue
		if Board.distance(actor.cell,u.cell)<=radius and field.obstruction(actor.cell,u.cell,sk)=="":
			out.append(u)
	return out

func reason(roster: Array, actor: Dictionary, sk: Dictionary, cell: Vector2i, barrels: Dictionary) -> String:
	if sk.is_empty() or not actor.alive:
		return "无法行动"
	if int(actor.mp)<int(sk.get("mp_cost",0)):
		return "内力不足"
	var kind := String(sk.get("target_type","enemy"))
	if kind=="self":
		return "" if cell==actor.cell else "请选择自身"
	if kind in ["self_aoe","ally_aoe"]:
		if cell!=actor.cell:
			return "请选择自身"
		return "范围内无可见目标" if targets(roster,actor,sk,cell).is_empty() else ""
	if Board.distance(actor.cell,cell)>int(sk.get("range",1)):
		return "超出射程"
	var blocked := field.obstruction(actor.cell,cell,sk)
	if blocked!="":
		return blocked
	if kind=="enemy" and barrels.has(cell):
		return ""
	var u := Board.occupant(roster,cell)
	if u.is_empty() or (actor.team==u.team)!=(kind=="ally"):
		return "请选择同伴" if kind=="ally" else "请选择敌军或油桶"
	if sk.get("effect")=="shield_cover" and (u.uid==actor.uid or u.get("def_buff_turns",0)>0):
		return "已有护卫或目标是自身"
	if sk.get("effect")=="heal" and u.hp>=u.max_hp:
		return "气血已满"
	return ""

func modifiers(a: Dictionary,t: Dictionary,roster: Array) -> Dictionary:
	var tags: Array[String] = []
	var percent := 100
	var from_target: Vector2i = a.cell-t.cell
	if field.height(a.cell)>field.height(t.cell):
		percent += 15
		tags.append("俯攻+15%")
	elif field.height(a.cell)<field.height(t.cell):
		percent -= 10
		tags.append("仰攻−10%")
	if field.covered(a.cell,t.cell):
		percent -= 30
		tags.append("掩体−30%")
	var melee := Board.distance(a.cell,t.cell)==1
	if melee:
		var mate := Board.occupant(roster,t.cell-from_target)
		if not mate.is_empty() and mate.team==a.team and field.edge_cost(mate.cell,t.cell)>0:
			percent += 25
			tags.append("夹击+25%")
		var facing: Vector2i = t.get("facing",Vector2i.ZERO)
		if from_target.x*facing.x+from_target.y*facing.y<0:
			percent += 20
			tags.append("背击+20%")
	else:
		for other in roster:
			if other.alive and other.team==t.team and other.get("char_id","") in GUARDS and Board.distance(other.cell,t.cell)==1 and Board.distance(a.cell,other.cell)<Board.distance(a.cell,t.cell):
				percent -= 25
				tags.append("盾护−25%")
				break
	if t.has("charge"):
		percent += 25
		tags.append("蓄势破绽+25%")
	return {"percent":percent,"tags":tags}

func displace(a: Dictionary,t: Dictionary,sk: Dictionary,roster: Array) -> String:
	if sk.get("effect")!="stagger_push" or not t.alive or Board.distance(a.cell,t.cell)!=1:
		return ""
	var dest: Vector2i = t.cell+(t.cell-a.cell)
	if field.edge_cost(t.cell,dest)==0 or field.height(dest)>field.height(t.cell) or not Board.occupant(roster,dest).is_empty():
		return "受阻原地"
	t.cell = dest
	if t.has("charge"):
		t.erase("charge")
		return "击退破招"
	return "击退一格"

# Expand connected orthogonal oil once, in stable map order. A barrel ignites
# on a direct hit or beside the landing cell of a struck unit, after push.
static func ignite(live: Dictionary, cell: Vector2i, pending: Array[Vector2i], direct := false) -> void:
	var queue: Array[Vector2i] = [cell]
	while not queue.is_empty():
		var origin: Vector2i = queue.pop_front()
		for b: Vector2i in live:
			if b in pending or Board.distance(origin,b)>(0 if direct else 1):
				continue
			pending.append(b)
			queue.append(b)
		direct = false

static func blast(roster: Array, cell: Vector2i) -> Array[Dictionary]:
	var affected: Array[Dictionary] = []
	for u in roster:
		if u.alive and Board.distance(u.cell,cell)<=1:
			affected.append(u)
			TimelineEngine.apply_barrel_hit(u)
	return affected

# Each commander commits to a fixed footprint. The next turn is spent on
# that footprint even if every target has escaped. Only the first half-HP
# crossing can start a charge. Pushing the commander interrupts it.
const PATTERNS := {
	"tiezhua_xiong":["横斧",0], "granary_captain":["封仓",1],
	"hedong_pursuer_cap":["截路",2], "bowang_rider_cap":["突骑",3],
	"smuggler_captain":["钩船",2], "cui_retainer_cap":["锁阵",1],
	"sandbar_leader":["扫滩",0]
}

func windup(boss: Dictionary, roster: Array) -> Dictionary:
	if not PATTERNS.has(boss.char_id) or boss.has("committed") or boss.hp*2>boss.max_hp:
		return {}
	var pattern: Array = PATTERNS[boss.char_id]
	var best := {}
	var score := 0
	for d: Vector2i in Board.DIRS:
		var side := Vector2i(-d.y,d.x)
		var line := [d,2*d,3*d]
		var offsets: Array = [[d,d+side,d-side],[d,2*d,d+side,d-side],[d,2*d,2*d+side,2*d-side],line][pattern[1]]
		var cells: Array[Vector2i] = []
		var hits := 0
		for off: Vector2i in offsets:
			var c: Vector2i = boss.cell+off
			if not field.tiles.has(c) or not field.tiles[c].walkable or field.obstruction(boss.cell,c,{})!="":
				continue
			cells.append(c)
			var u := Board.occupant(roster,c)
			if not u.is_empty() and u.team!=boss.team:
				hits += 1
		if hits>score:
			best = {"cells":cells,"name":pattern[0],"direction":d,"damage":36 if pattern[1]!=3 else 44}
			score = hits
	return best
