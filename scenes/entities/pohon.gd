extends StaticBody2D

@onready var gambar_pohon: Sprite2D = $gambar_pohon
@onready var interaction_prompt: Label = $InteractionPrompt
@onready var interaction_area: Area2D = $interaction_area
@onready var inventory_ui = get_node("../hud/InventoryUi")

var waiting_for_submission: bool = false
var player_nearby: bool = false
@export var required_item_id: String = "TK12"

func _ready() -> void:
	interaction_prompt.hide()
	inventory_ui.item_submitted.connect(_on_item_submitted)

func _process(_delta: float) -> void:
	if PlayerLock.is_locked():
		return
	if player_nearby:
		if Input.is_action_just_pressed("interact"):
			interact_with_tree()


func _on_interaction_area_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_nearby = true
		interaction_prompt.show()


func _on_interaction_area_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_nearby = false
		interaction_prompt.hide()


func interact_with_tree() -> void:
	if not ObjectiveManager.is_active("ikatkan_tali_janji"):
		return

	waiting_for_submission = true
	inventory_ui.open_for_submission(required_item_id)


func _on_item_submitted() -> void:
	if not waiting_for_submission:
		return

	waiting_for_submission = false
	ObjectiveManager.add_progress("ikatkan_tali_janji")
