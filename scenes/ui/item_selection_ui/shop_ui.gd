extends CanvasLayer

@onready var item_container = $ShopPanel/MainContainer/ItemCenter/ItemContainer
@onready var detail_name = $ShopPanel/MainContainer/DetailPanel/DetailMargin/DetailInfo/DetailName
@onready var detail_description = $ShopPanel/MainContainer/DetailPanel/DetailMargin/DetailInfo/DetailDescription
@onready var shop_title = $ShopPanel/MainContainer/ShopTitle
@onready var background_etalase: TextureRect = $ShopPanel/Background2
@export_group("Shop Audio")
@export var sfx_shop_open: AudioStream
@export var sfx_shop_close: AudioStream
@export var sfx_buy_success: AudioStream

var current_shop_items: Array = []
var current_shop_stock: Array[bool] = []

var selected_item: int = -1
var SHOP: ShopData

const COLUMNS: int = 5
const TOTAL_ITEMS: int = 15

var holds_locks := false

func _ready() -> void:
	visible = false
	clear_shop_display()


func clear_shop_display() -> void:
	var slots = item_container.get_children()

	for slot in slots:
		slot.clear_item()
		slot.set_selected(false)

	detail_name.text = ""
	detail_description.text = ""


func open_shop(shop_data: ShopData, shop_stock: Array[bool], etalase_texture: Texture2D = null) -> void:
	AudioManager.play_sfx(sfx_shop_open)
	
	if visible or PlayerLock.is_locked():
		return
	if etalase_texture != null:
		background_etalase.texture = etalase_texture
	if shop_data == null:
		return

	if shop_stock.size() != shop_data.shop_items.size():
		push_warning("Jumlah status stok tidak sesuai dengan jumlah item ShopData.")
		return

	SHOP = shop_data
	current_shop_items = shop_data.shop_items
	current_shop_stock = shop_stock
	
	shop_title.text = shop_data.shop_name

	clear_shop_display()

	var slots = item_container.get_children()

	for i in range(mini(slots.size(), TOTAL_ITEMS)):
		var slot = slots[i]

		if i < current_shop_items.size():
			if current_shop_stock[i]:
				slot.clear_item()
			else:
				slot.set_item(current_shop_items[i])
		else:
			slot.clear_item()

	selected_item = 0
	_set_open(true)

	update_selection()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return

	if not event.pressed or event.echo:
		return

	if not visible:
		return

	if event.keycode == KEY_ESCAPE:
		close_shop()

	elif event.keycode == KEY_W:
		move_selection(-1, 0)

	elif event.keycode == KEY_S:
		move_selection(1, 0)

	elif event.keycode == KEY_A:
		move_selection(0, -1)

	elif event.keycode == KEY_D:
		move_selection(0, 1)

	elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE:
		take_item()

	get_viewport().set_input_as_handled()


func move_selection(row_change: int, column_change: int) -> void:
	if selected_item < 0:
		return

	var row: int = floori(float(selected_item) / float(COLUMNS))
	var column: int = selected_item % COLUMNS

	row += row_change
	column += column_change

	if row < 0 or row >= 3:
		return

	if column < 0 or column >= COLUMNS:
		return

	selected_item = row * COLUMNS + column

	update_selection()


func update_selection() -> void:
	var slots = item_container.get_children()

	for i in range(slots.size()):
		slots[i].set_selected(i == selected_item)

	var item: ItemData = get_selected_item()

	if item == null:
		clear_item_detail()
		return

	if selected_item >= current_shop_stock.size():
		clear_item_detail()
		return

	if current_shop_stock[selected_item]:
		clear_item_detail()
		return

	show_item_detail(item)


func show_item_detail(item: ItemData) -> void:
	detail_name.text = item.item_name
	detail_description.text = item.item_description


func clear_item_detail() -> void:
	detail_name.text = ""
	detail_description.text = ""


func get_selected_item() -> ItemData:
	if selected_item < 0 or selected_item >= current_shop_items.size():
		return null

	return current_shop_items[selected_item]


func take_item() -> void:
	if selected_item < 0:
		return

	if selected_item >= current_shop_items.size():
		return

	if selected_item >= current_shop_stock.size():
		return
	
	AudioManager.play_sfx(sfx_buy_success)
	var item: ItemData = get_selected_item()

	if item == null:
		return

	if current_shop_stock[selected_item]:
		return

	var leftover := InventoryManager.add_item(item.item_id, 1)
	if leftover > 0:
		return
	
	if SHOP.quest_objective_id and item.item_id == SHOP.quest_item_id:
		ObjectiveManager.add_progress(SHOP.quest_objective_id)
	
	current_shop_stock[selected_item] = true
	item_container.get_child(selected_item).clear_item()
	update_selection()

func close_shop() -> void:
	AudioManager.play_sfx(sfx_shop_close)
	
	_set_open(false)
	selected_item = -1

	clear_shop_display()

	current_shop_items = []
	current_shop_stock = []

func _set_open(open: bool) -> void:
	visible = open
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
