extends Node

const Board := preload("res://scripts/combat/battle_board.gd")
const Rules := preload("res://scripts/combat/battle_resolver.gd")
const Outcome := preload("res://scripts/combat/battle_outcome.gd")
const Battle := preload("res://scripts/combat/battle_scene.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func fighter(uid: String,team: String,cell: Vector2i) -> Dictionary:
	return {"uid":uid,"char_id":uid,"name":uid,"team":team,"cell":cell,"facing":Vector2i.LEFT,
		"hp":100,"max_hp":100,"mp":35,"max_mp":35,"atk":28,"def":10,"spd":100,"move":3,
		"alive":true,"skills":[],"next_time":1.0,"ai_role":"melee","slow_turns":0,
		"atk_buff":0,"def_buff":0,"atk_debuff":0}

func _ready() -> void:
	if "--p0-isolated" not in OS.get_cmdline_user_args() or OS.get_environment("APPDATA").simplify_path()!=ProjectSettings.globalize_path("res://.godot/p0-verify").simplify_path():
		get_tree().quit(2)
		return
	run.call_deferred()

func run() -> void:
	var b := Battle.new()
	var field := b.terrain
	for layout in Board.MAPS:
		var wild: bool = layout not in Outcome.MODES
		field.configure("wild" if wild else layout,layout)
		var placed: Array = []
		var paths: Dictionary = field.routes(Vector2i(1,1),100,[]).costs
		for c in field.tiles:
			check(b.screen_to_cell(b.cell_to_screen(c))==c,layout+" click "+str(c))
			check(paths.has(c)==field.tiles[c].walkable,layout+" reach "+str(c))
		for i in 12:
			var team := "ally" if i<7 else "enemy"
			var at := field.spawn(Vector2i(1 if i<7 else 5,2),placed,team)
			check(Board.occupant(placed,at).is_empty() and field.tiles[at].walkable,"unique "+layout)
			placed.append(fighter(str(i),team,at))
	for mode in Outcome.MODES:
		check(mode=="wild" or mode=="skirmish" or Board.MAPS.has(mode),"registered "+mode)
	for c in field.tiles:
		field.set_tile(c,".")
	var a := Vector2i(1,2)
	var t := Vector2i(2,2)
	var d := Vector2i(3,2)
	var archer := fighter("forest_archer","enemy",a)
	archer.skills = ["enemy_bow_shot"]
	archer.ai_role = "ranged"
	var foe := fighter("target","ally",d)
	var bow := DataRegistry.get_skill("enemy_bow_shot")
	var spear := DataRegistry.get_skill("point_spear")
	field.set_tile(t,"m")
	var tree := field.routes(a,3,[])
	check(tree.costs[d]==3 and Board.path(tree,d)==[a,t,d],"mud path and cost")
	check(TimelineEngine.compute_action_cost(tree.costs[d],95)==131 and TimelineEngine.compute_action_cost(2,95)==119,"weighted time")
	field.set_tile(t,"s")
	check(field.edge_cost(a,t)==2 and field.edge_cost(t,a)==1,"hill asymmetric")
	check(field.obstruction(a,d,spear)!="" and field.obstruction(a,d,bow)=="","arcing arrow")
	field.set_tile(t,"W")
	check(field.obstruction(a,d,bow)!="" and field.obstruction(d,a,bow)!="","tall wall both ways")
	check(field.obstruction(a,t+Vector2i.DOWN,bow)!="","corner supercover")
	field.set_tile(t,".")
	field.set_tile(d,"<")
	check(field.covered(a,d) and not field.covered(d+Vector2i.RIGHT*2,d) and field.edge_cost(t,d)==1,"directional walkable cover")
	var guard := fighter("shield_bandit","ally",t)
	check(b.rules.modifiers(archer,foe,[archer,guard,foe]).percent==45,"shield + cover")
	var striker := fighter("blade_bandit","enemy",d+Vector2i.RIGHT)
	var flank := fighter("hook_sailor","enemy",t)
	var group := [striker,flank,foe]
	check(b.rules.modifiers(striker,foe,group).percent==145,"back and opposing pincer")
	var original_facing: Vector2i = foe.facing
	foe.facing += Vector2i.UP
	check(b.rules.modifiers(striker,foe,group).percent==145,"diagonal rear flank")
	foe.facing = original_facing
	check(b.rules.displace(striker,foe,spear,group)=="受阻原地","occupied push")
	foe.charge = {"cells":[a]}
	check(b.rules.displace(striker,foe,spear,[foe,striker])=="击退破招" and foe.cell==t and not foe.has("charge"),"interrupt")
	for id in Rules.PATTERNS:
		var boss := fighter(id,"enemy",a)
		boss.hp = 50
		var warning := b.rules.windup(boss,[boss,foe])
		check(not warning.is_empty() and t in warning.cells,"telegraph "+id)
		boss.committed = true
		check(b.rules.windup(boss,[boss,foe]).is_empty(),"single charge")
	field.set_tile(d,".")
	foe.cell = d
	field.set_tile(Vector2i(0,2),"s")
	var duo := [archer,foe]
	var plan := BattleAI.choose_action(archer,duo,b.rules,{},b._simulate)
	check(plan.dest==Vector2i(0,2) and plan.skill_id=="enemy_bow_shot","archer seeks elevation "+str(plan))
	check(plan==BattleAI.choose_action(archer,duo,b.rules,{},b._simulate),"stable AI")
	var medic := fighter("medic","enemy",a)
	medic.skills = ["huichun_heal"]
	var wounded := fighter("friend","enemy",t)
	wounded.hp = 10
	var aid := BattleAI.choose_action(medic,[medic,wounded,foe],b.rules,{},b._simulate)
	check(aid.skill_id=="huichun_heal" and aid.cell==t,"effective support "+str(aid))
	var tank := fighter("shield_bandit","enemy",Vector2i(0,1))
	foe.cell = Vector2i(6,2)
	var escort := BattleAI.choose_action(tank,[tank,archer,foe],b.rules,{},b._simulate)
	check(escort.dest==t and escort.skill_id=="enemy_cover","shield interposes "+str(escort))
	var contingent := [foe,archer,tank]
	var leader := fighter("bowang_rider_cap","enemy",a)
	leader.ai_role = "boss"
	contingent.append(leader)
	check(Outcome.result(contingent,"bowang_rescue")=="","no bypass around live commander")
	TimelineEngine.apply_hit(foe,leader,{},100,false)
	check(Outcome.result(contingent,"bowang_rescue")=="victory" and Outcome.result(contingent,"story")=="","authorised breakthrough only")
	var barrel := Vector2i(2,2)
	var next := Vector2i(2,3)
	b.fire_barrels = {barrel:null,next:null}
	foe.cell = Vector2i(3,3)
	var original := duo.duplicate(true)
	var sim := b._simulate(duo,archer,bow,barrel,2,true)
	check(sim.barrels.size()==2 and sim.roster[0].hp==64 and sim.roster[1].hp==64,"chain hits both sides")
	check(duo==original and b.fire_barrels.size()==2,"simulation is pure")
	check(sim.actor_mp_after==archer.mp-int(bow.mp_cost) and sim.net_time==sim.delta_time+38,"net clock and mana")
	var victims := []
	for unit in duo:
		var v: Dictionary = unit.duplicate()
		v.hp = 36
		victims.append(v)
	for point in sim.barrels:
		Rules.blast(victims,point)
	check(Outcome.result(victims)=="defeat","mutual destruction")
	var state := {"gold":20,"world_flags":{}}
	var fixture := {"loss_demo":{"cost":7,"position":Vector2(a),"scene":"huaiyin_town","line":"退回镇内"}}
	var config := {"mode":"story","event_id":"loss_demo","return_scene":"huaiyin_town"}
	check(Outcome.contract(config).type=="required_win","unapproved defeat cannot progress")
	var branch := Outcome.contract(config,fixture)
	check(Outcome.conclude_loss(branch,state) and not Outcome.conclude_loss(branch,state) and state.gold==13 and state.world_flags.size()==1,"fixture price once")
	b._quick.free()
	b.free()
	print("P0 CONTRACT checks=",checks," failures=",failures)
	await AudioManager.stop_playback()
	get_tree().quit(int(failures>0))
