extends Node

# Mendukung 1 ID atau beberapa ID dipisah koma (mis. "obj_a, obj_b")
@export var visible_from_objective := ""
@export var hidden_after_objectives := ""

# Opsional: isi jika node ini tidak diletakkan langsung sebagai child objek target
@export var target_node: Node = null
@export var toggle_collision := true

var _target: Node = null


func _ready() -> void:
	_target = _resolve_target()
	ObjectiveManager.objective_started.connect(_on_objective_changed)
	ObjectiveManager.objective_completed.connect(_on_objective_changed)
	ObjectiveManager.objectives_loaded.connect(_update_visibility)
	_update_visibility()


func _resolve_target() -> Node:
	if target_node != null:
		return target_node
	if is_instance_of(self, CanvasItem):
		return self
	var parent := get_parent()
	if parent != null and parent != get_tree().current_scene:
		return parent
	push_warning("StoryVisibility (%s): target_node tidak ditemukan atau mengarah ke root scene." % name)
	return null


func _on_objective_changed(_objective: ObjectiveData) -> void:
	_update_visibility()


func _update_visibility() -> void:
	if _target == null:
		return

	var should_show := _evaluate_visibility()
	if _target is CanvasItem:
		(_target as CanvasItem).visible = should_show

	if toggle_collision:
		_set_collisions_enabled(_target, should_show)


func _evaluate_visibility() -> bool:
	var required_ids := _parse_ids(visible_from_objective)
	if not required_ids.is_empty():
		var unlocked := false
		for id in required_ids:
			if ObjectiveManager.is_active(id) or ObjectiveManager.is_completed(id):
				unlocked = true
				break
		if not unlocked:
			return false

	var hide_ids := _parse_ids(hidden_after_objectives)
	for id in hide_ids:
		if ObjectiveManager.is_completed(id):
			return false

	return true


func _parse_ids(raw: String) -> Array[String]:
	var result: Array[String] = []
	for part in raw.split(",", false):
		var clean := part.strip_edges()
		if clean != "":
			result.append(clean)
	return result


func _set_collisions_enabled(root: Node, enabled: bool) -> void:
	if root is CollisionShape2D or root is CollisionPolygon2D:
		root.set_deferred("disabled", not enabled)
	elif root is Area2D:
		root.set_deferred("monitoring", enabled)
		root.set_deferred("monitorable", enabled)

	for child in root.get_children():
		_set_collisions_enabled(child, enabled)
