extends Resource

class_name Slot

@export var item_id: String = ""
@export var item_amount: int = 0

func is_empty() -> bool:
	return item_id == "" or item_amount <= 0

func clear() -> void:
	item_id = ""
	item_amount = 0
