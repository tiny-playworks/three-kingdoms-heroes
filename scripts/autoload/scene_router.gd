extends Node

const SCENES := {
	"main_menu": "res://scenes/main_menu.tscn",
	"opening_sequence": "res://scenes/opening_sequence.tscn",
	"cloud_valley_observatory": "res://scenes/cloud_valley_observatory.tscn",
	"overworld_map": "res://scenes/overworld_map.tscn",
	"huaiyin_town": "res://scenes/huaiyin_town.tscn",
	"zuiyue_tavern": "res://scenes/zuiyue_tavern.tscn",
	"huaiyin_shop_interior": "res://scenes/huaiyin_shop_interior.tscn",
	"xuchang_main_street": "res://scenes/xuchang_main_street.tscn",
	"xuchang_bookshop_interior": "res://scenes/xuchang_bookshop_interior.tscn",
	"xuchang_granary_yard": "res://scenes/xuchang_granary_yard.tscn",
	"nanyang_main_street": "res://scenes/nanyang_main_street.tscn",
	"nanyang_west_post": "res://scenes/nanyang_west_post.tscn",
	"chaisang_main_street": "res://scenes/chaisang_main_street.tscn",
	"chaisang_dock_pier": "res://scenes/chaisang_dock_pier.tscn",
	"gudu_battle": "res://scenes/gudu_battle.tscn"
}

var pending_spawn: Vector2 = Vector2(-1, -1)
var battle_config: Dictionary = {}
var is_in_battle: bool = false

func go_to(scene_id: String, spawn_pos: Vector2 = Vector2(-1, -1)) -> void:
	if not SCENES.has(scene_id):
		push_error("SceneRouter unknown scene: " + scene_id)
		return
	pending_spawn = spawn_pos
	is_in_battle = (scene_id == "gudu_battle")
	if not is_in_battle:
		battle_config.clear()
	if scene_id != "main_menu" and scene_id != "gudu_battle" and scene_id != "opening_sequence":
		GameState.current_scene = scene_id
		if spawn_pos.x >= 0:
			if scene_id == "overworld_map":
				GameState.overworld_pos = spawn_pos
			else:
				GameState.player_pos = spawn_pos
	get_tree().change_scene_to_file(SCENES[scene_id])

# Push caller's exact scene/anchor/pos/dir onto GameState.scene_return_stack and enter nested city/interior subscene
func enter_subscene(target_scene: String, target_spawn: Vector2, return_scene: String, return_pos: Vector2, return_dir: String = "SE", anchor_id: String = "") -> void:
	GameState.scene_return_stack.append({
		"scene": return_scene,
		"pos": [return_pos.x, return_pos.y],
		"dir": return_dir,
		"anchor": anchor_id
	})
	go_to(target_scene, target_spawn)

# Pop return stack cleanly back to parent street or world-map gate with exact pos & facing
func leave_subscene(fallback_scene: String, fallback_pos: Vector2, fallback_dir: String = "SE") -> void:
	if not GameState.scene_return_stack.is_empty():
		var top: Dictionary = GameState.scene_return_stack.pop_back()
		var rscene := String(top.get("scene", fallback_scene))
		var p = top.get("pos", [fallback_pos.x, fallback_pos.y])
		var rpos := Vector2(float(p[0]), float(p[1])) if (typeof(p) == TYPE_ARRAY and p.size() >= 2) else fallback_pos
		GameState.player_dir = String(top.get("dir", fallback_dir))
		if SCENES.has(rscene):
			go_to(rscene, rpos)
			return
	GameState.player_dir = fallback_dir
	go_to(fallback_scene, fallback_pos)

func start_battle(config: Dictionary) -> void:
	battle_config = config.duplicate(true)
	is_in_battle = true
	get_tree().change_scene_to_file(SCENES["gudu_battle"])

func load_saved_scene(slot_idx: int = -1) -> bool:
	var ok := false
	if slot_idx >= 0:
		ok = GameState.load_from_slot(slot_idx)
	elif GameState.active_save_path != GameState.SAVE_PATH and GameState.save_dir_override == "":
		ok = GameState.load_game()
	else:
		var recent: Dictionary = GameState.get_most_recent_slot()
		if not recent.is_empty():
			ok = GameState.load_from_slot(int(recent["slot"]))
		else:
			ok = GameState.load_game()
	if not ok:
		return false
	var target := GameState.current_scene
	if not SCENES.has(target) or target == "gudu_battle" or target == "opening_sequence":
		target = "huaiyin_town"
	var sp := GameState.overworld_pos if target == "overworld_map" else GameState.player_pos
	go_to(target, sp)
	return true
