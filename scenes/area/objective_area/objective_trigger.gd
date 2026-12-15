extends Area2D

@export var objective_id := ""
@export var amount := 1
@export var once := true
@export var world_id := ""

var world_key := ""

func _ready() -> void:
	world_key = WorldState.id_for(self, world_id) + ":trigger"
	if once and WorldState.has_value(world_key):
		queue_free()
		return
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	if not ObjectiveManager.is_active(objective_id):
		return
	if once:
		WorldState.set_value(world_key)
	ObjectiveManager.add_progress(objective_id, amount)
	if once:
		queue_free()
