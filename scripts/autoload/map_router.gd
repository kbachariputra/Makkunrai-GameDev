extends Node

var next_spawn_id: String = ""

func go_to(scene_path: String, spawn_id: String) -> void:
	if not ResourceLoader.exists(scene_path):
		push_warning("MapRouter: scene not found: " + scene_path)
		return
	next_spawn_id = spawn_id
	ScreenFader.changing_scenes(scene_path)

func take_spawn_position() -> Variant:
	if next_spawn_id == "":
		return null
	var id := next_spawn_id
	next_spawn_id = ""
	for marker in get_tree().get_nodes_in_group("spawn_points"):
		print("  marker: ", marker.name)
		if marker.name == id:
			return marker.global_position
	push_warning("MapRouter: spawn point not found: " + id)
	return null
		
