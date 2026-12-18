extends Node

var snapshot: Dictionary = {}
var pending_position := false

func has_checkpoint() -> bool:
	return not snapshot.is_empty()

func current_order() -> int:
	return snapshot.get("order", 0)

func save_checkpoint(order: int, respawn_pos: Vector2) -> void:
	var current_scene := get_tree().current_scene
	if current_scene == null or current_scene.scene_file_path == "":
		push_warning("CheckpointManager: current_scene tidak valid.")
		return
	snapshot = {
		"order": order,
		"stage": current_scene.scene_file_path,
		"position": [respawn_pos.x, respawn_pos.y],
		"inventory": InventoryManager.get_state(),
		"objective": ObjectiveManager.get_state(),
		"world": WorldState.get_state(),
	}

func restore() -> bool:
	if not has_checkpoint():
		return false
	if ScreenFader.is_changing:
		return false

	var stage_path := str(snapshot.get("stage", ""))
	if stage_path == "" or not ResourceLoader.exists(stage_path):
		push_warning("CheckpointManager: stage tidak ditemukan: " + stage_path)
		return false

	var saved_snapshot := snapshot.duplicate(true)
	var saved_inv: Dictionary = saved_snapshot.get("inventory", {}) if saved_snapshot.get("inventory") is Dictionary else {}
	var saved_obj: Dictionary = saved_snapshot.get("objective", {}) if saved_snapshot.get("objective") is Dictionary else {}
	var saved_world: Dictionary = saved_snapshot.get("world", {}) if saved_snapshot.get("world") is Dictionary else {}

	ScreenFader.changing_scenes(stage_path, func() -> void:
		get_tree().paused = false
		PlayerLock.reset()
		SanityManager.reset()
		InventoryManager.load_state(saved_inv)
		ObjectiveManager.load_state(saved_obj)
		WorldState.load_state(saved_world)
		pending_position = true
	)
	return true

func take_respawn_position() -> Variant:
	if not pending_position:
		return null
	pending_position = false
	var pos = snapshot.get("position", [])
	if pos is Array and pos.size() >= 2:
		return Vector2(float(pos[0]), float(pos[1]))
	return null	

func clear() -> void:
	snapshot = {}
	pending_position = false

func get_state() -> Dictionary:
	return snapshot.duplicate(true)

func load_state(state: Dictionary) -> void:
	snapshot = state.duplicate(true)
	pending_position = false
