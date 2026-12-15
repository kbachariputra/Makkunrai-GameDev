extends VBoxContainer

const ROW_SCENE := preload("res://scenes/ui/objective_ui/objective_row.tscn")

var rows: Dictionary = {}
@onready var desc: Label = $description

func _ready() -> void:
	ObjectiveManager.objectives_loaded.connect(_rebuild)
	ObjectiveManager.objective_started.connect(_add_row)
	ObjectiveManager.objective_progressed.connect(_on_objective_progressed)
	ObjectiveManager.objective_completed.connect(_on_objective_completed)
	
	for objective in ObjectiveManager.get_active_objectives():
		_add_row(objective)

func _add_row(objective: ObjectiveData) -> void:
	if rows.has(objective.id):
		return
	var row = ROW_SCENE.instantiate()
	add_child(row)
	rows[objective.id] = row
	row.setup(objective)
	desc.text = objective.description

func _rebuild() -> void:
	for row in rows.values():
		row.queue_free()
	rows.clear()
	for objective in ObjectiveManager.get_active_objectives():
		_add_row(objective)


func _on_objective_progressed(objective: ObjectiveData) -> void:
	if not rows.has(objective.id):
		return
	var row = rows[objective.id]
	row.setup(objective)

func _on_objective_completed(objective: ObjectiveData) -> void:
	
	if not rows.has(objective.id):
		return
	var row = rows[objective.id]
	row.setup(objective)
