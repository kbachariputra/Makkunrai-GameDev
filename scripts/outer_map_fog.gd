@tool
extends Node2D

@export var bounds_rect: ReferenceRect
@export var fog_rect: ColorRect
@export var outer_padding: float = 520.0


func _ready() -> void:
	_sync_bounds()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		_sync_bounds()


func _sync_bounds() -> void:
	if bounds_rect == null or fog_rect == null:
		return
	var rect: Rect2 = bounds_rect.get_global_rect()
	fog_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fog_rect.global_position = rect.position - Vector2(outer_padding, outer_padding)
	fog_rect.size = rect.size + Vector2(outer_padding * 2.0, outer_padding * 2.0)

	var mat := fog_rect.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("map_min", rect.position)
		mat.set_shader_parameter("map_max", rect.end)
