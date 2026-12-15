extends StaticBody2D

const SKILL_CHECK_SCENE := preload("res://scenes/ui/minigame_ui/masapi_skill_check_ui/skill_check_ui.tscn")

@export var npc_name: String = ""
@export var objective_id: String = ""

@export var starts_minigame := false
@export var needle_speed_deg := 180.0
@export var zone_size_deg := 50.0
@export var sanity_penalty_per_miss := 25.0
@export var world_id = ""
@export var dialogue_lines: Array[Dictionary] = []
@onready var dialogue_box: CanvasLayer = get_tree().get_first_node_in_group("dialogue_ui")
@onready var prompt_label: Label = $prompt_label

var player_in_range: bool = false
var minigame_running := false
var minigame_done := false
var world_key := ""

func _ready() -> void:
	world_key = WorldState.id_for(self, world_id) + ":minigame_done"
	minigame_done = WorldState.has_value(world_key)
	prompt_label.visible = false


func _unhandled_key_input(event: InputEvent) -> void:
	if minigame_running or PlayerLock.is_locked(): return
	
	if player_in_range and event.is_action_pressed("interact"):
		if ObjectiveManager.is_active("suap_bale_masapi") and InventoryManager.has_item("KA1") and InventoryManager.has_item("TS2"):
			InventoryManager.remove_item("KA1", 1)
			InventoryManager.remove_item("KTS2", 1)
			
#		starts dialogue
		if not dialogue_box.is_active:
			prompt_label.visible = false
			dialogue_box.start_dialogue(dialogue_lines)
		else:
#			continues dialogue
			dialogue_box.next_line()
			if not dialogue_box.is_active: #dialogue ended
				prompt_label.visible = true
				_on_dialogue_finished()
				get_viewport().set_input_as_handled()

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

func _report_progress() -> void:
	if objective_id == "":
		return
	if not ObjectiveManager.is_active(objective_id):
		return
	ObjectiveManager.add_progress(objective_id)

func _on_dialogue_finished() -> void:
	if starts_minigame and not minigame_done:
		_start_minigame()
	else:
		_report_progress()

func _start_minigame() -> void:
	minigame_running = true
	prompt_label.visible = false
	
	var check = SKILL_CHECK_SCENE.instantiate()
	check.needle_speed_deg = needle_speed_deg
	check.zone_size_deg = zone_size_deg
	get_tree().current_scene.add_child(check)
	
	check.finished.connect(_on_minigame_finished.bind(check))
	check.check_resolved.connect(_on_check_resolved)
	check.start()

func _on_check_resolved(success: bool) -> void:
	if not success:
		SanityManager.reduce(sanity_penalty_per_miss)

func _on_minigame_finished(success: bool, check: Node) -> void:
	check.queue_free()
	minigame_running = false
	prompt_label.visible = player_in_range
	if success:
		minigame_done = true
		WorldState.set_value(world_key)
		_report_progress()
