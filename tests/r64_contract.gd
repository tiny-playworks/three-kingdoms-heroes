extends Node

# Local dictionary fixtures and a detached state instance. No disk saves, no real
# player actions, no assertions of playability. Run separately from the graphical route.
var failures := 0

func check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		printerr("R64 CONTRACT FAIL ", why)

func _ready() -> void:
	var home := OS.get_environment("APPDATA").simplify_path()
	var safe := ProjectSettings.globalize_path("res://.godot/r64/").simplify_path().trim_suffix("/") + "/"
	if "--r64-contract" not in OS.get_cmdline_user_args() or not home.begins_with(safe) or not home.ends_with("/r64-verify") or AudioServer.get_driver_name() != "Dummy":
		get_tree().quit(2)
		return
	for key in ["LOCALAPPDATA","HOME","USERPROFILE","TEMP","TMP"]:
		if OS.get_environment(key).simplify_path() != home:
			get_tree().quit(2)
			return
	_support()
	_party()
	print("R64 CONTRACT END failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)

func _support() -> void:
	var actor := {"uid":"test", "name":"甲", "team":"ally", "alive":true, "spd":100, "next_time":10.0,
		"hp":97, "max_hp":100, "mp":80, "max_mp":80, "slow_turns":0, "atk_debuff":0}
	var target := actor.duplicate(true)
	var heal := DataRegistry.get_skill("huichun_heal")
	var result := TimelineEngine.resolve_support(target, heal)
	check(result.hp == 3 and target.hp == 100 and actor.hp == 97, "capped healing on copy")
	check(TimelineEngine.resolve_support(target, heal).hp == 0, "zero gain at cap")
	var pull := DataRegistry.get_skill("binggui_shensu")
	target = actor.duplicate(true)
	var pulled := TimelineEngine.resolve_support(target, pull)
	check(is_equal_approx(pulled.pull, 10.0) and is_zero_approx(target.next_time) and pulled.hp == 3, "pull clamped at zero")
	var delay := TimelineEngine.skill_delay(pull)
	var queued := TimelineEngine.preview_after_action([target], "test", 2, delay)
	TimelineEngine.advance_clock(target, 2, delay)
	check(is_equal_approx(target.next_time, queued.queue[0].time) and is_equal_approx(target.next_time - actor.next_time, float(queued.delta_time) - 10.0), "net versus raw action time")
	var cleanse := DataRegistry.get_skill("qingyi_cleanse")
	target = actor.duplicate(true)
	target.mp -= int(cleanse.mp_cost)
	target.slow_turns = 2
	target.atk_debuff = 6
	target.def_buff = 9
	var ward := TimelineEngine.resolve_support(target, cleanse)
	check(ward.hp == 3 and ward.mp == 14 and target.mp == 78 and ward.cleared_slow and ward.cleared_weak, "cost before self recovery")
	check(ward.defense == 9 and target.def_buff_turns == 2, "keep stronger ward")
	target = actor.duplicate(true)
	target.slow_turns = 2
	target.next_time = 100.0
	var old := target.duplicate(true)
	var first := TimelineEngine.resolve_support(target, DataRegistry.get_skill("wangzuo_ce"))
	var second := TimelineEngine.resolve_support(old, DataRegistry.get_skill("juding_qiankun"))
	check(is_equal_approx(first.pull, 32.0 / 0.78) and is_equal_approx(second.pull, 26.0), "cleanse order preserved")
	for id in DataRegistry.skills:
		var skill := DataRegistry.get_skill(id)
		if skill.get("target_type") not in ["ally","ally_aoe"] and id != "combat_rest":
			continue
		var unit := actor.duplicate(true)
		var delta := TimelineEngine.resolve_support(unit, skill)
		check(unit.hp <= actor.max_hp and unit.mp <= actor.max_mp and unit.next_time >= 0.0 and delta.mp == 0 and delta.hp in [0,3], "support bounds " + id)

func _party() -> void:
	var gs := preload("res://scripts/autoload/game_state.gd").new()
	gs.reset_new_game("许褚", false)
	gs.recruit_hero("xu_chu")
	var initial := gs.get_item_count("jinchuang_balm")
	var cap := gs.consumable_preview("xu_chu", "jinchuang_balm")
	check(not cap.ok and cap.full == "气血", "specific gauge")
	check(not gs.use_consumable_on_hero("xu_chu","jinchuang_balm").ok and gs.get_item_count("jinchuang_balm") == initial, "no item spent")
	check(gs.learn_skill_with_jp("xu_chu", "huichun_heal").ok and gs.party.xu_chu.jp == 10, "Xu studies")
	check(not gs.learn_skill_with_jp("xu_chu", "huichun_heal").ok and gs.party.lin_qingyun.jp == 60, "no double debit or wrong owner")
	gs.toggle_squad_member("xu_chu")
	check(PartyBanter.pick_next_banter(gs, "huaiyin_town").is_empty(), "no road speaker on bench")
	var save := gs.to_save_dict()
	check(gs.from_save_dict(save) and gs.get_battle_squad().size() == 1, "explicit solo persisted")
	gs.toggle_squad_member("xu_chu")
	check(PartyBanter.pick_next_banter(gs, "huaiyin_town").id == "road_xuchu_spirit", "recall")
	for id in ["guojia","guanyu","xunyu"]:
		gs.recruit_hero(id)
	var bid := "wei_trio_sima_yi_letter"
	var map := "overworld_map"
	check(not gs.is_in_battle_squad("xunyu") and PartyBanter.get_available_banters(gs,map).any(func(row): return row.id == bid), "roster correspondence preserved")
	check(PartyBanter.resolve_mediation(gs,map,bid,"banter_med_wisdom").is_empty(), "reject unpresented topic")
	PartyBanter.mark_banter_seen(gs,bid)
	check(PartyBanter.resolve_mediation(gs,map,bid,"banter_med_fake").is_empty(), "reject fabricated choice")
	check(PartyBanter.resolve_mediation(gs,"nanyang_west_post",bid,"banter_med_wisdom").is_empty(), "reject wrong location")
	check(not PartyBanter.resolve_mediation(gs,map,bid,"banter_med_wisdom").is_empty() and gs.wisdom == 12, "map choice")
	save = gs.to_save_dict()
	check(gs.from_save_dict(save), "round trip")
	PartyBanter.resolve_mediation(gs,"huaiyin_town",bid,"banter_med_courage")
	check(gs.wisdom == 12 and gs.courage == 10 and gs.claimed_rewards.has("banter_reward_" + bid), "one key across choices and scenes")
	var damaged := gs.to_save_dict()
	damaged.active_squad = ["xu_chu","guojia","guanyu","xunyu"]
	damaged.party_order.append("xu_chu")
	check(gs.from_save_dict(damaged) and gs.active_squad.size() == 4 and gs.active_squad[0] == gs.PROTAGONIST_ID and not gs.is_in_battle_squad("xunyu"), "legacy four without leader")
	check(gs.party_order.count("xu_chu") == 1, "no duplicate roster entry")
	damaged.erase("active_squad")
	check(gs.from_save_dict(damaged) and gs.get_battle_squad().size() == 4, "pre-squad legacy fallback")
	gs.free()
