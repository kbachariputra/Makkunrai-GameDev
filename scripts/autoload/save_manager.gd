extends Node

signal saves_changed

const MAX_SLOTS := 5
const SAVE_DIR := "user://saves"
const SAVE_VERSION := 1

const STAGE_LABELS: Dictionary = {
	"res://scenes/maps/rumah.tscn": "Rumah",
	"res://scenes/maps/desa.tscn": "Desa",
	"res://scenes/maps/mata_air_tilanga.tscn": "Mata Air Tilanga",
}

var active_slot: int = 0
var _pending_load_pos: Variant = null


func is_valid_slot(slot: int) -> bool:
	return slot >= 1 and slot <= MAX_SLOTS


func slot_path(slot: int) -> String:
	return SAVE_DIR.path_join("slot_%d.json" % slot)


func has_save(slot: int) -> bool:
	return is_valid_slot(slot) and FileAccess.file_exists(slot_path(slot))


func has_any_save() -> bool:
	for slot in range(1, MAX_SLOTS + 1):
		if has_save(slot):
			return true
	return false


func can_save_now() -> bool:
	var scene := get_tree().current_scene
	if scene == null or scene.scene_file_path == "":
		return false
	if get_tree().get_first_node_in_group("player") == null:
		return false
	if PlayerLock.is_locked() or ScreenFader.is_changing:
		return false
	if SanityManager.sanity <= 0.0:
		return false
	return true


func save_slot(slot: int) -> bool:
	if not is_valid_slot(slot):
		push_warning("SaveManager: nomor slot tidak valid: %d" % slot)
		return false
	if not can_save_now():
		push_warning("SaveManager: tidak bisa menyimpan pada kondisi saat ini.")
		return false

	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		push_warning("SaveManager: node group 'player' tidak ditemukan.")
		return false

	var now := Time.get_datetime_dict_from_system()
	var saved_at := "%04d-%02d-%02d %02d:%02d" % [
		now["year"], now["month"], now["day"], now["hour"], now["minute"]
	]
	var scene_path := get_tree().current_scene.scene_file_path
	var data := {
		"version": SAVE_VERSION,
		"slot": slot,
		"saved_at": saved_at,
		"stage": scene_path,
		"stage_label": _get_stage_label(scene_path),
		"position": [player.global_position.x, player.global_position.y],
		"sanity": SanityManager.get_state(),
		"objective_title": _get_active_objective_title(),
		"inventory": InventoryManager.get_state(),
		"objective": ObjectiveManager.get_state(),
		"world": WorldState.get_state(),
		"checkpoint": CheckpointManager.get_state(),
	}

	if not _write_json_atomic(slot_path(slot), data):
		return false

	active_slot = slot
	saves_changed.emit()
	return true


func read_slot_data(slot: int) -> Dictionary:
	if not has_save(slot):
		return {}
	var file := FileAccess.open(slot_path(slot), FileAccess.READ)
	if file == null:
		push_warning("SaveManager: gagal membaca slot %d: %s" % [slot, error_string(FileAccess.get_open_error())])
		return {}
	var text := file.get_as_text()
	file.close()

	var json := JSON.new()
	var parse_err := json.parse(text)
	if parse_err != OK or not (json.data is Dictionary):
		push_warning("SaveManager: file save slot %d rusak (baris %d): %s" % [slot, json.get_error_line(), json.get_error_message()])
		return {}
	return json.data


func get_slot_summary(slot: int) -> Dictionary:
	var data := read_slot_data(slot)
	if data.is_empty():
		return {"slot": slot, "exists": false}

	return {
		"slot": slot,
		"exists": true,
		"stage": str(data.get("stage", "")),
		"stage_label": str(data.get("stage_label", _get_stage_label(str(data.get("stage", ""))))),
		"saved_at": str(data.get("saved_at", "")),
		"sanity": float(data.get("sanity", SanityManager.MAX_SANITY)),
		"objective_title": str(data.get("objective_title", "-")),
	}


func get_all_slot_summaries() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for slot in range(1, MAX_SLOTS + 1):
		list.append(get_slot_summary(slot))
	return list


func load_slot(slot: int) -> bool:
	if not is_valid_slot(slot) or ScreenFader.is_changing:
		return false

	var data := read_slot_data(slot)
	if data.is_empty():
		return false

	var stage_path := str(data.get("stage", ""))
	if stage_path == "" or not ResourceLoader.exists(stage_path):
		push_warning("SaveManager: scene pada slot %d tidak ditemukan: %s" % [slot, stage_path])
		return false

	var pos_arr = data.get("position", [])
	if not (pos_arr is Array and pos_arr.size() >= 2):
		push_warning("SaveManager: data posisi pada slot %d tidak valid." % slot)
		return false

	var target_pos := Vector2(float(pos_arr[0]), float(pos_arr[1]))
	var saved_sanity := float(data.get("sanity", SanityManager.MAX_SANITY))
	var saved_inv: Dictionary = data.get("inventory", {}) if data.get("inventory") is Dictionary else {}
	var saved_obj: Dictionary = data.get("objective", {}) if data.get("objective") is Dictionary else {}
	var saved_world: Dictionary = data.get("world", {}) if data.get("world") is Dictionary else {}
	var saved_cp: Dictionary = data.get("checkpoint", {}) if data.get("checkpoint") is Dictionary else {}

	ScreenFader.changing_scenes(stage_path, func() -> void:
		get_tree().paused = false
		PlayerLock.reset()
		MapRouter.next_spawn_id = ""
		InventoryManager.load_state(saved_inv)
		ObjectiveManager.load_state(saved_obj)
		WorldState.load_state(saved_world)
		CheckpointManager.load_state(saved_cp)
		SanityManager.load_state(saved_sanity)
		active_slot = slot
		_pending_load_pos = target_pos
	)
	return true


func delete_slot(slot: int) -> bool:
	if not has_save(slot):
		return false
	var err := DirAccess.remove_absolute(slot_path(slot))
	if err != OK:
		push_warning("SaveManager: gagal menghapus slot %d: %s" % [slot, error_string(err)])
		return false
	if active_slot == slot:
		active_slot = 0
	saves_changed.emit()
	return true


func take_load_position() -> Variant:
	if _pending_load_pos == null:
		return null
	var pos: Vector2 = _pending_load_pos
	_pending_load_pos = null
	return pos


func clear_session() -> void:
	active_slot = 0
	_pending_load_pos = null


func _get_stage_label(scene_path: String) -> String:
	if STAGE_LABELS.has(scene_path):
		return str(STAGE_LABELS[scene_path])
	return scene_path.get_file().get_basename().replace("_", " ").capitalize()


func _get_active_objective_title() -> String:
	var actives := ObjectiveManager.get_active_objectives()
	if actives.is_empty():
		return "-"
	return str(actives[0].title)


func _write_json_atomic(path: String, data: Dictionary) -> bool:
	var dir_err := DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
		push_warning("SaveManager: gagal membuat folder save: %s" % error_string(dir_err))
		return false

	var tmp_path := path + ".tmp"
	var bak_path := path + ".bak"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_warning("SaveManager: gagal membuka file tmp: %s" % error_string(FileAccess.get_open_error()))
		return false

	file.store_string(JSON.stringify(data, "\t"))
	file.flush()
	file.close()

	var has_existing := FileAccess.file_exists(path)
	if has_existing:
		if FileAccess.file_exists(bak_path):
			DirAccess.remove_absolute(bak_path)
		var bak_err := DirAccess.rename_absolute(path, bak_path)
		if bak_err != OK:
			push_warning("SaveManager: gagal membuat backup sementara: %s" % error_string(bak_err))
			DirAccess.remove_absolute(tmp_path)
			return false

	var rename_err := DirAccess.rename_absolute(tmp_path, path)
	if rename_err != OK:
		push_warning("SaveManager: gagal menyimpan file final: %s" % error_string(rename_err))
		if has_existing and FileAccess.file_exists(bak_path):
			DirAccess.rename_absolute(bak_path, path)
		DirAccess.remove_absolute(tmp_path)
		return false

	if has_existing and FileAccess.file_exists(bak_path):
		DirAccess.remove_absolute(bak_path)
	return true
