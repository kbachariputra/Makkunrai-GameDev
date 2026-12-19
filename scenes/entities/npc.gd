extends StaticBody2D
signal submission_completed()
signal minigame_dialogue_requested()
signal minigame_completed(success: bool)

const SKILL_CHECK_SCENE := preload("res://scenes/ui/minigame_ui/masapi_skill_check_ui/skill_check_ui.tscn")

@export var npc_name: String = ""
@export var objective_id: String = ""

# Objective untuk penyerahan bahan
@export var submission_objective_id: String = "serahkan_bahan_persembahan"

@export var starts_minigame := false
@export var needle_speed_deg := 180.0
@export var zone_size_deg := 50.0
@export var sanity_penalty_per_miss := 25.0
@export var world_id: String = ""
@export var dialogue_lines_before: Array[Dictionary] = []
@export var dialogue_lines_after: Array[Dictionary] = []
@export var can_receive_submission := false

@export_group("Checkpoint")
@export var sets_checkpoint_on_dialogue := false
@export var checkpoint_order: int = 1
@export var checkpoint_respawn_marker: Marker2D = null

#@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var animated_sprite: AnimatedSprite2D = _resolve_sprite()
@onready var dialogue_box: CanvasLayer = get_tree().get_first_node_in_group("dialogue_ui")
@onready var prompt_label: Label = $prompt_label
@onready var inventory_ui = get_node_or_null("../hud/InventoryUi")

var player_in_range: bool = false
var minigame_running := false
var _active_skill_check: Node = null
var minigame_done := false
var world_key := ""
var submission_step_key := ""

# 0 = belum mulai
# 1 = meminta KA1
# 2 = meminta TS2
var submission_step: int = 0
var materials_submitted: bool = false
var _awaiting_submission: bool = false
var interact_enabled: bool = true
var _custom_dialogue: Array[Dictionary] = []
var _in_dialogue: bool = false
var _interact_cooldown_until_ms: int = 0


func _ready() -> void:
	print("NPC: ", name)
	print("Current scene: ", get_tree().current_scene.name)
	print("Dialogue box: ", dialogue_box)
	if dialogue_box == null:
		push_error("Dialogue UI tidak ditemukan!")
	
	#print(animated_sprite.sprite_frames.get_animation_names())
	#animated_sprite.play("default")
	if animated_sprite != null and animated_sprite.sprite_frames != null:
		print(animated_sprite.sprite_frames.get_animation_names())
		_play_idle_animation()
	
	var base_world_key := WorldState.id_for(self, world_id)
	world_key = base_world_key + ":minigame_done"
	submission_step_key = base_world_key + ":submission_step"
	
	minigame_done = WorldState.has_value(world_key)
	materials_submitted = ObjectiveManager.is_completed(submission_objective_id)
	if materials_submitted:
		submission_step = 0
	else:
		submission_step = clampi(int(WorldState.get_value(submission_step_key, 0)), 0, 2)
		
	if prompt_label != null:
		prompt_label.visible = false
	
	if inventory_ui != null:
		inventory_ui.item_submitted.connect(_on_item_submitted)
		inventory_ui.submission_cancelled.connect(_on_submission_cancelled)
	
	if dialogue_box != null:
		if dialogue_box.has_signal("dialogue_completed") and not dialogue_box.dialogue_completed.is_connected(_on_dialogue_completed):
			dialogue_box.dialogue_completed.connect(_on_dialogue_completed)
		if dialogue_box.has_signal("dialogue_ended") and not dialogue_box.dialogue_ended.is_connected(_on_dialogue_ended):
			dialogue_box.dialogue_ended.connect(_on_dialogue_ended)

	if has_node("/root/CutsceneManager") and not CutsceneManager.cutscene_ended.is_connected(_on_cutscene_ended):
		CutsceneManager.cutscene_ended.connect(_on_cutscene_ended)

func _exit_tree() -> void:
	if is_instance_valid(dialogue_box):
		if dialogue_box.has_signal("dialogue_completed") and dialogue_box.dialogue_completed.is_connected(_on_dialogue_completed):
			dialogue_box.dialogue_completed.disconnect(_on_dialogue_completed)
		if dialogue_box.has_signal("dialogue_ended") and dialogue_box.dialogue_ended.is_connected(_on_dialogue_ended):
			dialogue_box.dialogue_ended.disconnect(_on_dialogue_ended)
	if has_node("/root/CutsceneManager") and CutsceneManager.cutscene_ended.is_connected(_on_cutscene_ended):
		CutsceneManager.cutscene_ended.disconnect(_on_cutscene_ended)

func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not interact_enabled or minigame_running:
		return
	if CutsceneManager.is_playing or PlayerLock.is_locked():
		return
	if Time.get_ticks_msec() < _interact_cooldown_until_ms:
		return
	if dialogue_box == null or dialogue_box.is_active:
		return
	if not player_in_range or not event.is_action_pressed("interact") or event.is_echo():
		return

	# Proses penyerahan bahan terlebih dahulu
	if can_receive_submission and ObjectiveManager.is_active(submission_objective_id) and not materials_submitted:
		_start_material_submission()
		get_viewport().set_input_as_handled()
		return

	# Jika cutscene mantra & transisi minigame dikendalikan oleh script map
	if starts_minigame and not minigame_done and not minigame_dialogue_requested.get_connections().is_empty():
		if prompt_label != null:
			prompt_label.visible = false
		minigame_dialogue_requested.emit()
		get_viewport().set_input_as_handled()
		return

	# Memulai dialog (lanjut/tutup dialog ditangani langsung oleh dialogue_ui.gd)
	_in_dialogue = true
	if prompt_label != null:
		prompt_label.visible = false
	dialogue_box.start_dialogue(_get_current_dialogue())
	if not dialogue_box.is_active:
		_in_dialogue = false
		_refresh_prompt()
	get_viewport().set_input_as_handled()

# Memulai submission sesuai urutan item
func _start_material_submission() -> void:
	if inventory_ui == null:
		push_warning("NPC (%s): InventoryUi tidak ditemukan untuk submission." % name)
		return

	if submission_step == 0:
		submission_step = 1
		WorldState.set_value(submission_step_key, submission_step)

	_awaiting_submission = true
	if prompt_label != null:
		prompt_label.visible = false
	if submission_step == 1:
		inventory_ui.open_for_submission("KA1")
	elif submission_step == 2:
		inventory_ui.open_for_submission("TS2")


# Dipanggil ketika item berhasil diserahkan
func _on_item_submitted() -> void:
	if not _awaiting_submission:
		return

	if submission_step == 1:
		print("KA1 berhasil diserahkan")
		ObjectiveManager.add_progress(submission_objective_id, 1)

		# Lanjut meminta TS2
		submission_step = 2
		WorldState.set_value(submission_step_key, submission_step)
		inventory_ui.open_for_submission("TS2")

	elif submission_step == 2:
		print("TS2 berhasil diserahkan")
		ObjectiveManager.add_progress(submission_objective_id, 1)

		# Semua bahan sudah diserahkan
		submission_step = 0
		_awaiting_submission = false
		materials_submitted = true
		WorldState.set_value(submission_step_key, submission_step)

		print("Semua bahan berhasil diserahkan!")
		if submission_completed.get_connections().is_empty():
			if dialogue_box != null:
				_in_dialogue = true
				if prompt_label != null:
					prompt_label.visible = false
				dialogue_box.start_dialogue(dialogue_lines_after)
				if not dialogue_box.is_active:
					_in_dialogue = false
					_refresh_prompt()
		else:
			submission_completed.emit()

# Jika pemain membatalkan submission
func _on_submission_cancelled() -> void:
	if not _awaiting_submission:
		return
	_awaiting_submission = false
	WorldState.set_value(submission_step_key, submission_step)
	# Progress yang sudah berhasil tidak diulang.
	# Submission berikutnya akan tetap meminta item yang belum diserahkan.
	print("Submission dibatalkan")
	_refresh_prompt()


# Signal ketika pemain memasuki jangkauan NPC
func _on_interaction_area_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = true
		_refresh_prompt()


# Signal ketika pemain meninggalkan jangkauan NPC
func _on_interaction_area_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = false
		_refresh_prompt()
		if CutsceneManager.is_playing:
			return
		if _in_dialogue and dialogue_box != null and dialogue_box.is_active:
			dialogue_box.end_dialogue(false)

func set_interact_enabled(enabled: bool) -> void:
	interact_enabled = enabled
	_refresh_prompt()

func _on_dialogue_completed() -> void:
	if not _in_dialogue:
		return
	_in_dialogue = false
	_interact_cooldown_until_ms = Time.get_ticks_msec() + 180
	_on_dialogue_finished()
	_refresh_prompt()

func _on_dialogue_ended() -> void:
	if _in_dialogue:
		_in_dialogue = false
		_interact_cooldown_until_ms = Time.get_ticks_msec() + 180
	_refresh_prompt()

func _on_cutscene_ended(_cutscene_id: String) -> void:
	_refresh_prompt()

func _refresh_prompt() -> void:
	if prompt_label == null:
		return
	var dialogue_active: bool = dialogue_box != null and bool(dialogue_box.is_active)
	prompt_label.visible = (
		interact_enabled
		and player_in_range
		and not minigame_running
		and not CutsceneManager.is_playing
		and not PlayerLock.is_locked()
		and not dialogue_active
	)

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
		_try_save_checkpoint()

func _start_minigame() -> void:
	minigame_running = true
	if prompt_label != null:
		prompt_label.visible = false

	var check = SKILL_CHECK_SCENE.instantiate()
	check.needle_speed_deg = needle_speed_deg
	check.zone_size_deg = zone_size_deg
	_active_skill_check = check

	get_tree().current_scene.add_child(check)

	check.finished.connect(_on_minigame_finished.bind(check))
	check.check_resolved.connect(_on_check_resolved)
	check.start()

func _on_check_resolved(success: bool) -> void:
	if not success:
		SanityManager.reduce(sanity_penalty_per_miss)

func _get_current_dialogue() -> Array[Dictionary]:
	if not _custom_dialogue.is_empty():
		return _custom_dialogue
	if materials_submitted:
		return dialogue_lines_after
	else:
		return dialogue_lines_before

func start_minigame_from_cutscene() -> void:
	if minigame_running or minigame_done:
		return
	_start_minigame()

func _on_minigame_finished(success: bool, check: Node) -> void:
	if check != _active_skill_check:
		if is_instance_valid(check):
			check.queue_free()
		return

	_active_skill_check = null
	if is_instance_valid(check):
		check.queue_free()
	minigame_running = false

	var has_listener := not minigame_completed.get_connections().is_empty()
	if success and has_listener:
		if prompt_label != null:
			prompt_label.visible = false
	else:
		_refresh_prompt()

	if success:
		minigame_done = true
		WorldState.set_value(world_key, true)
		_report_progress()
		_try_save_checkpoint()

	if has_listener:
		minigame_completed.emit(success)

func _try_save_checkpoint() -> void:
	if not sets_checkpoint_on_dialogue:
		return
	if objective_id != "" and not ObjectiveManager.is_completed(objective_id):
		return
	if checkpoint_order <= CheckpointManager.current_order():
		return

	var respawn_pos := global_position
	if checkpoint_respawn_marker != null:
		respawn_pos = checkpoint_respawn_marker.global_position
	else:
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player != null:
			respawn_pos = player.global_position

	CheckpointManager.save_checkpoint(checkpoint_order, respawn_pos)

func _resolve_sprite() -> AnimatedSprite2D:
	var spr2 := get_node_or_null("AnimatedSprite2D2") as AnimatedSprite2D
	if spr2 != null and spr2.visible:
		return spr2
	var spr1 := get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if spr1 != null:
		return spr1
	return spr2

func get_cutscene_sprite() -> AnimatedSprite2D:
	return animated_sprite

func _play_idle_animation() -> void:
	if animated_sprite == null or animated_sprite.sprite_frames == null:
		return
	for raw in animated_sprite.sprite_frames.get_animation_names():
		var n := str(raw)
		if n.ends_with("_idle") or n == "idle":
			animated_sprite.play(n)
			return
	if animated_sprite.sprite_frames.has_animation("default"):
		animated_sprite.play("default")

func set_custom_dialogue(lines: Array[Dictionary]) -> void:
	_custom_dialogue = lines

func clear_custom_dialogue() -> void:
	_custom_dialogue.clear()
