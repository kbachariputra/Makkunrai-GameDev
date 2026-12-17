extends Node

@export var bgm_stream: AudioStream
@export var ambience_stream: AudioStream
@export var ambience_volume_db: float = -6.0
@export var fade_duration: float = 1.2


func _ready() -> void:
	AudioManager.play_music(bgm_stream, fade_duration)
	AudioManager.play_ambience(ambience_stream, ambience_volume_db)
