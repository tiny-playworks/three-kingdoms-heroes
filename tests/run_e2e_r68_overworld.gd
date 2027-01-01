extends Node

# Verifies new actual sprites, old travel footprints, and star-stele hit mask.
# No game save is reused.
const TEST_SAVE := "user://test_e2e_r68_overworld.json"

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	GameState.active_save_path = TEST_SAVE
	GameState.reset_new_game("美术检验", false)
	SceneRouter.go_to("overworld_map", Vector2(6855, 3575))
	for i in 12:
		await get_tree().process_frame
	var ow := get_tree().current_scene
	var art_paths := {}
	for child in ow._ysort_world.get_children():
		if child is Sprite2D and child.texture:
			art_paths[child.texture.resource_path.get_file().get_basename()] = true
	for child in ow._countryside_ground_details.get_children():
		if child is Sprite2D and child.texture:
			art_paths[child.texture.resource_path.get_file().get_basename()] = true
	art_paths[ow._stele.texture.resource_path.get_file().get_basename()] = true
	for expected in ["overworld_roadside_stele", "overworld_abandoned_pavilion",
			"overworld_mooring_posts", "overworld_layered_rock_outcrop",
			"overworld_boulder_cluster", "overworld_reed_clump",
			"overworld_grass_earth_bank", "central_plains_pine",
			"central_plains_cypress", "central_plains_elm", "central_plains_poplar",
			"central_plains_shrub", "central_plains_willow", "ancient_locust_tree"]:
		if not art_paths.has(expected):
			_fail("Missing actual world sprite: %s" % expected)
			return
	# Independently replay previous deterministic obstacle generation, preserving
	# city/water prefix. Art must not affect generated positions or footprints.
	var prefix: int = WorldRegistry.ACCESSIBLE_NODES.size() + WorldRegistry.water_polygons().size()
	var expected_polys: Array[PackedVector2Array] = []
	for i in prefix:
		expected_polys.append(ow._obstacle_polygons[i])
	var groves := [
		Vector2(5410, 2480), Vector2(5660, 2780), Vector2(5960, 2360),
		Vector2(6130, 2830), Vector2(6330, 2530), Vector2(6930, 2500),
		Vector2(7060, 2880), Vector2(7420, 2660), Vector2(7800, 3050),
		Vector2(6500, 3030), Vector2(6120, 3250), Vector2(5910, 3390),
		Vector2(5290, 3300), Vector2(5360, 3720), Vector2(5870, 3790),
		Vector2(5970, 4250), Vector2(5440, 4430), Vector2(5830, 4660),
		Vector2(6380, 3870), Vector2(6650, 4050), Vector2(6280, 4140),
		Vector2(7160, 3410), Vector2(7430, 3650), Vector2(6850, 4300)
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for center in groves:
		for i in rng.randi_range(3, 6):
			var foot: Vector2 = center + Vector2(rng.randf_range(-105, 105), rng.randf_range(-48, 48))
			if _blocked(foot, expected_polys) or _blocked(foot + Vector2(0, 24), expected_polys):
				continue
			var sc := rng.randf_range(0.26, 0.51)
			expected_polys.append(ow._make_diamond(foot, 31.0 * sc, 19.0 * sc))
	for row in [[Vector2(6760, 2630), 0.48, Vector2(80, 38)],
			[Vector2(6290, 2825), 0.46, Vector2(16, 10)],
			[Vector2(6010, 3050), 0.49, Vector2(50, 27)],
			[Vector2(5960, 3070), 0.34, Vector2(35, 18)],
			[Vector2(5680, 3450), 0.45, Vector2(16, 10)]]:
		expected_polys.append(ow._make_diamond(row[0], row[2].x * row[1], row[2].y * row[1]))
	if expected_polys != ow._obstacle_polygons:
		_fail("Overworld terrain footprint changed")
		return
	var rect: Rect2 = ow._stele.get_rect()
	var face: Vector2 = ow.to_local(ow._stele.to_global(rect.position + Vector2(82, 100)))
	var corner: Vector2 = ow.to_local(ow._stele.to_global(rect.position + Vector2(0, 0)))
	if not ow._on_stele(face) or ow._on_stele(corner) or ow._gate_at(face) != "runan_star_stele":
		_fail("Stone face and transparent corners do not match the interaction mask")
		return
	ow.trigger_location("runan_star_stele")
	if not GameState.has_item("star_rubbing_3") or ow._on_stele(face):
		_fail("Star rubbing reward or post-claim hit-state changed")
		return
	print("[R68 OVERWORLD] PASS: 14 distinct assets, %d unchanged collision polygons, stone hit mask and reward" % expected_polys.size())
	await AudioManager.stop_playback()
	get_tree().quit(0)

func _blocked(foot: Vector2, polys: Array[PackedVector2Array]) -> bool:
	for polygon in polys:
		if Geometry2D.is_point_in_polygon(foot, polygon):
			return true
	return false

func _fail(message: String) -> void:
	push_error("[R68 OVERWORLD] " + message)
	await AudioManager.stop_playback()
	get_tree().quit(1)
