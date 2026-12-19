extends Area2D

signal blocked_message(message: String)

@export_file("*.tscn") var target_scene: String
@export var target_spawn := "default"
@export var required_objective_id := ""
@export var completes_objective_id := ""

@export_group("Syarat Tambahan & Pesan Blokir")
## Daftar objective tambahan yang wajib selesai (selain required_objective_id).
@export var required_objectives: Array[String] = []
## Daftar key WorldState yang wajib ada (misalnya cutscene penutup map).
@export var required_world_flags: Array[String] = []
@export var blocked_speaker: String = "Sang Ibu"
@export var blocked_text: String = "Masih ada urusan yang belum kuselesaikan di sini."
## True = tampilkan dialog otomatis jika sinyal blocked_message belum disambungkan ke UI lain.
@export var show_dialogue_if_unhandled: bool = true
@export var notice_cooldown_sec: float = 1.0

var used := false
var _notice_cooldown_until_ms: int = 0
var _showing_notice: bool = false


func _ready() -> void:
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if used or _showing_notice or not body.is_in_group("player"):
		return
	if PlayerLock.is_locked():
		return
	if has_node("/root/CutsceneManager") and CutsceneManager.is_playing:
		return
	if has_node("/root/ScreenFader") and ScreenFader.is_changing:
		return

	if not _are_requirements_met():
		_notify_blocked()
		return

	if target_scene == "":
		push_warning("[MapExit] target_scene belum diisi pada %s" % name)
		return

	used = true
	if completes_objective_id != "" and ObjectiveManager.is_active(completes_objective_id):
		ObjectiveManager.add_progress(completes_objective_id)
	MapRouter.go_to(target_scene, target_spawn)


func _are_requirements_met() -> bool:
	if required_objective_id != "" and not ObjectiveManager.is_completed(required_objective_id):
		return false
	for obj_id in required_objectives:
		if obj_id != "" and not ObjectiveManager.is_completed(obj_id):
			return false
	for flag_key in required_world_flags:
		if flag_key != "" and not WorldState.has_value(flag_key):
			return false
	return true


func _notify_blocked() -> void:
	blocked_message.emit(blocked_text)
	if not show_dialogue_if_unhandled or not blocked_message.get_connections().is_empty():
		return
	if blocked_text == "" or not has_node("/root/CutsceneManager"):
		return
	if Time.get_ticks_msec() < _notice_cooldown_until_ms:
		return
	if CutsceneManager.is_playing or PlayerLock.is_locked():
		return

	_showing_notice = true
	var token: int = CutsceneManager.begin_cutscene("map_exit_blocked", self)
	var lines: Array[Dictionary] = [
		{
			"speaker": blocked_speaker,
			"text": blocked_text,
		},
	]
	await CutsceneManager.play_dialogue(lines)
	if not is_inside_tree():
		return
	if CutsceneManager.is_token_active(token):
		CutsceneManager.end_cutscene(token)
	_notice_cooldown_until_ms = Time.get_ticks_msec() + int(notice_cooldown_sec * 1000.0)
	_showing_notice = false
