extends StaticBody2D

@export var building_data: BuildingData

@onready var gambar_rumah: Sprite2D = $gambar_rumah
@onready var interaction_prompt: Label = $InteractionPrompt

var player_nearby: bool = false
var shop_stock: Array[bool] = []
var shop_ui: Node

func _ready() -> void:
	shop_ui = get_tree().get_first_node_in_group("shop_ui")
	interaction_prompt.hide()

	if building_data != null:
		# Load building texture
		if building_data.building_texture != null:
			gambar_rumah.texture = building_data.building_texture

		# Initialize independent shop stock
		if building_data.shop_data != null:
			var stock_key := WorldState.id_for(self) + ":stock"
			if not WorldState.has_value(stock_key):
				var fresh: Array[bool] = []
				fresh.resize(building_data.shop_data.shop_items.size())
				fresh.fill(false)
				WorldState.set_value(stock_key, fresh)
			shop_stock = WorldState.get_value(stock_key)


func _process(_delta: float) -> void:
	if shop_ui != null and player_nearby and not shop_ui.visible:
		if Input.is_action_just_pressed("interact"):
			interact_with_building()


func _on_rumahinteraction_area_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_nearby = true
		interaction_prompt.show()


func _on_rumahinteraction_area_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_nearby = false
		interaction_prompt.hide()


func interact_with_building() -> void:
	if shop_ui == null:
		push_warning("No ShopUI found for " + name)
		return
	if building_data == null:
		return

	if building_data.shop_data == null:
		return

	shop_ui.open_shop(
		building_data.shop_data,
		shop_stock,
		building_data.etalase_texture
	)
