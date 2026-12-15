extends Node

# --- Signals: the UI listens to these, the manager never touches the UI ---
signal objective_started(objective: ObjectiveData)
signal objective_progressed(objective: ObjectiveData)
signal objective_completed(objective: ObjectiveData)
signal objectives_loaded

# Folder where all objective .tres files live
const OBJECTIVES_FOLDER := "res://resources/objectives/"

# All objective templates, looked up by id (loaded once at startup)
var definitions: Dictionary = {}

# Live copies, looked up by id
var active_objectives: Dictionary = {}
var completed_objectives: Dictionary = {}


func _ready() -> void:
	_load_definitions()


# Loads every .tres in the objectives folder and stores it by its id
func _load_definitions() -> void:
	var dir := DirAccess.open(OBJECTIVES_FOLDER)
	if dir == null:
		push_warning("ObjectiveManager: folder not found: " + OBJECTIVES_FOLDER)
		return

	for file_name in dir.get_files():
		# In exported games, files can show up with a .remap suffix
		var clean_name := file_name.trim_suffix(".remap")
		if not clean_name.ends_with(".tres"):
			continue

		var resource := load(OBJECTIVES_FOLDER + clean_name)
		if resource is ObjectiveData:
			definitions[resource.id] = resource


# Start an objective by its id
func start_objective(id: String) -> void:
	if not definitions.has(id):
		push_warning("ObjectiveManager: unknown objective id: " + id)
		return
	if active_objectives.has(id) or completed_objectives.has(id):
		return  # already started or finished

	# Duplicate so we never change the original .tres template
	var objective: ObjectiveData = definitions[id].duplicate()
	objective.current_progress = 0
	objective.status = ObjectiveData.State.ACTIVE

	active_objectives[id] = objective
	objective_started.emit(objective)


# Add progress to an active objective (default +1)
func add_progress(id: String, amount: int = 1) -> void:
	if not active_objectives.has(id):
		push_warning("ObjectiveManager: objective is not active: " + id)
		return

	var objective: ObjectiveData = active_objectives[id]
	objective.current_progress += amount
	objective_progressed.emit(objective)

	if objective.current_progress >= objective.target_amount:
		_complete_objective(id)


# Moves an objective from active to completed
func _complete_objective(id: String) -> void:
	var objective: ObjectiveData = active_objectives[id]
	objective.status = ObjectiveData.State.COMPLETED

	active_objectives.erase(id)
	completed_objectives[id] = objective
	objective_completed.emit(objective)
	if objective.next_objective_id != "":
		start_objective(objective.next_objective_id)


# --- Other scripts can call these to get info on objectives ---

func is_active(id: String) -> bool:
	return active_objectives.has(id)

func is_completed(id: String) -> bool:
	return completed_objectives.has(id)

func get_state() -> Dictionary:
	var state := {}
	for id in active_objectives:
		state[id] = active_objectives[id].current_progress
	return {
		"active": state,
		"completed": completed_objectives.keys(),
	}

func load_state(data: Dictionary) -> void:
	active_objectives.clear()
	completed_objectives.clear()
	
	var active: Dictionary = data.get("active", {})
	for id in active:
		if not definitions.has(id):
			push_warning("ObjectiveManager: unknown objective in save: " + str(id))
			continue
		var objective: ObjectiveData = definitions[id].duplicate()
		objective.current_progress = int(active[id])
		objective.status = ObjectiveData.State.ACTIVE
		active_objectives[id] = objective
	
	for id in data.get("completed", []):
		if not definitions.has(id):
			continue
		var objective: ObjectiveData = definitions[id].duplicate()
		objective.current_progress = objective.target_amount
		objective.status = ObjectiveData.State.COMPLETED
		completed_objectives[id] = objective
	
	objectives_loaded.emit()

# The HUD calls this when it loads, to build its list
func get_active_objectives() -> Array:
	return active_objectives.values()

# Reset the objective manager
func reset() -> void:
	active_objectives.clear()
	completed_objectives.clear()
	objectives_loaded.emit()
