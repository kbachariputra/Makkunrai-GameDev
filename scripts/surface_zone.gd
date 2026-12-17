extends Area2D

@export_enum("tanah", "kayu", "rumput", "batu") var surface_type: String = "tanah"


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and body.has_method("set_surface"):
		body.set_surface(surface_type, true)


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player") and body.has_method("set_surface"):
		body.set_surface(surface_type, false)
