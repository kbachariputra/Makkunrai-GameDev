extends StaticBody2D

@export var building_data: BuildingData

@onready var gambar_rumah: Sprite2D = $gambar_rumah
@onready var interaction_prompt: Label = $InteractionPrompt
@onready var interaction_area: Area2D = $"[rumah]interaction_area"

@onready var shop_ui = get_node("../../../ShopUI")

var player_nearby: bool = false
var shop_stock: Array[bool] = []


func _ready() -> void:
	interaction_prompt.hide()

	if building_data != null:
		# Load building texture
		if building_data.building_texture != null:
			gambar_rumah.texture = building_data.building_texture

		# Initialize independent shop stock
		if building_data.shop_data != null:
			for i in range(building_data.shop_data.shop_items.size()):
				shop_stock.append(false)


func _process(_delta: float) -> void:
	if player_nearby and not shop_ui.visible:
		if Input.is_action_just_pressed("interact"):
			interact_with_building()


func _on_rumahinteraction_area_body_entered(body: Node2D) -> void:
	if body.name == "sang_ibu":
		player_nearby = true
		interaction_prompt.show()


func _on_rumahinteraction_area_body_exited(body: Node2D) -> void:
	if body.name == "sang_ibu":
		player_nearby = false
		interaction_prompt.hide()


func interact_with_building() -> void:
	if building_data == null:
		return

	if building_data.shop_data == null:
		return

	shop_ui.open_shop(
		building_data.shop_data,
		shop_stock,
		building_data.etalase_texture
	)
