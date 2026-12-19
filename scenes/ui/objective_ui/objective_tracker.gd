extends PanelContainer

const ROW_SCENE := preload("res://scenes/ui/objective_ui/objective_row.tscn")

var rows: Dictionary = {}

@onready var vbox: VBoxContainer = $VBoxContainer
@onready var title_label: Label = $VBoxContainer/TitleLabel
@onready var sub_label: Label = get_node_or_null("VBoxContainer/SubObjectiveLabel")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if vbox != null:
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if title_label != null:
		title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if sub_label != null:
		# Baris sub-objective dibuat dinamis lewat objective_row.tscn
		sub_label.visible = false
		sub_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	if not ObjectiveManager.objectives_loaded.is_connected(_rebuild):
		ObjectiveManager.objectives_loaded.connect(_rebuild)
	if not ObjectiveManager.objective_started.is_connected(_add_row):
		ObjectiveManager.objective_started.connect(_add_row)
	if not ObjectiveManager.objective_progressed.is_connected(_on_objective_progressed):
		ObjectiveManager.objective_progressed.connect(_on_objective_progressed)
	if not ObjectiveManager.objective_completed.is_connected(_on_objective_completed):
		ObjectiveManager.objective_completed.connect(_on_objective_completed)

	_rebuild()


func _exit_tree() -> void:
	if not has_node("/root/ObjectiveManager"):
		return
	if ObjectiveManager.objectives_loaded.is_connected(_rebuild):
		ObjectiveManager.objectives_loaded.disconnect(_rebuild)
	if ObjectiveManager.objective_started.is_connected(_add_row):
		ObjectiveManager.objective_started.disconnect(_add_row)
	if ObjectiveManager.objective_progressed.is_connected(_on_objective_progressed):
		ObjectiveManager.objective_progressed.disconnect(_on_objective_progressed)
	if ObjectiveManager.objective_completed.is_connected(_on_objective_completed):
		ObjectiveManager.objective_completed.disconnect(_on_objective_completed)


func _add_row(objective: ObjectiveData) -> void:
	if objective == null or rows.has(objective.id):
		return
	var row := ROW_SCENE.instantiate()
	vbox.add_child(row)
	rows[objective.id] = row
	row.setup(objective)
	_refresh_header_and_visibility(objective)


func _rebuild() -> void:
	for row in rows.values():
		if is_instance_valid(row):
			row.queue_free()
	rows.clear()

	for objective in ObjectiveManager.get_active_objectives():
		if objective == null or rows.has(objective.id):
			continue
		var row := ROW_SCENE.instantiate()
		vbox.add_child(row)
		rows[objective.id] = row
		row.setup(objective)

	_refresh_header_and_visibility()


func _on_objective_progressed(objective: ObjectiveData) -> void:
	if objective == null or not rows.has(objective.id):
		return
	rows[objective.id].setup(objective)
	_refresh_header_and_visibility()


func _on_objective_completed(objective: ObjectiveData) -> void:
	if objective == null or not rows.has(objective.id):
		return
	rows[objective.id].setup(objective)
	_refresh_header_and_visibility()


func _refresh_header_and_visibility(fallback_objective: ObjectiveData = null) -> void:
	var active_objectives := ObjectiveManager.get_active_objectives()
	visible = not rows.is_empty() or not active_objectives.is_empty()
	if not visible or title_label == null:
		return

	# Ambil deskripsi dari objective aktif pertama yang belum selesai
	var header_text := ""
	for obj in active_objectives:
		if obj != null and not ObjectiveManager.is_completed(obj.id):
			header_text = obj.description
			break

	if header_text == "" and not active_objectives.is_empty() and active_objectives[0] != null:
		header_text = active_objectives[0].description
	if header_text == "" and fallback_objective != null:
		header_text = fallback_objective.description

	title_label.text = header_text
	title_label.visible = header_text != ""
