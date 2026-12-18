extends Control

@export_file("*.tscn") var next_scene_path: String = ""
@export var fade_in_duration: float = 0.6
@export var fade_out_duration: float = 0.6

@export_group("Skip")
@export var allow_skip: bool = true
@export var skip_button_delay: float = 1.5

@onready var video_player: VideoStreamPlayer = $VideoPlayer
@onready var skip_button: Button = get_node_or_null("SkipButton") as Button
@onready var fade_rect: ColorRect = get_node_or_null("FadeRect") as ColorRect

var _leaving: bool = false
var _skip_visible: bool = false


func _ready() -> void:
	if video_player == null:
		push_error("[PrologCutscene] Node VideoPlayer tidak ditemukan.")
		_go_to_next_scene()
		return

	if not video_player.finished.is_connected(_on_video_finished):
		video_player.finished.connect(_on_video_finished)

	if skip_button != null:
		skip_button.visible = false
		skip_button.disabled = true
		skip_button.modulate.a = 0.0
		if not skip_button.pressed.is_connected(_on_skip_pressed):
			skip_button.pressed.connect(_on_skip_pressed)

	if fade_rect != null:
		fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
		fade_rect.visible = true

	if video_player.stream == null:
		push_warning("[PrologCutscene] Stream video prolog belum diisi di Inspector VideoPlayer!")
		_go_to_next_scene()
		return
	
	if has_node("/root/AudioManager"):
		AudioManager.fade_out_music_and_ambience(0.4)
	
	video_player.play()
	_fade_in()

	if allow_skip and skip_button != null:
		_schedule_skip_button()


func _unhandled_input(event: InputEvent) -> void:
	if not allow_skip or _leaving:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
		if not _skip_visible and skip_button != null:
			_show_skip_button()
		else:
			_go_to_next_scene()
		get_viewport().set_input_as_handled()


func _fade_in() -> void:
	if fade_rect == null:
		return
	if fade_in_duration <= 0.0:
		fade_rect.color.a = 0.0
		return
	var tween: Tween = create_tween()
	tween.tween_property(fade_rect, "color:a", 0.0, fade_in_duration)


func _schedule_skip_button() -> void:
	if skip_button_delay > 0.0:
		await get_tree().create_timer(skip_button_delay).timeout
		if not is_inside_tree() or _leaving or _skip_visible:
			return
	_show_skip_button()


func _show_skip_button() -> void:
	if skip_button == null or _skip_visible or _leaving:
		return
	_skip_visible = true
	skip_button.visible = true
	skip_button.disabled = false
	skip_button.modulate.a = 0.0
	create_tween().tween_property(skip_button, "modulate:a", 1.0, 0.35)


func _on_video_finished() -> void:
	_go_to_next_scene()


func _on_skip_pressed() -> void:
	_go_to_next_scene()


func _go_to_next_scene() -> void:
	if _leaving:
		return
	if next_scene_path == "":
		push_error("[PrologCutscene] next_scene_path belum diisi di Inspector PrologCutscene!")
		return

	_leaving = true
	if skip_button != null:
		skip_button.disabled = true

	if fade_rect != null and fade_out_duration > 0.0:
		fade_rect.visible = true
		var tween: Tween = create_tween()
		tween.tween_property(fade_rect, "color:a", 1.0, fade_out_duration)
		if video_player != null and video_player.is_playing():
			tween.parallel().tween_property(video_player, "volume_db", -40.0, fade_out_duration)
		await tween.finished
		if not is_inside_tree():
			return

	if video_player != null and video_player.is_playing():
		video_player.stop()

	get_tree().change_scene_to_file(next_scene_path)
