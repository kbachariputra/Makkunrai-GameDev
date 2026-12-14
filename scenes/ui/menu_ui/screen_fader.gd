extends CanvasLayer

const FADE_TIME := 0.6

@onready var fade_rect: ColorRect = $fade_rectangle

var is_changing = false

func _ready() -> void:
	fade_rect.modulate.a = 0.0
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

func changing_scenes(path: String) -> void:
	if is_changing:
		return
	is_changing = true
	PlayerLock.lock()
	fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	
#	fade to black
	var tween := create_tween()
	tween.tween_property(fade_rect, "modulate:a", 1.0, FADE_TIME)
	await tween.finished
	
#	swapping scenes
	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		push_warning("ScreenFader: could not load scene: " + path)
	else:
		await get_tree().process_frame
	
#	fade back in
	tween = create_tween()
	tween.tween_property(fade_rect, "modulate:a", 0.0, FADE_TIME)
	await tween.finished
	
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	PlayerLock.unlock()
	is_changing = false
	
