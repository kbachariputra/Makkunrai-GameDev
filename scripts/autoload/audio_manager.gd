extends Node

const SFX_POOL_SIZE := 8
const DEFAULT_FADE_SEC := 1.0

const SETTINGS_PATH := "user://audio_settings.cfg"
const AUDIO_BUSES: Array[String] = ["Master", "Music", "SFX", "Ambience"]

var _default_bus_volumes: Dictionary = {}

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _active_music: AudioStreamPlayer
var _ambience_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_index := 0
var _music_tween: Tween
var _ambience_tween: Tween

func _ready() -> void:
	# Tetap berjalan saat game di-pause (misalnya saat Game Over / menu)
	process_mode = Node.PROCESS_MODE_ALWAYS

	_music_a = _create_player("Music")
	_music_b = _create_player("Music")
	_active_music = _music_a
	_ambience_player = _create_player("Ambience")

	for i in SFX_POOL_SIZE:
		_sfx_pool.append(_create_player("SFX"))
	
	for bus_name in AUDIO_BUSES:
		_default_bus_volumes[bus_name] = get_bus_volume_linear(bus_name)
	load_audio_settings()

	# Hubungkan sinyal global yang aman (tidak terpanggil massal saat load_state)
	if has_node("/root/ObjectiveManager"):
		ObjectiveManager.objective_completed.connect(_on_objective_completed)
	if has_node("/root/InventoryManager"):
		InventoryManager.inventory_full.connect(_on_inventory_full)
		InventoryManager.selected_changed.connect(_on_hotbar_selected)

# --- PENGATURAN VOLUME & EFEK BUS ---
func get_bus_volume_linear(bus_name: String) -> float:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1 or AudioServer.is_bus_mute(idx):
		return 0.0
	return clampf(db_to_linear(AudioServer.get_bus_volume_db(idx)), 0.0, 1.0)


func save_audio_settings() -> void:
	var config := ConfigFile.new()
	for bus_name in AUDIO_BUSES:
		config.set_value("audio", bus_name, get_bus_volume_linear(bus_name))
	var err := config.save(SETTINGS_PATH)
	if err != OK:
		push_warning("Gagal menyimpan pengaturan audio: %s" % error_string(err))


func load_audio_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	for bus_name in AUDIO_BUSES:
		var fallback: float = float(_default_bus_volumes.get(bus_name, 1.0))
		var value: float = float(config.get_value("audio", bus_name, fallback))
		set_bus_volume_linear(bus_name, value)


func reset_audio_settings() -> void:
	for bus_name in AUDIO_BUSES:
		var default_val: float = float(_default_bus_volumes.get(bus_name, 1.0))
		set_bus_volume_linear(bus_name, default_val)
	save_audio_settings()

func _create_player(bus_name: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus_name if AudioServer.get_bus_index(bus_name) != -1 else "Master"
	add_child(player)
	return player


# --- MUSIK & AMBIENCE ---

func play_music(stream: AudioStream, fade_duration: float = DEFAULT_FADE_SEC) -> void:
	if stream == null:
		stop_music(fade_duration)
		return
	if _active_music.playing and _active_music.stream == stream:
		if _music_tween and _music_tween.is_valid():
			_music_tween.kill()
		var other_player := _music_b if _active_music == _music_a else _music_a
		if other_player.playing:
			other_player.stop()
		_active_music.volume_db = 0.0
		return

	var next_player := _music_b if _active_music == _music_a else _music_a
	var prev_player := _active_music
	_active_music = next_player

	next_player.stream = stream
	next_player.volume_db = -40.0
	next_player.play()

	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()

	_music_tween = create_tween().set_parallel(true)
	_music_tween.tween_property(next_player, "volume_db", 0.0, fade_duration)
	if prev_player.playing:
		_music_tween.tween_property(prev_player, "volume_db", -40.0, fade_duration)
		_music_tween.chain().tween_callback(prev_player.stop)

func stop_music(fade_duration: float = DEFAULT_FADE_SEC) -> void:
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()

	var playing_players: Array[AudioStreamPlayer] = []
	if _music_a.playing:
		playing_players.append(_music_a)
	if _music_b.playing:
		playing_players.append(_music_b)
	if playing_players.is_empty():
		return

	if fade_duration <= 0.0:
		for player in playing_players:
			player.stop()
		return

	_music_tween = create_tween().set_parallel(true)
	for player in playing_players:
		_music_tween.tween_property(player, "volume_db", -40.0, fade_duration)
	_music_tween.chain().tween_callback(func() -> void:
		for player in playing_players:
			if is_instance_valid(player):
				player.stop()
	)


func play_ambience(stream: AudioStream, volume_db: float = 0.0) -> void:
	if _ambience_tween and _ambience_tween.is_valid():
		_ambience_tween.kill()
	if stream == null:
		_ambience_player.stop()
		return
	if _ambience_player.playing and _ambience_player.stream == stream:
		_ambience_player.volume_db = volume_db
		return
	_ambience_player.stream = stream
	_ambience_player.volume_db = volume_db
	_ambience_player.play()


func stop_ambience(fade_duration: float = DEFAULT_FADE_SEC) -> void:
	if _ambience_tween and _ambience_tween.is_valid():
		_ambience_tween.kill()
	if not _ambience_player.playing:
		return
	if fade_duration <= 0.0:
		_ambience_player.stop()
		return

	_ambience_tween = create_tween()
	_ambience_tween.tween_property(_ambience_player, "volume_db", -40.0, fade_duration)
	_ambience_tween.tween_callback(_ambience_player.stop)


func fade_out_music_and_ambience(fade_duration: float = DEFAULT_FADE_SEC) -> void:
	stop_music(fade_duration)
	stop_ambience(fade_duration)


func cut_all_for_horror_beat() -> void:
	# Memotong musik & ambience seketika sebelum kemunculan Bombo
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	if _ambience_tween and _ambience_tween.is_valid():
		_ambience_tween.kill()
	_music_a.stop()
	_music_b.stop()
	_ambience_player.stop()

# --- SFX ONE-SHOT ---

func play_sfx(stream: AudioStream, volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	if stream == null:
		return
	var player := _sfx_pool[_sfx_index]
	_sfx_index = (_sfx_index + 1) % SFX_POOL_SIZE
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	player.play()


# --- PENGATURAN VOLUME & EFEK BUS ---

func set_bus_volume_linear(bus_name: String, linear_value: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(clampf(linear_value, 0.0001, 1.0)))
	AudioServer.set_bus_mute(idx, linear_value <= 0.0001)


func set_bus_effect_enabled(bus_name: String, effect_index: int, enabled: bool) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx != -1 and effect_index < AudioServer.get_bus_effect_count(idx):
		AudioServer.set_bus_effect_enabled(idx, effect_index, enabled)


# --- HANDLER SINYAL GLOBAL ---

func _get_sfx(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		return load(path)
	return null


func _on_objective_completed(_objective: ObjectiveData) -> void:
	play_sfx(_get_sfx("res://assets/audio/sfx/ui/sfx_quest_complete.wav"))


func _on_inventory_full(_item_id: String) -> void:
	play_sfx(_get_sfx("res://assets/audio/sfx/ui/sfx_inventory_full.wav"))


func _on_hotbar_selected(_index: int) -> void:
	play_sfx(_get_sfx("res://assets/audio/sfx/ui/sfx_hotbar_tick.wav"), -6.0)
