extends CanvasLayer

# Device settings are independent of every journey and manual save.
const ACTIONS := {
	"up":"向上", "down":"向下", "left":"向左", "right":"向右", "interact":"交谈／调查",
	"menu":"群侠菜单", "map":"地图", "journal":"任务日志", "book":"寻英志", "talk":"同行闲谈", "track":"追踪开关"
}
const KEYS := {"up":KEY_W, "down":KEY_S, "left":KEY_A, "right":KEY_D, "interact":KEY_E,
	"menu":KEY_TAB, "map":KEY_M, "journal":KEY_J, "book":KEY_F1, "talk":KEY_T, "track":KEY_Q}
const SIZES := [Vector2i(1024,576), Vector2i(1280,720), Vector2i(1600,900), Vector2i(1920,1080), Vector2i(2560,1440)]
const DEFAULTS := {"size":1, "fullscreen":false, "smooth":true, "track":false, "camera":true,
	"master":100, "music":100, "ambience":100, "effects":100, "voices":100}
const BUSES := {"master":"Master", "music":"Score", "ambience":"Ambience", "effects":"Effects", "voices":"Voices"}
const QUICK := ["basic_attack","slot1","slot2","jinchuang_balm","cloud_valley_herbs","huiqi_pill","combat_rest","rest_wait","slot3"]
const LABELS := {"":"空", "slot1":"主动一", "slot2":"主动二", "slot3":"主动三", "basic_attack":"普攻",
	"combat_rest":"休息", "rest_wait":"待机"}
var options := DEFAULTS.duplicate()
var keys := KEYS.duplicate()
var overrides := {}
var overlay: Control
var path := "user://preferences.cfg"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 110
	if "--r58-isolated" in OS.get_cmdline_user_args():
		path = "res://.godot/r58-health/preferences.cfg"
	var config := ConfigFile.new()
	var loaded := config.load(path) == OK
	if loaded:
		options = _read_options(config)
		for k in KEYS:
			keys[k] = int(config.get_value("keys", k, KEYS[k]))
		var custom = config.get_value("battle", "slots", {})
		if custom is Dictionary:
			overrides = custom
	for bus in BUSES.values():
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	_apply(loaded)

# Old device configs had environment and music on the same Score bus.
# Inherit that level only once, so a player who muted music does not hear
# unexpected ambience on upgrade; subsequent changes are independent.
func _read_options(config: ConfigFile) -> Dictionary:
	var loaded_options := DEFAULTS.duplicate()
	for k in DEFAULTS:
		var v = config.get_value("game", k, DEFAULTS[k])
		if typeof(v) == typeof(DEFAULTS[k]):
			loaded_options[k] = v
	if not config.has_section_key("game", "ambience"):
		loaded_options["ambience"] = clampi(loaded_options["music"], 0, 100)
	return loaded_options

func _apply(display: bool) -> void:
	for k in BUSES:
		var idx := AudioServer.get_bus_index(BUSES[k])
		var level := clampi(options[k], 0, 100)
		AudioServer.set_bus_mute(idx, level == 0)
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(0.001, level / 100.0)))
	var window := get_window()
	window.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR if options.smooth else Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	if display and DisplayServer.get_name() != "headless":
		window.mode = Window.MODE_FULLSCREEN if options.fullscreen else Window.MODE_WINDOWED
		if not options.fullscreen:
			window.size = SIZES[clampi(options.size,0,SIZES.size()-1)]

func persist(display := false) -> Error:
	_apply(display)
	var cfg := ConfigFile.new()
	for k in options:
		cfg.set_value("game", k, options[k])
	for k in keys:
		cfg.set_value("keys", k, int(keys[k]))
	cfg.set_value("battle", "slots", overrides)
	return cfg.save(path)

func key_name(action: String) -> String:
	return OS.get_keycode_string(keys[action])

func rebind(action: String, key: Key) -> String:
	if not (key in [KEY_TAB, KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7, KEY_F8, KEY_F9, KEY_F10, KEY_F11, KEY_F12] or (key >= KEY_A and key <= KEY_Z)):
		return "此键保留，请用字母、Tab 或 F1 至 F12。"
	for k in keys:
		if k != action and keys[k] == key:
			return "与「%s」冲突，原键保留。" % ACTIONS[k]
	keys[action] = key
	return "已改为 " + key_name(action) if persist() == OK else "无法保存设置"

func direction(key: Key) -> Key:
	for k in ["up","down","left","right"]:
		if keys[k] == key:
			return KEYS[k]
	return KEY_NONE if key in [KEY_W,KEY_A,KEY_S,KEY_D] else key

func binding(cid: String, index: int) -> String:
	return overrides.get(cid, {}).get(str(index), QUICK[index])

func bind_quick(cid: String, index: int, action: String) -> Error:
	if not overrides.has(cid):
		overrides[cid] = {}
	overrides[cid][str(index)] = action
	return persist()

func resolved(uid: String, index: int, active: Array) -> String:
	var action := binding(uid, index)
	if action in ["slot1","slot2","slot3"]:
		var pos := int(action.right(1))-1
		return active[pos] if pos < active.size() else ""
	return action

func caption(action: String) -> String:
	if LABELS.has(action):
		return LABELS[action]
	return DataRegistry.get_skill(action).get("name", DataRegistry.get_item(action).get("name","未习"))

func open_panel(page: String, cid := "", topic := "") -> void:
	if is_instance_valid(overlay):
		return
	overlay = load("res://scripts/ui/" + page + ".gd").new()
	add_child(overlay)
	get_tree().paused = true
	overlay.call("build", cid, topic)

func close_panel() -> void:
	if not is_instance_valid(overlay):
		return
	overlay.queue_free()
	overlay = null
	get_tree().paused = false
	AudioManager.play_sfx("page")
