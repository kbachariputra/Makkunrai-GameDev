
extends StaticBody2D

const SKILL_CHECK_SCENE := preload("res://scenes/ui/minigame_ui/masapi_skill_check_ui/skill_check_ui.tscn")

@export var npc_name: String = ""
@export var objective_id: String = ""

# Objective untuk penyerahan bahan
@export var submission_objective_id: String = "serahkan_bahan_persembahan"

@export var starts_minigame := false
@export var needle_speed_deg := 180.0
@export var zone_size_deg := 50.0
@export var sanity_penalty_per_miss := 25.0
@export var world_id = ""
@export var dialogue_lines_before: Array[Dictionary] = []
@export var dialogue_lines_after: Array[Dictionary] = []
@export var can_receive_submission := false

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var dialogue_box: CanvasLayer = get_tree().get_first_node_in_group("dialogue_ui")
@onready var prompt_label: Label = $prompt_label
@onready var inventory_ui = get_node("../hud/InventoryUi")

var player_in_range: bool = false
var minigame_running := false
var minigame_done := false
var world_key := ""

# 0 = belum mulai
# 1 = meminta KA1
# 2 = meminta TS2
var submission_step: int = 0
var materials_submitted: bool = false


func _ready() -> void:
	print("NPC: ", name)
	print("Current scene: ", get_tree().current_scene.name)
	print("Dialogue box: ", dialogue_box)
	if dialogue_box == null:
		push_error("Dialogue UI tidak ditemukan!")
	
	print(animated_sprite.sprite_frames.get_animation_names())
	animated_sprite.play("default")
	world_key = WorldState.id_for(self, world_id) + ":minigame_done"
	minigame_done = WorldState.has_value(world_key)

	prompt_label.visible = false
	
	inventory_ui.item_submitted.connect(_on_item_submitted)
	inventory_ui.submission_cancelled.connect(_on_submission_cancelled)

	materials_submitted = ObjectiveManager.is_completed(submission_objective_id)


func _unhandled_key_input(event: InputEvent) -> void:
	if minigame_running or PlayerLock.is_locked():
		return
	
	if player_in_range and event.is_action_pressed("interact"):

		# Proses penyerahan bahan terlebih dahulu
		if can_receive_submission and ObjectiveManager.is_active(submission_objective_id) and not materials_submitted:
			_start_material_submission()
			get_viewport().set_input_as_handled()
			return

		# Memulai dialogue
		if not dialogue_box.is_active:
			print("Starting dialogue...")
			print("Dialogue lines: ", dialogue_lines_before)
			
			prompt_label.visible = false
			dialogue_box.start_dialogue(_get_current_dialogue())

		else:
			# Melanjutkan dialogue
			dialogue_box.next_line()

			if not dialogue_box.is_active:
				prompt_label.visible = true
				_on_dialogue_finished()

		get_viewport().set_input_as_handled()


# Memulai submission sesuai urutan item
func _start_material_submission() -> void:
	if submission_step == 0:
		submission_step = 1

	if submission_step == 1:
		inventory_ui.open_for_submission("KA1")

	elif submission_step == 2:
		inventory_ui.open_for_submission("TS2")


# Dipanggil ketika item berhasil diserahkan
func _on_item_submitted() -> void:

	if submission_step == 1:
		print("KA1 berhasil diserahkan")

		ObjectiveManager.add_progress(submission_objective_id, 1)

		# Lanjut meminta TS2
		submission_step = 2
		inventory_ui.open_for_submission("TS2")

	elif submission_step == 2:
		print("TS2 berhasil diserahkan")

		ObjectiveManager.add_progress(submission_objective_id, 1)

		# Semua bahan sudah diserahkan
		submission_step = 0
		materials_submitted = true

		print("Semua bahan berhasil diserahkan!")
		dialogue_box.start_dialogue(dialogue_lines_after)


# Jika pemain membatalkan submission
func _on_submission_cancelled() -> void:
	# Progress yang sudah berhasil tidak diulang.
	# Submission berikutnya akan tetap meminta item yang belum diserahkan.
	print("Submission dibatalkan")


# Signal ketika pemain memasuki jangkauan NPC
func _on_interaction_area_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = true
		prompt_label.visible = true


# Signal ketika pemain meninggalkan jangkauan NPC
func _on_interaction_area_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = false
		prompt_label.visible = false

		if dialogue_box.is_active:
			dialogue_box.end_dialogue()


func _report_progress() -> void:
	if objective_id == "":
		return

	if not ObjectiveManager.is_active(objective_id):
		return

	ObjectiveManager.add_progress(objective_id)


func _on_dialogue_finished() -> void:
	if starts_minigame and not minigame_done:
		_start_minigame()
	else:
		_report_progress()


func _start_minigame() -> void:
	minigame_running = true
	prompt_label.visible = false

	var check = SKILL_CHECK_SCENE.instantiate()
	check.needle_speed_deg = needle_speed_deg
	check.zone_size_deg = zone_size_deg

	get_tree().current_scene.add_child(check)

	check.finished.connect(_on_minigame_finished.bind(check))
	check.check_resolved.connect(_on_check_resolved)
	check.start()


func _on_check_resolved(success: bool) -> void:
	if not success:
		SanityManager.reduce(sanity_penalty_per_miss)

func _get_current_dialogue() -> Array[Dictionary]:
	if materials_submitted:
		return dialogue_lines_after
	else:
		return dialogue_lines_before

func _on_minigame_finished(success: bool, check: Node) -> void:
	check.queue_free()
	minigame_running = false
	prompt_label.visible = player_in_range

	if success:
		minigame_done = true
		WorldState.set_value(world_key)
		_report_progress()
