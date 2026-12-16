extends CanvasLayer

signal dialogue_ended()

@onready var panel: PanelContainer = $PanelContainer
@onready var name_label: Label = $PanelContainer/MarginContainer/VBoxContainer/name_label
@onready var label: Label = $PanelContainer/MarginContainer/VBoxContainer/dialogue_label
@onready var hotbar := get_node_or_null("../Hotbar")
@export var sfx_dialogue_next: AudioStream
var _dialogue_audio_player: AudioStreamPlayer

var lines: Array[Dictionary] = []
var current_line: int = 0
var is_active: bool = false


func _ready() -> void:
	SanityManager.sanity_depleted.connect(_on_sanity_depleted)
	panel.visible = false
	_dialogue_audio_player = AudioStreamPlayer.new()
	_dialogue_audio_player.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
	add_child(_dialogue_audio_player)

func start_dialogue(new_lines: Array[Dictionary]) -> void:
	if new_lines.is_empty():
		push_warning("Dialogue started with no lines")
		return
	lines = new_lines
	current_line = 0
	is_active = true
	panel.visible = true
	
	if hotbar != null:
		hotbar.visible = false

	
	show_current_line()

func show_current_line() -> void:
	var current_dialogue = lines[current_line]
	
	var speaker = current_dialogue.get("speaker", "")
	var dialogue_text = current_dialogue.get("text", "")
	var raw_audio = current_dialogue.get("audio", null)
	var line_audio: AudioStream = null
	
	if raw_audio is AudioStream:
		line_audio = raw_audio
	elif raw_audio is String and raw_audio != "":
		if ResourceLoader.exists(raw_audio):
			line_audio = load(raw_audio) as AudioStream
		else:
			push_warning("Audio dialog tidak ditemukan: " + raw_audio)
	
	var line_volume: float = float(current_dialogue.get("audio_volume_db", 0.0))
	
	if line_audio == null:
		AudioManager.play_sfx(sfx_dialogue_next, -4.0)
	_play_line_audio(line_audio, line_volume)
	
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
	#hotbar.visible = true
	is_active = false
	panel.visible = false
	if hotbar != null:
		hotbar.visible = true
	_dialogue_audio_player.stop()
	dialogue_ended.emit()

func _on_sanity_depleted() -> void:
	if is_active:
		end_dialogue()

func _play_line_audio(audio: AudioStream, volume_db: float = 0.0) -> void:
	_dialogue_audio_player.stop()
	if audio != null:
		_dialogue_audio_player.stream = audio
		_dialogue_audio_player.volume_db = volume_db
		_dialogue_audio_player.play()
