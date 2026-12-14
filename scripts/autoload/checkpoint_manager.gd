extends Node

var snapshot: Dictionary = {}
var pending_position := false

func has_checkpoint() -> bool:
	return not snapshot.is_empty()

func current_order() -> int:
	return snapshot.get("order", 0)

func save_checkpoint(order: int, respawn_pos: Vector2) -> void:
	snapshot = {
		"order": order,
		"stage": get_tree().current_scene.scene_file_path,
		"position": [respawn_pos.x, respawn_pos.y],
		"inventory": InventoryManager.get_state(),
		"objective": ObjectiveManager.get_state(),
		"world": WorldState.get_state(),
	}

func restore() -> void:
	if not has_checkpoint():
		return
	get_tree().paused = false
	PlayerLock.reset()
	SanityManager.reset()
	InventoryManager.load_state(snapshot["inventory"].duplicate(true))
	ObjectiveManager.load_state(snapshot["objective"].duplicate(true))
	WorldState.load_state(snapshot["world"])
	pending_position = true
	ScreenFader.changing_scenes(snapshot["stage"])

func take_respawn_position() -> Variant:
	if not pending_position:
		return null
	pending_position = false
	return Vector2(snapshot["position"][0], snapshot["position"][1])

func clear() -> void:
	snapshot = {}
	pending_position = false
