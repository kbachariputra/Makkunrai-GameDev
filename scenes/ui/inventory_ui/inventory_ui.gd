
extends CanvasLayer

signal item_submitted
signal submission_cancelled

const SLOT_SCENE := preload("res://scenes/ui/inventory_ui/slot_ui.tscn")
const COLUMNS: int = 4
const ROWS: int = 4

@onready var grid: GridContainer = $Control/PanelContainer/GridContainer

var slot_uis: Array = []

var current_selection: int = 0
var submission_mode: bool = false
var required_item_id: String = ""

var holds_locks := false

func _ready() -> void:
	for i in InventoryManager.SLOT_COUNT:
		var slot_ui = SLOT_SCENE.instantiate()
		grid.add_child(slot_ui)
		slot_uis.append(slot_ui)
	InventoryManager.inventory_changed.connect(_refresh_slot)
	for i in slot_uis.size():
		_refresh_slot(i)
	_update_selection()
	visible = false

func _refresh_slot(index: int) -> void:
	slot_uis[index].set_slot(InventoryManager.get_slot(index))

func _update_selection() -> void:
	for i in slot_uis.size():
		slot_uis[i].set_selected(i == current_selection)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return

	# Toggle inventory menggunakan B
	if event.is_action_pressed("toggle_inventory"):
		if submission_mode:
			_close_submission()
			submission_cancelled.emit()
			get_viewport().set_input_as_handled()
			return
		if PlayerLock.is_locked() and not visible:
			return
		_set_open(not visible)
		get_viewport().set_input_as_handled()
		return

	if not visible:
		return

	# Navigasi inventory menggunakan WASD
	if event.keycode == KEY_W:
		move_selection(-1, 0)

	elif event.keycode == KEY_S:
		move_selection(1, 0)

	elif event.keycode == KEY_A:
		move_selection(0, -1)

	elif event.keycode == KEY_D:
		move_selection(0, 1)

	elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
		submit_selected_item()
	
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

	_set_open(true)

	_update_selection()

	print("Submission Mode aktif!")
	print("Item yang dibutuhkan: ", required_item_id)

func submit_selected_item() -> void:
	var selected_slot: Slot = InventoryManager.get_slot(current_selection)

	if selected_slot == null or selected_slot.is_empty():
		print("Slot kosong!")
		return

	if selected_slot.item_id != required_item_id:
		print("Item tidak sesuai! Dibutuhkan: ", required_item_id)
		return

	# Kurangi 1 item dari inventory
	var success := InventoryManager.remove_item(required_item_id, 1)

	if success:
		print("Item berhasil disubmit!")
		_close_submission()
		item_submitted.emit()
	else:
		_close_submission()
		submission_cancelled.emit()
		

func _close_submission() -> void:
	submission_mode = false
	required_item_id = ""
	_set_open(false)


func _set_open(open: bool) -> void:
	visible = open
	var hotbar := get_node_or_null("../Hotbar")
	if hotbar != null:
		hotbar.visible = not open
	if open and not holds_locks:
		PlayerLock.lock()
		holds_locks = true
	elif not open and holds_locks:
		PlayerLock.unlock()
		holds_locks = false

func _exit_tree() -> void:
	if holds_locks:
		holds_locks = false
		PlayerLock.unlock()
		
