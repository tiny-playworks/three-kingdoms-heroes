class_name WorldRegistry
extends RefCounted

# One world space for travel, the atlas, terrain baking and save migration.
const LAYOUT_VERSION := 2
const TERRAIN_SCALE := 4.0
const WORLD_SIZE := Vector2(10880.0, 6120.0)
const LOGICAL_STEP_PX := 32.0
const DEFAULT_WALK_SPEED := 148.0

# Walkable frontier boundary around Songshan–Runan–Xuchang–Nanyang–Chaisang (no debug box rendered!)
const ACTIVE_FRONTIER_RECT := Rect2(5260.0, 2240.0, 2700.0, 2500.0)
const HD_TERRAIN_ORIGIN := Vector2(4420.0, 1740.0)
const HD_TERRAIN_SIZE := Vector2(4308.0, 3580.0)

const PROVINCES := [
	{"id": "liangzhou", "name": "凉州", "pos": Vector2(2470, 1380)},
	{"id": "sili", "name": "司隶", "pos": Vector2(5040, 2580)},
	{"id": "bingzhou", "name": "并州", "pos": Vector2(5660, 1720)},
	{"id": "youzhou", "name": "幽州", "pos": Vector2(7580, 1110)},
	{"id": "jizhou", "name": "冀州", "pos": Vector2(6640, 1660)},
	{"id": "qingzhou", "name": "青州", "pos": Vector2(8430, 1960)},
	{"id": "yanzhou", "name": "兖州", "pos": Vector2(7050, 2110)},
	{"id": "yuzhou", "name": "豫州", "pos": Vector2(6980, 3070)},
	{"id": "xuzhou", "name": "徐州", "pos": Vector2(8280, 2780)},
	{"id": "jingzhou", "name": "荆州", "pos": Vector2(6090, 4320)},
	{"id": "yangzhou", "name": "扬州", "pos": Vector2(8170, 4190)},
	{"id": "yizhou", "name": "益州", "pos": Vector2(3280, 4060)},
	{"id": "jiaozhou", "name": "交州", "pos": Vector2(5430, 5750)}
]

# Accessible locations with real oblique exterior sprites, solid footprint & actual gate/dock entrance anchors!
const ACCESSIBLE_NODES := [
	{
		"id": "xuchang_main_street",
		"city_id": "xuchang",
		"exterior_id": "xuchang_exterior",
		"exterior_scale": 0.86,
		"name": "豫州 · 许昌（许县）",
		"short": "许昌城",
		"tag": "豫州核心大城",
		"pos": Vector2(6630, 2465),
		"gate_pos": Vector2(6630, 2540),
		"spawn": Vector2(3835, 1922.5),
		"collision_half": Vector2(188, 100),
		"safe_radius": 220.0,
		"color": Color(0.76, 0.34, 0.24)
	},
	{
		"id": "nanyang_main_street",
		"city_id": "nanyang",
		"exterior_id": "nanyang_exterior",
		"exterior_scale": 0.82,
		"name": "荆州 · 南阳（宛城）",
		"short": "南阳宛城",
		"tag": "荆北要郡",
		"pos": Vector2(5510, 3295),
		"gate_pos": Vector2(5510, 3370),
		"spawn": Vector2(930, 835),
		"collision_half": Vector2(168, 95),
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
		"spawn": preload("res://scripts/world/valley_layout.gd").RETURN,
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
		"exterior_id": "chaisang_exterior",
		"exterior_scale": 0.88,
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
	{"id": "planned_wuwei", "name": "武威", "province": "凉州", "pos": Vector2(2000, 1380), "desc": "凉州河西重镇，地处长安西北，关道远阻，暂未能行。"},
	{"id": "planned_changan", "name": "长安", "province": "司隶", "pos": Vector2(4340, 2820), "desc": "司隶关中故都，临渭水、东经潼关通洛阳，关隘封锁，暂未能行。"},
	{"id": "planned_luoyang", "name": "洛阳", "province": "司隶", "pos": Vector2(5500, 2180), "desc": "司隶残都，嵩山之北、陆衡旧脉所居，兵燹未息，暂未能入。"},
	{"id": "planned_jicheng", "name": "蓟城", "province": "幽州", "pos": Vector2(7220, 780), "desc": "幽州燕地边城，远在邺城之北，关山阻隔，暂未能行。"},
	{"id": "planned_yecheng", "name": "邺城", "province": "冀州", "pos": Vector2(6560, 1880), "desc": "冀州重镇，黄河以北、洛阳东北，北道尚阻，暂未能行。"},
	{"id": "planned_beihai", "name": "北海", "province": "青州", "pos": Vector2(7960, 1840), "desc": "青州海滨名城，邺城以东、下邳北方，驿路尚阻，暂未能行。"},
	{"id": "planned_chenliu", "name": "陈留", "province": "兖州", "pos": Vector2(7440, 2370), "desc": "兖州要冲，许昌东北、洛阳东侧，战乱阻道，暂未能入。"},
	{"id": "planned_xiapi", "name": "下邳", "province": "徐州", "pos": Vector2(7940, 2960), "desc": "徐州淮水重镇，青州以南、许昌以东，驿路尚阻，暂未能行。"},
	{"id": "planned_xinye", "name": "新野", "province": "荆州", "pos": Vector2(5650, 4510), "desc": "南阳与襄阳之间的荆北小城，防务森严，暂未能入。"},
	{"id": "planned_xiangyang", "name": "襄阳", "province": "荆州", "pos": Vector2(5730, 4930), "desc": "汉水重镇、荆州治所，城门戒严，暂未能入。"},
	{"id": "planned_jiangxia", "name": "江夏", "province": "荆州", "pos": Vector2(6610, 5010), "desc": "襄阳东南、濒临长江的水陆大城，水寨封航，暂未能入。"},
	{"id": "planned_changsha", "name": "长沙", "province": "荆州", "pos": Vector2(6060, 5550), "desc": "江夏西南、湘水流域重镇，水路远阻，暂未能行。"},
	{"id": "planned_jianye", "name": "建业", "province": "扬州", "pos": Vector2(8300, 3720), "desc": "扬州秣陵建业，长江下游南岸东吴大城，水路待通。"},
	{"id": "planned_hanzhong", "name": "汉中", "province": "益州", "pos": Vector2(4140, 3460), "desc": "秦岭以南汉水重镇，栈道连关中与巴蜀，山道尚阻，暂未能行。"},
	{"id": "planned_chengdu", "name": "成都", "province": "益州", "pos": Vector2(2500, 4260), "desc": "益州天府大城，远在汉中西南，蜀道难通，暂未能行。"}
]

# Shorelines in world pixels. The bake and foot collision use the same outlines.
# The eastern river continues past the playable bounds. The meadow pool can
# be passed on either bank, clear of the direct Xuchang–Nanyang crossing.
const BANKS := [
	[Vector2(6110, 3145), Vector2(6170, 3090), Vector2(6270, 3074),
	 Vector2(6330, 3025), Vector2(6410, 3038), Vector2(6468, 3090),
	 Vector2(6420, 3140), Vector2(6335, 3160), Vector2(6290, 3218),
	 Vector2(6190, 3210), Vector2(6160, 3174)],
	[Vector2(8800, 2310), Vector2(8170, 3000), Vector2(7980, 3170),
	 Vector2(7810, 3350), Vector2(7780, 3470), Vector2(7660, 3670),
	 Vector2(7630, 3850), Vector2(7660, 4040), Vector2(7620, 4180),
	 Vector2(7630, 4320), Vector2(7540, 4450), Vector2(7530, 4550),
	 Vector2(7370, 4650), Vector2(7180, 4660), Vector2(6950, 4750),
	 Vector2(6730, 4780), Vector2(6290, 4960), Vector2(6080, 5340),
	 Vector2(6400, 5340), Vector2(6830, 5070), Vector2(7370, 4970),
	 Vector2(7760, 4850), Vector2(8110, 4390), Vector2(8040, 3980),
	 Vector2(8130, 3540), Vector2(8800, 2820)]
]

# Cut the sharp corners of each shore equally for terrain and collision.
static func water_polygons() -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	for bank in BANKS:
		var outline := PackedVector2Array()
		for i in bank.size():
			var a: Vector2 = bank[i - 1]
			var b: Vector2 = bank[i]
			outline.append(a.lerp(b, 0.22))
			outline.append(a.lerp(b, 0.78))
		result.append(outline)
	return result

static func measure_logical_steps(a: Vector2, b: Vector2) -> float:
	return a.distance_to(b) / LOGICAL_STEP_PX

static func get_accessible_node(node_id: String) -> Dictionary:
	for n in ACCESSIBLE_NODES:
		if String(n["id"]) == node_id:
			return n
	return {}

static func gate_return(node_id: String) -> Vector2:
	return Vector2(get_accessible_node(node_id)["gate_pos"]) + Vector2(0, 20)

# Only move old positions in the immediate vicinity of a relocated gate.
# Ordinary field saves stay in place. The scene handles newly solid terrain.
static func migrate_gate_position(pos: Vector2) -> Vector2:
	const OLD_GATES := {
		"xuchang_main_street": Vector2(6340, 2515),
		"nanyang_main_street": Vector2(5600, 3495)
	}
	for id in OLD_GATES:
		var offset := pos - Vector2(OLD_GATES[id])
		if offset.length() <= 118.0:
			return Vector2(get_accessible_node(id)["gate_pos"]) + offset
	return pos

# Huaiyin–Xuchang dual-corridor terrain zones (shared by terrain risk, POIs, and M overview).
# Roads are visual landmarks only; travellers may freely cross between zones at any point.
const HUAIXU_ZONES := {
	"ridge": {
		"center": Vector2(6690, 3040),
		"radii": Vector2(215, 315),
		"label": "槐岗野径",
	},
	"guandao": {
		"polygon": [
			Vector2(6910, 3420),
			Vector2(7360, 3360),
			Vector2(7410, 2940),
			Vector2(7160, 2550),
			Vector2(6770, 2520),
			Vector2(6880, 2760),
			Vector2(6925, 3040),
			Vector2(6905, 3300),
		],
		"label": "许槐官道",
	},
}

# Interactive & landmark POIs along the Huaiyin–Xuchang routes (reusing approved Han25D props).
const ROUTE_POIS := [
	{
		"id": "huaixu_post_station",
		"name": "十里驿亭",
		"atlas_label": "十里驿亭",
		"atlas_pos": Vector2(7330, 3175),
		"route": "guandao",
		"pos": Vector2(7195, 3105),
		"interact_pos": Vector2(7165, 3145),
		"collision_half": Vector2(64, 32),
		"interactive": true,
		"cursor": "door",
	},
	{
		"id": "huaixu_ridge_peddler",
		"name": "槐岗塌坡",
		"atlas_label": "槐岗野径",
		"atlas_pos": Vector2(6550, 2940),
		"route": "ridge",
		"pos": Vector2(6685, 3010),
		"interact_pos": Vector2(6730, 3045),
		"collision_half": Vector2(58, 24),
		"interactive": true,
		"cursor": "pickup",
	},
	{
		"id": "huaixu_fork_signpost",
		"name": "官道岔口路标",
		"route": "guandao",
		"pos": Vector2(7005, 3330),
		"interact_pos": Vector2(6995, 3355),
		"collision_half": Vector2(14, 9),
		"interactive": false,
	},
	{
		"id": "huaixu_north_milestone",
		"name": "许槐里程石",
		"route": "guandao",
		"pos": Vector2(7010, 2705),
		"interact_pos": Vector2(6995, 2730),
		"collision_half": Vector2(20, 14),
		"interactive": false,
	},
]

static func get_route_poi(poi_id: String) -> Dictionary:
	for p in ROUTE_POIS:
		if String(p["id"]) == poi_id:
			return p
	return {}

static func _in_ellipse(pt: Vector2, center: Vector2, radii: Vector2) -> bool:
	var dx := (pt.x - center.x) / maxf(1.0, radii.x)
	var dy := (pt.y - center.y) / maxf(1.0, radii.y)
	return dx * dx + dy * dy <= 1.0

static func get_terrain_at(pos: Vector2) -> Dictionary:
	# 1. Safe town/observatory aprons (zero hidden encounters right outside gates!)
	for n in ACCESSIBLE_NODES:
		var sr := float(n.get("safe_radius", 0.0))
		if sr > 0.0 and pos.distance_to(Vector2(n["gate_pos"])) <= sr:
			return {
				"kind": "safe_apron",
				"label": "%s 外围官道（安全）" % String(n["short"]),
				"speed_mult": 1.0,
				"surface": "dirt",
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
			"surface": "grass",
			"encounter_region": "yangtze_riverbank",
			"rec_lv_min": 4,
			"rec_lv_max": 6,
			"danger_tier": 3
		}
	# 3. Huaiyin–Xuchang dual corridors: shorter risky ridge vs longer patrolled official road.
	var ridge_cfg: Dictionary = HUAIXU_ZONES["ridge"]
	if _in_ellipse(pos, Vector2(ridge_cfg["center"]), Vector2(ridge_cfg["radii"])):
		return {
			"kind": "huaixu_ridge",
			"label": "槐岗野径（近道多寇 · 推荐 Lv.2–3）",
			"speed_mult": 0.90,
			"surface": "dirt",
			"encounter_region": "huaixu_ridge",
			"rec_lv_min": 2,
			"rec_lv_max": 3,
			"danger_tier": 2
		}
	var gd_poly := PackedVector2Array(HUAIXU_ZONES["guandao"]["polygon"])
	if Geometry2D.is_point_in_polygon(pos, gd_poly):
		return {
			"kind": "huaixu_guandao",
			"label": "许槐官道（巡骑常过 · 较稳）",
			"speed_mult": 1.05,
			"surface": "dirt",
			"encounter_region": "huaixu_guandao",
			"rec_lv_min": 1,
			"rec_lv_max": 2,
			"danger_tier": 1
		}
	# Footpaths are paint only. Regional danger never depends on following a line.
	var foothills := pos.distance_to(Vector2(5700, 2660)) < 490.0
	var woods := pos.distance_to(Vector2(6460, 3960)) < 420.0
	if foothills or woods:
		var m_lbl := "嵩山南麓（推荐 Lv.2–4）" if foothills else "汝南荒林（推荐 Lv.2–4）"
		return {
			"kind": "mountain_woodland",
			"label": m_lbl,
			"speed_mult": 0.89,
			"surface": "dirt",
			"encounter_region": "mountain_woodland",
			"rec_lv_min": 2,
			"rec_lv_max": 4,
			"danger_tier": 2
		}
	# Open grassland
	return {
		"kind": "grassland",
		"label": "中原草野（推荐 Lv.1–2）",
		"speed_mult": 1.0,
		"surface": "grass",
		"encounter_region": "plains_grassland",
		"rec_lv_min": 1,
		"rec_lv_max": 2,
		"danger_tier": 1
	}

static func is_in_runan_wilds(pos: Vector2) -> bool:
	var t := get_terrain_at(pos)
	return String(t["encounter_region"]) != "cloud_valley_road"
