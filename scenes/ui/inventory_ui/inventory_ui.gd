extends CanvasLayer

const SLOT_SCENE := preload("res://scenes/ui/inventory_ui/slot_ui.tscn")

@onready var grid: GridContainer = $Control/PanelContainer/GridContainer

var slot_uis: Array = []

func _ready() -> void:
	for i in InventoryManager.SLOT_COUNT:
		var slot_ui = SLOT_SCENE.instantiate()
		grid.add_child(slot_ui)
		slot_uis.append(slot_ui)
	
	InventoryManager.inventory_changed.connect(_refresh_slot)
	
	for i in slot_uis.size():
		_refresh_slot(i)
	
	visible = false

func _refresh_slot(index: int) -> void:
	slot_uis[index].set_slot(InventoryManager.get_slot(index))

func _unhandled_input(event: InputEvent) -> void:
	if PlayerLock.is_locked():
		return
	if event.is_action_pressed("toggle_inventory") and visible == false:
		visible = true
		$"../Hotbar".visible = false
	elif event.is_action_pressed("toggle_inventory") and visible == true:
		visible = false
		$"../Hotbar".visible = true
