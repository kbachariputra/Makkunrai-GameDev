extends CanvasLayer

signal dialogue_ended()

@onready var panel: PanelContainer = $PanelContainer
@onready var name_label: Label = $PanelContainer/MarginContainer/VBoxContainer/name_label
@onready var label: Label = $PanelContainer/MarginContainer/VBoxContainer/dialogue_label
@onready var hotbar := get_node_or_null("../Hotbar")

@export var sfx_dialogue_next: AudioStream

@export_group("Word Animation")
@export var sfx_dialogue_word: AudioStream
@export var word_sfx_volume_db: float = -8.0
@export var word_interval: float = 0.12
@export var punctuation_pause: float = 0.24
@export var word_pitch_min: float = 0.94
@export var word_pitch_max: float = 1.06

var _dialogue_audio_player: AudioStreamPlayer
var lines: Array[Dictionary] = []
var current_line: int = 0
var is_active: bool = false

# State animasi per kata
var _word_end_indices: Array[int] = []
var _word_index: int = -1
var _word_timer: float = 0.0
var _is_typing: bool = false
var _handles_own_input: bool = false
var _input_block_frame: int = -1

func _ready() -> void:
	SanityManager.sanity_depleted.connect(_on_sanity_depleted)
	panel.visible = false
	_dialogue_audio_player = AudioStreamPlayer.new()
	_dialogue_audio_player.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
	add_child(_dialogue_audio_player)

func _process(delta: float) -> void:
	if not _is_typing:
		return

	_word_timer -= delta
	if _word_timer <= 0.0:
		_reveal_next_word()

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

func start_cutscene_dialogue(new_lines: Array[Dictionary]) -> void:
	if new_lines.is_empty():
		push_warning("Cutscene dialogue started with no lines")
		return
	_handles_own_input = true
	_input_block_frame = Engine.get_process_frames()
	start_dialogue(new_lines)

func _unhandled_input(event: InputEvent) -> void:
	if not is_active or not _handles_own_input:
		return
	if Engine.get_process_frames() == _input_block_frame:
		return
	if event.is_echo():
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		next_line()
		get_viewport().set_input_as_handled()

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
	
	name_label.text = speaker
	name_label.visible = speaker != ""
	label.text = dialogue_text
	
	_play_line_audio(line_audio, line_volume)
	
	# Baris dengan audio khusus (seperti mantra Padati) tampil penuh tanpa SFX per kata
	if line_audio != null:
		_finish_typing()
		return

	_start_word_animation(dialogue_text)
	
	#if line_audio == null:
		#AudioManager.play_sfx(sfx_dialogue_next, -4.0)
	#_play_line_audio(line_audio, line_volume)

func _start_word_animation(text: String) -> void:
	_word_end_indices = _build_word_end_indices(text)
	_word_index = -1
	_word_timer = 0.0

	if _word_end_indices.is_empty():
		_finish_typing()
		return

	_is_typing = true
	label.visible_characters = 0
	_reveal_next_word() # Munculkan kata pertama seketika tanpa jeda kosong

func _build_word_end_indices(text: String) -> Array[int]:
	var indices: Array[int] = []
	var in_word := false

	for i in text.length():
		var ch := text[i]
		var is_space := (ch == " " or ch == "\n" or ch == "\t" or ch == "\r")
		if not is_space:
			in_word = true
		elif in_word:
			indices.append(i)
			in_word = false

	if in_word:
		indices.append(text.length())

	return indices

func _reveal_next_word() -> void:
	_word_index += 1
	var end_idx := _word_end_indices[_word_index]
	label.visible_characters = end_idx

	if sfx_dialogue_word != null:
		var random_pitch := randf_range(word_pitch_min, word_pitch_max)
		AudioManager.play_sfx(sfx_dialogue_word, word_sfx_volume_db, random_pitch)

	if _word_index >= _word_end_indices.size() - 1:
		_finish_typing()
		return

	# Beri jeda lebih panjang saat kata berakhir tanda baca
	var last_char := label.text[end_idx - 1]
	if last_char in [".", "!", "?"]:
		_word_timer = punctuation_pause
	elif last_char in [",", ";", ":"]:
		_word_timer = (word_interval + punctuation_pause) * 0.5
	else:
		_word_timer = word_interval

func _finish_typing() -> void:
	_is_typing = false
	label.visible_characters = -1

func next_line() -> void:
	# Jika animasi belum selesai, tampilkan semua teks dulu sebelum pindah baris
	if _is_typing:
		_finish_typing()
		return

	if sfx_dialogue_next != null:
		AudioManager.play_sfx(sfx_dialogue_next, -4.0)
	
	current_line += 1
	if current_line < lines.size():
		show_current_line()
	else:
		end_dialogue()

func end_dialogue() -> void:
	_handles_own_input = false
	#hotbar.visible = true
	_finish_typing()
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
