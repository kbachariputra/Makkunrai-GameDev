extends CanvasLayer

@onready var bar: ProgressBar = $MarginContainer/VBoxContainer/ProgressBar

func set_value(new_value: float) -> void:
	bar.value = new_value
