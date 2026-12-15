extends CanvasLayer

signal dialogue_ended()

@onready var panel: PanelContainer = $PanelContainer
@onready var name_label: Label = $PanelContainer/MarginContainer/VBoxContainer/name_label
@onready var label: Label = $PanelContainer/MarginContainer/VBoxContainer/dialogue_label

var lines: Array[Dictionary] = []
var current_line: int = 0
var is_active: bool = false

func _ready() -> void:
	SanityManager.sanity_depleted.connect(_on_sanity_depleted)
	panel.visible = false

func start_dialogue(new_lines: Array[Dictionary]) -> void:
	if new_lines.is_empty():
		push_warning("Dialogue started with no lines")
		return
	lines = new_lines
	current_line = 0
	is_active = true
	panel.visible = true
	show_current_line()

func show_current_line() -> void:
	var current_dialogue = lines[current_line]
	
	var speaker = current_dialogue.get("speaker", "")
	var dialogue_text = current_dialogue.get("text", "")
	
	name_label.text = speaker
	name_label.visible = speaker != ""
	label.text = dialogue_text


func next_line() -> void:
	current_line += 1
	if current_line < lines.size():
		show_current_line()
	else:
		end_dialogue()

func end_dialogue() -> void:
	is_active = false
	panel.visible = false
	dialogue_ended.emit()

func _on_sanity_depleted() -> void:
	if is_active:
		end_dialogue()
