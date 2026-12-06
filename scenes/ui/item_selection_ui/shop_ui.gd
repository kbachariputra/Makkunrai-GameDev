
extends CanvasLayer

@onready var item_container = $ShopPanel/MainContainer/ItemCenter/ItemContainer
@onready var detail_name = $ShopPanel/MainContainer/DetailPanel/DetailMargin/DetailInfo/DetailName
@onready var detail_description = $ShopPanel/MainContainer/DetailPanel/DetailMargin/DetailInfo/DetailDescription

var items = [
	{
		"name": "ayam",
		"description": "pok pok pok"
	},
	{}, {}, {}, {}, {},
	{}, {}, {}, {}, {},
	{}, {}, {}, {}
]

var selected_item = -1
var taken_items = []

const COLUMNS = 5
const TOTAL_ITEMS = 15


func _ready():
	setup_shop()
	visible = false


func setup_shop():
	var slots = item_container.get_children()

	taken_items.clear()

	for i in range(items.size()):
		taken_items.append(false)

		if i >= slots.size():
			break

		var slot = slots[i]

		var item_image = slot.get_node("ItemBackground/ItemImage")
		var highlight = slot.get_node("ItemBackground/SelectionHighlight")

		highlight.visible = false
		item_image.visible = not items[i].is_empty()


func _unhandled_key_input(event: InputEvent):
	if not event is InputEventKey:
		return

	if not event.pressed or event.echo:
		return

	# Jika toko belum terbuka, abaikan input
	if not visible:
		return

	# Menutup toko
	if event.keycode == KEY_ESCAPE:
		close_shop()

	# Navigasi
	elif event.keycode == KEY_W:
		move_selection(-1, 0)

	elif event.keycode == KEY_S:
		move_selection(1, 0)

	elif event.keycode == KEY_A:
		move_selection(0, -1)

	elif event.keycode == KEY_D:
		move_selection(0, 1)

	# Mengambil item
	elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE:
		take_item()

	get_viewport().set_input_as_handled()


func move_selection(row_change: int, column_change: int):
	if selected_item < 0:
		return

	var row = selected_item / COLUMNS
	var column = selected_item % COLUMNS

	row += row_change
	column += column_change

	if row < 0 or row >= 3:
		return

	if column < 0 or column >= COLUMNS:
		return

	selected_item = row * COLUMNS + column

	update_selection()


func update_selection():
	var slots = item_container.get_children()

	for i in range(slots.size()):
		var highlight = slots[i].get_node("ItemBackground/SelectionHighlight")
		highlight.visible = (i == selected_item)

	var item = get_selected_item()

	if item.is_empty() or taken_items[selected_item]:
		detail_name.text = ""
		detail_description.text = ""
	else:
		show_item_detail(item)


func show_item_detail(item: Dictionary):
	detail_name.text = item.get("name", "")
	detail_description.text = item.get("description", "")


func get_selected_item() -> Dictionary:
	if selected_item < 0 or selected_item >= items.size():
		return {}

	return items[selected_item]


func take_item():
	if selected_item < 0:
		return

	var item = get_selected_item()

	if item.is_empty():
		return

	if taken_items[selected_item]:
		return

	taken_items[selected_item] = true

	var slot = item_container.get_child(selected_item)
	var item_image = slot.get_node("ItemBackground/ItemImage")

	item_image.visible = false

	detail_name.text = ""
	detail_description.text = ""


func close_shop():
	visible = false
	selected_item = -1

	detail_name.text = ""
	detail_description.text = ""


func open_shop():
	visible = true
	selected_item = 0

	update_selection()
