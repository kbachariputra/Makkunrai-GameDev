extends CanvasLayer

@onready var bar: ProgressBar = $MarginContainer/VBoxContainer/ProgressBar

func _ready() -> void:
	ObjectiveManager.start_objective("go_to_the_village")

func set_value(new_value: float) -> void:
	bar.value = new_value
