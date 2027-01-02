class_name EncounterSystem
extends RefCounted

# Regional Fixed-Tier Hidden Encounter ("暗雷") & Avoidance System (Round 15)
# - Strictly FIXED regional difficulty tiers (Weak beginner zones NEVER rubber-band scale up!)
# - Distinct biomes: Grassland (Tier 1), Mountain/Woodland (Tier 2), Yangtze Riverbank (Tier 3 Strong-Foe Zone)
# - Different enemy formations, battlefields, silver/JP yields, and consumable drops per biome
# - Sustainable exploration rhythm: generous post-battle / post-escape cooldown steps, smoke bombs,
#   qingxin_pendant encounter reduction (-50%), threat assessment & non-combat evasion options!

const REGION_TABLES := {
	"cloud_valley_road": {
		"enabled": false,
		"biome": "safe",
		"danger_tier": 0,
		"rec_lv_min": 1,
		"rec_lv_max": 1,
		"label": "城关外围（安全区）",
		"step_px": 32.0,
		"base_chance": 0.0,
		"cooldown_steps": 18,
		"silver_base": 0,
		"drop_pool": [],
		"enemy_groups": []
	},
	"huaixu_guandao": {
		"enabled": true,
		"biome": "plains_grassland",
		"danger_tier": 1,
		"rec_lv_min": 1,
		"rec_lv_max": 2,
		"label": "许槐官道（巡骑常过 · 推荐 Lv.1–2）",
		"battle_title": "许槐官道 · 散匪劫道遭遇战",
		"step_px": 32.0,
		"base_chance": 0.011,
		"ramp_after": 36,
		"cooldown_steps": 24,
		"silver_base": 36,
		"drop_pool": ["cloud_valley_herbs"],
		"drop_chance": 0.35,
		"enemy_groups": [
			["blade_bandit"],
			["blade_bandit", "shield_bandit"]
		]
	},
	"huaixu_ridge": {
		"enabled": true,
		"biome": "mountain_woodland",
		"danger_tier": 2,
		"rec_lv_min": 2,
		"rec_lv_max": 3,
		"label": "槐岗野径（近道多寇 · 推荐 Lv.2–3）",
		"battle_title": "槐岗野径 · 坡林伏哨遭遇战",
		"step_px": 32.0,
		"base_chance": 0.072,
		"ramp_after": 8,
		"cooldown_steps": 14,
		"silver_base": 54,
		"drop_pool": ["cloud_valley_herbs", "smoke_bomb"],
		"drop_chance": 0.48,
		"enemy_groups": [
			["blade_bandit", "forest_archer"],
			["shield_bandit", "forest_archer"],
			["hedong_spearman", "hedong_scout"]
		]
	},
	"plains_grassland": {
		"enabled": true,
		"biome": "plains_grassland",
		"danger_tier": 1,
		"rec_lv_min": 1,
		"rec_lv_max": 2,
		"label": "中原草野官道（推荐 Lv.1–2）",
		"battle_title": "中原草野 · 流寇游哨遭遇战",
		"step_px": 32.0,
		"base_chance": 0.038,
		"ramp_after": 30,
		"cooldown_steps": 22,
		"silver_base": 38,
		"drop_pool": ["cloud_valley_herbs"],
		"drop_chance": 0.40,
		"enemy_groups": [
			["blade_bandit"],
			["blade_bandit", "shield_bandit"]
		]
	},
	"runan_road_mild": {
		"enabled": true,
		"biome": "plains_grassland",
		"danger_tier": 1,
		"rec_lv_min": 1,
		"rec_lv_max": 2,
		"label": "嵩山至汝南草道（推荐 Lv.1–2）",
		"battle_title": "汝南草道 · 游寇遭遇战",
		"step_px": 32.0,
		"base_chance": 0.036,
		"cooldown_steps": 22,
		"silver_base": 38,
		"drop_pool": ["cloud_valley_herbs"],
		"drop_chance": 0.40,
		"enemy_groups": [
			["blade_bandit"],
			["blade_bandit", "forest_archer"]
		]
	},
	"mountain_woodland": {
		"enabled": true,
		"biome": "mountain_woodland",
		"danger_tier": 2,
		"rec_lv_min": 2,
		"rec_lv_max": 4,
		"label": "嵩山山道 / 汝南荒林（推荐 Lv.2–4）",
		"battle_title": "山道密林 · 伏兵拦路战",
		"step_px": 32.0,
		"base_chance": 0.056,
		"ramp_after": 30,
		"cooldown_steps": 18,
		"silver_base": 58,
		"drop_pool": ["jinchuang_balm", "smoke_bomb"],
		"drop_chance": 0.50,
		"enemy_groups": [
			["shield_bandit", "forest_archer"],
			["hedong_spearman", "hedong_scout"],
			["masked_halberdier", "masked_crossbowman"]
		]
	},
	"runan_wilds": {
		"enabled": true,
		"biome": "mountain_woodland",
		"danger_tier": 2,
		"rec_lv_min": 2,
		"rec_lv_max": 4,
		"label": "汝南荒林密道（推荐 Lv.2–4）",
		"battle_title": "汝南荒林 · 暗雷伏击战",
		"step_px": 32.0,
		"base_chance": 0.062,
		"cooldown_steps": 18,
		"silver_base": 56,
		"drop_pool": ["jinchuang_balm", "smoke_bomb"],
		"drop_chance": 0.48,
		"enemy_groups": [
			["blade_bandit", "shield_bandit"],
			["shield_bandit", "forest_archer"]
		]
	},
	"yangtze_riverbank": {
		"enabled": true,
		"biome": "yangtze_riverbank",
		"danger_tier": 3,
		"rec_lv_min": 4,
		"rec_lv_max": 6,
		"label": "淮江水岸芦苇滩（强敌 · 推荐 Lv.4+）",
		"battle_title": "淮江水岸 · 伪商水贼强敌战",
		"step_px": 32.0,
		"base_chance": 0.064,
		"cooldown_steps": 18,
		"silver_base": 88,
		"drop_pool": ["huiqi_pill", "jinchuang_balm"],
		"drop_chance": 0.65,
		"enemy_groups": [
			["smuggler_captain", "hook_sailor", "oil_thrower"],
			["hook_sailor", "oil_thrower", "blade_bandit"]
		]
	},
	"hulao_frontier": {
		"enabled": true,
		"biome": "mountain_woodland",
		"danger_tier": 4,
		"rec_lv_min": 8,
		"rec_lv_max": 12,
		"label": "虎牢关外（高危 · 推荐 Lv.8+）",
		"battle_title": "虎牢险关 · 强敌遭遇战",
		"step_px": 52.0,
		"base_chance": 0.16,
		"cooldown_steps": 14,
		"silver_base": 120,
		"drop_pool": ["huiqi_pill", "jinchuang_balm"],
		"drop_chance": 0.70,
		"enemy_groups": [
			["tiezhua_xiong", "shield_bandit", "forest_archer"]
		]
	}
}

var _accum_px: float = 0.0
var _post_cd_steps: int = 0
var _rng := RandomNumberGenerator.new()

func _init(seed_val: int = 0) -> void:
	if seed_val != 0:
		_rng.seed = seed_val
	else:
		_rng.randomize()

func reset_accum() -> void:
	_accum_px = 0.0
	_post_cd_steps = 0

static func _get_gs() -> Node:
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		return ml.root.get_node_or_null("GameState")
	return null

static func _get_dr() -> Node:
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		return ml.root.get_node_or_null("DataRegistry")
	return null

static func get_region_config(region_id: String) -> Dictionary:
	return Dictionary(REGION_TABLES.get(region_id, {}))

static func get_party_avg_level(gs: Node) -> float:
	if gs == null or gs.party_order.is_empty():
		return 1.0
	var squad: Array = Array(gs.get_battle_squad())
	if squad.is_empty():
		squad = Array(gs.party_order)
	var sum_lv := 0.0
	for cid in squad:
		sum_lv += float(int(gs.party.get(cid, {}).get("level", 1)))
	return sum_lv / float(maxi(1, squad.size()))

static func get_encounter_rate_multiplier(gs: Node) -> float:
	if gs == null:
		return 1.0
	var dr := _get_dr()
	if dr == null:
		return 1.0
	var reduce_pct := 0
	for cid in gs.get_battle_squad():
		var m: Dictionary = gs.party.get(cid, {})
		var acc := String(m.get("accessory", ""))
		if acc != "":
			var item: Dictionary = dr.get_item(acc)
			reduce_pct = maxi(reduce_pct, int(item.get("bonuses", {}).get("encounter_reduce_pct", 0)))
	return clampf(1.0 - float(reduce_pct) / 100.0, 0.35, 1.0)

static func assess_threat(gs: Node, region_id: String) -> Dictionary:
	var cfg := get_region_config(region_id)
	var rec_min := int(cfg.get("rec_lv_min", 1))
	var rec_max := int(cfg.get("rec_lv_max", 2))
	var avg_lv := get_party_avg_level(gs)
	var squad_sz: int = gs.get_battle_squad().size() if gs != null else 1
	# Effective strength accounts for party level + squad size (solo Lv.1 feels Tier 3 strongly!)
	var eff_lv := avg_lv + float(maxi(0, squad_sz - 1)) * 0.45
	var level_gap := float(rec_min) - eff_lv
	var level_tag := "matched"
	var warn_text := "势均力敌 · 适于历练赚取 EXP/JP"
	var is_danger := false
	if level_gap >= 1.5 or (int(cfg.get("danger_tier", 1)) >= 3 and avg_lv < float(rec_min)):
		level_tag = "strong_foe"
		is_danger = true
		warn_text = "【强敌预警】敌锋甚锐（推荐 Lv.%d+，当前均级 Lv.%.1f），建议绕避或集结同袍再战！" % [rec_min, avg_lv]
	elif avg_lv >= float(rec_max) + 2.0:
		level_tag = "weak_zone"
		warn_text = "敌势偏弱，可轻松清剿或直接绕行。"
	return {
		"tag": level_tag,
		"is_danger": is_danger,
		"rec_lv_min": rec_min,
		"rec_lv_max": rec_max,
		"avg_lv": avg_lv,
		"warn_text": warn_text
	}

static func compute_evade_chance(gs: Node, region_id: String) -> int:
	var cfg := get_region_config(region_id)
	var tier := int(cfg.get("danger_tier", 1))
	var threat := assess_threat(gs, region_id)
	if String(threat["tag"]) == "weak_zone":
		return 100
	var rate_mult := get_encounter_rate_multiplier(gs)
	if rate_mult <= 0.55 and tier <= 2:
		return 100
	var spd := 116
	var wis := 10
	if gs != null:
		var eff: Dictionary = gs.get_effective_stats(gs.PROTAGONIST_ID)
		spd = int(eff.get("spd", 116))
		wis = int(gs.wisdom)
	var base := 64 - (tier - 1) * 14 + int((spd - 105) * 0.6) + int(wis * 0.8)
	return clampi(base, 35, 95)

static func compute_wild_rewards(gs: Node, region_id: String, enemy_ids: Array, rng_roll: float = -1.0) -> Dictionary:
	var cfg := get_region_config(region_id)
	var dr := _get_dr()
	var raw_exp := 0
	var raw_jp := 0
	for eid in enemy_ids:
		var etpl: Dictionary = dr.get_enemy_template(String(eid)) if dr != null else {}
		raw_exp += int(etpl.get("exp_reward", 24))
		raw_jp += int(etpl.get("jp_reward", 32))
	var raw_silver := int(cfg.get("silver_base", 45))
	var threat := assess_threat(gs, region_id)
	var is_overleveled := String(threat["tag"]) == "weak_zone"
	# Sustainable repeat-reward guard: weak beginner zones stay easy (never scale up),
	# with mild diminishing yield so players naturally graduate to Mountain/Riverbank zones!
	var exp_mult := 0.60 if is_overleveled else 1.0
	var jp_mult := 0.75 if is_overleveled else 1.0
	var silver_mult := 0.60 if is_overleveled else 1.0
	var drop_item := ""
	var pool: Array = Array(cfg.get("drop_pool", []))
	var dchance := float(cfg.get("drop_chance", 0.0))
	if not pool.is_empty() and dchance > 0.0:
		var r := rng_roll if rng_roll >= 0.0 else randf()
		if r < dchance:
			drop_item = String(pool[int(floor(r * 100.0)) % pool.size()])
	return {
		"exp": maxi(12, int(round(float(raw_exp) * exp_mult))),
		"jp": maxi(18, int(round(float(raw_jp) * jp_mult))),
		"silver": maxi(18, int(round(float(raw_silver) * silver_mult))),
		"drop_item": drop_item,
		"is_weak_zone": is_overleveled
	}

func build_encounter_payload(region_id: String, enemy_group: Array) -> Dictionary:
	var cfg := get_region_config(region_id)
	return {
		"triggered": true,
		"region_id": region_id,
		"biome": String(cfg.get("biome", "plains_grassland")),
		"region_label": String(cfg.get("label", "中原山野")),
		"battle_title": String(cfg.get("battle_title", "中原山野 · 野外暗雷遭遇战")),
		"danger_tier": int(cfg.get("danger_tier", 1)),
		"enemies": enemy_group.duplicate(),
		"is_story_battle": false
	}

func tick_movement(region_id: String, distance_px: float) -> Dictionary:
	var cfg: Dictionary = REGION_TABLES.get(region_id, {})
	if cfg.is_empty() or not bool(cfg.get("enabled", false)):
		return {"triggered": false, "reason": "safe_zone"}

	var gs := _get_gs()
	var step_px: float = maxf(16.0, float(cfg.get("step_px", 32.0)))
	var rate_mult := get_encounter_rate_multiplier(gs)
	if region_id == "huaixu_ridge" and gs != null and String(gs.world_flags.get("huaixu_ridge_peddler", "")) == "scouted":
		rate_mult *= 0.42
	_accum_px += maxf(0.0, distance_px)
	while _accum_px >= step_px:
		_accum_px -= step_px
		if gs != null and int(gs.encounter_cooldown) > 0:
			gs.encounter_cooldown -= 1
			_post_cd_steps = 0
			continue
		_post_cd_steps += 1
		# Ordinary crossings can stay quiet. Raise the chance only on longer
		# stretches outside safe aprons. The dangerous river keeps its early ramp.
		var ramp_bonus := float(maxi(0, _post_cd_steps - int(cfg.get("ramp_after", 6)))) * 0.008
		var eff_chance := minf(0.30, float(cfg.get("base_chance", 0.05)) + ramp_bonus) * rate_mult
		var roll := _rng.randf()
		if roll < eff_chance:
			var groups: Array = cfg.get("enemy_groups", [])
			if groups.is_empty():
				return {"triggered": false, "reason": "no_groups"}
			var chosen: Array = groups[_rng.randi_range(0, groups.size() - 1)]
			_post_cd_steps = 0
			if gs != null:
				gs.encounter_cooldown = int(cfg.get("cooldown_steps", 18))
			return build_encounter_payload(region_id, chosen)
	return {"triggered": false, "reason": "no_roll"}

static func snapshot_return_point(scene_id: String, pos: Vector2, dir: String) -> void:
	var gs := _get_gs()
	if gs == null:
		return
	gs.pre_battle_snapshot = {
		"scene": scene_id,
		"pos": [pos.x, pos.y],
		"dir": dir
	}

static func consume_return_point(default_scene: String, default_pos: Vector2) -> Dictionary:
	var gs := _get_gs()
	var fallback_dir := String(gs.player_dir) if gs != null else "SE"
	if gs == null:
		return {"scene": default_scene, "pos": default_pos, "dir": fallback_dir}
	var snap: Dictionary = gs.pre_battle_snapshot.duplicate(true)
	gs.pre_battle_snapshot.clear()
	if snap.is_empty() or not snap.has("scene"):
		return {"scene": default_scene, "pos": default_pos, "dir": fallback_dir}
	var p = snap.get("pos", [default_pos.x, default_pos.y])
	var pos_v := Vector2(float(p[0]), float(p[1])) if (typeof(p) == TYPE_ARRAY and p.size() >= 2) else default_pos
	return {
		"scene": String(snap.get("scene", default_scene)),
		"pos": pos_v,
		"dir": String(snap.get("dir", fallback_dir))
	}
