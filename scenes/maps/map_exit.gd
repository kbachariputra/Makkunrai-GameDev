extends Area2D

signal blocked_message(message: String)

@export_file("*.tscn") var target_scene: String
@export var target_spawn := "default"
@export var required_objective_id := ""
@export var completes_objective_id := ""

var used := false

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if used or not body.is_in_group("player"):
		return
	if PlayerLock.is_locked():
		return
	if required_objective_id != "" and not ObjectiveManager.is_completed(required_objective_id):
		blocked_message.emit("Path blocked, complete the quest first.")
		return
	
	used = true
	if completes_objective_id:
		ObjectiveManager.add_progress(completes_objective_id)
	MapRouter.go_to(target_scene, target_spawn)
