extends CanvasLayer

signal check_resolved(success: bool)
signal finished(success: bool)

@export var max_misses := 3
@export var required_hits := 1
@export var pause_between_checks := 0.6

@export var needle_speed_deg := 180.0
@export var zone_size_deg := 50.0

@onready var ring: Node2D = $Control/dial/ring
@onready var needle_pivot: Node2D = $Control/dial/needle_pivot

@export var sfx_skill_success: AudioStream
@export var sfx_skill_fail: AudioStream
@export var sfx_masapi_open_it_mouth: AudioStream

var hits := 0
var misses := 0

var active := false

func _ready() -> void:
	visible = false

func start() -> void:
	if visible == true or active == true:
		return
	hits = 0
	misses = 0
	PlayerLock.lock()
	PlayerLock.hold_locks = true
	SanityManager.sanity_depleted.connect(_on_sanity_depleted)
	ring.zone_size_deg = zone_size_deg
	visible = true
	_begin_check()

func _begin_check() -> void:
	ring.zone_start_deg = randf_range(0.0, 360.0)
	ring.queue_redraw()
	needle_pivot.rotation_degrees = 0.0
	active = true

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
	check_resolved.emit(success)
	if not PlayerLock.hold_locks: return
	
	if success:
		AudioManager.play_sfx(sfx_skill_success, -6.0)
		AudioManager.play_sfx(sfx_masapi_open_it_mouth, 1.0)
		hits += 1
	else:
		AudioManager.play_sfx(sfx_skill_fail, -4.0)
		misses += 1
	
	if hits >= required_hits:
		await get_tree().create_timer(pause_between_checks).timeout
		if not is_inside_tree():
			return
		_end(true)
	elif misses >= max_misses:
		await get_tree().create_timer(pause_between_checks).timeout
		if not is_inside_tree():
			return
		_end(false)
	else:
		await get_tree().create_timer(pause_between_checks).timeout
		if not is_inside_tree():
			return
		_begin_check()

func _end(success: bool) -> void:
	if not PlayerLock.hold_locks:
		return
	PlayerLock.hold_locks = false
	active = false
	visible = false
	PlayerLock.unlock()
	if SanityManager.sanity_depleted.is_connected(_on_sanity_depleted):
		SanityManager.sanity_depleted.disconnect(_on_sanity_depleted)
	finished.emit(success)

func _exit_tree() -> void:
	if PlayerLock.hold_locks:
		PlayerLock.hold_locks = false
		PlayerLock.unlock()

func _on_sanity_depleted() -> void:
	_end(false)
