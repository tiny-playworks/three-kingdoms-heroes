extends Node

# Real-audio Movie Maker showcase recorder for #43 & #44 (R1).
# Run WITHOUT --audio-driver Dummy using:
#   --write-movie docs/screenshots/r70_audio/r70_audio_showcase.avi --fixed-fps 30
# Produces an audible video with clear on-screen segment labels for human headphone review.
const TEST_SAVE := "user://test_r70_audio_demo.json"

var _banner_layer: CanvasLayer
var _banner_lbl: Label

func _ready() -> void:
	_banner_layer = CanvasLayer.new()
	_banner_layer.layer = 100
	get_tree().root.call_deferred("add_child", _banner_layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(24, 16)
	panel.size = Vector2(760, 44)
	panel.add_theme_stylebox_override("panel", UITheme.make_wood_panel(Color(0.10, 0.08, 0.06, 0.88), Color(0.92, 0.76, 0.42), 2, 6))
	_banner_layer.add_child(panel)

	_banner_lbl = Label.new()
	_banner_lbl.add_theme_font_override("font", UITheme.get_title_font())
	_banner_lbl.add_theme_font_size_override("font_size", 18)
	_banner_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.78))
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(_banner_lbl)

	call_deferred("_run")

func _set_caption(txt: String) -> void:
	if is_instance_valid(_banner_lbl):
		_banner_lbl.text = txt
	print("[R70 DEMO] %s" % txt)

func _wait_sec(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func _find_unit(bs: Node, cid: String, team: String = "") -> Dictionary:
	for u in bs.units:
		if String(u.get("char_id", "")) == cid and (team.is_empty() or String(u["team"]) == team):
			return u
	return {}

func _run() -> void:
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	GameState.active_save_path = TEST_SAVE
	GameState.reset_new_game("实听试演", false)
	GameState.recruit_hero("xu_chu")
	GameState.recruit_hero("xunyu")
	GameState.recruit_hero("zhaoyun")

	# === PART 1: COMBAT WEAPONS & OUTCOMES ===
	_set_caption("【实听演示 1/2】战斗兵器与结算实音（刀 / 剑 / 枪 / 锤 / 杖 / 弓 / 盾甲 / 免疫 / 击破）")
	SceneRouter.start_battle({
		"mode": "wild",
		"biome": "mountain_woodland",
		"region_id": "huaixu_ridge",
		"is_story_battle": false,
		"enemies": ["blade_bandit", "shield_bandit", "hedong_spearman"],
		"return_scene": "overworld_map",
		"return_pos": Vector2(6730, 3045),
		"title": "槐岗野径 · 兵器实音演示",
		"subtitle": "真实挥击、命中、盾甲接触、清议明辨与击破"
	})
	await _wait_sec(1.0)
	var bs := get_tree().current_scene
	if bs._dialogue and bs._dialogue.is_open():
		bs._dialogue._close()
	await _wait_sec(0.8)

	var lin := _find_unit(bs, "lin_qingyun", "ally")
	var xu := _find_unit(bs, "xu_chu", "ally")
	var xun := _find_unit(bs, "xunyu", "ally")
	var zhao := _find_unit(bs, "zhaoyun", "ally")
	var blade_e := _find_unit(bs, "blade_bandit", "enemy")
	var shield_e := _find_unit(bs, "shield_bandit", "enemy")

	lin["cell"] = Vector2i(3, 2)
	blade_e["cell"] = Vector2i(4, 2)
	shield_e["cell"] = Vector2i(3, 3)
	xu["cell"] = Vector2i(4, 1)
	zhao["cell"] = Vector2i(4, 3)
	xun["cell"] = Vector2i(2, 2)
	for u in bs.units:
		if bs.unit_nodes.has(u["uid"]):
			bs.unit_nodes[u["uid"]].position = bs.cell_to_screen(u["cell"])
	blade_e["hp"] = 500; blade_e["max_hp"] = 500
	shield_e["hp"] = 500; shield_e["max_hp"] = 500
	lin["hp"] = 500; lin["max_hp"] = 500
	var basic_sk := DataRegistry.get_skill("basic_attack")

	_set_caption("1. 刀（林青云 · 赤绦环刀）：blade 挥击 → saber_impact 命中 → body_hurt")
	GameState.party["lin_qingyun"]["weapon"] = "forge_saber"
	await bs._apply_skill_effect(lin, basic_sk, blade_e["cell"])
	await _wait_sec(0.8)

	_set_caption("2. 剑（林青云 · 青锋剑）：sword_swish → sword_cut 锐削 → body_hurt")
	GameState.party["lin_qingyun"]["weapon"] = "qingfeng_blade"
	await bs._apply_skill_effect(lin, basic_sk, blade_e["cell"])
	await _wait_sec(0.8)

	_set_caption("3. 枪（赵云 · 银枪）：spear_thrust → spear_pierce 贯刺 → body_hurt")
	await bs._apply_skill_effect(zhao, basic_sk, blade_e["cell"])
	await _wait_sec(0.8)

	_set_caption("4. 锤（许褚 · 青铜重锤）：hammer_swing 沉风 → heavy 钝砸 → body_hurt")
	await bs._apply_skill_effect(xu, basic_sk, blade_e["cell"])
	await _wait_sec(0.8)

	_set_caption("5. 杖（荀彧 · 朝笏/策杖）：staff_swing → staff_knock 干脆木击 → body_hurt")
	xun["cell"] = Vector2i(4, 3)
	zhao["cell"] = Vector2i(1, 1)
	if bs.unit_nodes.has(xun["uid"]): bs.unit_nodes[xun["uid"]].position = bs.cell_to_screen(xun["cell"])
	if bs.unit_nodes.has(zhao["uid"]): bs.unit_nodes[zhao["uid"]].position = bs.cell_to_screen(zhao["cell"])
	await bs._apply_skill_effect(xun, basic_sk, blade_e["cell"])
	await _wait_sec(0.8)

	_set_caption("6. 弓（林青云 · 锻弓）：bow_release 离弦 → arrow_impact 箭入靶 → body_hurt")
	GameState.party["lin_qingyun"]["weapon"] = "forge_bow"
	await bs._apply_skill_effect(lin, basic_sk, blade_e["cell"])
	await _wait_sec(0.8)

	_set_caption("7. 盾甲接触（击中寨中盾匪）：sword_cut + shield_contact 盾面闷响 + 真实扣血受击")
	GameState.party["lin_qingyun"]["weapon"] = "qingfeng_blade"
	await bs._apply_skill_effect(lin, basic_sk, shield_e["cell"])
	await _wait_sec(0.8)

	_set_caption("8. 真实免疫（荀彧「清议明辨」化解降攻）：命中＋ward_chime 清音化解")
	xun["equipped_passive"] = "qingyi_mingbian"
	var debuff_sk := {"id": "demo_weaken", "name": "威吓斩", "target_type": "enemy", "range": 1, "power_mult": 1.0, "effect": "weaken_atk", "effect_value": 6, "delay": 100}
	await bs._apply_skill_effect(blade_e, debuff_sk, lin["cell"])
	await _wait_sec(0.9)

	_set_caption("9. 击破倒地（敌方归零）：sword_cut + body_hurt + ko_fall 倒地收束")
	blade_e["hp"] = 1
	await bs._apply_skill_effect(lin, basic_sk, blade_e["cell"])
	await _wait_sec(1.0)

	# === PART 2: SOUNDSCAPE TRANSITIONS & OVERWORLD ROUTES ===
	_set_caption("【实听演示 2/2】槐荫街面（street：镇曲 -12dB + amb_street）")
	SceneRouter.go_to("huaiyin_town", Vector2(930, 650))
	await _wait_sec(3.2)

	_set_caption("切入槐荫室内（interior：同曲不中断，平滑压低至 -19dB + amb_room）")
	SceneRouter.go_to("huaiyin_shop_interior", Vector2(540, 520))
	await _wait_sec(3.2)

	_set_caption("切入醉月酒肆（tavern：0.8s 交叉淡换酒肆曲 -12dB + 轻室内底噪）")
	SceneRouter.go_to("zuiyue_tavern", Vector2(560, 500))
	await _wait_sec(3.2)

	_set_caption("出镇入中原野外（field：镇曲压低 -17dB + amb_field 风草虫鸣 ＋ 土路实步）")
	GameState.encounter_cooldown = 200
	SceneRouter.go_to("overworld_map", Vector2(7005, 3355))
	await _wait_sec(0.8)
	var ow := get_tree().current_scene
	ow._walk_to(Vector2(7165, 3145))
	await _wait_sec(3.2)

	_set_caption("进入许昌朱雀大街（street：平滑抬升至街面声场 -12dB + amb_street）")
	SceneRouter.go_to("xuchang_main_street", WorldRegistry.get_accessible_node("xuchang_main_street")["spawn"])
	await _wait_sec(3.0)

	_set_caption("进入许昌文渊书肆（interior：同曲不断平滑压低 -19dB + amb_room）")
	SceneRouter.go_to("xuchang_bookshop_interior", Vector2(585, 522))
	await _wait_sec(3.0)

	if is_instance_valid(_banner_layer):
		_banner_layer.queue_free()
	print("[R70 DEMO] COMPLETE")
	await AudioManager.stop_playback()
	get_tree().quit(0)
