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

@export_group("Masapi Audio")
@export var sfx_masapi_emerge: AudioStream
@export var emerge_frame: int = 0
@export var sfx_masapi_open_it_mouth: AudioStream
@export var open_mouth_frame: int = 2
@export var sfx_masapi_submerge: AudioStream
@export var submerge_frame: int = 4
@export var masapi_sfx_volume_db: float = 0.0

var _masapi_sfx_active := false
var _last_masapi_sfx_frame := -1

@export_group("Masapi Animation")
@export var masapi_anim_name: StringName = &"default"
@export var wait_masapi_anim := true

@onready var masapi_anim: AnimatedSprite2D = $Control/MasapiAnim

var hits := 0
var misses := 0
var _run_id := 0
var active := false
var _owns_lock := false
var _owns_hold_lock := false

func _ready() -> void:
	visible = false
	if not masapi_anim.frame_changed.is_connected(_on_masapi_frame_changed):
		masapi_anim.frame_changed.connect(_on_masapi_frame_changed)
	if not masapi_anim.animation_finished.is_connected(_on_masapi_anim_finished):
		masapi_anim.animation_finished.connect(_on_masapi_anim_finished)
	
	_reset_masapi()

func start() -> void:
	if visible == true or active == true:
		return
	_run_id += 1
	hits = 0
	misses = 0
	_reset_masapi()
	_owns_hold_lock = not PlayerLock.hold_locks
	PlayerLock.lock()
	_owns_lock = true
	if _owns_hold_lock:
		PlayerLock.hold_locks = true
	if not SanityManager.sanity_depleted.is_connected(_on_sanity_depleted):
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
	var run_id := _run_id
	active = false
	var needle_angle := fposmod(needle_pivot.rotation_degrees, 360.0)
	var offset := fposmod(needle_angle - ring.zone_start_deg, 360.0)
	var success := offset <= zone_size_deg
	check_resolved.emit(success)
	if not _owns_lock or run_id != _run_id:
		return
	
	var wait_time := pause_between_checks
	if success:
		AudioManager.play_sfx(sfx_skill_success, -6.0)
		var anim_duration := _trigger_masapi()
		if wait_masapi_anim and anim_duration > wait_time:
			wait_time = anim_duration
		hits += 1
	else:
		AudioManager.play_sfx(sfx_skill_fail, -4.0)
		misses += 1
	
	await get_tree().create_timer(wait_time, false).timeout
	if not is_inside_tree() or run_id != _run_id or not _owns_lock:
		return
	
	if hits >= required_hits:
		_end(true)
	elif misses >= max_misses:
		_end(false)
	else:
		_begin_check()

func _end(success: bool) -> void:
	if not _owns_lock:
		return
	_run_id += 1
	active = false
	visible = false
	_reset_masapi()
	if SanityManager.sanity_depleted.is_connected(_on_sanity_depleted):
		SanityManager.sanity_depleted.disconnect(_on_sanity_depleted)
	_release_lock()
	finished.emit(success)

func _exit_tree() -> void:
	if SanityManager.sanity_depleted.is_connected(_on_sanity_depleted):
		SanityManager.sanity_depleted.disconnect(_on_sanity_depleted)
	_release_lock()

func _release_lock() -> void:
	if _owns_hold_lock:
		PlayerLock.hold_locks = false
		_owns_hold_lock = false
	if _owns_lock:
		_owns_lock = false
		PlayerLock.unlock()

func _on_sanity_depleted() -> void:
	_end(false)

func _reset_masapi() -> void:
	_masapi_sfx_active = false
	_last_masapi_sfx_frame = -1
	if masapi_anim == null:
		return
	masapi_anim.stop()
	masapi_anim.frame = 0
	masapi_anim.visible = false

func _trigger_masapi() -> float:
	if masapi_anim == null or masapi_anim.sprite_frames == null:
		return 0.0

	var anim_to_play: StringName = masapi_anim_name
	if not masapi_anim.sprite_frames.has_animation(anim_to_play):
		anim_to_play = masapi_anim.animation
	if anim_to_play == &"" or not masapi_anim.sprite_frames.has_animation(anim_to_play):
		push_warning("Animasi Masapi tidak ditemukan di SpriteFrames.")
		return 0.0

	_masapi_sfx_active = false
	_last_masapi_sfx_frame = -1
	masapi_anim.stop()
	masapi_anim.frame = 0
	masapi_anim.visible = true
	_masapi_sfx_active = true
	masapi_anim.play(anim_to_play)
	# Wajib dipanggil manual karena Godot tidak selalu memicu frame_changed untuk frame 0
	_handle_masapi_frame_sfx(0)

	return _get_anim_duration(anim_to_play)

func _on_masapi_frame_changed() -> void:
	if not _masapi_sfx_active or not masapi_anim.visible:
		return
	_handle_masapi_frame_sfx(masapi_anim.frame)

func _handle_masapi_frame_sfx(frame_idx: int) -> void:
	if frame_idx == _last_masapi_sfx_frame:
		return
	_last_masapi_sfx_frame = frame_idx

	if frame_idx == emerge_frame:
		AudioManager.play_sfx(sfx_masapi_emerge, masapi_sfx_volume_db)
	if frame_idx == open_mouth_frame:
		AudioManager.play_sfx(sfx_masapi_open_it_mouth, masapi_sfx_volume_db + 1.0)
	if frame_idx == submerge_frame:
		AudioManager.play_sfx(sfx_masapi_submerge, masapi_sfx_volume_db)

func _get_anim_duration(anim_name: StringName) -> float:
	var frames := masapi_anim.sprite_frames
	var fps := frames.get_animation_speed(anim_name)
	var spd_scale := absf(masapi_anim.speed_scale)
	if fps <= 0.0 or spd_scale <= 0.0:
		return 0.0

	var total_relative := 0.0
	for i in frames.get_frame_count(anim_name):
		total_relative += frames.get_frame_duration(anim_name, i)

	return total_relative / (fps * spd_scale)

func _on_masapi_anim_finished() -> void:
	_masapi_sfx_active = false
	masapi_anim.visible = false
