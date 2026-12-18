extends CanvasLayer

const MAIN_MENU := "res://scenes/ui/menu_ui/main_menu.tscn"
const FIRST_STAGE := "res://scenes/maps/rumah.tscn"
const INITIAL_OBJECTIVE := "periksa_setiap_ruangan_rumah"

@onready var retry_button: Button = $Control/VBoxContainer/retry_button
@onready var menu_button: Button = $Control/VBoxContainer/menu_button

var triggered := false

func _ready() -> void:
	visible = false
	SanityManager.sanity_depleted.connect(_on_sanity_depleted)
	retry_button.pressed.connect(_on_retry_pressed)
	menu_button.pressed.connect(_on_menu_pressed)

func _on_sanity_depleted() -> void:
	if triggered:
		return
	var current := get_tree().current_scene
	if current != null and current.scene_file_path == MAIN_MENU:
		return

	triggered = true
	PlayerLock.lock()
	await get_tree().create_timer(0.8).timeout

	# Cegah layar Game Over muncul jika pemain sudah pindah ke Main Menu
	# atau nilai sanity sudah dipulihkan (mis. lewat Load Game / reset).
	if not is_inside_tree() or not triggered:
		return
	if SanityManager.sanity > 0.0:
		triggered = false
		return
	current = get_tree().current_scene
	if current != null and current.scene_file_path == MAIN_MENU:
		triggered = false
		return

	visible = true
	retry_button.grab_focus()

func _close() -> void:
	visible = false
	triggered = false
	get_tree().paused = false

func _on_menu_pressed() -> void:
	if ScreenFader.is_changing:
		return
	_close()
	ScreenFader.changing_scenes(MAIN_MENU, func() -> void:
		PlayerLock.reset()
		SanityManager.reset()
		MapRouter.next_spawn_id = ""
		SaveManager.clear_session()
	)

func _on_retry_pressed() -> void:
	if ScreenFader.is_changing:
		return
	if CheckpointManager.has_checkpoint():
		_close()
		if not CheckpointManager.restore():
			# Jika restore gagal (mis. path stage tidak valid), tampilkan lagi UI Game Over
			triggered = true
			visible = true
			retry_button.grab_focus()
	else:
		_close()
		ScreenFader.changing_scenes(FIRST_STAGE, func() -> void:
			_reset_everything()
			ObjectiveManager.start_objective(INITIAL_OBJECTIVE)
		)

func _reset_everything() -> void:
	PlayerLock.reset()
	SanityManager.reset()
	ObjectiveManager.reset()
	InventoryManager.reset()
	CheckpointManager.clear()
	WorldState.reset()
	MapRouter.next_spawn_id = ""
	SaveManager.clear_session()
