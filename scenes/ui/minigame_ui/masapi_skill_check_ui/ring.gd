extends Node2D

@export var radius := 120.0
@export var zone_start_deg := 40.0
@export var zone_size_deg := 50.0

func _draw() -> void:
	draw_arc(Vector2.ZERO, radius, 0, TAU, 64, Color.WHITE, 6.0)
	draw_arc(Vector2.ZERO, radius, deg_to_rad(zone_start_deg), deg_to_rad(zone_start_deg + zone_size_deg), 32, Color.GREEN, 10.0)
