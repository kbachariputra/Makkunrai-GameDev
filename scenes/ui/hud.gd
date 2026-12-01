extends CanvasLayer

@onready var bar: ProgressBar = $MarginContainer/VBoxContainer/ProgressBar

func _ready() -> void:
	ObjectiveManager.start_objective("talk_to_kucing_hitam")

func set_value(new_value: float) -> void:
	bar.value = new_value
