extends Node

const SCENES := {
	"main_menu": "res://scenes/main_menu.tscn",
	"opening_sequence": "res://scenes/opening_sequence.tscn",
	"cloud_valley_observatory": "res://scenes/cloud_valley_observatory.tscn",
	"cloud_valley_training": "res://scenes/cloud_valley_training.tscn",
	"cloud_valley_pharmacy": "res://scenes/cloud_valley_pharmacy.tscn",
	"cloud_valley_study": "res://scenes/cloud_valley_study.tscn",
	"overworld_map": "res://scenes/overworld_map.tscn",
	"huaiyin_town": "res://scenes/huaiyin_town.tscn",
	"zuiyue_tavern": "res://scenes/zuiyue_tavern.tscn",
	"zuiyue_guestroom": "res://scenes/zuiyue_guestroom.tscn",
	"huaiyin_shop_interior": "res://scenes/huaiyin_shop_interior.tscn",
	"huaiyin_forge_interior": "res://scenes/huaiyin_forge_interior.tscn",
	"huaiyin_potter_yard": "res://scenes/huaiyin_potter_yard.tscn",
	"huaiyin_potter_house": "res://scenes/huaiyin_potter_house.tscn",
	"xuchang_main_street": "res://scenes/xuchang_main_street.tscn",
	"xuchang_bookshop_interior": "res://scenes/xuchang_bookshop_interior.tscn",
	"xuchang_granary_yard": "res://scenes/xuchang_granary_yard.tscn",
	"xuchang_forge_interior": "res://scenes/xuchang_forge_interior.tscn",
	"nanyang_main_street": "res://scenes/nanyang_main_street.tscn",
	"nanyang_west_post": "res://scenes/nanyang_west_post.tscn",
	"chaisang_main_street": "res://scenes/chaisang_main_street.tscn",
	"chaisang_dock_pier": "res://scenes/chaisang_dock_pier.tscn",
	"gudu_ford": "res://scenes/gudu_ford.tscn",
	"gudu_battle": "res://scenes/gudu_battle.tscn"
}

var pending_spawn: Vector2 = Vector2(-1, -1)
var battle_config: Dictionary = {}
var is_in_battle: bool = false
# Kept in memory only. Manual slots and the player autosave never serve as retry buffers.
const Outcome := preload("res://scripts/combat/battle_outcome.gd")
var _battle_checkpoint: Dictionary = {}

func go_to(scene_id: String, spawn_pos: Vector2 = Vector2(-1, -1)) -> void:
	if not SCENES.has(scene_id):
		push_error("SceneRouter unknown scene: " + scene_id)
		return
	if scene_id == "gudu_battle":
		start_battle({})
		return
	pending_spawn = spawn_pos
	is_in_battle = false
	battle_config.clear()
	_battle_checkpoint.clear()
	GameState.pre_battle_snapshot.clear()
	if scene_id != "main_menu" and scene_id != "opening_sequence":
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
		if rscene == fallback_scene and SCENES.has(rscene):
			go_to(rscene, rpos)
			return
		# Older saves may contain a different city’s return stack after defeat.
		GameState.scene_return_stack.clear()
	GameState.player_dir = fallback_dir
	go_to(fallback_scene, fallback_pos)

func start_battle(config: Dictionary) -> void:
	if is_in_battle:
		return
	battle_config = config.duplicate(true)
	if GameState.pre_battle_snapshot.is_empty():
		var origin := String(config.get("return_scene", GameState.current_scene))
		var pos := GameState.overworld_pos if origin == "overworld_map" else GameState.player_pos
		EncounterSystem.snapshot_return_point(origin, config.get("return_pos", pos), GameState.player_dir)
	_battle_checkpoint = GameState.to_save_dict()
	is_in_battle = true
	get_tree().change_scene_to_file(SCENES["gudu_battle"])

func battle_origin_name() -> String:
	return GameState.get_scene_display_name(String(GameState.pre_battle_snapshot.get("scene", GameState.current_scene)))

func recover_defeat(retry: bool) -> void:
	if not is_in_battle or _battle_checkpoint.is_empty() or Outcome.contract(battle_config).type not in ["sparring","required_win"]:
		return
	if not GameState.from_save_dict(_battle_checkpoint):
		push_error("Cannot restore battle checkpoint")
		return
	if retry:
		# Rebuild all combatants and props from the original configuration.
		get_tree().change_scene_to_file(SCENES["gudu_battle"])
		return
	var point := EncounterSystem.consume_return_point(GameState.current_scene, GameState.player_pos)
	GameState.player_dir = point["dir"]
	go_to(point["scene"], point["pos"])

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
