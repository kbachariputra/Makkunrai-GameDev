extends PanelContainer

signal slot_clicked(slot_ui: PanelContainer)
@onready var icon: TextureRect = $Icon
@onready var amount_label: Label = $AmountLabel
@onready var selection_frame: ColorRect = $SelectionFrame

func _ready() -> void:
	selection_frame.visible = false
	
func set_slot(slot: Slot) -> void:
	if slot == null or slot.is_empty():
		icon.texture = null
		amount_label.text = ""
		return

	if not InventoryManager.definitions.has(slot.item_id):
		push_warning("InventoryManager: Unknown Object ID: " + slot.item_id)
		icon.texture = null
		amount_label.text = ""
		return

	var item: ItemData = InventoryManager.definitions[slot.item_id]

	icon.texture = item.item_texture
	amount_label.text = str(slot.item_amount)


func set_selected(selected: bool) -> void:
	selection_frame.visible = selected

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			slot_clicked.emit(self)
