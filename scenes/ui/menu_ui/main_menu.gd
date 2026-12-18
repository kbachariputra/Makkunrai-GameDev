extends Control

const FIRST_STAGE := "res://scenes/maps/rumah.tscn"

@onready var title_label: Label = $title_label
@onready var main_panel: VBoxContainer = $MarginContainer/main_panel
@onready var settings_panel: VBoxContainer = $MarginContainer/settings_panel
@onready var start_panel: VBoxContainer = $MarginContainer/start_panel
@onready var save_panel: VBoxContainer = $MarginContainer/save_panel
@onready var save_slot_ui = $MarginContainer/save_panel/SaveSlotUI
@onready var load_game_button: Button = $MarginContainer/start_panel/load_game_button

@export_group("Menu Audio")
@export var sfx_ui_hover: AudioStream
@export var sfx_ui_click: AudioStream
@export var sfx_ui_start: AudioStream
@export var ui_volume_db: float = -4.0

var _is_exiting := false
var _is_starting := false

func _ready() -> void:
	start_panel.visible = false
	settings_panel.visible = false
	save_panel.visible = false
	if save_slot_ui.sfx_ui_click == null:
		save_slot_ui.sfx_ui_click = sfx_ui_click
	save_slot_ui.closed.connect(_on_save_slot_ui_closed)
	SaveManager.saves_changed.connect(_update_load_button_state)
	_update_load_button_state()
	show_panel(main_panel)
	_connect_menu_button_audio()

func _connect_menu_button_audio() -> void:
	for node in find_children("*", "BaseButton", true, false):
		var btn := node as BaseButton
		if btn == null:
			continue
		btn.mouse_entered.connect(_on_menu_button_hover.bind(btn))
		btn.focus_entered.connect(_on_menu_button_hover.bind(btn))

func _on_menu_button_hover(btn: BaseButton) -> void:
	if btn.disabled:
		return
	AudioManager.play_sfx(sfx_ui_hover, ui_volume_db - 4.0)

func _play_ui_click() -> void:
	AudioManager.play_sfx(sfx_ui_click, ui_volume_db)

func _play_ui_start() -> void:
	var stream := sfx_ui_start if sfx_ui_start != null else sfx_ui_click
	AudioManager.play_sfx(stream, ui_volume_db)

func show_panel(panel: VBoxContainer) -> void:
	main_panel.visible = false
	settings_panel.visible = false
	start_panel.visible = false
	save_panel.visible = false
	
	if panel == null:
		push_warning("Not any of the known panels (main, start, settings)")
		return
	
	title_label.visible = (panel != save_panel)
	panel.visible = true	

func _update_load_button_state() -> void:
	load_game_button.disabled = not SaveManager.has_any_save()

func _on_start_game_button_pressed() -> void:
	_play_ui_click()
	_update_load_button_state()
	show_panel(start_panel)

func _on_load_game_button_pressed() -> void:
	_play_ui_click()
	save_slot_ui.open_load()
	show_panel(save_panel)

func _on_save_slot_ui_closed() -> void:
	_play_ui_click()
	_update_load_button_state()
	show_panel(start_panel)

func _on_exit_button_pressed() -> void:
	if _is_exiting:
		return
	_is_exiting = true
	_play_ui_click()
	await get_tree().create_timer(0.15).timeout
	get_tree().quit()

func _on_settings_button_pressed() -> void:
	_play_ui_click()
	show_panel(settings_panel)

func _on_new_game_button_pressed() -> void:
	if _is_starting:
		return
	_is_starting = true
	_play_ui_start()
	ObjectiveManager.reset()
	SanityManager.reset()
	CheckpointManager.clear()
	PlayerLock.reset()
	InventoryManager.reset()
	WorldState.reset()
	ObjectiveManager.start_objective("periksa_setiap_ruangan_rumah")
	ScreenFader.changing_scenes(FIRST_STAGE)

func _on_back_button_pressed() -> void:
	_play_ui_click()
	show_panel(main_panel)
