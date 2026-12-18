extends CanvasLayer

const FADE_TIME := 0.6

@onready var fade_rect: ColorRect = $fade_rectangle

var is_changing = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	fade_rect.modulate.a = 0.0
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

func changing_scenes(path: String, before_swap: Callable = Callable()) -> void:
	if is_changing:
		return
	
	if path == "" or not ResourceLoader.exists(path):
		push_warning("ScreenFader: path scene tidak valid: " + path)
		return
	
	is_changing = true
	PlayerLock.lock()
	fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	
#	fade to black
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(fade_rect, "modulate:a", 1.0, FADE_TIME)
	await tween.finished
	
	# ubah state save/checkpoint saat layar sudah gelap penuh
	if before_swap.is_valid():
		before_swap.call()

	# jaga agar lock ScreenFader tetap aktif selama perpindahan & fade-in
	# walaupun before_swap memanggil PlayerLock.reset()
	if not PlayerLock.is_locked():
		PlayerLock.lock()
	
#	swapping scenes
	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		push_warning("ScreenFader: could not load scene: " + path)
	else:
		await get_tree().process_frame
	
#	fade back in
	tween = create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(fade_rect, "modulate:a", 0.0, FADE_TIME)
	await tween.finished
	
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	PlayerLock.unlock()
	is_changing = false
	
