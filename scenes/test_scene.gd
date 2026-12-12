extends Node2D

@onready var skill_check = $skill_check_ui
@onready var skill2 = $skill_check_ui2

func _ready() -> void:
	skill_check.check_resolved.connect(func(ok): print("check: ", ok))
	skill_check.finished.connect(func(ok): print("FINISHED: ", ok, " locked: ", PlayerLock.is_locked()))
	skill_check.start()
	print("Locked at start: ", PlayerLock.is_locked())

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		skill_check.queue_free()
		await get_tree().process_frame
		print("after free, counter: ", PlayerLock.counter)
		skill2.start()
	
	if event.is_action_pressed("ui_focus_next"):
		get_tree().change_scene_to_file("res://scenes/test_empty.tscn")
