extends Control

const FIRST_STAGE := "res://scenes/levels/stage_1.tscn"

func _on_new_game_button_pressed() -> void:
	ObjectiveManager.reset()
	ScreenFader.changing_scenes(FIRST_STAGE)

func _on_quit_game_button_pressed() -> void:
	get_tree().quit()
