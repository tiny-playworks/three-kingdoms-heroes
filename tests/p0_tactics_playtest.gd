extends Node

# Isolated battle-entry fixtures, real templates and input. No changes to
# production rosters, encounter flags, HP, clocks or skill equipment.
const Outcome := preload("res://scripts/combat/battle_outcome.gd")
const CASES := {
	"story":[],
	"xuchang_granary":["granary_captain","masked_halberdier","masked_crossbowman"],
	"xuchang_tuntian":["cui_retainer_cap","cui_shield_guard","cui_bow_guard"],
	"nanyang_pursuit":["hedong_pursuer_cap","hedong_spearman","hedong_scout"],
	"bowang_rescue":["bowang_rider_cap","bowang_spear_rider","bowang_archer_rider"],
	"chaisang_dock":["smuggler_captain","hook_sailor","oil_thrower"],
	"chaisang_lumeng_rescue":["sandbar_leader","sandbar_oarsman","sandbar_bowman"],
	"stele_trial":["hedong_spearman","hedong_scout"],
	"tutorial":[],
	"plains_grassland":["blade_bandit","shield_bandit"],
	"mountain_woodland":["shield_bandit","forest_archer","blade_bandit"],
	"yangtze_riverbank":["blade_bandit","forest_archer","shield_bandit"]
}
var tree: SceneTree
var b
var folder: String
var checks := 0
var failed := false

func _ready() -> void:
	tree = get_tree()
	folder = OS.get_environment("APPDATA").simplify_path()
	if "--p0-isolated" not in OS.get_cmdline_user_args() or folder!=ProjectSettings.globalize_path("res://.godot/p0-verify").simplify_path() or DisplayServer.get_name()=="headless":
		tree.quit(2)
		return
	get_window().unfocusable = true
	GameState.save_dir_override = folder+"/test_saves"
	Preferences.path = folder+"/test_prefs.cfg"
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failed = true
		printerr("FAIL ",label)
		tree.quit(1)

func frames(n: int) -> void:
	for i in n:
		await tree.process_frame

func snap(tag: String) -> void:
	await frames(4)
	RenderingServer.force_draw(false)
	var im := get_viewport().get_texture().get_image()
	check(im.save_webp(folder+"/"+tag+".webp",false,0.94)==OK,tag)
	print("P0 ",tag," ",im.get_size())

func hover(pos: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = pos
	event.global_position = pos
	get_viewport().push_input(event,true)
	await frames(2)

func click(pos: Vector2,right := false) -> void:
	await hover(pos)
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = pos
		event.global_position = pos
		get_viewport().push_input(event,true)
	await frames(4)

func button(ctrl: Button) -> void:
	check(ctrl.is_visible_in_tree() and not ctrl.disabled,"enabled "+ctrl.text)
	await click(ctrl.get_global_rect().get_center())

func enter(id: String, single_boss := false) -> void:
	if SceneRouter.is_in_battle:
		SceneRouter.go_to("main_menu")
		await frames(8)
	GameState.reset_new_game("演阵")
	var mode := id if Outcome.MODES.has(id) else "wild"
	var cfg := {"mode":mode,"enemies":CASES[id],"return_scene":"huaiyin_town","return_pos":Vector2(930,650),"is_story_battle":id=="story"}
	if mode=="wild":
		cfg.biome = id
	if single_boss:
		# Test-only single-opponent formation on the plains. Keep the real
		# captain's stats, AI, attacks and roster – never edit HP or phase.
		cfg.enemies = ["tiezhua_xiong"]
	SceneRouter.start_battle(cfg)
	await frames(5)
	b = tree.current_scene
	if b._dialogue.is_open():
		await click(Vector2(64,345),true)
	await player_turn()
	check(b.battle_phase=="player_input","turn "+id)
	var occupied := {}
	for u in b.units:
		check(b.terrain.tiles[u.cell].walkable and not occupied.has(u.cell) and b.unit_nodes[u.uid].position==b.cell_to_screen(u.cell),id+" spawn "+u.uid)
		occupied[u.cell] = true

func player_turn() -> void:
	for i in 1200:
		if b.battle_phase in ["player_input","defeat","victory"]:
			return
		await frames(1)
	check(false,"turn timed out")

func menu() -> void:
	if b.input_mode!="main_menu":
		await click(b.cell_to_screen(b.current_unit.cell),true)
	check(b.input_mode=="main_menu","open orders")

func move_to(cell: Vector2i) -> void:
	var fee := int(b.reachable_cells[cell])
	await click(b.cell_to_screen(cell))
	await player_turn()
	check(b.current_unit.cell==cell and b.moved_steps_this_turn==fee,"mouse path "+str(cell))

func cast(index: int,cell: Vector2i,label: String) -> void:
	await menu()
	await button(b._cmd_buttons[1])
	await button(b._submenu_buttons[index])
	check(b.input_mode=="target_select" and b._can_target(cell),"legal cast "+label)
	var actor: Dictionary = b.current_unit
	var sk: Dictionary = DataRegistry.get_skill(b.selected_skill_id)
	var before: Array = b.units.duplicate(true)
	var sim: Dictionary = b._preview_skill(sk,cell)
	await hover(b.cell_to_screen(cell))
	check(b.hovered_cell==cell and before==b.units,"pointer and purity "+label)
	await snap(label)
	var due := float(actor.next_time)+float(sim.net_time)
	await click(b.cell_to_screen(cell))
	for i in 180:
		if b.battle_phase!="animating":
			break
		await frames(1)
	check(absf(actor.next_time-due)<0.01 and actor.mp==sim.actor_mp_after,"forecast time and MP")
	for j in b.units.size():
		var u: Dictionary = b.units[j]
		var projected: Dictionary = sim.roster[j]
		check(u.hp==projected.hp and u.cell==projected.cell and u.alive==projected.alive,"forecast health and cell "+u.uid)
		if u.uid!=actor.uid:
			check(absf(u.next_time-projected.next_time)<0.01 and u.slow_turns==projected.slow_turns,"forecast effects")
	await player_turn()

func losses() -> void:
	GameState.reset_new_game("存档校验")
	check(GameState.save_to_slot(1),"write real slot")
	for id in ["plains_grassland","story","stele_trial","branch"]:
		await enter(id if id!="branch" else "story")
		if id=="branch":
			var fixture := {"loss_demo":{"cost":7,"position":Vector2(930,650),"scene":"huaiyin_town","line":"本次试验退回镇内，损失七两。"}}
			b.outcome_rule = Outcome.contract({"mode":"story","event_id":"loss_demo","return_scene":"huaiyin_town"},fixture)
		var gold := GameState.gold
		var flags := GameState.world_flags.duplicate(true)
		var rewards := GameState.claimed_rewards.duplicate(true)
		for turn in 50:
			if b.battle_phase=="defeat":
				break
			await menu()
			await button(b._cmd_buttons[3])
			await player_turn()
		check(b.battle_phase=="defeat" and GameState.world_flags==flags and GameState.claimed_rewards==rewards and GameState.gold==gold,"natural loss no progress "+id)
		await snap("loss_"+id)
		var buttons: Array = b._result_btn_box.get_children()
		if id=="plains_grassland":
			b._recover_defeat(true)
			SceneRouter.recover_defeat(false)
			await frames(5)
			check(tree.current_scene==b and buttons.size()==2 and "读取" in buttons[0].text,"wild no resume")
			await button(buttons[0])
			await frames(10)
			check(GameState.player_name=="存档校验" and not SceneRouter.is_in_battle,"wild actual load")
		elif id=="story":
			await button(buttons[0])
			await frames(8)
			check(tree.current_scene!=b and SceneRouter.is_in_battle and GameState.world_flags==flags,"required retry")
		else:
			await button(buttons[0 if id=="branch" else 1])
			await frames(8)
			check(not SceneRouter.is_in_battle and GameState.current_scene=="huaiyin_town" and GameState.gold==gold-(7 if id=="branch" else 0),"loss return "+id)
			check(not GameState.world_flags.has("nanyang_stele_trial_won") and GameState.world_flags.has("battle_loss.loss_demo")==(id=="branch"),"receipts "+id)

func duel(press: bool) -> void:
	await enter("plains_grassland",true)
	var boss: Dictionary = b.units[1]
	var purse := GameState.gold
	# Approach from a clear lane. Strike until the captain commits.
	for turn in 16:
		if boss.has("charge") or b.battle_phase!="player_input":
			break
		var hero: Dictionary = b.current_unit
		var sk := DataRegistry.get_skill("qimen_slow")
		var dest: Vector2i = hero.cell
		var best := 999
		for c: Vector2i in b.reachable_cells:
			var d := BattleAI.manhattan(c,boss.cell)
			if b.terrain.obstruction(c,boss.cell,sk)!="" or b._pointer_cell(b.cell_to_screen(c))!=c:
				continue
			var score := maxi(d-3,0)*10+int(b.reachable_cells[c])
			if score<best:
				best = score
				dest = c
		if dest!=hero.cell:
			await move_to(dest)
		var dist := BattleAI.manhattan(hero.cell,boss.cell)
		if not press and dist==1 and boss.hp*2<=boss.max_hp:
			await menu()
			await button(b._cmd_buttons[3])
			await player_turn()
		elif dist==1 or (hero.mp>=sk.mp_cost and dist<=3 and b.terrain.obstruction(hero.cell,boss.cell,sk)==""):
			await cast(1 if dist==1 else 2,boss.cell,"duel_hit")
		else:
			await menu()
			await button(b._cmd_buttons[4])
			await player_turn()
		print("P0 duel turn ",turn," HP ",hero.hp," boss ",boss.hp," at ",boss.cell," hero ",hero.cell," committed ",boss.has("committed"))
	if press:
		check(b.battle_phase=="victory" and not boss.has("committed") and GameState.gold>purse,"press before windup")
		var reward := GameState.to_save_dict()
		b._show_victory()
		check(GameState.gold==reward.gold and GameState.party==reward.party and GameState.inventory==reward.inventory,"no duplicate victory payout")
		await snap("pressure_win")
		return
	check(boss.has("charge") and b.battle_phase=="player_input","boss windup reached")
	if failed:
		return
	await snap("boss_warning")
	var before := int(b.current_unit.hp)
	for c: Vector2i in b.reachable_cells:
		if c not in boss.charge.cells and c!=b.current_unit.cell and b._pointer_cell(b.cell_to_screen(c))==c:
			await move_to(c)
			break
	for i in 5:
		if not boss.has("charge"):
			break
		await menu()
		await button(b._cmd_buttons[3])
		await player_turn()
	check(not boss.has("charge") and b.current_unit.hp==before,"warned strike missed")

func run() -> void:
	reparent(tree.root)
	await frames(6)
	var args := OS.get_cmdline_user_args()
	if "--duel" in args or "--press" in args:
		await duel("--press" in args)
	elif "--losses" in args:
		await losses()
	else:
		for id in CASES:
			await enter(id)
			await snap(id)
		await enter("tutorial")
		await hover(b.cell_to_screen(Vector2i(2,2)))
		await snap("hill")
		await move_to(Vector2i(2,2))
		await button(b._cmd_buttons[0])
		check(b.current_unit.cell==Vector2i(1,1) and b.moved_steps_this_turn==0,"undo slope")
		await move_to(Vector2i(1,3))
		await cast(2,Vector2i(4,3),"slow")
		await enter("yangtze_riverbank")
		await move_to(Vector2i(3,2))
		await cast(0,Vector2i(4,2),"oil")
		check(b.fire_barrels.is_empty() and b.terrain.tiles[Vector2i(4,2)].walkable,"barrel cleared")
	if not failed:
		print("P0 PLAY PASS checks=",checks)
	await AudioManager.quit_game()
