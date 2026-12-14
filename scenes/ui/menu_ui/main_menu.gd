extends Control

const FIRST_STAGE := "res://scenes/maps/rumah.tscn"

@onready var main_panel: VBoxContainer = $MarginContainer/main_panel
@onready var settings_panel: VBoxContainer = $MarginContainer/settings_panel
@onready var start_panel: VBoxContainer = $MarginContainer/start_panel

func _ready() -> void:
	start_panel.visible = false
	settings_panel.visible = false

func show_panel(panel: VBoxContainer) -> void:
	main_panel.visible = false
	settings_panel.visible = false
	start_panel.visible = false
	
	if panel == null:
		push_warning("Not any of the known panels (main, start, settings)")
		return
	
	panel.visible = true

func _on_start_game_button_pressed() -> void:
	show_panel(start_panel)

func _on_exit_button_pressed() -> void:
	get_tree().quit()

func _on_settings_button_pressed() -> void:
	show_panel(settings_panel)

func _on_new_game_button_pressed() -> void:
	ObjectiveManager.reset()
	SanityManager.reset()
	CheckpointManager.clear()
	PlayerLock.reset()
	InventoryManager.reset()
	WorldState.reset()
	ObjectiveManager.start_objective("periksa_setiap_ruangan_rumah")
	ScreenFader.changing_scenes(FIRST_STAGE)

func _on_back_button_pressed() -> void:
	show_panel(main_panel)
