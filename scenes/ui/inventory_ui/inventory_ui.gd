extends CanvasLayer

signal item_submitted
signal submission_cancelled

const SLOT_SCENE := preload("res://scenes/ui/inventory_ui/slot_ui.tscn")
const COLUMNS: int = 4
const ROWS: int = 4

@onready var control_root: Control = $Control
@onready var panel: PanelContainer = $Control/PanelContainer
@onready var grid: GridContainer = $Control/PanelContainer/GridContainer

@export_group("Data & Nama Item")
## Folder resource item untuk membaca nama item secara otomatis (rekursif).
@export var item_resource_dir: String = "res://resources/items"
## Override manual jika ada item_id yang namanya ingin ditentukan sendiri, contoh: {"KA1": "Daging Ayam"}
@export var item_display_names: Dictionary = {}

@export_group("Label & Petunjuk UI")
@export var browse_hint_text: String = "[WASD / Panah] Pilih Slot  •  [B / Esc] Tutup"
@export var submission_hint_text: String = "[WASD / Panah] Pilih  •  [Spasi / Enter] Serahkan  •  [Esc / B] Batal"
@export var overlay_bg_color: Color = Color(0.05, 0.07, 0.09, 0.92)
@export var overlay_border_color: Color = Color(0.72, 0.61, 0.4, 0.72)

var slot_uis: Array = []

var current_selection: int = 0
var submission_mode: bool = false
var required_item_id: String = ""

var holds_locks := false

var _auto_item_names: Dictionary = {}
var _layout_vbox: VBoxContainer = null
var _banner_panel: PanelContainer = null
var _banner_label: Label = null
var _hint_panel: PanelContainer = null
var _selected_label: Label = null
var _feedback_label: Label = null
var _hint_label: Label = null
var _feedback_timer: float = 0.0


func _ready() -> void:
	_load_item_names_from_dir(item_resource_dir)

	var original_panel_size := Vector2.ZERO
	if panel != null:
		original_panel_size = panel.size

	# Susun layout VBox sebelum membuat slot_ui agar slot tidak ikut di-reparent
	_setup_overlay_panels()

	for i in InventoryManager.SLOT_COUNT:
		var slot_ui = SLOT_SCENE.instantiate()
		grid.add_child(slot_ui)
		slot_uis.append(slot_ui)

	if not InventoryManager.inventory_changed.is_connected(_refresh_slot):
		InventoryManager.inventory_changed.connect(_refresh_slot)

	for i in slot_uis.size():
		_refresh_slot(i)

	if panel != null and not panel.resized.is_connected(_sync_overlay_widths):
		panel.resized.connect(_sync_overlay_widths)

	_update_selection()
	_update_info_ui()
	call_deferred("_finalize_layout", original_panel_size)
	visible = false


func _process(delta: float) -> void:
	if _feedback_timer > 0.0:
		_feedback_timer -= delta
		if _feedback_timer <= 0.0 and _feedback_label != null:
			_feedback_label.text = ""
			_feedback_label.visible = false


func _refresh_slot(index: int) -> void:
	if index < 0 or index >= slot_uis.size():
		return
	slot_uis[index].set_slot(InventoryManager.get_slot(index))
	if visible and index == current_selection:
		_update_info_ui()


func _update_selection() -> void:
	for i in slot_uis.size():
		slot_uis[i].set_selected(i == current_selection)
	_update_info_ui()


func _can_open_inventory() -> bool:
	if PlayerLock.is_locked():
		return false
	if has_node("/root/CutsceneManager") and CutsceneManager.is_playing:
		return false
	var dialogue_box := get_tree().get_first_node_in_group("dialogue_ui")
	if dialogue_box != null and bool(dialogue_box.get("is_active")):
		return false
	return true


func _is_key_pressed(event: InputEvent, keycode: Key) -> bool:
	return event is InputEventKey and event.pressed and not event.echo and event.keycode == keycode


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return

	# Prioritas Esc: batalkan submission atau tutup tas dulu sebelum PauseMenu
	if visible and event.is_action_pressed("ui_cancel"):
		if submission_mode:
			_close_submission()
			submission_cancelled.emit()
		else:
			_set_open(false)
		get_viewport().set_input_as_handled()
		return

	# Toggle inventory (action: toggle_inventory, default: B)
	if event.is_action_pressed("toggle_inventory"):
		if submission_mode:
			_close_submission()
			submission_cancelled.emit()
			get_viewport().set_input_as_handled()
			return
		if not visible and not _can_open_inventory():
			return
		_set_open(not visible)
		get_viewport().set_input_as_handled()
		return

	if not visible:
		return

	# Navigasi slot mendukung Arrow Keys / D-pad (ui_*) dan WASD
	if event.is_action_pressed("ui_up") or _is_key_pressed(event, KEY_W):
		move_selection(-1, 0)
	elif event.is_action_pressed("ui_down") or _is_key_pressed(event, KEY_S):
		move_selection(1, 0)
	elif event.is_action_pressed("ui_left") or _is_key_pressed(event, KEY_A):
		move_selection(0, -1)
	elif event.is_action_pressed("ui_right") or _is_key_pressed(event, KEY_D):
		move_selection(0, 1)
	# Spasi (eksplisit) + ui_accept (Enter / Spasi / gamepad) untuk menyerahkan item
	elif event.is_action_pressed("ui_accept") or _is_key_pressed(event, KEY_SPACE):
		if submission_mode:
			submit_selected_item()
		else:
			return
	else:
		return

	get_viewport().set_input_as_handled()


func move_selection(row_change: int, column_change: int) -> void:
	var row: int = floori(float(current_selection) / float(COLUMNS))
	var column: int = current_selection % COLUMNS

	row += row_change
	column += column_change

	if row < 0 or row >= ROWS:
		return
	if column < 0 or column >= COLUMNS:
		return

	current_selection = row * COLUMNS + column
	_update_selection()


func open_for_submission(item_id: String) -> void:
	submission_mode = true
	required_item_id = item_id
	current_selection = 0
	_clear_feedback()
	_set_open(true)
	_update_selection()


func submit_selected_item() -> void:
	if not submission_mode or required_item_id == "":
		return

	var selected_slot: Slot = InventoryManager.get_slot(current_selection)

	if selected_slot == null or selected_slot.is_empty():
		_show_feedback("Slot kosong. Pilih item yang dibutuhkan.", Color(0.95, 0.72, 0.35))
		return

	if selected_slot.item_id != required_item_id:
		_show_feedback(
			"Item tidak sesuai! Dibutuhkan: %s" % _get_item_display_name(required_item_id),
			Color(0.95, 0.45, 0.45)
		)
		return

	var success := InventoryManager.remove_item(required_item_id, 1)

	if success:
		_clear_feedback()
		_close_submission()
		item_submitted.emit()
	else:
		_clear_feedback()
		_close_submission()
		submission_cancelled.emit()


func _close_submission() -> void:
	submission_mode = false
	required_item_id = ""
	_clear_feedback()
	_set_open(false)


func _set_open(open: bool) -> void:
	visible = open
	var hotbar := get_node_or_null("../Hotbar")
	if hotbar != null:
		hotbar.visible = not open
	if open:
		_clear_feedback()
		_update_info_ui()
		call_deferred("_sync_overlay_widths")
	if open and not holds_locks:
		PlayerLock.lock()
		holds_locks = true
	elif not open and holds_locks:
		PlayerLock.unlock()
		holds_locks = false


func _exit_tree() -> void:
	if has_node("/root/InventoryManager") and InventoryManager.inventory_changed.is_connected(_refresh_slot):
		InventoryManager.inventory_changed.disconnect(_refresh_slot)
	if holds_locks:
		holds_locks = false
		PlayerLock.unlock()


func _setup_overlay_panels() -> void:
	if control_root == null or panel == null:
		return

	_layout_vbox = VBoxContainer.new()
	_layout_vbox.name = "InventoryLayout"
	_layout_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layout_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_layout_vbox.add_theme_constant_override("separation", 8)
	control_root.add_child(_layout_vbox)

	var card_style := StyleBoxFlat.new()
	card_style.bg_color = overlay_bg_color
	card_style.border_color = overlay_border_color
	card_style.set_border_width_all(1)
	card_style.set_corner_radius_all(4)
	card_style.content_margin_left = 10
	card_style.content_margin_right = 10
	card_style.content_margin_top = 6
	card_style.content_margin_bottom = 6

	# 1. Banner mode penyerahan di atas kotak inventory
	_banner_panel = PanelContainer.new()
	_banner_panel.name = "SubmissionBanner"
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_banner_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_banner_panel.add_theme_stylebox_override("panel", card_style.duplicate())
	_banner_panel.visible = false

	_banner_label = Label.new()
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_banner_label.add_theme_font_size_override("font_size", 13)
	_banner_label.add_theme_color_override("font_color", Color("#f2e3b6"))
	_banner_panel.add_child(_banner_label)
	_layout_vbox.add_child(_banner_panel)

	# 2. Panel grid inventory asli di tengah
	panel.reparent(_layout_vbox, false)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	# 3. Panel info slot aktif, pesan salah/kosong, dan petunjuk kontrol di bawah grid
	_hint_panel = PanelContainer.new()
	_hint_panel.name = "ControlHintPanel"
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_hint_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hint_panel.add_theme_stylebox_override("panel", card_style)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 3)
	_hint_panel.add_child(vbox)

	_selected_label = Label.new()
	_selected_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_selected_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_selected_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_selected_label.add_theme_font_size_override("font_size", 13)
	_selected_label.add_theme_color_override("font_color", Color("#f2f2f2"))
	vbox.add_child(_selected_label)

	_feedback_label = Label.new()
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feedback_label.add_theme_font_size_override("font_size", 12)
	_feedback_label.visible = false
	vbox.add_child(_feedback_label)

	_hint_label = Label.new()
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.add_theme_font_size_override("font_size", 12)
	_hint_label.add_theme_color_override("font_color", Color("#c8d0d6"))
	vbox.add_child(_hint_label)

	_layout_vbox.add_child(_hint_panel)


func _finalize_layout(original_panel_size: Vector2) -> void:
	if panel == null or grid == null:
		return
	# Pengaman jika ukuran grid sebelumnya bergantung pada offset manual PanelContainer
	if panel.custom_minimum_size == Vector2.ZERO:
		var grid_min := grid.get_combined_minimum_size()
		if grid_min.x < 100.0 or grid_min.y < 100.0:
			var fallback_w := clampf(original_panel_size.x, 260.0, 420.0) if original_panel_size.x > 0.0 else 360.0
			var fallback_h := clampf(original_panel_size.y, 260.0, 420.0) if original_panel_size.y > 0.0 else 360.0
			panel.custom_minimum_size = Vector2(fallback_w, fallback_h)
	_sync_overlay_widths()


func _sync_overlay_widths() -> void:
	if panel == null or _banner_panel == null or _hint_panel == null:
		return
	var target_width := maxf(maxf(panel.size.x, panel.get_combined_minimum_size().x), 320.0)
	_banner_panel.custom_minimum_size = Vector2(target_width, 0.0)
	_hint_panel.custom_minimum_size = Vector2(target_width, 0.0)


func _update_info_ui() -> void:
	if _banner_panel == null or _hint_panel == null:
		return

	if submission_mode:
		_banner_panel.visible = true
		_banner_label.text = "Serahkan Bahan: %s" % _get_item_display_name(required_item_id)
		_hint_label.text = submission_hint_text
	else:
		_banner_panel.visible = false
		_hint_label.text = browse_hint_text

	_selected_label.text = "Dipilih: %s" % _get_selected_slot_label()
	call_deferred("_sync_overlay_widths")


func _show_feedback(message: String, color: Color) -> void:
	if _feedback_label == null:
		return
	_feedback_label.text = message
	_feedback_label.add_theme_color_override("font_color", color)
	_feedback_label.visible = true
	_feedback_timer = 2.2
	call_deferred("_sync_overlay_widths")


func _clear_feedback() -> void:
	_feedback_timer = 0.0
	if _feedback_label != null:
		_feedback_label.text = ""
		_feedback_label.visible = false


func _load_item_names_from_dir(dir_path: String) -> void:
	if dir_path == "":
		return
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return

	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if not entry.begins_with("."):
			var full_path := dir_path.path_join(entry)
			if dir.current_is_dir():
				_load_item_names_from_dir(full_path)
			else:
				var clean_name := entry.trim_suffix(".remap")
				if clean_name.ends_with(".tres") or clean_name.ends_with(".res"):
					var res_path := dir_path.path_join(clean_name)
					if ResourceLoader.exists(res_path):
						var res := ResourceLoader.load(res_path)
						if res != null:
							var id_str := _read_first_string_prop(res, ["item_id", "id"])
							var title_str := _read_first_string_prop(res, ["display_name", "item_name", "name"])
							if id_str != "" and title_str != "":
								_auto_item_names[id_str] = title_str
		entry = dir.get_next()
	dir.list_dir_end()


func _read_first_string_prop(obj: Object, prop_names: Array[String]) -> String:
	for prop in prop_names:
		var val = obj.get(prop)
		if val != null and str(val) != "":
			return str(val)
	return ""


func _get_item_display_name(item_id: String) -> String:
	if item_display_names.has(item_id) and str(item_display_names[item_id]) != "":
		return str(item_display_names[item_id])
	if _auto_item_names.has(item_id):
		return str(_auto_item_names[item_id])
	return item_id


func _get_selected_slot_label() -> String:
	var slot: Slot = InventoryManager.get_slot(current_selection)
	if slot == null or slot.is_empty():
		return "Slot kosong"
	var qty = slot.get("quantity")
	if qty == null:
		qty = slot.get("amount")
	var display_name := _get_item_display_name(slot.item_id)
	if qty != null:
		return "%s (x%s)" % [display_name, str(qty)]
	return display_name
