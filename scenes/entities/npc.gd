extends StaticBody2D

const SKILL_CHECK := preload("res://scenes/ui/minigame_ui/masapi_skill_check_ui/skill_check_ui.tscn")

@export var npc_name: String = ""
@export var objective_id: String = ""

@export var starts_minigame := false
@export var needle_speed_deg := 180.0
@export var zone_size_deg := 50.0
@export_multiline var dialogue_lines: Array[String] = []

@onready var prompt_label: Label = $prompt_label
@onready var dialogue_box: CanvasLayer = get_tree().current_scene.get_node("%npc_dialogue")

var player_in_range: bool = false
var minigame_running := false
var minigame_done := false 

func _ready() -> void:
	prompt_label.visible = false
	if dialogue_lines.is_empty():
		return

func _unhandled_key_input(event: InputEvent) -> void:
	if player_in_range and event.is_action_pressed("interact"):
#		starts dialogue
		if not dialogue_box.is_active:
			prompt_label.visible = false
			dialogue_box.start_dialogue(dialogue_lines, npc_name)
			
		else:
#			continues dialogue
			dialogue_box.next_line()
			if not dialogue_box.is_active: #dialogue ended
				prompt_label.visible = true

# signal to detect if the player gets within range npc
func _on_interaction_area_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = true
		prompt_label.visible = true

# signal to detect if the player exits range of npc
func _on_interaction_area_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = false
		prompt_label.visible = false
		if dialogue_box.is_active:
			dialogue_box.end_dialogue()

func check_objective() -> void:
	if objective_id != "" and ObjectiveManager.is_active(objective_id):
		ObjectiveManager.add_progress(objective_id)
