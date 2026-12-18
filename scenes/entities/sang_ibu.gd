extends CharacterBody2D

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@export_group("Footstep Audio")
@export_enum("tanah", "kayu", "rumput") var default_surface: String = "tanah"
@export var step_volume_db: float = -8.0
@export var footsteps_tanah: Array[AudioStream] = []
@export var footsteps_kayu: Array[AudioStream] = []
@export var footsteps_rumput: Array[AudioStream] = []

# movement speed constant
const SPEED = 500

var _active_surfaces: Array[String] = []
var _step_timer: float = 0.0
const STEP_INTERVAL := 0.36 # Sesuaikan dengan kecepatan jalan karakter
var is_cutscene_controlled: bool = false

func _ready() -> void:
	var load_pos = SaveManager.take_load_position()
	if load_pos != null:
		MapRouter.next_spawn_id = ""
		global_position = load_pos
		return

	var respawn = CheckpointManager.take_respawn_position()
	if respawn != null:
		MapRouter.next_spawn_id = ""
		global_position = respawn
		return

	var spawn = MapRouter.take_spawn_position()
	if spawn != null:
		global_position = spawn

func _physics_process(delta: float) -> void:
	if is_cutscene_controlled:
		velocity = Vector2.ZERO
		return
	
	if PlayerLock.is_locked():
		velocity = Vector2.ZERO
		move_and_slide()
		animated_sprite.play("sang_ibu_idle")
		return

	var input_direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if input_direction.x < 0:
		animated_sprite.flip_h = true
	elif input_direction.x > 0:
		animated_sprite.flip_h = false
	
	velocity = input_direction * SPEED
	move_and_slide()
	
	# Memutar SFX langkah kaki saat karakter benar-benar berpindah posisi
	if get_real_velocity().length() > 10.0:
		_step_timer -= delta
		if _step_timer <= 0.0:
			play_footstep()
			_step_timer = STEP_INTERVAL
	else:
		_step_timer = 0.05
	
#	Menentukan animasi berdasarkan arah jalan
	if input_direction == Vector2.LEFT or input_direction == Vector2.RIGHT:
		animated_sprite.play("sang_ibu_walk_sideway")
	elif input_direction == Vector2.UP:
		animated_sprite.play("sang_ibu_walk_up")
	elif (input_direction.x != 1 and input_direction.x != -1) and (input_direction.y < 0 and input_direction.y != -1):
		animated_sprite.play("sang_ibu_walk_up")
	elif input_direction == Vector2.DOWN:
		animated_sprite.play("sang_ibu_walk_down")
	elif (input_direction.x != 1 and input_direction.x != -1) and (input_direction.y > 0 and input_direction.y != 1):
		animated_sprite.play("sang_ibu_walk_down")
	elif input_direction == Vector2.ZERO:
		animated_sprite.play("sang_ibu_idle")

func set_surface(surface: String, entered: bool) -> void:
	if entered:
		if not _active_surfaces.has(surface):
			_active_surfaces.append(surface)
	else:
		_active_surfaces.erase(surface)


func _get_current_surface() -> String:
	# Mengambil zona terakhir yang dimasuki player; jika kosong, kembali ke default map
	if not _active_surfaces.is_empty():
		return _active_surfaces.back()
	return default_surface


func play_footstep() -> void:
	var pool: Array[AudioStream] = []
	match _get_current_surface():
		"kayu":
			pool = footsteps_kayu
		"rumput":
			pool = footsteps_rumput
		_:
			pool = footsteps_tanah

	if pool.is_empty():
		return

	var stream: AudioStream = pool.pick_random()
	var random_pitch := randf_range(0.92, 1.08)
	AudioManager.play_sfx(stream, step_volume_db, random_pitch)
