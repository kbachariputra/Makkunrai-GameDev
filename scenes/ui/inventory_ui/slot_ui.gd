extends PanelContainer

@onready var icon: TextureRect = $Icon
@onready var amount_label: Label = $AmountLabel

func set_slot(slot: Slot) -> void:
	if slot == null or slot.is_empty():
		icon.texture = null
		amount_label.text = ""
		return
	
	if not InventoryManager.definitions.has(slot.item_id):
		push_warning("InventoryManager: Uknown Object id: " + InventoryManager.definitions[slot.item_id])
		icon.texture = null
		amount_label.text = ""
		return
	
	var item: ItemData = InventoryManager.definitions[slot.item_id]
	icon.texture = item.item_texture
	amount_label.text = str(slot.item_amount)
