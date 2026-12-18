extends StaticBody2D

@onready var gambar_pohon: Sprite2D = $gambar_pohon
@onready var interaction_prompt: Label = $InteractionPrompt
@onready var interaction_area: Area2D = $interaction_area
@onready var inventory_ui = get_node("../hud/InventoryUi")

var waiting_for_submission: bool = false
var player_nearby: bool = false
@export var required_item_id: String = "TK12"

@export_group("Checkpoint")
@export var checkpoint_order: int = 1
@export var checkpoint_respawn_marker: Marker2D = null

func _ready() -> void:
	interaction_prompt.hide()
	if inventory_ui != null:
		inventory_ui.item_submitted.connect(_on_item_submitted)
		inventory_ui.submission_cancelled.connect(_on_submission_cancelled)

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
	if inventory_ui == null:
		push_warning("Pohon (%s): InventoryUi tidak ditemukan." % name)
		return

	waiting_for_submission = true
	inventory_ui.open_for_submission(required_item_id)

func _on_item_submitted() -> void:
	if not waiting_for_submission:
		return

	waiting_for_submission = false
	ObjectiveManager.add_progress("ikatkan_tali_janji")
	_save_tree_checkpoint()

func _on_submission_cancelled() -> void:
	if not waiting_for_submission:
		return
	waiting_for_submission = false


func _save_tree_checkpoint() -> void:
	if checkpoint_order <= CheckpointManager.current_order():
		return

	var respawn_pos := Vector2.ZERO
	if checkpoint_respawn_marker != null:
		respawn_pos = checkpoint_respawn_marker.global_position
	else:
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player == null:
			push_warning("Pohon (%s): Marker2D dan node 'player' tidak ditemukan untuk checkpoint." % name)
			return
		respawn_pos = player.global_position

	CheckpointManager.save_checkpoint(checkpoint_order, respawn_pos)
