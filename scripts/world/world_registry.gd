class_name WorldRegistry
extends RefCounted

# Authoritative Unified World Coordinate Registry (AGENTS.md 01:52 & WORLD_MAP_ART_BRIEF.md)
# Single 10880 x 6120 Eastern Han 13-Province coordinate space (4x of 2720x1530 terrain canvas)
# shared identically by BOTH zoomed-in real exploration AND M/Esc 13-Province Overview!
# - NO permanent yellow inter-city lines, NO node-routing UI, NO visible encounter boxes.
# - Real entrance-to-entrance walking distance:
#     * Cloud Valley Gate <-> Huaiyin Town Gate: ~38.8 logical steps (30-50 step target!)
#     * Huaiyin Town Gate <-> Gudu Ford Entrance: ~25.0 logical steps (near outskirts)
#     * Huaiyin Town Gate <-> Planned Xuchang: ~37.5 logical steps (adjacent ordinary city)

const TERRAIN_SCALE := 4.0
const WORLD_SIZE := Vector2(10880.0, 6120.0)
const LOGICAL_STEP_PX := 32.0
const DEFAULT_WALK_SPEED := 148.0

# Walkable frontier boundary around Songshan–Runan–Xuchang–Nanyang–Chaisang (no debug box rendered!)
const ACTIVE_FRONTIER_RECT := Rect2(5260.0, 2240.0, 2700.0, 2500.0)
const HD_TERRAIN_ORIGIN := Vector2(4420.0, 1740.0)
const HD_TERRAIN_SIZE := Vector2(4308.0, 3580.0)

const PROVINCES := [
	{"id": "liangzhou", "name": "凉州", "pos": Vector2(2240, 1540)},
	{"id": "sili", "name": "司隶", "pos": Vector2(5040, 2580)},
	{"id": "bingzhou", "name": "并州", "pos": Vector2(5660, 1720)},
	{"id": "youzhou", "name": "幽州", "pos": Vector2(7340, 1000)},
	{"id": "jizhou", "name": "冀州", "pos": Vector2(6640, 1660)},
	{"id": "qingzhou", "name": "青州", "pos": Vector2(8160, 1980)},
	{"id": "yanzhou", "name": "兖州", "pos": Vector2(7080, 2540)},
	{"id": "yuzhou", "name": "豫州", "pos": Vector2(6540, 3260)},
	{"id": "xuzhou", "name": "徐州", "pos": Vector2(8100, 2880)},
	{"id": "jingzhou", "name": "荆州", "pos": Vector2(5940, 4440)},
	{"id": "yangzhou", "name": "扬州", "pos": Vector2(7940, 4260)},
	{"id": "yizhou", "name": "益州", "pos": Vector2(3280, 4060)},
	{"id": "jiaozhou", "name": "交州", "pos": Vector2(5760, 5740)}
]

# Accessible locations with real oblique exterior sprites, solid footprint & actual gate/dock entrance anchors!
const ACCESSIBLE_NODES := [
	{
		"id": "xuchang_main_street",
		"city_id": "xuchang",
		"exterior_id": "huaiyin_town_exterior",
		"exterior_scale": 0.86,
		"exterior_tint": Color(0.96, 0.90, 0.80),
		"name": "豫州 · 许昌（许县）",
		"short": "许昌城",
		"tag": "豫州核心大城",
		"pos": Vector2(6340, 2440),
		"gate_pos": Vector2(6340, 2515),
		"spawn": Vector2(930, 825),
		"collision_half": Vector2(142, 114),
		"safe_radius": 220.0,
		"color": Color(0.76, 0.34, 0.24)
	},
	{
		"id": "nanyang_main_street",
		"city_id": "nanyang",
		"exterior_id": "huaiyin_town_exterior",
		"exterior_scale": 0.82,
		"exterior_tint": Color(0.88, 0.94, 0.86),
		"name": "荆州 · 南阳（宛城）",
		"short": "南阳宛城",
		"tag": "荆北要郡",
		"pos": Vector2(5600, 3420),
		"gate_pos": Vector2(5600, 3495),
		"spawn": Vector2(930, 825),
		"collision_half": Vector2(138, 110),
		"safe_radius": 215.0,
		"color": Color(0.24, 0.66, 0.42)
	},
	{
		"id": "cloud_valley_observatory",
		"city_id": "cloud_valley",
		"exterior_id": "cloud_valley_exterior",
		"exterior_scale": 0.68,
		"name": "云谷 · 观星台",
		"short": "云谷观星台",
		"tag": "隐士山台",
		"pos": Vector2(5880, 2860),
		"gate_pos": Vector2(5790, 2915),
		"spawn": Vector2(1030, 660),
		"collision_half": Vector2(105, 88),
		"safe_radius": 180.0,
		"color": Color(0.28, 0.72, 0.56)
	},
	{
		"id": "huaiyin_town",
		"city_id": "huaiyin",
		"exterior_id": "huaiyin_town_exterior",
		"exterior_scale": 0.74,
		"name": "汝南 · 槐荫镇",
		"short": "槐荫镇",
		"tag": "集镇枢纽",
		"pos": Vector2(6920, 3490),
		"gate_pos": Vector2(6855, 3555),
		"spawn": Vector2(930, 650),
		"collision_half": Vector2(124, 102),
		"safe_radius": 205.0,
		"color": Color(0.92, 0.68, 0.24)
	},
	{
		"id": "runan_star_stele",
		"city_id": "runan_wilds",
		"exterior_id": "",
		"exterior_scale": 0.52,
		"name": "汝南 · 荒林残星碑",
		"short": "荒林残星碑",
		"tag": "野外石碑",
		"pos": Vector2(6490, 3965),
		"gate_pos": Vector2(6490, 3995),
		"spawn": Vector2(-1, -1),
		"collision_half": Vector2(44, 34),
		"safe_radius": 0.0,
		"color": Color(0.42, 0.68, 0.88)
	},
	{
		"id": "gudu_battle",
		"city_id": "gudu",
		"exterior_id": "gudu_ford_exterior",
		"exterior_scale": 0.68,
		"name": "南郊 · 古渡枯林",
		"short": "古渡枯林",
		"tag": "水岸渡口",
		"pos": Vector2(7610, 3910),
		"gate_pos": Vector2(7545, 3960),
		"spawn": Vector2(-1, -1),
		"collision_half": Vector2(108, 86),
		"safe_radius": 95.0,
		"color": Color(0.84, 0.30, 0.22)
	},
	{
		"id": "chaisang_main_street",
		"city_id": "chaisang",
		"exterior_id": "gudu_ford_exterior",
		"exterior_scale": 0.88,
		"exterior_tint": Color(0.84, 0.94, 0.96),
		"name": "扬州 · 柴桑江口",
		"short": "柴桑江口",
		"tag": "东吴水寨要津",
		"pos": Vector2(7360, 4485),
		"gate_pos": Vector2(7295, 4565),
		"spawn": Vector2(930, 320),
		"collision_half": Vector2(102, 74),
		"safe_radius": 215.0,
		"color": Color(0.22, 0.58, 0.72)
	}
]

# All 18 historical named cities from WORLD_MAP_ART_BRIEF.md (PLANNED — shown cleanly on M overview!)
const PLANNED_CITIES := [
	{"id": "planned_wuwei", "name": "武威", "province": "凉州", "pos": Vector2(2000, 1380), "desc": "凉州河西重镇，长安西北（后续里程碑开放完整城池）。"},
	{"id": "planned_changan", "name": "长安", "province": "司隶", "pos": Vector2(4340, 2820), "desc": "司隶关中故都，渭水之滨，东经潼关通洛阳（规划中，尚未开放）。"},
	{"id": "planned_luoyang", "name": "洛阳", "province": "司隶", "pos": Vector2(5680, 2680), "desc": "司隶残都，嵩山之北、陆衡旧脉所居之城（规划中，尚未开放）。"},
	{"id": "planned_jicheng", "name": "蓟城", "province": "幽州", "pos": Vector2(7220, 780), "desc": "幽州燕地边城，位于邺城之北（规划中，尚未开放）。"},
	{"id": "planned_yecheng", "name": "邺城", "province": "冀州", "pos": Vector2(6560, 1880), "desc": "冀州重镇，黄河以北、洛阳东北（规划中，尚未开放）。"},
	{"id": "planned_beihai", "name": "北海", "province": "青州", "pos": Vector2(7960, 1840), "desc": "青州海滨名城，邺城以东、下邳北方（规划中，尚未开放）。"},
	{"id": "planned_chenliu", "name": "陈留", "province": "兖州", "pos": Vector2(7160, 2720), "desc": "兖州要冲，许昌东北、洛阳东侧（规划中，尚未开放）。"},
	{"id": "planned_xiapi", "name": "下邳", "province": "徐州", "pos": Vector2(7940, 2960), "desc": "徐州淮水重镇，青州以南、许昌以东（规划中，尚未开放）。"},
	{"id": "planned_xinye", "name": "新野", "province": "荆州", "pos": Vector2(5680, 3760), "desc": "南阳与襄阳之间的小城枢纽（规划中，尚未开放）。"},
	{"id": "planned_xiangyang", "name": "襄阳", "province": "荆州", "pos": Vector2(5740, 4100), "desc": "汉水重镇，荆州治所（规划中，尚未开放）。"},
	{"id": "planned_jiangxia", "name": "江夏", "province": "荆州", "pos": Vector2(6540, 4520), "desc": "襄阳东南、濒临长江的水陆大城（规划中，尚未开放）。"},
	{"id": "planned_changsha", "name": "长沙", "province": "荆州", "pos": Vector2(6080, 5140), "desc": "江夏西南、湘水流域重镇（规划中，尚未开放）。"},
	{"id": "planned_jianye", "name": "建业", "province": "扬州", "pos": Vector2(8300, 3720), "desc": "扬州秣陵/建业，长江下游南岸东吴大城（规划中，尚未开放）。"},
	{"id": "planned_hanzhong", "name": "汉中", "province": "益州", "pos": Vector2(4140, 3460), "desc": "秦岭以南汉水重镇，栈道连关中与巴蜀（规划中，尚未开放）。"},
	{"id": "planned_chengdu", "name": "成都", "province": "益州", "pos": Vector2(2500, 4260), "desc": "益州天府大城，位于汉中西南（规划中，尚未开放）。"}
]

# Organic curved footpaths embedded softly into the landscape (NOT bright yellow node connectors!)
const NATURAL_TRAIL_POLYLINES := [
	[Vector2(5790, 2915), Vector2(6040, 3090), Vector2(6340, 3260), Vector2(6620, 3435), Vector2(6855, 3555)],
	[Vector2(6855, 3555), Vector2(6740, 3260), Vector2(6590, 2980), Vector2(6460, 2740), Vector2(6340, 2515)],
	[Vector2(5790, 2915), Vector2(6015, 2765), Vector2(6195, 2635), Vector2(6340, 2515)],
	[Vector2(5790, 2915), Vector2(5710, 3115), Vector2(5645, 3310), Vector2(5600, 3495)],
	[Vector2(6855, 3555), Vector2(6520, 3540), Vector2(6180, 3520), Vector2(5860, 3505), Vector2(5600, 3495)],
	[Vector2(6855, 3555), Vector2(7090, 3700), Vector2(7325, 3845), Vector2(7545, 3960)],
	[Vector2(6855, 3555), Vector2(6685, 3740), Vector2(6490, 3995)],
	[Vector2(6855, 3555), Vector2(6970, 3820), Vector2(7115, 4085), Vector2(7235, 4315), Vector2(7340, 4530)],
	[Vector2(7545, 3960), Vector2(7470, 4170), Vector2(7405, 4360), Vector2(7340, 4530)]
]

static func measure_logical_steps(a: Vector2, b: Vector2) -> float:
	return a.distance_to(b) / LOGICAL_STEP_PX

static func get_accessible_node(node_id: String) -> Dictionary:
	for n in ACCESSIBLE_NODES:
		if String(n["id"]) == node_id:
			return n
	return {}

static func _dist_to_segment(pt: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq < 0.001:
		return pt.distance_to(a)
	var t := clampf((pt - a).dot(ab) / len_sq, 0.0, 1.0)
	return pt.distance_to(a + ab * t)

static func get_terrain_at(pos: Vector2) -> Dictionary:
	# 1. Safe town/observatory aprons (zero hidden encounters right outside gates!)
	for n in ACCESSIBLE_NODES:
		var sr := float(n.get("safe_radius", 0.0))
		if sr > 0.0 and pos.distance_to(Vector2(n["gate_pos"])) <= sr:
			return {
				"kind": "safe_apron",
				"label": "%s 外围官道（安全）" % String(n["short"]),
				"speed_mult": 1.0,
				"encounter_region": "cloud_valley_road",
				"rec_lv_min": 1,
				"rec_lv_max": 1,
				"danger_tier": 0
			}
	# 2. High-tier Yangtze / Gudu Riverbank (Fixed Tier 3: Strong-Foe Zone, Rec Lv.4+!)
	if pos.x >= 7200.0 and pos.y >= 3720.0:
		return {
			"kind": "riverbank",
			"label": "淮江水岸芦苇滩（强敌 · 推荐 Lv.4+）",
			"speed_mult": 0.90,
			"encounter_region": "yangtze_riverbank",
			"rec_lv_min": 4,
			"rec_lv_max": 6,
			"danger_tier": 3
		}
	# 3. Natural dirt trail between settlements (Fixed Tier 1: Mild Plains/Grassland Road, Rec Lv.1-2!)
	var min_trail_d := 99999.0
	for poly in NATURAL_TRAIL_POLYLINES:
		for i in range(poly.size() - 1):
			min_trail_d = minf(min_trail_d, _dist_to_segment(pos, poly[i], poly[i + 1]))
	if min_trail_d <= 46.0:
		return {
			"kind": "road",
			"label": "中原草野官道（推荐 Lv.1–2）",
			"speed_mult": 1.0,
			"encounter_region": "plains_grassland",
			"rec_lv_min": 1,
			"rec_lv_max": 2,
			"danger_tier": 1
		}
	# 4. Songshan Mountain Ridge OR Runan Southern Woodland (Fixed Tier 2: Mountain/Woodland Ambush, Rec Lv.2-4!)
	if pos.y <= 3060.0 or (pos.y >= 3640.0 and pos.x < 7200.0):
		var m_lbl := "嵩山北麓山道（推荐 Lv.2–4）" if pos.y <= 3060.0 else "汝南荒林密道（推荐 Lv.2–4）"
		return {
			"kind": "mountain_woodland",
			"label": m_lbl,
			"speed_mult": 0.89,
			"encounter_region": "mountain_woodland",
			"rec_lv_min": 2,
			"rec_lv_max": 4,
			"danger_tier": 2
		}
	# 5. Open Central Plains Grassland (Fixed Tier 1: Weak Beginner Zone, Rec Lv.1-2 — NEVER rubber-band scales!)
	return {
		"kind": "grassland",
		"label": "豫州草野平川（推荐 Lv.1–2）",
		"speed_mult": 0.96,
		"encounter_region": "plains_grassland",
		"rec_lv_min": 1,
		"rec_lv_max": 2,
		"danger_tier": 1
	}

static func is_in_runan_wilds(pos: Vector2) -> bool:
	var t := get_terrain_at(pos)
	return String(t["encounter_region"]) != "cloud_valley_road"
