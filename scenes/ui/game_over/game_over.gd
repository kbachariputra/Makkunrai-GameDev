extends CanvasLayer

const MAIN_MENU := "res://scenes/ui/menu_ui/main_menu.tscn"
const FIRST_STAGE := "res://scenes/levels/stage_1.tscn"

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
	triggered = true
	PlayerLock.lock()
	await get_tree().create_timer(0.8).timeout
	visible = true
	retry_button.grab_focus()

func _close() -> void:
	visible = false
	triggered = false
	get_tree().paused = false

func _on_menu_pressed() -> void:
	_close()
	ScreenFader.changing_scenes(MAIN_MENU)

func _on_retry_pressed() -> void:
	_close()
	if CheckpointManager.has_checkpoint():
		CheckpointManager.restore()
	else:
		_reset_everything()
		ScreenFader.changing_scenes(FIRST_STAGE)

func _reset_everything() -> void:
	PlayerLock.reset()
	SanityManager.reset()
	ObjectiveManager.reset()
	InventoryManager.reset()
	CheckpointManager.clear()
	WorldState.reset()
