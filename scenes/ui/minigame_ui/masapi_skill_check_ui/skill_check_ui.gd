extends CanvasLayer

signal finished(success: bool)

@export var needle_speed_deg := 180.0
@export var zone_size_deg := 50.0

@onready var ring: Node2D = $Control/dial/ring
@onready var needle_pivot: Node2D = $Control/dial/needle_pivot

var active := false

func _ready() -> void:
	visible = false

func start() -> void:
	ring.zone_size_deg = zone_size_deg
	ring.zone_start_deg = randf_range(0.0, 360.0)
	ring.queue_redraw()
	needle_pivot.rotation_degrees = 0.0
	active = true
	visible = true

func _process(delta: float) -> void:
	if not active:
		return
	needle_pivot.rotation_degrees += needle_speed_deg * delta

func _unhandled_input(event: InputEvent) -> void:
	if active and event.is_action_pressed("skillcheck_press"):
		_check()
		get_viewport().set_input_as_handled()

func _check() -> void:
	active = false
	var needle_angle := fposmod(needle_pivot.rotation_degrees, 360.0)
	var offset := fposmod(needle_angle - ring.zone_start_deg, 360.0)
	var success := offset <= zone_size_deg
	visible = false
	finished.emit(success)
