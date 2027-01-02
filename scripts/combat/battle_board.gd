extends RefCounted

# Map rows use x across and y down. Terrain and static scenery are immutable
# during a fight. Live occupants and destructible barrels are separate.
const SIZE := Vector2i(8,6)
const DIRS := [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]
const MAPS := {
	"tutorial": ["........","...F....","..h.....","........","....r...","........"],
	"story": [".....www","...F..h.","..m.....","....C...","...D..m.","..r..h.."],
	"xuchang_granary": ["...rh...","....F...","...C.h..","...>....","....C..r","..h....."],
	"xuchang_tuntian": ["..mm....","...F.h..","...mC...","...h..m.","...F.m..",".mm....."],
	"nanyang_pursuit": ["...B....","...W....","..r...h.","....<B..","...C....","..h..B.."],
	"bowang_rescue": ["...hh...","...B..h.","...r....","..h.>B..","...C..r.",".....h.."],
	"stele_trial": ["....s...","...B.s..","..s.r...","....W...","...r.s..","..s....."],
	"chaisang_dock": [".....www","...F....","....O...","..>.....","...C.O..","....wwww"],
	"chaisang_lumeng_rescue": ["..wwww..","..m..h..","...rO...","....<...","...B.Om.","....mwww"],
	"plains_grassland": ["........","...F....",".....r..","...h....","....>...","........"],
	"mountain_woodland": ["...s....","...T..s.","..r.B...","...s..r.","...T....","....s..."],
	"yangtze_riverbank": ["...m.www","...F....","..m.O...","....h...","...C..m.","...wwwww"]
}
const SOLID := {"W":"earth_wall","B":"root_boulder","F":"railing","C":"grain_cart","D":"dummy","T":"pine","O":"oil_barrel","w":"river_edge"}
const FLOOR := {"m":"mud_patch","r":"rubble_patch","h":"earthen_ramp","s":"rock_slope",">":"wood_barricade","<":"wood_barricade"}
const TITLES := {".":"平地","m":"泥地","r":"碎石","h":"土坡","s":"石阶",">":"拒马 · 挡右下","<":"拒马 · 挡左上","O":"火油桶","C":"粮车","D":"木桩","W":"土墙","F":"石栏","B":"根岩","T":"松树","w":"深水"}
const OBJECTIVES := {
	"story":"古渡 · 击破铁爪熊一众，守住归路",
	"tutorial":"演武 · 击破木人或随时收招",
	"stele_trial":"碑前切磋 · 胜出方算过关",
	"xuchang_granary":"护粮 · 绕过粮车，击破伏兵",
	"xuchang_tuntian":"屯田 · 借田埂挡箭，击退私兵",
	"nanyang_pursuit":"狭道 · 拦下追兵",
	"bowang_rescue":"博望 · 登坡截骑，解救被围者",
	"chaisang_dock":"水坞 · 击退走私船队，当心火油",
	"chaisang_lumeng_rescue":"沙洲 · 破围救人，远离火油",
	"wild":"野外 · 击破敌军或撤退，败战须读档"
}
var tiles := {}
var solids := {}
var layout := ""

func configure(mode: String, biome := "plains_grassland") -> void:
	layout = (biome if MAPS.has(biome) else "plains_grassland") if mode == "wild" else ("story" if mode == "skirmish" else mode)
	tiles.clear()
	solids.clear()
	for y in SIZE.y:
		for x in SIZE.x:
			var c := Vector2i(x,y)
			set_tile(c,MAPS[layout][y][x])

func set_tile(c: Vector2i, code: String) -> void:
	solids.erase(c)
	if SOLID.has(code):
		solids[c] = SOLID[code]
	tiles[c] = {
		"tag":code, "walkable":not SOLID.has(code), "height":int(code in ["s","h"]),
		"move_cost":2 if code in ["r","m"] else 1,
		"cover":Vector2i.RIGHT if code == ">" else (Vector2i.LEFT if code == "<" else Vector2i.ZERO),
		"blocks_los":code in ["W","B","T","C","D","F","O"],
		"tall":code in ["W","B","T"]
	}

func height(c: Vector2i) -> int:
	return int(tiles[c].height) if tiles.has(c) else 0

func edge_cost(a: Vector2i, b: Vector2i) -> int:
	if not tiles.has(a) or not tiles.has(b) or not tiles[b].walkable or distance(a,b)!=1 or absi(height(a)-height(b))>1:
		return 0
	return maxi(tiles[b].move_cost, 2 if height(b)>height(a) else 1)

static func distance(a: Vector2i,b: Vector2i) -> int:
	return absi(a.x-b.x)+absi(a.y-b.y)

static func occupant(roster: Array, cell: Vector2i) -> Dictionary:
	for u in roster:
		if u.alive and u.cell == cell:
			return u
	return {}

func spawn(preferred: Vector2i, roster: Array, side: String) -> Vector2i:
	var chosen := Vector2i(-1,-1)
	var best := 999
	for c: Vector2i in tiles:
		if not tiles[c].walkable or not occupant(roster,c).is_empty():
			continue
		var score := distance(preferred,c)
		if (side=="ally" and c.x>3) or (side=="enemy" and c.x<4):
			score += 20
		if score < best:
			best = score
			chosen = c
	assert(best<999,"No free battle spawn")
	return chosen

# Stable tie-breaking keeps the path on hover identical to the animated one.
func routes(start: Vector2i, budget: int, roster: Array) -> Dictionary:
	var costs := {start:0}
	var parents := {}
	var open: Array[Vector2i] = [start]
	var occupied := {}
	for u in roster:
		if u.alive and u.cell != start:
			occupied[u.cell] = true
	while not open.is_empty():
		var current := open[0]
		for cell in open:
			if costs[cell]<costs[current]:
				current = cell
		open.erase(current)
		for d: Vector2i in DIRS:
			var next := current+d
			var cost := edge_cost(current,next)
			var total := int(costs[current])+cost
			if cost==0 or occupied.has(next) or total>budget or total>=int(costs.get(next,999)):
				continue
			costs[next] = total
			parents[next] = current
			if not open.has(next):
				open.append(next)
	return {"costs":costs,"parents":parents}

static func path(tree: Dictionary, dest: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if tree.costs.has(dest):
		result.append(dest)
		while tree.parents.has(result.front()):
			result.push_front(tree.parents[result.front()])
	return result

# Integer supercover, including BOTH orthogonal neighbours at a corner.
static func ray(a: Vector2i,b: Vector2i) -> Array[Vector2i]:
	var delta := (b-a).abs()
	var step := (b-a).sign()
	var x := Vector2i(step.x,0)
	var y := Vector2i(0,step.y)
	var at := a
	var out: Array[Vector2i] = []
	while at!=b:
		var done := (at-a).abs()
		var cmp := (1+2*done.x)*delta.y-(1+2*done.y)*delta.x
		if cmp==0:
			out.append(at+x)
			out.append(at+y)
		if cmp<=0:
			at += x
		if cmp>=0:
			at += y
		if at!=b:
			out.append(at)
	return out

func obstruction(a: Vector2i,b: Vector2i,sk: Dictionary) -> String:
	if not tiles.has(a) or not tiles.has(b):
		return "棋盘外"
	var bow: bool = sk.get("weapon")=="bow" or sk.get("id")=="enemy_bow_shot"
	if absi(height(a)-height(b))>1 and not bow:
		return "高差过大"
	for c in ray(a,b):
		var t: Dictionary = tiles[c]
		if t.tall or (not bow and (t.blocks_los or height(c)>maxi(height(a),height(b)))):
			return TITLES[t.tag]+"挡住视线"
	return ""

func covered(a: Vector2i,b: Vector2i) -> bool:
	var edge: Vector2i = tiles[b].cover
	var delta := a-b
	return edge!=Vector2i.ZERO and delta.x*edge.x>0 and absi(delta.x)>=absi(delta.y) and distance(a,b)>1

func describe(c: Vector2i) -> String:
	if not tiles.has(c):
		return ""
	var t: Dictionary = tiles[c]
	if not t.walkable:
		return TITLES[t.tag]+" · 不可通行 · "+("挡弧射" if t.tall else ("弓可越" if t.blocks_los else "可越射"))
	if height(c)>0:
		return TITLES[t.tag]+" · 上坡 2 · 俯攻 +15%"
	if t.cover!=Vector2i.ZERO:
		return TITLES[t.tag]+" · 迎面远伤 −30%"
	return TITLES[t.tag]+" · 地费 "+str(t.move_cost)
