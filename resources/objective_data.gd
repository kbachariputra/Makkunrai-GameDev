extends Resource

class_name ObjectiveData

enum State {INACTIVE, ACTIVE, COMPLETED}

@export var id: String = "example_id"
@export var title: String = "example_title"
@export var description: String = "This is an example of a description for an objective"
@export var target_amount: int = 1
@export var current_progress: int = 0
@export var status: State = State.INACTIVE
@export var next_objective_id := ""
