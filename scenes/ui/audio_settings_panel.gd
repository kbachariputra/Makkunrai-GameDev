extends VBoxContainer

@export var sfx_preview: AudioStream

@onready var _controls: Dictionary = {
	"Master": {
		"slider": $MasterRow/MasterSlider as HSlider,
		"label": $MasterRow/ValueLabel as Label,
	},
	"Music": {
		"slider": $MusicRow/MusicSlider as HSlider,
		"label": $MusicRow/ValueLabel as Label,
	},
	"SFX": {
		"slider": $SfxRow/SfxSlider as HSlider,
		"label": $SfxRow/ValueLabel as Label,
	},
	"Ambience": {
		"slider": $AmbienceRow/AmbienceSlider as HSlider,
		"label": $AmbienceRow/ValueLabel as Label,
	},
}
@onready var reset_button: Button = $ResetButton


func _ready() -> void:
	for bus_name in _controls.keys():
		var slider: HSlider = _controls[bus_name]["slider"]
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value_changed.connect(_on_slider_value_changed.bind(bus_name))
		slider.drag_ended.connect(_on_slider_drag_ended.bind(bus_name))

	reset_button.pressed.connect(_on_reset_pressed)
	visibility_changed.connect(_on_visibility_changed)
	sync_from_audio_manager()


func sync_from_audio_manager() -> void:
	for bus_name in _controls.keys():
		var value := AudioManager.get_bus_volume_linear(bus_name)
		var slider: HSlider = _controls[bus_name]["slider"]
		slider.set_value_no_signal(value)
		_update_value_label(bus_name, value)


func _on_slider_value_changed(value: float, bus_name: String) -> void:
	AudioManager.set_bus_volume_linear(bus_name, value)
	_update_value_label(bus_name, value)


func _on_slider_drag_ended(value_changed: bool, bus_name: String) -> void:
	if not value_changed:
		return
	AudioManager.save_audio_settings()
	if bus_name == "SFX" and sfx_preview != null:
		AudioManager.play_sfx(sfx_preview, -4.0)


func _on_reset_pressed() -> void:
	AudioManager.reset_audio_settings()
	sync_from_audio_manager()
	if sfx_preview != null:
		AudioManager.play_sfx(sfx_preview, -4.0)


func _on_visibility_changed() -> void:
	if not is_inside_tree():
		return
	if is_visible_in_tree():
		sync_from_audio_manager()
	else:
		AudioManager.save_audio_settings()


func _update_value_label(bus_name: String, linear_value: float) -> void:
	var value_label: Label = _controls[bus_name]["label"]
	value_label.text = "%d%%" % roundi(linear_value * 100.0)


func _exit_tree() -> void:
	AudioManager.save_audio_settings()
