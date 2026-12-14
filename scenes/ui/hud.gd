extends CanvasLayer

@onready var bar: ProgressBar = $MarginContainer/VBoxContainer/ProgressBar

func _ready() -> void:
	SanityManager.sanity_changed.connect(_on_sanity_changed)
	_on_sanity_changed(SanityManager.sanity, SanityManager.MAX_SANITY)

func _on_sanity_changed(value: float, max_value: float) -> void:
	bar.max_value = max_value
	bar.value = value
