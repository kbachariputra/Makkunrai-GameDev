extends CanvasLayer

@onready var bar: ProgressBar = $MarginContainer/VBoxContainer/ProgressBar

@export_group("Animasi & Warna")
@export_range(0.05, 1.0, 0.01) var value_tween_duration: float = 0.28
@export var color_high: Color = Color(0.55, 0.82, 0.78, 1.0)
@export var color_mid: Color = Color(0.86, 0.68, 0.28, 1.0)
@export var color_low: Color = Color(0.78, 0.18, 0.22, 1.0)
@export_range(0.1, 0.9, 0.05) var mid_sanity_threshold: float = 0.6
@export_range(0.05, 0.6, 0.05) var low_sanity_threshold: float = 0.35

@export_group("Feedback Turun Sanity")
@export var enable_hit_shake: bool = true
@export_range(0.0, 12.0, 0.5) var shake_strength_px: float = 5.0
@export_range(0.05, 0.6, 0.01) var shake_duration: float = 0.24
@export var damage_flash_color: Color = Color(1.0, 0.45, 0.45, 1.0)

@export_group("Vignette Kewarasan Rendah")
@export var enable_low_sanity_vignette: bool = true
@export var vignette_color: Color = Color(0.32, 0.02, 0.04, 1.0)
@export_range(0.0, 0.85, 0.05) var vignette_max_alpha: float = 0.52
@export_range(1.0, 6.0, 0.1) var vignette_pulse_speed: float = 2.6

const VIGNETTE_SHADER_CODE := """
shader_type canvas_item;
uniform vec4 vignette_color : source_color = vec4(0.32, 0.02, 0.04, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float softness : hint_range(0.1, 1.5) = 0.65;

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float dist = length(uv * vec2(1.15, 1.0)) * 1.4142;
	float edge = smoothstep(0.45, 0.45 + softness, dist);
	COLOR = vec4(vignette_color.rgb, edge * intensity);
}
"""

var _fill_style: StyleBoxFlat = null
var _value_tween: Tween = null
var _color_tween: Tween = null
var _flash_tween: Tween = null
var _vignette_mat: ShaderMaterial = null
var _vignette_rect: ColorRect = null

var _base_layer_offset: Vector2 = Vector2.ZERO
var _shake_time: float = 0.0
var _pulse_time: float = 0.0
var _last_value: float = 0.0
var _current_ratio: float = 1.0
var _is_initialized: bool = false


func _ready() -> void:
	_base_layer_offset = offset
	if bar == null:
		push_error("[SanityUI] Node ProgressBar tidak ditemukan pada path $MarginContainer/VBoxContainer/ProgressBar.")
		return

	_apply_ignore_mouse_filters()
	_setup_fill_style()
	_setup_vignette()

	if not SanityManager.sanity_changed.is_connected(_on_sanity_changed):
		SanityManager.sanity_changed.connect(_on_sanity_changed)

	_on_sanity_changed(SanityManager.sanity, SanityManager.MAX_SANITY)


func _exit_tree() -> void:
	if has_node("/root/SanityManager") and SanityManager.sanity_changed.is_connected(_on_sanity_changed):
		SanityManager.sanity_changed.disconnect(_on_sanity_changed)
	_kill_tweens()
	offset = _base_layer_offset


func _process(delta: float) -> void:
	if _shake_time > 0.0:
		_shake_time = maxf(_shake_time - delta, 0.0)
		var falloff := _shake_time / maxf(shake_duration, 0.001)
		var amp := shake_strength_px * falloff
		offset = _base_layer_offset + Vector2(randf_range(-amp, amp), randf_range(-amp, amp))
		if _shake_time <= 0.0:
			offset = _base_layer_offset

	if _vignette_mat != null:
		var target_alpha := 0.0
		if _current_ratio <= low_sanity_threshold and low_sanity_threshold > 0.0:
			_pulse_time += delta * vignette_pulse_speed
			var danger_t := clampf((low_sanity_threshold - _current_ratio) / low_sanity_threshold, 0.0, 1.0)
			var pulse := 0.68 + 0.32 * ((sin(_pulse_time) + 1.0) * 0.5)
			target_alpha = danger_t * vignette_max_alpha * pulse
		var current_alpha := float(_vignette_mat.get_shader_parameter("intensity"))
		_vignette_mat.set_shader_parameter("intensity", lerpf(current_alpha, target_alpha, clampf(delta * 5.0, 0.0, 1.0)))


func _on_sanity_changed(value: float, max_value: float) -> void:
	if bar == null:
		return

	var safe_max := maxf(max_value, 1.0)
	var clamped := clampf(value, 0.0, safe_max)
	bar.max_value = safe_max
	_current_ratio = clamped / safe_max
	var target_color := _get_target_color(_current_ratio)

	if not _is_initialized:
		_is_initialized = true
		_last_value = clamped
		bar.value = clamped
		_apply_bar_color_instant(target_color)
		return

	var lost_sanity := clamped < _last_value
	_last_value = clamped

	if _value_tween != null and _value_tween.is_valid():
		_value_tween.kill()
	_value_tween = create_tween()
	_value_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_value_tween.tween_property(bar, "value", clamped, value_tween_duration)

	_tween_bar_color(target_color)

	if lost_sanity:
		_play_hit_feedback()


func _get_target_color(ratio: float) -> Color:
	if ratio <= low_sanity_threshold:
		return color_low
	if ratio <= mid_sanity_threshold:
		var span := maxf(mid_sanity_threshold - low_sanity_threshold, 0.001)
		return color_low.lerp(color_mid, (ratio - low_sanity_threshold) / span)
	var high_span := maxf(1.0 - mid_sanity_threshold, 0.001)
	return color_mid.lerp(color_high, (ratio - mid_sanity_threshold) / high_span)


func _apply_bar_color_instant(color: Color) -> void:
	if _fill_style != null:
		_fill_style.bg_color = color
	else:
		bar.self_modulate = color


func _tween_bar_color(color: Color) -> void:
	if _color_tween != null and _color_tween.is_valid():
		_color_tween.kill()
	_color_tween = create_tween()
	_color_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _fill_style != null:
		_color_tween.tween_property(_fill_style, "bg_color", color, value_tween_duration)
	else:
		_color_tween.tween_property(bar, "self_modulate", color, value_tween_duration)


func _play_hit_feedback() -> void:
	if enable_hit_shake and shake_strength_px > 0.0 and shake_duration > 0.0:
		_shake_time = shake_duration

	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	bar.modulate = damage_flash_color
	_flash_tween = create_tween()
	_flash_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_flash_tween.tween_property(bar, "modulate", Color.WHITE, 0.25)


func _setup_fill_style() -> void:
	var existing_fill := bar.get_theme_stylebox("fill")
	if existing_fill is StyleBoxFlat:
		_fill_style = existing_fill.duplicate() as StyleBoxFlat
		bar.add_theme_stylebox_override("fill", _fill_style)


func _setup_vignette() -> void:
	if not enable_low_sanity_vignette:
		return
	var shader := Shader.new()
	shader.code = VIGNETTE_SHADER_CODE
	_vignette_mat = ShaderMaterial.new()
	_vignette_mat.shader = shader
	_vignette_mat.set_shader_parameter("vignette_color", vignette_color)
	_vignette_mat.set_shader_parameter("intensity", 0.0)

	_vignette_rect = ColorRect.new()
	_vignette_rect.name = "LowSanityVignette"
	_vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette_rect.material = _vignette_mat
	_vignette_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	# Lebihkan 16px di tiap sisi agar tepi layar tidak bocor saat efek shake aktif
	_vignette_rect.offset_left = -16.0
	_vignette_rect.offset_top = -16.0
	_vignette_rect.offset_right = 16.0
	_vignette_rect.offset_bottom = 16.0
	add_child(_vignette_rect)
	move_child(_vignette_rect, 0)


func _apply_ignore_mouse_filters() -> void:
	var margin := get_node_or_null("MarginContainer") as Control
	if margin != null:
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vbox := get_node_or_null("MarginContainer/VBoxContainer") as Control
	if vbox != null:
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _kill_tweens() -> void:
	if _value_tween != null and _value_tween.is_valid():
		_value_tween.kill()
	if _color_tween != null and _color_tween.is_valid():
		_color_tween.kill()
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
