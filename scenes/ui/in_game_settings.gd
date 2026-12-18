extends CanvasLayer

@export_file("*.tscn") var main_menu_scene: String = "res://scenes/ui/menu_ui/main_menu.tscn"
@export var pause_game_when_open := true

@export_group("UI Audio")
@export var sfx_ui_hover: AudioStream
@export var sfx_ui_click: AudioStream
@export var ui_volume_db: float = -4.0

@onready var settings_button: Button = $SettingsButton
@onready var overlay: Control = $Overlay
@onready var resume_button: Button = $Overlay/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ResumeButton
@onready var main_menu_button: Button = $Overlay/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/MainMenuButton
@onready var settings_card: Control = $Overlay/CenterContainer/PanelContainer
@onready var save_game_button: Button = $Overlay/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/SaveGameButton
@onready var save_slot_ui = $Overlay/CenterContainer/SaveSlotUI

var _is_leaving := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	overlay.visible = false
	settings_button.focus_mode = Control.FOCUS_NONE

	settings_button.pressed.connect(_on_settings_button_pressed)
	resume_button.pressed.connect(_on_resume_button_pressed)
	main_menu_button.pressed.connect(_on_main_menu_button_pressed)
	save_slot_ui.visible = false
	if save_slot_ui.sfx_ui_click == null:
		save_slot_ui.sfx_ui_click = sfx_ui_click
	save_game_button.pressed.connect(_on_save_game_button_pressed)
	save_slot_ui.closed.connect(_on_save_slot_ui_closed)

	for node in find_children("*", "BaseButton", true, false):
		var btn := node as BaseButton
		if btn == null:
			continue
		btn.mouse_entered.connect(_on_button_hover.bind(btn))
		btn.focus_entered.connect(_on_button_hover.bind(btn))

func _unhandled_input(event: InputEvent) -> void:
	if _is_leaving:
		return
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		if overlay.visible:
			close_menu()
		else:
			open_menu()
		get_viewport().set_input_as_handled()

func open_menu() -> void:
	AudioManager.play_sfx(sfx_ui_click, ui_volume_db)
	overlay.visible = true
	settings_button.visible = false
	settings_card.visible = true
	save_slot_ui.visible = false
	save_game_button.disabled = not SaveManager.can_save_now()
	if pause_game_when_open:
		get_tree().paused = true

func close_menu() -> void:
	if save_slot_ui.visible:
		save_slot_ui._on_close_pressed()
		return
	save_slot_ui.visible = false
	settings_card.visible = true

	AudioManager.play_sfx(sfx_ui_click, ui_volume_db)
	AudioManager.save_audio_settings()
	overlay.visible = false
	settings_button.visible = true
	if pause_game_when_open:
		get_tree().paused = false

func _on_settings_button_pressed() -> void:
	open_menu()

func _on_resume_button_pressed() -> void:
	close_menu()

func _on_main_menu_button_pressed() -> void:
	if _is_leaving or ScreenFader.is_changing:
		return
	if main_menu_scene.is_empty() or not ResourceLoader.exists(main_menu_scene):
		push_warning("InGameSettings: main_menu_scene tidak valid (%s)." % main_menu_scene)
		return
	_is_leaving = true
	AudioManager.play_sfx(sfx_ui_click, ui_volume_db)
	AudioManager.save_audio_settings()
	overlay.visible = false
	ScreenFader.changing_scenes(main_menu_scene, func() -> void:
		if pause_game_when_open:
			get_tree().paused = false
		if has_node("/root/PlayerLock"):
			PlayerLock.reset()
		MapRouter.next_spawn_id = ""
		SaveManager.clear_session()
	)

func _on_button_hover(btn: BaseButton) -> void:
	if btn.disabled:
		return
	AudioManager.play_sfx(sfx_ui_hover, ui_volume_db - 4.0)

func _exit_tree() -> void:
	var tree := get_tree()
	if pause_game_when_open and overlay != null and overlay.visible and tree != null:
		tree.paused = false

func _on_save_game_button_pressed() -> void:
	settings_card.visible = false
	save_slot_ui.open_save()

func _on_save_slot_ui_closed() -> void:
	settings_card.visible = true
	save_game_button.disabled = not SaveManager.can_save_now()
