extends HBoxContainer

const SLOT_SCENE := preload("res://scenes/ui/inventory_ui/slot_ui.tscn")

var slot_uis: Array = []

func _ready() -> void:
	for i in InventoryManager.HOTBAR_SIZE:
		var slot_ui = SLOT_SCENE.instantiate()
		slot_ui.custom_minimum_size = Vector2(64, 64)
		add_child(slot_ui)
		slot_uis.append(slot_ui)
	
	InventoryManager.inventory_changed.connect(_refresh_slot)
	InventoryManager.selected_changed.connect(_update_selection)
	
	for i in slot_uis.size():
		_refresh_slot(i)
	_update_selection(InventoryManager.selected_index)

func _refresh_slot(index: int) -> void:
	if index >= InventoryManager.HOTBAR_SIZE:
		return
	slot_uis[index].set_slot(InventoryManager.get_slot(index))

func _update_selection(selected: int) -> void:
	for i in slot_uis.size():
		slot_uis[i].set_selected(i == selected)

func _unhandled_input(event: InputEvent) -> void:
	for i in InventoryManager.HOTBAR_SIZE:
		if event.is_action_pressed("hotbar_%d" % (i + 1)):
			InventoryManager.select_slot(i)
