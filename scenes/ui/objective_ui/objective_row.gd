extends HBoxContainer

@onready var title_label: Label = $title
@onready var progress_label: Label = $progress

func setup(data: ObjectiveData) -> void:
	title_label.text = data.title
	progress_label.text = str(data.current_progress) + "/" + str(data.target_amount)
