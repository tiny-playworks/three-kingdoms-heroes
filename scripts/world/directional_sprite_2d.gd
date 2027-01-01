class_name DirectionalSprite2D
extends Node2D

# Generic pure-2D 8-direction character sprite controller.
# Supports N, NE, E, SE, S, SW, W, NW and idle/walk/attack/skill/hit states.
# Strictly NEVER mirrors sprites horizontally (flip_h stays false for real art),
# preventing weapon handedness (sword/warhammer) swaps.

const DIRS_8 := ["E", "SE", "S", "SW", "W", "NW", "N", "NE"]
const MANIFEST_PATH := "res://assets/art_han25d/manifest.json"

static var _manifest_cache: Dictionary = {}

var character_id: String = ""
var weapon_art := ""
var asset_tier: String = "static_raster" # "real_han25d" | "static_raster"
var logical_dir: String = "SE"
var rendered_dir: String = "SE"
var anim_state: String = "idle"
var sprite_scale: float = 0.50

var _last_horiz: String = "E"
var _last_vert: String = "S"
var _anim_timer: float = 0.0
var _frame_idx: int = 0
var _audit_manual_mode: bool = false

const WALK_STEP_INTERVAL := 0.125 # Crisp 8 FPS stride matching 250 px/s town speed (~62px per footstep)

var _sprite: Sprite2D
var _shadow: Sprite2D
static var _soft_shadow_tex: GradientTexture2D
static var _ground_contact_tex: GradientTexture2D
var _grounded_exploration := false
var _idle_frames: Dictionary = {}     # dir -> {tex, foot_x, foot_y}
var _walk_frames: Dictionary = {}     # dir -> Array[{tex, foot_x, foot_y}]
var _combat_frames: Dictionary = {}   # state -> {dir -> Array}
var _missing_dirs: Array = []
var _missing_states: Array = []
var _known_art_notes: String = ""
var _static_tex: Texture2D
var _stationary_work_frames: Array[Texture2D] = []
var _stationary_work_dir := ""
var _stationary_work_anchor := Vector2.ZERO
var _stationary_work_clock := 0.0

signal stationary_event_finished(completed: bool)
var _stationary_event_frames: Array[Texture2D] = []
var _stationary_event_durations: Array[float] = []
var _stationary_event_dir := ""
var _stationary_event_anchor := Vector2.ZERO
var _stationary_event_clock := 0.0
var _stationary_event_index := 0

# An authored one-shot gesture. The caller owns any navigation lock, task flags
# and dialogue; this visual-only action never moves the actor or loops.
func play_stationary_event(paths: Array[String], dir: String, foot: Vector2, frame_seconds: Array[float]) -> bool:
	if _sprite == null or anim_state != "idle" or logical_dir != dir or not DIRS_8.has(dir):
		return false
	if is_stationary_event_playing() or paths.is_empty() or paths.size() != frame_seconds.size():
		return false
	var frames: Array[Texture2D] = []
	for i in paths.size():
		if frame_seconds[i] <= 0.0 or not ResourceLoader.exists(paths[i]):
			return false
		var tex := load(paths[i]) as Texture2D
		if tex == null:
			return false
		frames.append(tex)
	_stationary_event_frames = frames
	_stationary_event_durations.assign(frame_seconds)
	_stationary_event_dir = dir
	_stationary_event_anchor = foot
	_stationary_event_clock = 0.0
	_stationary_event_index = 0
	_apply_current_frame()
	return true

func is_stationary_event_playing() -> bool:
	return not _stationary_event_frames.is_empty()

func cancel_stationary_event() -> void:
	if is_stationary_event_playing():
		_finish_stationary_event(false)

func _finish_stationary_event(completed: bool) -> void:
	_stationary_event_frames.clear()
	_stationary_event_durations.clear()
	_stationary_event_dir = ""
	_stationary_event_index = 0
	_stationary_event_clock = 0.0
	_apply_current_frame()
	stationary_event_finished.emit(completed)

# Optional dedicated stationary labor: no walking, mirroring, or combat fallback.
func use_stationary_work(paths: Array[String], dir: String, foot: Vector2) -> void:
	var frames: Array[Texture2D] = []
	for path in paths:
		var tex := load(path) as Texture2D
		if tex == null:
			return
		frames.append(tex)
	if frames.size() != 4:
		return
	_stationary_work_frames = frames
	_stationary_work_dir = dir
	_stationary_work_anchor = foot
	_stationary_work_clock = 0.0
	_apply_current_frame()

const CANDIDATE_SPRITE_ALIAS := {
	"guojia": "zuoci",
	"guanyu": "xu_chu",
	"ganning": "blade_bandit",
	"xunyu": "nanhua",
	"lusu": "yuji",
	"lusu_witness": "lusu",
	"cui_retainer_cap": "tiezhua_xiong",
	"cui_shield_guard": "shield_bandit",
	"cui_bow_guard": "forest_archer",
	"zhaoyun": "courier_ashun",
	"bowang_refugee": "refugee_woman",
	"bowang_rider_cap": "tiezhua_xiong",
	"bowang_spear_rider": "shield_bandit",
	"bowang_archer_rider": "forest_archer",
	"lumeng": "shield_bandit",
	"lumeng_study": "lumeng",
	"jianye_envoy": "courier_ashun",
	"sandbar_leader": "tiezhua_xiong",
	"sandbar_oarsman": "blade_bandit",
	"sandbar_bowman": "forest_archer"
}

static func clear_manifest_cache() -> void:
	_manifest_cache.clear()

static func load_manifest() -> Dictionary:
	if _manifest_cache.is_empty() and FileAccess.file_exists(MANIFEST_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			_manifest_cache = parsed
	return _manifest_cache

func _ready() -> void:
	if _soft_shadow_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.44, 0.80, 1.0])
		g.colors = PackedColorArray([
			Color(0.11, 0.08, 0.05, 0.42),
			Color(0.11, 0.08, 0.05, 0.24),
			Color(0.11, 0.08, 0.05, 0.05),
			Color(0.11, 0.08, 0.05, 0.0)
		])
		_soft_shadow_tex = GradientTexture2D.new()
		_soft_shadow_tex.gradient = g
		_soft_shadow_tex.width = 64
		_soft_shadow_tex.height = 64
		_soft_shadow_tex.fill = GradientTexture2D.FILL_RADIAL
		_soft_shadow_tex.fill_from = Vector2(0.5, 0.5)
		_soft_shadow_tex.fill_to = Vector2(1.0, 0.5)

	_shadow = Sprite2D.new()
	_shadow.texture = _soft_shadow_tex
	_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_shadow.position = Vector2(0.0, 2.0)
	_shadow.z_index = -1
	add_child(_shadow)

	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_sprite)

# Scoped opt-in for the Huaiyin close-up camera. The foot anchor already
# matches the source raster; keep the boot soles still and make their contact
# with the ground legible. Combat and other scenes retain the existing style.
func use_grounded_exploration() -> void:
	_grounded_exploration = true
	if _ground_contact_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.28, 0.58, 0.82, 1.0])
		g.colors = PackedColorArray([
			Color(0.16, 0.11, 0.07, 0.77),
			Color(0.16, 0.11, 0.07, 0.62),
			Color(0.16, 0.11, 0.07, 0.32),
			Color(0.16, 0.11, 0.07, 0.08),
			Color(0.16, 0.11, 0.07, 0.0)
		])
		_ground_contact_tex = GradientTexture2D.new()
		_ground_contact_tex.gradient = g
		_ground_contact_tex.width = 64
		_ground_contact_tex.height = 64
		_ground_contact_tex.fill = GradientTexture2D.FILL_RADIAL
		_ground_contact_tex.fill_from = Vector2(0.5, 0.5)
		_ground_contact_tex.fill_to = Vector2(1.0, 0.5)
	if _shadow != null:
		_shadow.texture = _ground_contact_tex
		_shadow.position = Vector2(0.0, -2.0)
	if _sprite != null:
		_sprite.position.y = 0.0
	_update_shadow_size()

func _update_shadow_size(lift_ratio: float = 0.0) -> void:
	if _shadow == null:
		return
	if _grounded_exploration:
		# Broad enough to cover both soles, shallow enough not to resemble a
		# black platform. It moves with the true logical footpoint.
		var foot_w := 58.0 if character_id == "xu_chu" else 53.0
		_shadow.scale = Vector2(foot_w, 24.0) * (sprite_scale / 0.50) / 64.0
		return
	var base_w := (58.0 if character_id == "xu_chu" else 46.0) * (sprite_scale / 0.50)
	var base_h := (22.0 if character_id == "xu_chu" else 18.0) * (sprite_scale / 0.50)
	var shrink := 1.0 - clampf(lift_ratio, 0.0, 1.0) * 0.07
	_shadow.scale = Vector2(base_w * shrink, base_h * shrink) / 64.0

func setup_character(char_id: String, fallback_raster_path: String = "", scale_val: float = 0.50, combat := false) -> void:
	character_id = char_id
	weapon_art = ""
	sprite_scale = scale_val
	_static_tex = null
	_idle_frames.clear()
	_walk_frames.clear()
	_combat_frames.clear()
	_missing_dirs.clear()
	_missing_states.clear()

	var manifest := load_manifest()
	var chars: Dictionary = manifest.get("characters", {})
	var lookup_id: String = char_id if chars.has(char_id) else String(CANDIDATE_SPRITE_ALIAS.get(char_id, char_id))
	if chars.has(lookup_id):
		var meta: Dictionary = chars[lookup_id]
		asset_tier = String(meta.get("asset_tier", "real_han25d"))
		if char_id == GameState.PROTAGONIST_ID:
			var family := SkillTree.weapon_family(GameState.party.get(char_id, {}))
			weapon_art = "sword"
			if family in meta.get("weapon_atlases", {}):
				weapon_art = family
				_load_weapon_atlas(meta.weapon_atlases[family], combat)
				_update_shadow_size()
				_apply_current_frame()
				return
			if family not in ["", "sword"]:
				weapon_art = "fallback"
		_missing_dirs = Array(meta.get("missing_idle_directions", meta.get("missing_directions", []))).duplicate()
		_missing_states = Array(meta.get("missing_states", [])).duplicate()
		_known_art_notes = String(meta.get("known_art_notes", ""))
		if combat and lookup_id == char_id and weapon_art != "fallback":
			for state in ["attack", "hit", "skill"]:
				_load_combat_frames(state, meta.get(state, {}))
		var idle_dict: Dictionary = meta.get("idle", {})
		for d in idle_dict.keys():
			var f: Dictionary = idle_dict[d]
			var p := String(f.get("path", ""))
			if ResourceLoader.exists(p):
				_idle_frames[String(d)] = {
					"tex": load(p),
					"foot_x": float(f.get("foot_x", 64)),
					"foot_y": float(f.get("foot_y", 200))
				}
		var walk_dict: Dictionary = meta.get("walk", {})
		for d in walk_dict.keys():
			var arr: Array = []
			for f in walk_dict[d]:
				var p := String(f.get("path", ""))
				if ResourceLoader.exists(p):
					arr.append({
						"tex": load(p),
						"foot_x": float(f.get("foot_x", 64)),
						"foot_y": float(f.get("foot_y", 200))
					})
			if not arr.is_empty():
				# Build smooth 4-beat ping-pong stride when 3 unique frames exist (avoids abrupt snap)
				if arr.size() == 3:
					arr.append(arr[1])
				_walk_frames[String(d)] = arr
		_update_shadow_size(0.0)
	else:
		asset_tier = "static_raster"
		_missing_dirs = DIRS_8.duplicate()
		_missing_states = ["idle", "walk", "attack", "skill", "hit"]
		if fallback_raster_path.get_extension().to_lower() in ["webp", "png", "jpg", "jpeg"] and ResourceLoader.exists(fallback_raster_path):
			_static_tex = load(fallback_raster_path) as Texture2D
		_update_shadow_size(0.0)

	_apply_current_frame()

func _load_weapon_atlas(meta: Dictionary, combat: bool) -> void:
	var atlas: Texture2D = load(meta.path)
	var tile := int(meta.tile)
	var cols := atlas.get_width() / tile
	var cache := {}
	for state in ["idle", "walk", "attack", "hit"]:
		if not combat and state in ["attack","hit"]:
			continue
		var animation: Dictionary = meta.get(state, {})
		for dir in animation:
			var frames: Array[Dictionary] = []
			for id in animation[dir]:
				if not cache.has(id):
					var tex := AtlasTexture.new()
					tex.atlas = atlas
					tex.region = Rect2(int(id) % cols * tile, floori(id / cols) * tile, tile, tile)
					tex.filter_clip = true
					cache[id] = {"tex":tex, "foot_x":meta.foot_x, "foot_y":meta.foot_y}
				frames.append(cache[id])
			match state:
				"idle": _idle_frames[dir] = frames[0]
				"walk": _walk_frames[dir] = frames
				_:
					if not _combat_frames.has(state):
						_combat_frames[state] = {}
					_combat_frames[state][dir] = frames
	_missing_dirs = DIRS_8.filter(func(dir): return not _idle_frames.has(dir))
	_missing_states = meta.get("missing_states", [])
	_known_art_notes = meta.get("known_art_notes","")

func _load_combat_frames(state: String, directions: Dictionary) -> void:
	# Never fill a missing beat from another direction or character.
	_combat_frames[state] = {}
	for dir in directions:
		var frames: Array[Dictionary] = []
		for f in directions[dir]:
			var path := String(f["path"])
			if not ResourceLoader.exists(path):
				break
			var tex := load(path) as Texture2D
			if tex == null:
				break
			frames.append({"tex": tex, "foot_x": f["foot_x"], "foot_y": f["foot_y"]})
		if frames.size() == 3:
			_combat_frames[state][dir] = frames

func has_combat_frames(state: String, dir: String) -> bool:
	return _combat_frames.get(state, {}).has(dir)

func _pose_direction(state: String) -> String:
	# For an axial target use the closest drawn weapon pose, never a sword beat.
	if weapon_art in ["bow","saber","spear"] and not _combat_frames.get(state, {}).is_empty():
		return resolve_available_direction(logical_dir, _combat_frames[state])
	# Two-view enemies use the existing visible idle orientation on the board.
	# Never select from the action-only dictionary: missing NE hit must not borrow SW hit.
	if weapon_art == "" and _idle_frames.size() == 2 and _idle_frames.has("SW") and _idle_frames.has("NE"):
		return resolve_available_direction(logical_dir, _idle_frames)
	return logical_dir

func pose_count(state: String) -> int:
	return _combat_frames.get(state, {}).get(_pose_direction(state), []).size()

# Combat beats are driven by the battle's impact clock, never the walk loop.
func show_combat_frame(state: String, beat: int) -> void:
	assert(state in ["attack", "hit", "skill"] and beat >= 0 and beat < maxi(3,pose_count(state)))
	anim_state = state
	_frame_idx = beat
	_sprite.position = Vector2.ZERO
	_update_shadow_size()
	_apply_current_frame()

static func vector_to_dir8(vec: Vector2) -> String:
	if vec.length_squared() < 0.001:
		return "SE"
	var angle := rad_to_deg(vec.angle()) # 0=E, 90=S, -90=N, 180=W
	if angle < 0.0:
		angle += 360.0
	var idx := int(round(angle / 45.0)) % 8
	return DIRS_8[idx]

func set_facing_vector(vec: Vector2) -> void:
	if vec.length_squared() < 0.001:
		return
	if vec.x > 0.15:
		_last_horiz = "E"
	elif vec.x < -0.15:
		_last_horiz = "W"
	if vec.y > 0.15:
		_last_vert = "S"
	elif vec.y < -0.15:
		_last_vert = "N"
	set_direction(vector_to_dir8(vec))

func set_direction(dir8: String) -> void:
	if not DIRS_8.has(dir8):
		return
	if dir8.contains("E"): _last_horiz = "E"
	elif dir8.contains("W"): _last_horiz = "W"
	if dir8.contains("S"): _last_vert = "S"
	elif dir8.contains("N"): _last_vert = "N"
	if logical_dir != dir8:
		logical_dir = dir8
		if is_stationary_event_playing() and dir8 != _stationary_event_dir:
			cancel_stationary_event()
		# Keep stride phase (_frame_idx & _anim_timer) continuous across mid-walk turns!
		_apply_current_frame()

func set_anim_state(state: String) -> void:
	if anim_state != state:
		anim_state = state
		if state != "idle":
			cancel_stationary_event()
		_frame_idx = 0
		_anim_timer = 0.0
		if _sprite != null and state == "idle":
			_sprite.position.y = 0.0
		_update_shadow_size(0.0)
		_apply_current_frame()

func get_walk_frame_count(dir8: String) -> int:
	if _walk_frames.has(dir8):
		return (_walk_frames[dir8] as Array).size()
	return 0

func set_audit_manual_frame(enabled: bool, state: String = "idle", dir8: String = "SE", frame_idx: int = 0) -> void:
	_audit_manual_mode = enabled
	if enabled:
		anim_state = state
		if DIRS_8.has(dir8):
			logical_dir = dir8
		_frame_idx = maxi(0, frame_idx)
		if _sprite != null:
			_sprite.position.y = -1.5 if (state == "walk" and _frame_idx % 2 == 1) else 0.0
		_update_shadow_size(0.5 if (state == "walk" and _frame_idx % 2 == 1) else 0.0)
		_apply_current_frame()

func resolve_available_direction(requested: String, available_dict: Dictionary) -> String:
	if available_dict.has(requested):
		return requested
	# Two-view foes face left or right toward the opponent on the wide board.
	if available_dict.size() == 2 and available_dict.has("SW") and available_dict.has("NE"):
		if requested.ends_with("W"): return "SW"
		if requested.ends_with("E"): return "NE"
	# Deterministic nearest-real-direction mapping WITHOUT mirroring:
	match requested:
		"S":
			var pref := "S" + _last_horiz
			if available_dict.has(pref): return pref
			if available_dict.has("SE"): return "SE"
			if available_dict.has("SW"): return "SW"
		"N":
			var pref := "N" + _last_horiz
			if available_dict.has(pref): return pref
			if available_dict.has("NE"): return "NE"
			if available_dict.has("NW"): return "NW"
		"E":
			var pref := _last_vert + "E"
			if available_dict.has(pref): return pref
			if available_dict.has("SE"): return "SE"
			if available_dict.has("NE"): return "NE"
		"W":
			var pref := _last_vert + "W"
			if available_dict.has(pref): return pref
			if available_dict.has("SW"): return "SW"
			if available_dict.has("NW"): return "NW"
		"SE":
			if available_dict.has("SW"): return "SW"
		"SW":
			if available_dict.has("SE"): return "SE"
		"NE":
			if available_dict.has("NW"): return "NW"
		"NW":
			if available_dict.has("NE"): return "NE"
	var keys := available_dict.keys()
	return String(keys[0]) if not keys.is_empty() else requested

func get_direction_audit() -> Dictionary:
	return {
		"character_id": character_id,
		"weapon_art": weapon_art,
		"asset_tier": asset_tier,
		"anim_state": anim_state,
		"logical_dir": logical_dir,
		"rendered_dir": rendered_dir,
		"is_fallback_direction": logical_dir != rendered_dir,
		"native_idle_count": _idle_frames.size(),
		"uses_walk_frames": anim_state == "walk" and _walk_frames.has(logical_dir),
		"uses_combat_frames": has_combat_frames(anim_state, rendered_dir),
		"frame": _frame_idx,
		"has_any_walk_frames": not _walk_frames.is_empty(),
		"flip_h": _sprite.flip_h if _sprite != null else false,
		"missing_directions": _missing_dirs,
		"missing_states": _missing_states,
		"known_art_notes": _known_art_notes
	}

func _process(delta: float) -> void:
	if _sprite == null or _audit_manual_mode or anim_state in ["attack", "hit", "skill"]:
		return
	if is_stationary_event_playing():
		if logical_dir != _stationary_event_dir or anim_state != "idle":
			cancel_stationary_event()
			return
		_stationary_event_clock += delta
		while _stationary_event_clock >= _stationary_event_durations[_stationary_event_index]:
			_stationary_event_clock -= _stationary_event_durations[_stationary_event_index]
			_stationary_event_index += 1
			if _stationary_event_index >= _stationary_event_frames.size():
				_finish_stationary_event(true)
				return
		_apply_current_frame()
		return
	if not _stationary_work_frames.is_empty() and anim_state == "idle":
		_stationary_work_clock += delta
		_apply_current_frame()
		return
	if asset_tier == "real_han25d":
		_sprite.flip_h = false # Strictly forbid mirroring on real art!
		if anim_state == "walk":
			# A partial real walk set must not make the actor walk toward the wrong direction.
			var d_walk := logical_dir if _walk_frames.has(logical_dir) else ""
			if d_walk != "" and _walk_frames.has(d_walk):
				_anim_timer += delta
				while _anim_timer >= WALK_STEP_INTERVAL:
					_anim_timer -= WALK_STEP_INTERVAL
					_frame_idx = (_frame_idx + 1) % _walk_frames[d_walk].size()
					_apply_current_frame()
				# Subtle grounded stride arc (0px on contact beats 0/2, -1.5px on passing beats 1/3)
				var is_passing := (_frame_idx % 2 == 1)
				_sprite.position.y = -1.5 if is_passing and not _grounded_exploration else 0.0
				_update_shadow_size(0.6 if is_passing else 0.0)
			else:
				# Real walk frames pending (e.g. Xu Chu): keep true directional idle with gentle grounded bob
				_anim_timer += delta * 8.0
				var bob := absf(sin(_anim_timer))
				_sprite.position.y = 0.0 if _grounded_exploration or not _walk_frames.is_empty() else -bob * 2.4
				_update_shadow_size(bob * 0.6)
		else:
			_anim_timer += delta * 2.0
			_sprite.position.y = 0.0 if _grounded_exploration else -absf(sin(_anim_timer)) * 0.55
			_update_shadow_size(0.0)
	else:
		# Static raster fallback for NPCs and the training dummy.
		_anim_timer += delta * (8.0 if anim_state == "walk" else 2.2)
		_sprite.position.y = 0.0 if _grounded_exploration else -absf(sin(_anim_timer)) * (2.6 if anim_state == "walk" else 0.8)
		_update_shadow_size(0.0)

# Only the displayed frame participates, never the contact shadow or the
# surrounding transparent rectangle. Keep atlas offsets and scale intact.
func hit_body(world_point: Vector2) -> bool:
	if not _sprite.is_visible_in_tree() or _sprite.texture == null:
		return false
	var local := _sprite.to_local(world_point)
	return _sprite.get_rect().has_point(local) and _sprite.is_pixel_opaque(local)

func _apply_current_frame() -> void:
	if _sprite == null:
		return
	if is_stationary_event_playing() and anim_state == "idle" and logical_dir == _stationary_event_dir:
		rendered_dir = _stationary_event_dir
		_sprite.flip_h = false
		_sprite.scale = Vector2.ONE * sprite_scale
		_sprite.texture = _stationary_event_frames[_stationary_event_index]
		_sprite.offset = -_stationary_event_anchor
		_sprite.position = Vector2.ZERO
		_update_shadow_size()
		return
	if not _stationary_work_frames.is_empty() and anim_state == "idle":
		rendered_dir = _stationary_work_dir
		_sprite.flip_h = false
		_sprite.scale = Vector2.ONE * sprite_scale
		_sprite.texture = _stationary_work_frames[int(_stationary_work_clock / 0.45) % _stationary_work_frames.size()]
		_sprite.offset = -_stationary_work_anchor
		_sprite.position = Vector2.ZERO
		_update_shadow_size()
		return
	if asset_tier == "real_han25d" and not _idle_frames.is_empty():
		_sprite.flip_h = false
		_sprite.scale = Vector2(sprite_scale, sprite_scale)
		var frame_data: Dictionary = {}
		if pose_count(anim_state) > 0:
			rendered_dir = _pose_direction(anim_state)
			var beats: Array = _combat_frames[anim_state][rendered_dir]
			frame_data = beats[mini(_frame_idx, beats.size()-1)]
		elif anim_state == "walk" and _walk_frames.has(logical_dir):
			rendered_dir = logical_dir
			var arr: Array = _walk_frames[rendered_dir]
			frame_data = arr[_frame_idx % arr.size()]
		else:
			rendered_dir = resolve_available_direction(logical_dir, _idle_frames)
			frame_data = _idle_frames[rendered_dir]
		_sprite.texture = frame_data["tex"]
		_sprite.offset = Vector2(-float(frame_data["foot_x"]), -float(frame_data["foot_y"]))
	elif _static_tex != null:
		rendered_dir = logical_dir
		_sprite.texture = _static_tex
		_sprite.scale = Vector2(sprite_scale * 0.96, sprite_scale * 0.96)
		var tw := float(_static_tex.get_width())
		var th := float(_static_tex.get_height())
		_sprite.offset = Vector2(-tw * 0.5, -th * 0.94)
		# Static raster fallback keeps its original orientation.
		_sprite.flip_h = false
