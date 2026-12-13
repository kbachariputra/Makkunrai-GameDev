extends Area2D

@export var order := 1

@onready var sprite := $Sprite2D
@onready var respawn_point := $respawn_point

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	if order <= CheckpointManager.current_order():
		sprite.modulate = Color.GREEN

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	if PlayerLock.is_locked():
		return
	if order <= CheckpointManager.current_order():
		return
	
	CheckpointManager.save_checkpoint(order, respawn_point.global_position)
	sprite.modulate = Color.GREEN
