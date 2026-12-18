
extends CharacterBody2D

@export var move_speed: float = 45.0
@export var destination: Marker2D
@export var dialogue_lines: Array[Dictionary] = []

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var dialogue_box: CanvasLayer = get_tree().get_first_node_in_group("dialogue_ui")

var is_approaching: bool = false
var dialogue_started: bool = false
var is_cutscene_controlled: bool = false


func _ready() -> void:
	_play_animation("ambo_salle_idle")

# Dipanggil ketika progression Scene 2 memicu Ambo' Salle
func start_approach() -> void:
	if is_approaching or dialogue_started:
		return

	if destination == null:
		push_warning("Destination Ambo' Salle belum diatur!")
		return

	is_approaching = true


func _physics_process(_delta: float) -> void:
	if is_cutscene_controlled:
		velocity = Vector2.ZERO
		return
	
	if not is_approaching:
		return

	var distance := global_position.distance_to(destination.global_position)

	# Berhenti ketika sampai di tujuan
	if distance <= 3.0:
		velocity = Vector2.ZERO
		move_and_slide()

		is_approaching = false
		_start_dialogue()
		return

	# Bergerak menuju Sang Ibu
	var direction := global_position.direction_to(destination.global_position)

	velocity = direction * move_speed
	move_and_slide()

	#_play_animation("walk")
	if absf(direction.x) > absf(direction.y):
		animated_sprite.flip_h = direction.x < 0.0
		_play_animation("ambo_salle_walk_sideway")
	elif direction.y < 0.0:
		_play_animation("ambo_salle_walk_up")
	else:
		_play_animation("ambo_salle_walk_down")


func _start_dialogue() -> void:
	if dialogue_started:
		return

	dialogue_started = true
	#_play_animation("idle")
	_play_animation("ambo_salle_idle")

	if dialogue_box == null:
		push_warning("Dialogue UI tidak ditemukan!")
		return

	dialogue_box.start_dialogue(dialogue_lines)


func _play_animation(animation_name: String) -> void:
	if animated_sprite.sprite_frames.has_animation(animation_name):
		if animated_sprite.animation != animation_name:
			animated_sprite.play(animation_name)
