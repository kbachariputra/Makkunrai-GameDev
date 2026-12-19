extends CanvasLayer

signal dialogue_ended()
signal dialogue_completed()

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

@export_group("UI Polish")
@export_range(0.0, 0.5, 0.01) var panel_fade_duration: float = 0.14
## Kosongkan jika ingin memakai indikator teks otomatis di bawah dialogue_label.
@export var continue_indicator_node: CanvasItem = null
@export var auto_create_indicator: bool = true
@export var continue_indicator_text: String = "[E / Spasi] ▼"
@export var last_line_indicator_text: String = "[E / Spasi] •"
@export var indicator_pulse_speed: float = 4.5
## Contoh isi di Inspector: {"Bale Masapi": Color("#7be0d6"), "Padati": Color("#d9c28a")}
@export var speaker_color_overrides: Dictionary = {}

var _dialogue_audio_player: AudioStreamPlayer
var lines: Array[Dictionary] = []
var current_line: int = 0
var is_active: bool = false

# State animasi per kata & polish
var _word_end_indices: Array[int] = []
var _word_index: int = -1
var _word_timer: float = 0.0
var _is_typing: bool = false
var _is_cutscene_dialogue: bool = false
var _input_block_frame: int = -1
var _hotbar_was_visible: bool = true
var _panel_tween: Tween = null
var _indicator_pulse_time: float = 0.0
var _indicator_ref: CanvasItem = null
var _had_speaker_color_override: bool = false
var _default_speaker_color: Color = Color.WHITE


func _ready() -> void:
	if not SanityManager.sanity_depleted.is_connected(_on_sanity_depleted):
		SanityManager.sanity_depleted.connect(_on_sanity_depleted)

	panel.visible = false
	_apply_ignore_mouse_filters()

	_had_speaker_color_override = name_label.has_theme_color_override("font_color")
	_default_speaker_color = name_label.get_theme_color("font_color")

	_setup_continue_indicator()

	_dialogue_audio_player = AudioStreamPlayer.new()
	_dialogue_audio_player.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
	add_child(_dialogue_audio_player)


func _exit_tree() -> void:
	if has_node("/root/SanityManager") and SanityManager.sanity_depleted.is_connected(_on_sanity_depleted):
		SanityManager.sanity_depleted.disconnect(_on_sanity_depleted)
	_kill_panel_tween()


func _process(delta: float) -> void:
	if _is_typing:
		_word_timer -= delta
		if _word_timer <= 0.0:
			_reveal_next_word()

	if is_active and not _is_typing and _indicator_ref != null and _indicator_ref.visible:
		_indicator_pulse_time += delta * indicator_pulse_speed
		_indicator_ref.modulate.a = lerpf(0.35, 1.0, (sin(_indicator_pulse_time) + 1.0) * 0.5)


func start_dialogue(new_lines: Array[Dictionary]) -> void:
	_begin_dialogue(new_lines, false)


func start_cutscene_dialogue(new_lines: Array[Dictionary]) -> void:
	_begin_dialogue(new_lines, true)


func _begin_dialogue(new_lines: Array[Dictionary], is_cutscene: bool) -> void:
	if new_lines.is_empty():
		push_warning("Cutscene dialogue started with no lines" if is_cutscene else "Dialogue started with no lines")
		return

	var was_active := is_active
	_is_cutscene_dialogue = is_cutscene
	_input_block_frame = Engine.get_process_frames()
	lines = new_lines
	current_line = 0
	is_active = true
	panel.visible = true

	if hotbar != null:
		if not was_active:
			_hotbar_was_visible = hotbar.visible
		hotbar.visible = false

	_kill_panel_tween()
	if not was_active and panel_fade_duration > 0.0:
		panel.modulate.a = 0.0
		_panel_tween = create_tween()
		_panel_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_panel_tween.tween_property(panel, "modulate:a", 1.0, panel_fade_duration)
	else:
		panel.modulate.a = 1.0

	show_current_line()


func _unhandled_input(event: InputEvent) -> void:
	if not is_active:
		return
	if Engine.get_process_frames() == _input_block_frame:
		return
	if event.is_echo():
		return

	if event.is_action_pressed("ui_cancel"):
		var cutscene_playing := has_node("/root/CutsceneManager") and CutsceneManager.is_playing
		# Dialog cutscene tidak boleh dibatalkan lewat Esc, tetap konsumsi event agar Pause Menu tidak muncul
		if not _is_cutscene_dialogue and not cutscene_playing:
			end_dialogue(false)
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("dialogue_advance"):
		next_line()
		get_viewport().set_input_as_handled()


func show_current_line() -> void:
	var current_dialogue: Dictionary = lines[current_line]

	var raw_speaker = current_dialogue.get("speaker", "")
	var speaker: String = "" if raw_speaker == null else str(raw_speaker)
	var raw_text = current_dialogue.get("text", "")
	var dialogue_text: String = "" if raw_text == null else str(raw_text)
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
	_apply_speaker_color(speaker)
	label.text = dialogue_text
	_set_indicator_visible(false)

	_play_line_audio(line_audio, line_volume)

	# Baris dengan audio khusus (seperti mantra Padati) tampil penuh tanpa SFX per kata
	if line_audio != null:
		_finish_typing()
		return

	_start_word_animation(dialogue_text)


func _start_word_animation(text: String) -> void:
	_word_end_indices = _build_word_end_indices(text)
	_word_index = -1
	_word_timer = 0.0

	if _word_end_indices.is_empty():
		_finish_typing()
		return

	_is_typing = true
	label.visible_characters = 0
	_reveal_next_word()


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

	_word_timer = _get_pause_after_word(end_idx)


func _get_pause_after_word(word_end_idx: int) -> float:
	var idx := word_end_idx - 1
	while idx >= 0 and label.text[idx] in ["\"", "'", ")", "]", "”", "’"]:
		idx -= 1
	if idx < 0:
		return word_interval

	var last_char := label.text[idx]
	if last_char in [".", "!", "?"]:
		return punctuation_pause
	elif last_char in [",", ";", ":"]:
		return (word_interval + punctuation_pause) * 0.5
	return word_interval


func _finish_typing() -> void:
	_is_typing = false
	label.visible_characters = -1
	_set_indicator_visible(is_active)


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
		end_dialogue(true)


func end_dialogue(completed: bool = false) -> void:
	if not is_active and not panel.visible:
		return
	_kill_panel_tween()
	_is_cutscene_dialogue = false
	_is_typing = false
	_word_timer = 0.0
	_word_index = -1
	_word_end_indices.clear()
	_input_block_frame = -1
	label.visible_characters = -1
	_set_indicator_visible(false)

	is_active = false
	panel.modulate.a = 1.0
	panel.visible = false
	if hotbar != null:
		hotbar.visible = _hotbar_was_visible
	_dialogue_audio_player.stop()

	if completed:
		dialogue_completed.emit()
	dialogue_ended.emit()


func _on_sanity_depleted() -> void:
	if is_active:
		end_dialogue(false)


func _play_line_audio(audio: AudioStream, volume_db: float = 0.0) -> void:
	_dialogue_audio_player.stop()
	if audio != null:
		_dialogue_audio_player.stream = audio
		_dialogue_audio_player.volume_db = volume_db
		_dialogue_audio_player.play()


func _apply_ignore_mouse_filters() -> void:
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margin := panel.get_node_or_null("MarginContainer") as Control
	if margin != null:
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vbox := panel.get_node_or_null("MarginContainer/VBoxContainer") as Control
	if vbox != null:
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _setup_continue_indicator() -> void:
	if continue_indicator_node != null:
		_indicator_ref = continue_indicator_node
		_indicator_ref.visible = false
		if _indicator_ref is Control:
			(_indicator_ref as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		return

	if not auto_create_indicator:
		return

	var vbox := panel.get_node_or_null("MarginContainer/VBoxContainer") as VBoxContainer
	if vbox == null:
		return

	var ind := Label.new()
	ind.name = "ContinueIndicator"
	ind.text = continue_indicator_text
	ind.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ind.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if label.has_theme_font_override("font"):
		ind.add_theme_font_override("font", label.get_theme_font("font"))
	if label.has_theme_font_size_override("font_size"):
		ind.add_theme_font_size_override("font_size", maxi(label.get_theme_font_size("font_size") - 4, 8))
	ind.add_theme_color_override("font_color", Color("#f2e3b6"))
	ind.modulate = Color(1.0, 1.0, 1.0, 0.9)
	ind.visible = false
	vbox.add_child(ind)
	_indicator_ref = ind


func _set_indicator_visible(show_indicator: bool) -> void:
	if _indicator_ref == null:
		return
	if show_indicator and _indicator_ref is Label:
		var is_last := current_line >= lines.size() - 1
		(_indicator_ref as Label).text = last_line_indicator_text if is_last else continue_indicator_text
	_indicator_ref.visible = show_indicator
	if show_indicator:
		_indicator_pulse_time = PI * 0.5
		_indicator_ref.modulate.a = 1.0


func _apply_speaker_color(speaker: String) -> void:
	if speaker != "" and speaker_color_overrides.has(speaker):
		name_label.add_theme_color_override("font_color", speaker_color_overrides[speaker])
	elif _had_speaker_color_override:
		name_label.add_theme_color_override("font_color", _default_speaker_color)
	else:
		name_label.remove_theme_color_override("font_color")


func _kill_panel_tween() -> void:
	if _panel_tween != null and _panel_tween.is_valid():
		_panel_tween.kill()
	_panel_tween = null
