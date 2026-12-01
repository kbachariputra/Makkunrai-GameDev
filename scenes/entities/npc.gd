extends StaticBody2D

@export var npc_name: String = ""

@export var objective_id: String = ""

# baris dialog
@export_multiline var dialogue_lines: Array[String] = []

@onready var prompt_label: Label = $prompt_label

@onready var dialogue_box: CanvasLayer = get_tree().current_scene.get_node("%npc_dialogue")

var player_in_range: bool = false

func _ready() -> void:
	prompt_label.visible = false

func _unhandled_key_input(event: InputEvent) -> void:
	if player_in_range and event.is_action_pressed("interact"):
		if not dialogue_box.is_active:
			prompt_label.visible = false
			dialogue_box.start_dialogue(dialogue_lines, npc_name)
		else:
			dialogue_box.next_line()
			if not dialogue_box.is_active:
				prompt_label.visible = true
				ObjectiveManager.add_progress(objective_id)

# signal to detect if the player gets within range npc
func _on_interaction_area_body_entered(body: Node2D) -> void:
	if body.name == "sang_ibu":
		player_in_range = true
		prompt_label.visible = true

# signal to detect if the player exits range of npc
func _on_interaction_area_body_exited(body: Node2D) -> void:
	if body.name == "sang_ibu":
		player_in_range = false
		prompt_label.visible = false
		if dialogue_box.is_active:
			dialogue_box.end_dialogue()
