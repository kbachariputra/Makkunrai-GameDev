extends Node

signal inventory_changed(slot_index: int)
signal selected_changed(index: int)
signal inventory_full(item_id: String)

const ITEMS_FOLDER := "res://resources/items/"
const SLOT_COUNT: int = 16
const HOTBAR_SIZE: int = 4

var definitions: Dictionary = {}
var inventory: Array[Slot] = []
var selected_index: int = 0

func _ready() -> void:
	_load_definitions()
	for i in SLOT_COUNT:
		inventory.append(Slot.new())


func _load_definitions() -> void:
	definitions.clear()

	_load_items_from_directory(ITEMS_FOLDER)

	print("=== ITEM DEFINITIONS LOADED ===")
	print("Total items: ", definitions.size())
	print("Item IDs: ", definitions.keys())


func _load_items_from_directory(path: String) -> void:
	var dir := DirAccess.open(path)

	if dir == null:
		push_warning("InventoryManager: Folder not found: " + path)
		return

	dir.list_dir_begin()

	var file_name := dir.get_next()

	while file_name != "":
		if dir.current_is_dir():
			if file_name != "." and file_name != "..":
				var subfolder_path := path.path_join(file_name)
				_load_items_from_directory(subfolder_path)

		else:
			var clean_name := file_name.trim_suffix(".remap")

			if clean_name.ends_with(".tres"):
				var resource_path := path.path_join(clean_name)
				var resource = load(resource_path)

				if resource is ItemData:
					definitions[resource.item_id] = resource
				else:
					push_warning(
						"InventoryManager: Invalid ItemData: "
						+ resource_path
					)

		file_name = dir.get_next()

	dir.list_dir_end()
	
# Add item
func add_item(id: String, amount: int) -> int:
	if amount <= 0:
		push_warning("InventoryManager: Amount is 0 or under")
		return amount
	if not definitions.has(id):
		push_warning("InventoryManager: Unknown Object id: " + id)
		return amount
	
	var item: ItemData = definitions[id]
	var leftover: int = amount
	
	for i in inventory.size():
		var slot := inventory[i]
		if slot.item_id != id:
			continue
		var space := item.item_max_stack - slot.item_amount
		if space <= 0:
			continue
		var to_add := mini(space, leftover)
		slot.item_amount += to_add
		leftover -= to_add
		inventory_changed.emit(i)
		if leftover == 0:
			return 0
	
	for i in inventory.size():
		var slot := inventory[i]
		if not slot.is_empty():
			continue
		var to_add := mini(item.item_max_stack, leftover)
		slot.item_id = id
		slot.item_amount = to_add
		
		leftover -= to_add
		inventory_changed.emit(i)
		if leftover == 0:
			return 0

	if leftover > 0:
		inventory_full.emit(item.item_id)
	
	return leftover

func reset() -> void:
	for i in inventory.size():
		inventory[i].clear()
		inventory_changed.emit(i)
	selected_index = 0
	selected_changed.emit(selected_index)

func get_state() -> Dictionary:
	var slots: Array = []
	for slot in inventory:
		slots.append([slot.item_id, slot.item_amount])
	return {
		"slots": slots,
		"selected": selected_index
	}

func load_state(data: Dictionary) -> void:
	var slots: Array = data.get("slots", [])
	for i in inventory.size():
		var slot := inventory[i]
		slot.clear()
		if i < slots.size():
			var id := str(slots[i][0])
			var amount := int(slots[i][1])
			if definitions.has(id) and amount > 0:
				slot.item_id = id
				slot.item_amount = amount
		
		inventory_changed.emit(i)
	
	selected_index = clampi(int(data.get("selected", 0)), 0, HOTBAR_SIZE - 1)
	selected_changed.emit(selected_index)

# Remove item
func remove_item(id: String, amount: int = 1) -> bool:
	if amount <= 0 or not has_item(id, amount):
		return false
	
	var leftover := amount
	for i in inventory.size():
		var slot := inventory[i]
		if slot.item_id != id:
			continue
		
		var to_remove := mini(slot.item_amount, leftover)
		slot.item_amount -= to_remove
		leftover -= to_remove
		if slot.item_amount <= 0:
			slot.clear()
		inventory_changed.emit(i)
		if leftover == 0:
			break
	return true

# Has item + count item
func count_item(id: String) -> int:
	var total := 0
	for slot in inventory:
		if slot.item_id == id:
			total += slot.item_amount
	return total

func has_item(id: String, amount: int = 1) -> bool:
	return count_item(id) >= amount

# Get slot
func get_slot(index: int) -> Slot:
	if index < 0 or index >= inventory.size():
		return null
	return inventory[index]

func select_slot(index: int) -> void:
	if index < 0 or index >= HOTBAR_SIZE:
		push_warning("Invalid index " + str(index))
		return
	if index == selected_index:
		return
	
	selected_index = index
	selected_changed.emit(selected_index)
	
func get_selected_slot() -> Slot:
	return get_slot(selected_index)
