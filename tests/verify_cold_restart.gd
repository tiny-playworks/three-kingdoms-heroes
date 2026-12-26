extends Node

# Cold-restart verification against ISOLATED test save (user://test_e2e_diplomacy.json).
# Never overwrites or reads player's user://save_slot_1.json!

const SHOT_DIR := "res://docs/screenshots"
const TEST_SAVE := "user://test_e2e_diplomacy.json"

func _ready() -> void:
	call_deferred("_detach_and_verify")

func _detach_and_verify() -> void:
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	_verify()

func _verify() -> void:
	GameState.active_save_path = TEST_SAVE
	for _i in range(8):
		await get_tree().process_frame
	var loaded := SceneRouter.load_saved_scene()
	assert(loaded, "Cold restart failed to load isolated test save!")
	for _i in range(18):
		await get_tree().process_frame

	var ok := true
	if GameState.player_name != "沈清河":
		printerr("[RESTART FAIL] Expected custom player_name='沈清河', got ", GameState.player_name)
		ok = false
	if not GameState.has_hero("xu_chu"):
		printerr("[RESTART FAIL] Xu Chu missing after cold restart")
		ok = false
	if GameState.quest_stage != 4:
		printerr("[RESTART FAIL] Expected quest_stage=4, got ", GameState.quest_stage)
		ok = false
	if GameState.route_choice != "diplomacy":
		printerr("[RESTART FAIL] Expected route_choice=diplomacy, got ", GameState.route_choice)
		ok = false
	if not GameState.claimed_rewards.has("zhou_victory_reward"):
		printerr("[RESTART FAIL] Missing claimed_rewards lock")
		ok = false
	if GameState.party["lin_qingyun"]["accessory"] != "qingyu_pendant":
		printerr("[RESTART FAIL] Accessory qingyu_pendant not restored")
		ok = false

	var town := get_tree().current_scene
	if town == null or not town._grain_cart_prop.visible:
		printerr("[RESTART FAIL] Post-victory grain cart not visible after cold restart")
		ok = false

	var gold_before := GameState.gold
	var dup_claimed := GameState.claim_reward_once("zhou_victory_reward", {"gold": 220})
	if dup_claimed or GameState.gold != gold_before:
		printerr("[RESTART FAIL] Duplicate reward was allowed after restart!")
		ok = false

	town.hud.show_toast("【冷重启通过】%s与许褚在队 · 粮车已归 · 智%d 仁%d 勇%d" % [GameState.player_name, GameState.wisdom, GameState.benevolence, GameState.courage])
	for _i in range(12):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := img.save_webp(SHOT_DIR + "/08_cold_restart_restored.webp", false, 0.90)
	print("[COLD_RESTART] ok=%s err=%d stage=%d party=%s gold=%d" % [str(ok), err, GameState.quest_stage, str(GameState.party_order), GameState.gold])
	# Clean up isolated test save file
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	get_tree().quit(0 if ok else 1)
