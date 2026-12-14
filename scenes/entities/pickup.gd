extends Area2D

@export var item: ItemData
@export var item_count: int = 1
@export var objective_id: String = ""

@onready var sprite: Sprite2D = $Sprite2D

@export var world_id := ""
var world_key = ""

var picked_up := false
var player_in_range := false

func _ready() -> void:
	world_key = WorldState.id_for(self, world_id)
	if WorldState.has_value(world_key):
		queue_free()
		return

	if item == null:
		push_warning("Pickup has no item assigned: " + name)
		return
	sprite.texture = item.item_texture
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node2D) -> void:
	if picked_up or item == null:
		return
	if not body.is_in_group("player"):
		return
	player_in_range = true

func _on_body_exited(body: Node2D) -> void:
	if picked_up or item == null:
		return
	if not body.is_in_group("player"):
		return
	player_in_range = false

func _unhandled_input(event: InputEvent) -> void:
	if picked_up or item == null:
		return
	if player_in_range and event.is_action_pressed("interact"):
		var leftover := InventoryManager.add_item(item.item_id, item_count)
		var collected := item_count - leftover
		
		if collected > 0 and objective_id != "":
			if ObjectiveManager.is_active(objective_id):
				ObjectiveManager.add_progress(objective_id, collected)
		
		if leftover == 0:
			WorldState.set_value(world_key)
			picked_up = true
			queue_free()
		else:
			item_count = leftover
		get_viewport().set_input_as_handled()
