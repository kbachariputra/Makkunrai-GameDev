extends TextureButton

@onready var item_image: TextureRect = $ItemBackground/ItemImage
@onready var selection_highlight: Panel = $ItemBackground/SelectionHighlight

var item_data: ItemData = null


func _ready() -> void:
	selection_highlight.visible = false


func set_item(data: ItemData) -> void:
	item_data = data

	if item_data == null:
		clear_item()
		return

	item_image.texture = item_data.item_texture
	item_image.visible = item_data.item_texture != null


func clear_item() -> void:
	item_data = null
	item_image.texture = null
	item_image.visible = false
	set_selected(false)


func set_selected(value: bool) -> void:
	selection_highlight.visible = value
