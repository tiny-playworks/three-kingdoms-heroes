extends RefCounted

# Only scene callers select when these authored gestures are appropriate.
# This helper changes the rendered frame, never a person's identity, progress or position.
static func _metadata(actor: CharacterActor) -> Dictionary:
	if not is_instance_valid(actor) or actor.visual == null:
		return {}
	return DirectionalSprite2D.load_manifest().get("characters", {}).get(actor.visual.character_id, {})

static func work_metadata(actor: CharacterActor) -> Dictionary:
	var raw: Dictionary = _metadata(actor).get("stationary_work", {})
	if raw.is_empty():
		return {}
	if raw.has("frames"):
		return raw
	# Work banks can use the same direction -> frame record shape as walk
	# banks. Select only the actor's native direction and require fixed feet.
	var dir := actor.visual.rendered_dir
	var rows: Array = raw.get(dir, [])
	if rows.size() != 4:
		return {}
	var foot_x := float(rows[0].get("foot_x", 0))
	var foot_y := float(rows[0].get("foot_y", 0))
	var paths: Array[String] = []
	for row: Dictionary in rows:
		if float(row.get("foot_x", -1)) != foot_x or float(row.get("foot_y", -1)) != foot_y:
			return {}
		var path := String(row.get("path", ""))
		if path.is_empty():
			return {}
		paths.append(path)
	return {"direction": dir, "foot_x": foot_x, "foot_y": foot_y, "frames": paths}

static func apply_work(actor: CharacterActor) -> void:
	var meta := work_metadata(actor)
	if meta.is_empty():
		return
	var paths: Array[String] = []
	paths.assign(meta.get("frames", []))
	if paths.size() != 4:
		return
	actor.visual.use_stationary_work(paths, String(meta.direction), Vector2(meta.foot_x, meta.foot_y))

static func play_event(actor: CharacterActor, event_id: String) -> bool:
	var meta: Dictionary = _metadata(actor).get("stationary_events", {}).get(event_id, {})
	if meta.is_empty():
		return false
	var paths: Array[String] = []
	var seconds: Array[float] = []
	paths.assign(meta.get("frames", []))
	seconds.assign(meta.get("frame_seconds", []))
	if paths.is_empty() or paths.size() != seconds.size():
		return false
	if actor.visual.is_stationary_event_playing():
		return false
	actor.set_moving(false)
	actor.set_facing_dir(String(meta.direction))
	return actor.visual.play_stationary_event(paths, String(meta.direction), Vector2(meta.foot_x, meta.foot_y), seconds)
