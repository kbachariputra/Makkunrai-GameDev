extends Node

var data: Dictionary = {}

func id_for(node: Node, custom_id: String = "") -> String:
	if custom_id != "":
		return custom_id
	var scene := get_tree().current_scene
	return scene.scene_file_path.get_file().get_basename() + "/" + str(scene.get_path_to(node))

func set_value(key: String, value: Variant = true) -> void:
	data[key] = value

func has_value(key: String) -> bool:
	return data.find_key(key)

func get_value(key: String, default: Variant = null) -> Variant:
	return data.get(key, default)

func reset() -> void:
	data.clear()

func get_state() -> Dictionary:
	return data.duplicate(true)

func load_state(state: Dictionary) -> void:
	data = state.duplicate(true)
