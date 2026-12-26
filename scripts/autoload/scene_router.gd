extends Node

const SCENES := {
	"main_menu": "res://scenes/main_menu.tscn",
	"huaiyin_town": "res://scenes/huaiyin_town.tscn",
	"zuiyue_tavern": "res://scenes/zuiyue_tavern.tscn",
	"gudu_battle": "res://scenes/gudu_battle.tscn"
}

var pending_spawn: Vector2 = Vector2(-1, -1)

func go_to(scene_id: String, spawn_pos: Vector2 = Vector2(-1, -1)) -> void:
	if not SCENES.has(scene_id):
		push_error("SceneRouter unknown scene: " + scene_id)
		return
	pending_spawn = spawn_pos
	if scene_id != "main_menu" and scene_id != "gudu_battle":
		GameState.current_scene = scene_id
		if spawn_pos.x >= 0:
			GameState.player_pos = spawn_pos
	get_tree().change_scene_to_file(SCENES[scene_id])

func load_saved_scene() -> bool:
	if not GameState.load_game():
		return false
	var target := GameState.current_scene
	if not SCENES.has(target) or target == "gudu_battle":
		target = "huaiyin_town"
	go_to(target, GameState.player_pos)
	return true
