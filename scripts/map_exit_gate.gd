extends Area2D

@export_file("*.tscn") var next_scene_path: String = ""
## False = pindah otomatis saat pemain berjalan masuk ke Area2D.
## True = pemain harus menekan tombol `interact` di dalam Area2D.
@export var require_interact: bool = false

@export_group("Syarat Buka Map")
## ID quest/objective yang wajib selesai (dicek lewat ObjectiveManager.is_completed).
@export var required_objectives: Array[String] = []
## Key WorldState yang wajib ada (misalnya cutscene penutup map).
@export var required_world_flags: Array[String] = []
@export var blocked_speaker: String = "Sang Ibu"
@export var blocked_message: String = "Masih ada urusan yang belum kuselesaikan di sini."
@export var notice_cooldown_sec: float = 1.0

@export_group("Opsional")
## CollisionShape2D milik StaticBody2D penghalang fisik (otomatis nonaktif saat syarat terpenuhi).
@export var blocker_shape: CollisionShape2D = null
## Label prompt kecil, misalnya "[E] Menuju Mata Air Tilanga".
@export var prompt_label: Label = null

var _player_in_range: bool = false
var _blocked_notice_shown: bool = false
var _notice_cooldown_until_ms: int = 0
var _transitioning: bool = false


func _ready() -> void:
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)

	if has_node("/root/ObjectiveManager") and not ObjectiveManager.objective_completed.is_connected(_on_objective_completed):
		ObjectiveManager.objective_completed.connect(_on_objective_completed)
	if has_node("/root/CutsceneManager") and not CutsceneManager.cutscene_ended.is_connected(_on_cutscene_ended):
		CutsceneManager.cutscene_ended.connect(_on_cutscene_ended)

	_refresh_blocker()
	_refresh_prompt()


func _exit_tree() -> void:
	if has_node("/root/ObjectiveManager") and ObjectiveManager.objective_completed.is_connected(_on_objective_completed):
		ObjectiveManager.objective_completed.disconnect(_on_objective_completed)
	if has_node("/root/CutsceneManager") and CutsceneManager.cutscene_ended.is_connected(_on_cutscene_ended):
		CutsceneManager.cutscene_ended.disconnect(_on_cutscene_ended)


func _unhandled_input(event: InputEvent) -> void:
	if not require_interact or not _player_in_range or _transitioning:
		return
	if CutsceneManager.is_playing or PlayerLock.is_locked():
		return
	if event.is_action_pressed("interact") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_try_exit()


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_in_range = true
	_refresh_blocker()
	_refresh_prompt()

	if not require_interact and not _transitioning:
		_try_exit()


func _on_body_exited(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_in_range = false
	_blocked_notice_shown = false
	_refresh_prompt()


func _try_exit() -> void:
	if _transitioning or CutsceneManager.is_playing or PlayerLock.is_locked():
		return
	if has_node("/root/ScreenFader") and ScreenFader.is_changing:
		return

	if not _are_requirements_met():
		if not _blocked_notice_shown or require_interact:
			_show_blocked_notice()
		return

	_transition_to_next_map()


func _are_requirements_met() -> bool:
	for obj_id in required_objectives:
		if obj_id != "" and not ObjectiveManager.is_completed(obj_id):
			return false
	for flag_key in required_world_flags:
		if flag_key != "" and not WorldState.has_value(flag_key):
			return false
	return true


func _show_blocked_notice() -> void:
	if blocked_message == "":
		return
	if Time.get_ticks_msec() < _notice_cooldown_until_ms:
		return
	if CutsceneManager.is_playing or PlayerLock.is_locked():
		return

	_blocked_notice_shown = true
	var token: int = CutsceneManager.begin_cutscene("map_exit_blocked", self)
	var lines: Array[Dictionary] = [
		{
			"speaker": blocked_speaker,
			"text": blocked_message,
		},
	]
	await CutsceneManager.play_dialogue(lines)
	if not is_inside_tree():
		return
	if CutsceneManager.is_token_active(token):
		CutsceneManager.end_cutscene(token)
	_notice_cooldown_until_ms = Time.get_ticks_msec() + int(notice_cooldown_sec * 1000.0)
	_refresh_prompt()


func _transition_to_next_map() -> void:
	if next_scene_path == "":
		push_warning("[MapExitGate] next_scene_path belum diisi pada %s" % name)
		return
	_transitioning = true
	_refresh_prompt()
	# Jika proyek sudah punya MapRouter / ScreenFader untuk mengatur spawn point,
	# ganti baris di bawah ini dengan pemanggilan transisi map yang sudah dipakai.
	get_tree().change_scene_to_file(next_scene_path)


func _refresh_blocker() -> void:
	if blocker_shape != null:
		blocker_shape.set_deferred("disabled", _are_requirements_met())


func _refresh_prompt() -> void:
	if prompt_label == null:
		return
	prompt_label.visible = (
		require_interact
		and _player_in_range
		and not _transitioning
		and not CutsceneManager.is_playing
		and not PlayerLock.is_locked()
	)


func _on_objective_completed(_objective: ObjectiveData) -> void:
	_refresh_blocker()


func _on_cutscene_ended(_cutscene_id: String) -> void:
	_refresh_blocker()
	_refresh_prompt()
