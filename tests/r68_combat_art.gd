extends Node

# Isolated graphical-state contract (headless can verify texture paths/clock;
# not a substitute for the director's rendered playtest).
const SAFE := "res://.godot/r68-combat-verify/"
var failures := 0
var checks := 0
var completed := false
var battle: Node

func _ready() -> void:
	if "--r68-combat-art" not in OS.get_cmdline_user_args() or not OS.get_environment("APPDATA").ends_with("r68-combat-verify") or AudioServer.get_driver_name() != "Dummy":
		printerr("R68 combat art refused: isolated APPDATA and dummy audio required")
		get_tree().quit(2)
		return
	GameState.save_dir_override = SAFE + "saves"
	Preferences.path = SAFE + "preferences.cfg"
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("R68 COMBAT FAIL: ", label)

func _sprite(uid: String) -> DirectionalSprite2D:
	return battle.unit_nodes[uid].get_node("DirSprite")

func _unit(uid: String) -> Dictionary:
	for u in battle.units:
		if u.uid == uid:
			return u
	return {}

func _move(u: Dictionary, cell: Vector2i) -> void:
	u.cell = cell
	battle.unit_nodes[u.uid].position = battle.cell_to_screen(cell)

func _invoke(actor: Dictionary, sk: Dictionary, cell: Vector2i) -> void:
	await battle._apply_skill_effect(actor, sk, cell)
	completed = true

func _collect_action(actor: Dictionary, sk: Dictionary, cell: Vector2i, actor_state: String, actor_direction: String, victim: Dictionary = {}, victim_state: String = "", victim_direction: String = "") -> Dictionary:
	var actor_sprite := _sprite(actor.uid)
	var victim_sprite: DirectionalSprite2D = _sprite(victim.uid) if not victim.is_empty() else null
	var seen := {}
	var victim_seen := {}
	completed = false
	battle.current_unit = actor
	_invoke.call_deferred(actor, sk, cell)
	var start := Time.get_ticks_msec()
	while not completed and Time.get_ticks_msec() - start < 5000:
		await get_tree().process_frame
		for pair in [[actor_sprite, actor_state, actor_direction, seen], [victim_sprite, victim_state, victim_direction, victim_seen]]:
			var spr: DirectionalSprite2D = pair[0]
			if spr == null or pair[1] == "" or spr.anim_state != pair[1]:
				continue
			var audit := spr.get_direction_audit()
			if not audit.uses_combat_frames or audit.rendered_dir != pair[2] or audit.flip_h:
				continue
			var meta: Dictionary = DirectionalSprite2D.load_manifest().characters[spr.character_id][pair[1]][pair[2]][audit.frame]
			if spr._sprite.texture.resource_path == meta.path and spr._sprite.offset == -Vector2(meta.foot_x, meta.foot_y):
				pair[3][audit.frame] = true
	check(completed, "skill/strike returns without blocking")
	return {"actor":seen, "victim":victim_seen}

func _native_actions() -> void:
	var specs := {
		"enemy_blade":{"attack":["NE", "SW"],"hit":["NE","SW"]},
		"enemy_shield":{"attack":["NE","SW"],"hit":["NE","SW"]},
		"enemy_boss":{"attack":["NE","SW"],"hit":["NE","SW"]},
		"enemy_archer":{"hit":["SW"]},
		"xunyu":{"hit":["SW"],"skill":["SW"]},
		"guojia":{"skill":["SE"]},
	}
	for uid in specs:
		var spr := _sprite(uid)
		for state in specs[uid]:
			for direction in specs[uid][state]:
				spr.set_direction(direction)
				check(spr.pose_count(state)==3, uid + " native " + state + direction)
				for beat in 3:
					spr.show_combat_frame(state, beat)
					var audit := spr.get_direction_audit()
					var expected: Dictionary = DirectionalSprite2D.load_manifest().characters[spr.character_id][state][direction][beat]
					check(audit.uses_combat_frames and audit.rendered_dir == direction and not audit.flip_h and spr._sprite.texture.resource_path == expected.path and spr._sprite.offset == -Vector2(expected.foot_x, expected.foot_y), uid + " " + state + direction + str(beat))
				spr.set_anim_state("idle")
	var archer := _sprite("enemy_archer")
	archer.set_direction("E")
	archer.show_combat_frame("hit",0)
	check(archer.rendered_dir=="NE" and not archer.get_direction_audit().uses_combat_frames and archer._sprite.texture.resource_path.ends_with("idle_NE.webp"), "archer NE hit missing: no SW borrowing")
	archer.set_anim_state("idle")
	var bear := _sprite("enemy_boss")
	bear.set_direction("W")
	bear.show_combat_frame("attack",1)
	check(bear.rendered_dir=="SW" and bear._sprite.texture.resource_path.ends_with("attack_SW_1.webp"), "generic W maps to same rendered idle SW")
	bear.set_anim_state("idle")
	bear.set_direction("E")
	bear.show_combat_frame("attack",1)
	check(bear.rendered_dir=="NE" and bear._sprite.texture.resource_path.ends_with("attack_NE_1.webp"), "generic E maps to same rendered idle NE")
	bear.set_anim_state("idle")
	var g := _sprite("guojia")
	g.set_direction("SW")
	g.set_anim_state("walk")
	check(g.get_walk_frame_count("SW")==4 and g.get_direction_audit().uses_walk_frames, "Guo Jia real SW walk")
	g.set_direction("SE")
	check(g.get_walk_frame_count("SE")==0 and not g.get_direction_audit().uses_walk_frames and g._sprite.texture.resource_path.ends_with("idle_SE.webp"), "Guo Jia SE rejected gait remains idle fallback")
	g.set_anim_state("idle")

func _run() -> void:
	GameState.reset_new_game("R68战斗测试", false)
	GameState.recruit_hero("guojia")
	GameState.recruit_hero("xunyu")
	SceneRouter.battle_config = {"mode":"skirmish","is_story_battle":false}
	battle = load("res://scenes/gudu_battle.tscn").instantiate()
	get_tree().root.add_child(battle)
	await get_tree().process_frame
	battle.battle_phase="animating"
	for uid in ["guojia","xunyu","enemy_blade","enemy_shield","enemy_boss","enemy_archer"]:
		if not battle.unit_nodes.has(uid):
			check(false,"fixture missing "+uid)
	if failures>0:
		get_tree().quit(1)
		return
	_native_actions()
	var g := _unit("guojia")
	var x := _unit("xunyu")
	var b := _unit("enemy_blade")
	var lin := _unit("lin_qingyun")
	# Guo Jia SE targeted strategy: source and target match real direction.
	_move(g,Vector2i(2,2))
	_move(b,Vector2i(3,2))
	var target_skill := DataRegistry.get_skill("shisheng_shibai")
	g.mp=g.max_mp
	b.hp=b.max_hp
	b.alive=true
	var damage: int = battle._estimate_skill_damage(g,target_skill,b,battle.units)
	var expected_b := b.duplicate(true)
	var expected_g := g.duplicate(true)
	battle._spend_skill_mp(expected_g,target_skill)
	var expected_push := TimelineEngine.apply_hit(expected_g,expected_b,target_skill,damage,false)
	battle._spend_skill_mp(g,target_skill)
	var captured := await _collect_action(g,target_skill,b.cell,"skill","SE",b,"hit","NW")
	check(captured.actor.size()==3 and _sprite("guojia").anim_state=="idle", "SE strategy all three authored poses then idle")
	check(b.hp==expected_b.hp and is_equal_approx(float(b.next_time),float(expected_b.next_time)) and g.mp==expected_g.mp and expected_push>=0, "enemy-target strategy actual damage/clock/MP same settlement once")
	# Same skill facing unavailable NE: no skill playback; preserve damage.
	_move(b,Vector2i(2,1))
	b.hp=b.max_hp
	b.alive=true
	var no_pose_damage: int = battle._estimate_skill_damage(g,target_skill,b,battle.units)
	var before_hp: int = b.hp
	captured = await _collect_action(g,target_skill,b.cell,"skill","NE")
	check(captured.actor.is_empty() and _sprite("guojia").logical_dir=="NE" and _sprite("guojia").anim_state=="idle" and b.hp==maxi(0,before_hp-no_pose_damage), "missing NE strategy follows old clock and exact damage, no SE borrowing")
	# Xunyu SW party support, target-neutral; compare every recipient against old resolve_support once.
	_move(x,Vector2i(1,1))
	_move(g,Vector2i(2,1))
	_move(lin,Vector2i(1,2))
	_sprite("xunyu").set_direction("SW")
	var heal := DataRegistry.get_skill("qingyi_cleanse")
	battle._spend_skill_mp(x,heal)
	var expected = {}
	for ally in battle._skill_targets(battle.units,x,heal,x.cell):
		ally.hp=maxi(1,int(ally.max_hp)-20)
		ally.mp=maxi(0,int(ally.max_mp)-20)
		ally.slow_turns=2
		ally.atk_debuff=4
		var clone: Dictionary = ally.duplicate(true)
		TimelineEngine.resolve_support(clone,heal)
		expected[ally.uid]=clone
	captured=await _collect_action(x,heal,x.cell,"skill","SW")
	check(captured.actor.size()==3 and _sprite("xunyu").anim_state=="idle" and _sprite("xunyu").logical_dir=="SW","Xunyu SW AoE three strategy poses, no auto turn")
	for uid in expected:
		var got := _unit(uid)
		for key in ["hp","mp","next_time","slow_turns","atk_debuff","def_buff","def_buff_turns"]:
			check(got.get(key)==expected[uid].get(key),"support unchanged actual "+uid+":"+key)
	# Wrong facing single-target support should not turn just to show art.
	_sprite("xunyu").set_direction("SE")
	var single := DataRegistry.get_skill("wangzuo_ce")
	var expected_single := g.duplicate(true)
	TimelineEngine.resolve_support(expected_single,single)
	captured=await _collect_action(x,single,g.cell,"skill","SW")
	check(captured.actor.is_empty() and _sprite("xunyu").logical_dir=="SE" and _sprite("xunyu").anim_state=="idle" and is_equal_approx(float(g.next_time),float(expected_single.next_time)), "missing SE support no forced facing, correct once")
	# Ordinary blade NE attack at Xunyu selects victim's real SW hit, same damage.
	_move(x,Vector2i(2,2))
	_move(b,Vector2i(2,3))
	x.hp=x.max_hp
	x.alive=true
	var normal := DataRegistry.get_skill("basic_attack")
	var normal_damage:int=battle._estimate_skill_damage(b,normal,x,battle.units)
	before_hp=x.hp
	captured=await _collect_action(b,normal,x.cell,"attack","NE",x,"hit","SW")
	check(captured.actor.size()==3 and captured.victim.size()==3 and x.hp==maxi(0,before_hp-normal_damage), "ordinary attack/hit clocks remain real, same once damage")
	check(_sprite("enemy_blade").anim_state=="idle" and _sprite("xunyu").anim_state=="idle","ordinary attack/hit return idle")
	# Wait for the final combat floating-text tweens and audio to retire before fixture teardown.
	await get_tree().create_timer(1.30).timeout
	battle.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	await AudioManager.stop_playback()
	print("R68 COMBAT ART END checks=",checks," failures=",failures)
	get_tree().quit(0 if failures==0 else 1)
